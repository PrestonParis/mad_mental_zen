import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../logic/reminder_policy.dart';

/// Background FCM handler (must be a top-level function).
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Notification messages are shown by the system; nothing else to do.
}

/// Local daily reminders + Firebase Cloud Messaging.
///
/// Fatigue controls: reminders are never scheduled inside quiet hours, at
/// most [ReminderSettings.dailyCap] per day, and today's remaining reminders
/// are cancelled once the user checks in.
class NotificationService {
  NotificationService(this._messaging);

  final FirebaseMessaging? _messaging;
  final _local = FlutterLocalNotificationsPlugin();

  /// Routes to open from a tapped notification (deep links), e.g. '/mood'.
  final _routes = StreamController<String>.broadcast();
  Stream<String> get routeRequests => _routes.stream;

  /// Foreground FCM messages, shown as an in-app banner.
  final _inApp = StreamController<RemoteMessage>.broadcast();
  Stream<RemoteMessage> get foregroundMessages => _inApp.stream;

  static const _channel = AndroidNotificationDetails(
    'reminders',
    'Check-in reminders',
    channelDescription: 'Gentle daily mood check-in reminders',
    importance: Importance.defaultImportance,
  );
  static const _details = NotificationDetails(android: _channel);
  static const topic = 'wellness_tips';
  static const _baseId = 100;

  Future<void> init() async {
    tzdata.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation((await FlutterTimezone.getLocalTimezone()).identifier));
    } catch (_) {/* stays UTC */}

    await _local.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')),
      onDidReceiveNotificationResponse: (r) => _routes.add(r.payload ?? '/mood'),
    );
    final launch = await _local.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp == true) {
      scheduleMicrotask(() => _routes.add(launch!.notificationResponse?.payload ?? '/mood'));
    }

    final m = _messaging;
    if (m == null) return;
    FirebaseMessaging.onMessage.listen(_inApp.add);
    FirebaseMessaging.onMessageOpenedApp.listen((msg) => _routes.add(msg.data['route'] as String? ?? '/'));
    final initial = await m.getInitialMessage();
    if (initial != null) scheduleMicrotask(() => _routes.add(initial.data['route'] as String? ?? '/'));
  }

  /// Asks for permission. Returns false if the user denied notifications.
  Future<bool> requestPermission() async {
    final android = _local.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    final granted = await android?.requestNotificationsPermission() ?? true;
    await _messaging?.requestPermission();
    return granted;
  }

  /// Registers with FCM and returns the device token (or null if FCM is
  /// unavailable, e.g. no Google Play services or no network).
  Future<String?> fcmToken() async {
    final m = _messaging;
    if (m == null) return null;
    try {
      final next = m.onRegistered.first.timeout(const Duration(seconds: 10));
      await m.register();
      return await next;
    } catch (e) {
      debugPrint('FCM token unavailable: $e');
      return null;
    }
  }

  /// Emits refreshed tokens after registration.
  Stream<String> get tokenRefresh => _messaging?.onRegistered ?? const Stream.empty();

  Future<void> setTipsSubscription(bool on) async {
    final m = _messaging;
    if (m == null) return;
    on ? await m.subscribeToTopic(topic) : await m.unsubscribeFromTopic(topic);
  }

  /// The times (hour, minute) that will actually be scheduled each day, after
  /// applying the cap and skipping quiet hours. Extra reminders are 3h apart.
  static List<(int, int)> plannedSlots(ReminderSettings s) {
    if (!s.enabled) return const [];
    final out = <(int, int)>[];
    for (var i = 0; i < s.dailyCap; i++) {
      final h = s.hour + i * 3;
      if (h > 23) break;
      if (s.isQuietHour(h)) continue;
      out.add((h, s.minute));
    }
    return out;
  }

  /// (Re)schedules the daily reminders. If [checkedInToday], today's slots
  /// are skipped and reminders start tomorrow.
  Future<List<(int, int)>> schedule(ReminderSettings s, {required bool checkedInToday}) async {
    for (var i = 0; i < ReminderSettings.maxCap; i++) {
      await _local.cancel(id: _baseId + i);
    }
    final slots = plannedSlots(s);
    final now = tz.TZDateTime.now(tz.local);
    for (var i = 0; i < slots.length; i++) {
      final (h, m) = slots[i];
      var when = tz.TZDateTime(tz.local, now.year, now.month, now.day, h, m);
      if (checkedInToday || !when.isAfter(now)) when = when.add(const Duration(days: 1));
      try {
        await _local.zonedSchedule(
          id: _baseId + i,
          title: 'How are you today?',
          body: 'Take 10 seconds to log your mood.',
          scheduledDate: when,
          notificationDetails: _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.time,
          payload: '/mood',
        );
      } catch (e) {
        debugPrint('schedule failed: $e');
      }
    }
    return slots;
  }

  Future<void> showNow({required String title, required String body, String route = '/mood'}) =>
      _local.show(id: 1, title: title, body: body, notificationDetails: _details, payload: route);
}
