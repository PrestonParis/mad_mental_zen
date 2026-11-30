import 'package:flutter_test/flutter_test.dart';
import 'package:mental_zen/logic/reminder_policy.dart';

void main() {
  const s = ReminderSettings(hour: 20, quietStartHour: 22, quietEndHour: 7, dailyCap: 1);
  ReminderDecision at(int hour, {int delivered = 0, bool checkedIn = false, ReminderSettings settings = s}) =>
      decideReminder(settings: settings, localNow: DateTime(2026, 12, 10, hour), deliveredToday: delivered, checkedInToday: checkedIn);

  test('delivers in the normal case', () => expect(at(20).deliver, isTrue));
  test('suppressed when disabled', () => expect(at(20, settings: s.copyWith(enabled: false)).reason, 'disabled'));
  test('quiet hours wrap past midnight', () {
    expect(at(23).reason, 'quiet_hours');
    expect(at(3).reason, 'quiet_hours');
    expect(at(6).reason, 'quiet_hours');
    expect(at(7).deliver, isTrue); // boundary: quiet window ends at 7
    expect(at(22).reason, 'quiet_hours'); // boundary: starts at 22
  });
  test('daily cap is enforced (frequency cap)', () {
    expect(at(20, delivered: 1).reason, 'daily_cap');
    expect(at(20, delivered: 1, settings: s.copyWith(dailyCap: 2)).deliver, isTrue);
    expect(at(20, delivered: 2, settings: s.copyWith(dailyCap: 2)).reason, 'daily_cap');
  });
  test('no reminder after the user already checked in', () => expect(at(20, checkedIn: true).reason, 'already_checked_in'));
  test('every suppression has a human explanation', () {
    for (final r in ['disabled', 'quiet_hours', 'daily_cap', 'already_checked_in']) {
      expect(ReminderDecision.suppress(r).explanation, startsWith('Suppressed'));
    }
  });
  group('validate', () {
    test('valid default', () => expect(const ReminderSettings().validate(), isNull));
    test('cap out of range', () {
      expect(s.copyWith(dailyCap: 0).validate(), isNotNull);
      expect(s.copyWith(dailyCap: 4).validate(), isNotNull);
    });
    test('reminder inside quiet hours is rejected', () => expect(s.copyWith(hour: 23).validate(), isNotNull));
    test('equal start/end means no quiet window', () {
      expect(s.copyWith(quietStartHour: 0, quietEndHour: 0).isQuietHour(3), isFalse);
    });
  });
}
