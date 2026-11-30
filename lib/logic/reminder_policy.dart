/// Decides whether a reminder may be delivered right now. Every "no" carries a
/// reason so the app can show the user *why* a reminder was suppressed
/// (Must-Solve: reminders that help without causing notification fatigue).
class ReminderSettings {
  const ReminderSettings({
    this.enabled = true,
    this.hour = 20,
    this.minute = 0,
    this.quietStartHour = 22,
    this.quietEndHour = 7,
    this.dailyCap = 1,
  });

  final bool enabled;
  final int hour;
  final int minute;

  /// Quiet hours may wrap past midnight (22 -> 7).
  final int quietStartHour;
  final int quietEndHour;

  /// Max reminders delivered per local day (1..3).
  final int dailyCap;

  static const int maxCap = 3;

  String? validate() {
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return 'Invalid reminder time.';
    if (quietStartHour < 0 || quietStartHour > 23 || quietEndHour < 0 || quietEndHour > 23) {
      return 'Invalid quiet hours.';
    }
    if (dailyCap < 1 || dailyCap > maxCap) return 'Daily cap must be between 1 and $maxCap.';
    if (isQuietHour(hour)) return 'Reminder time falls inside your quiet hours.';
    return null;
  }

  bool isQuietHour(int h) {
    if (quietStartHour == quietEndHour) return false; // no quiet window
    if (quietStartHour < quietEndHour) return h >= quietStartHour && h < quietEndHour;
    return h >= quietStartHour || h < quietEndHour; // wraps midnight
  }

  Map<String, dynamic> toMap() => {
        'enabled': enabled,
        'hour': hour,
        'minute': minute,
        'quietStartHour': quietStartHour,
        'quietEndHour': quietEndHour,
        'dailyCap': dailyCap,
      };

  factory ReminderSettings.fromMap(Map<String, dynamic>? m) {
    if (m == null) return const ReminderSettings();
    return ReminderSettings(
      enabled: (m['enabled'] ?? true) as bool,
      hour: (m['hour'] ?? 20) as int,
      minute: (m['minute'] ?? 0) as int,
      quietStartHour: (m['quietStartHour'] ?? 22) as int,
      quietEndHour: (m['quietEndHour'] ?? 7) as int,
      dailyCap: (m['dailyCap'] ?? 1) as int,
    );
  }

  ReminderSettings copyWith({bool? enabled, int? hour, int? minute, int? quietStartHour, int? quietEndHour, int? dailyCap}) =>
      ReminderSettings(
        enabled: enabled ?? this.enabled,
        hour: hour ?? this.hour,
        minute: minute ?? this.minute,
        quietStartHour: quietStartHour ?? this.quietStartHour,
        quietEndHour: quietEndHour ?? this.quietEndHour,
        dailyCap: dailyCap ?? this.dailyCap,
      );
}

class ReminderDecision {
  const ReminderDecision.deliver() : deliver = true, reason = 'ok';
  const ReminderDecision.suppress(this.reason) : deliver = false;

  final bool deliver;

  /// 'ok', 'disabled', 'quiet_hours', 'daily_cap', 'already_checked_in'
  final String reason;

  String get explanation => switch (reason) {
        'ok' => 'Reminder delivered.',
        'disabled' => 'Suppressed: reminders are turned off.',
        'quiet_hours' => 'Suppressed: it is inside your quiet hours.',
        'daily_cap' => 'Suppressed: daily reminder limit reached.',
        'already_checked_in' => 'Suppressed: you already checked in today.',
        _ => 'Suppressed.',
      };
}

/// Pure decision function, shared logic mirrored in functions/index.js.
ReminderDecision decideReminder({
  required ReminderSettings settings,
  required DateTime localNow,
  required int deliveredToday,
  required bool checkedInToday,
}) {
  if (!settings.enabled) return const ReminderDecision.suppress('disabled');
  if (settings.isQuietHour(localNow.hour)) return const ReminderDecision.suppress('quiet_hours');
  if (checkedInToday) return const ReminderDecision.suppress('already_checked_in');
  if (deliveredToday >= settings.dailyCap) return const ReminderDecision.suppress('daily_cap');
  return const ReminderDecision.deliver();
}
