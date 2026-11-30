// Mental Zen Cloud Functions (2nd gen).
//
//   onMoodWritten        Firestore trigger: recomputes users/{uid}/stats/summary
//                        whenever a mood entry is created/updated/deleted, and
//                        sends a streak-milestone push. Idempotent via event id.
//   onDeletionRequested  Firestore trigger: deletes every document and photo a
//                        user owns when they request account data deletion.
//   sendDailyReminders   HTTPS endpoint (would be a scheduled job on Blaze):
//                        applies the reminder policy per user (quiet hours,
//                        daily cap, already-checked-in) and logs every
//                        delivery or suppression with its reason.
//
// Runs on the Firebase Local Emulator Suite (the project is on the free Spark
// plan); `firebase deploy --only functions` works unchanged on Blaze.
import { onDocumentWritten, onDocumentCreated } from "firebase-functions/v2/firestore";
import { onRequest } from "firebase-functions/v2/https";
import { logger } from "firebase-functions/v2";
import { initializeApp } from "firebase-admin/app";
import { getFirestore, FieldValue } from "firebase-admin/firestore";
import { getStorage } from "firebase-admin/storage";
import { getMessaging } from "firebase-admin/messaging";
import { computeStats } from "./stats.js";
import { decideReminder, localParts } from "./reminderPolicy.js";

initializeApp();
const db = getFirestore();
const STREAK_MILESTONES = new Set([3, 7, 14, 30]);

/** Records an event id once; returns false if it was already processed. */
async function claimEvent(eventId) {
  const ref = db.doc(`processedEvents/${eventId}`);
  try {
    await ref.create({ at: FieldValue.serverTimestamp() });
    return true;
  } catch (e) {
    if (e.code === 6 /* ALREADY_EXISTS */) return false;
    throw e;
  }
}

async function sendPush(token, title, body, data) {
  if (!token) return "no_token";
  try {
    await getMessaging().send({ token, notification: { title, body }, data, android: { priority: "high" } });
    return "sent";
  } catch (e) {
    // In the emulator there are no production FCM credentials, so delivery
    // can fail; we record it instead of crashing the trigger.
    logger.warn("FCM send failed", { code: e.code, message: e.message });
    return "delivery_failed";
  }
}

export const onMoodWritten = onDocumentWritten("users/{uid}/moods/{dateKey}", async (event) => {
  // Triggers are delivered at-least-once: skip duplicates.
  if (!(await claimEvent(event.id))) {
    logger.info("duplicate event ignored", { id: event.id });
    return;
  }
  const { uid } = event.params;
  const userSnap = await db.doc(`users/${uid}`).get();
  const tz = userSnap.get("timezone") || "UTC";
  const { dateKey: todayKey } = localParts(new Date(), tz);

  const moods = await db.collection(`users/${uid}/moods`).select("dateKey", "score").get();
  const entries = moods.docs.map((d) => ({ dateKey: d.get("dateKey"), score: d.get("score") }));
  const stats = computeStats(entries, todayKey);

  const summaryRef = db.doc(`users/${uid}/stats/summary`);
  const before = (await summaryRef.get()).get("currentStreak") ?? 0;
  await summaryRef.set({ ...stats, updatedAt: FieldValue.serverTimestamp() });

  // Notify only when the streak *reaches* a milestone (not on every rewrite).
  if (stats.currentStreak > before && STREAK_MILESTONES.has(stats.currentStreak)) {
    const result = await sendPush(
      userSnap.get("fcmToken"),
      "Nice consistency",
      `You have checked in ${stats.currentStreak} days in a row.`,
      { route: "/trends" },
    );
    logger.info("streak milestone", { uid, streak: stats.currentStreak, result });
  }
});

export const onDeletionRequested = onDocumentCreated("deletionRequests/{uid}", async (event) => {
  if (!(await claimEvent(event.id))) return;
  const { uid } = event.params;
  // recursiveDelete removes users/{uid} and every subcollection under it.
  await db.recursiveDelete(db.doc(`users/${uid}`));
  try {
    await getStorage().bucket().deleteFiles({ prefix: `users/${uid}/` });
  } catch (e) {
    logger.warn("storage cleanup failed", { uid, message: e.message });
  }
  await event.data.ref.set({ status: "done", completedAt: FieldValue.serverTimestamp() }, { merge: true });
  logger.info("user data deleted", { uid });
});

export const sendDailyReminders = onRequest(async (req, res) => {
  const now = req.query.now ? new Date(String(req.query.now)) : new Date();
  if (Number.isNaN(now.getTime())) {
    res.status(400).json({ error: "invalid now" });
    return;
  }
  const users = await db.collection("users").get();
  const results = [];
  for (const u of users.docs) {
    const settings = u.get("reminders") || {};
    const { dateKey, hour } = localParts(now, u.get("timezone"));
    const logRef = db.collection(`users/${u.id}/reminderLog`);
    const [delivered, checkedIn] = await Promise.all([
      logRef.where("dateKey", "==", dateKey).where("delivered", "==", true).count().get(),
      db.doc(`users/${u.id}/moods/${dateKey}`).get(),
    ]);
    const decision = decideReminder({
      settings,
      localHour: hour,
      deliveredToday: delivered.data().count,
      checkedInToday: checkedIn.exists,
    });
    let delivery = null;
    if (decision.deliver) {
      delivery = await sendPush(u.get("fcmToken"), "Mental Zen check-in", "How are you feeling today?", { route: "/mood" });
    }
    await logRef.add({
      dateKey,
      source: "server",
      delivered: decision.deliver,
      reason: decision.reason,
      delivery,
      at: FieldValue.serverTimestamp(),
    });
    results.push({ uid: u.id, ...decision, delivery });
  }
  res.json({ checked: results.length, results });
});
