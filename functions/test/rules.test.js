// Security rules tests (MEN-U1: private by default).
// Run: firebase emulators:exec --only firestore,storage "npm --prefix functions run test:rules"
import { test, before, after, beforeEach } from "node:test";
import { readFileSync } from "node:fs";
import {
  initializeTestEnvironment, assertSucceeds, assertFails,
} from "@firebase/rules-unit-testing";
import { doc, getDoc, setDoc, updateDoc, deleteDoc, collection, getDocs } from "firebase/firestore";
import { ref, uploadBytes, getBytes } from "firebase/storage";

let env;
const mood = (dateKey, extra = {}) => ({ dateKey, score: 3, tags: ["sleep"], note: "", timezone: "America/New_York", ...extra });
const journal = (extra = {}) => ({ title: "Day", body: "Synthetic entry", version: 1, ...extra });

before(async () => {
  env = await initializeTestEnvironment({
    projectId: "demo-mental-zen-rules",
    firestore: { rules: readFileSync("../firestore.rules", "utf8"), host: "127.0.0.1", port: 8080 },
    storage: { rules: readFileSync("../storage.rules", "utf8"), host: "127.0.0.1", port: 9199 },
  });
});
after(async () => env.cleanup());
beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    await setDoc(doc(db, "users/alice"), { role: "user" });
    await setDoc(doc(db, "users/alice/moods/2026-12-01"), mood("2026-12-01"));
    await setDoc(doc(db, "users/alice/journal/j1"), journal());
    await setDoc(doc(db, "users/admin1"), { role: "admin" });
    await setDoc(doc(db, "resources/r1"), { title: "988", category: "crisis" });
  });
});

const as = (uid) => env.authenticatedContext(uid).firestore();
const anon = () => env.unauthenticatedContext().firestore();

// --- ownership / privacy ---
test("owner can read own mood and journal", async () => {
  await assertSucceeds(getDoc(doc(as("alice"), "users/alice/moods/2026-12-01")));
  await assertSucceeds(getDoc(doc(as("alice"), "users/alice/journal/j1")));
});
test("another account cannot read, list, edit or delete Alice's data", async () => {
  const bob = as("bob");
  await assertFails(getDoc(doc(bob, "users/alice/journal/j1")));
  await assertFails(getDocs(collection(bob, "users/alice/journal")));
  await assertFails(getDoc(doc(bob, "users/alice/moods/2026-12-01")));
  await assertFails(setDoc(doc(bob, "users/alice/moods/2026-12-02"), mood("2026-12-02")));
  await assertFails(deleteDoc(doc(bob, "users/alice/journal/j1")));
});
test("signed-out users cannot read anything private", async () => {
  await assertFails(getDoc(doc(anon(), "users/alice/journal/j1")));
  await assertFails(getDoc(doc(anon(), "resources/r1")));
});

// --- validation ---
test("mood score must be an int 1..5 and key must match the doc id", async () => {
  const db = as("alice");
  await assertSucceeds(setDoc(doc(db, "users/alice/moods/2026-12-02"), mood("2026-12-02", { score: 5 })));
  await assertFails(setDoc(doc(db, "users/alice/moods/2026-12-03"), mood("2026-12-03", { score: 6 })));
  await assertFails(setDoc(doc(db, "users/alice/moods/2026-12-03"), mood("2026-12-03", { score: 0 })));
  await assertFails(setDoc(doc(db, "users/alice/moods/2026-12-03"), mood("2026-12-03", { score: "5" })));
  await assertFails(setDoc(doc(db, "users/alice/moods/2026-12-03"), mood("2026-12-04")));
  await assertFails(setDoc(doc(db, "users/alice/moods/not-a-date"), mood("not-a-date")));
  await assertFails(setDoc(doc(db, "users/alice/moods/2026-12-03"), mood("2026-12-03", { note: "x".repeat(281) })));
  await assertFails(setDoc(doc(db, "users/alice/moods/2026-12-03"), mood("2026-12-03", { extra: true })));
});

// --- conflict recovery (optimistic concurrency) ---
test("journal update must advance version by exactly one", async () => {
  const db = as("alice");
  await assertSucceeds(updateDoc(doc(db, "users/alice/journal/j1"), { body: "edit A", version: 2 }));
  // A stale device still thinks version is 1 and tries to write version 2.
  await assertFails(updateDoc(doc(db, "users/alice/journal/j1"), { body: "stale edit", version: 2 }));
  await assertFails(updateDoc(doc(db, "users/alice/journal/j1"), { body: "skip", version: 9 }));
});
test("new journal entries start at version 1", async () => {
  await assertFails(setDoc(doc(as("alice"), "users/alice/journal/j2"), journal({ version: 5 })));
});

// --- roles ---
test("users cannot promote themselves to admin", async () => {
  await assertFails(setDoc(doc(as("carol"), "users/carol"), { role: "admin" }));
  await assertSucceeds(setDoc(doc(as("carol"), "users/carol"), { role: "user" }));
  await assertFails(updateDoc(doc(as("alice"), "users/alice"), { role: "admin" }));
});
test("only admins can write public resources; any signed-in user can read", async () => {
  await assertSucceeds(getDoc(doc(as("alice"), "resources/r1")));
  await assertFails(setDoc(doc(as("alice"), "resources/r2"), { title: "x" }));
  await assertSucceeds(setDoc(doc(as("admin1"), "resources/r2"), { title: "x", category: "sleep" }));
});

// --- server-owned data and AI privacy boundary ---
test("clients cannot write server-computed stats", async () => {
  await assertFails(setDoc(doc(as("alice"), "users/alice/stats/summary"), { currentStreak: 999 }));
});
test("AI prompt records may only store scores/tags inputs (never journal text)", async () => {
  const db = as("alice");
  await assertSucceeds(setDoc(doc(db, "users/alice/aiPrompts/p1"), { inputs: { scores: [3], tags: [], count: 1 }, theme: "steady" }));
  await assertFails(setDoc(doc(db, "users/alice/aiPrompts/p2"), { inputs: { scores: [3], journalText: "secret" }, theme: "steady" }));
});
test("deletion request only for yourself", async () => {
  await assertSucceeds(setDoc(doc(as("alice"), "deletionRequests/alice"), { status: "pending", requestedAt: 1 }));
  await assertFails(setDoc(doc(as("bob"), "deletionRequests/alice"), { status: "pending", requestedAt: 1 }));
});

// --- storage ---
test("journal photos are private to their owner and must be images < 5MB", async () => {
  const png = new Uint8Array([137, 80, 78, 71]);
  const aliceStorage = env.authenticatedContext("alice").storage();
  await assertSucceeds(uploadBytes(ref(aliceStorage, "users/alice/journal/p.png"), png, { contentType: "image/png" }));
  await assertFails(uploadBytes(ref(aliceStorage, "users/alice/journal/a.txt"), png, { contentType: "text/plain" }));
  await assertFails(getBytes(ref(env.authenticatedContext("bob").storage(), "users/alice/journal/p.png")));
  await assertFails(uploadBytes(ref(env.authenticatedContext("bob").storage(), "users/alice/journal/x.png"), png, { contentType: "image/png" }));
});
