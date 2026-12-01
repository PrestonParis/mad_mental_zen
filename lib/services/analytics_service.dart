import 'package:firebase_analytics/firebase_analytics.dart';

/// Custom events. Together they form the funnel shown in the demo:
/// sign_up -> mood_logged -> ai_prompt_shown -> ai_prompt_used -> journal_saved
/// No event carries journal text, notes, or the mood score itself.
class AnalyticsService {
  AnalyticsService(this._a);
  final FirebaseAnalytics _a;

  Future<void> signUp(String method) => _a.logSignUp(signUpMethod: method);
  Future<void> login(String method) => _a.logLogin(loginMethod: method);
  Future<void> moodLogged({required bool revised, required int tagCount}) =>
      _a.logEvent(name: 'mood_logged', parameters: {'revised': revised ? 1 : 0, 'tag_count': tagCount});
  Future<void> aiPromptShown(String themeOrAbstain) =>
      _a.logEvent(name: 'ai_prompt_shown', parameters: {'result': themeOrAbstain});
  Future<void> aiPromptUsed(String theme) => _a.logEvent(name: 'ai_prompt_used', parameters: {'theme': theme});
  Future<void> aiPromptRated(bool helpful) =>
      _a.logEvent(name: 'ai_prompt_rated', parameters: {'helpful': helpful ? 1 : 0});
  Future<void> journalSaved({required bool isNew, required bool fromPrompt}) => _a.logEvent(
      name: 'journal_saved', parameters: {'is_new': isNew ? 1 : 0, 'from_prompt': fromPrompt ? 1 : 0});
  Future<void> journalConflict(String resolution) =>
      _a.logEvent(name: 'journal_conflict', parameters: {'resolution': resolution});
  Future<void> reminderDecision(String reason) =>
      _a.logEvent(name: 'reminder_decision', parameters: {'reason': reason});
  Future<void> resourceOpened(String category) =>
      _a.logEvent(name: 'resource_opened', parameters: {'category': category});
}
