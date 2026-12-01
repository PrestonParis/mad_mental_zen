import 'dart:async';

import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';

/// Runtime feature flags. Real-time updates mean a change published in the
/// Firebase console reaches an open app within seconds (live demo toggle).
class RemoteConfigService extends ChangeNotifier {
  RemoteConfigService(this._rc);
  final FirebaseRemoteConfig? _rc;
  StreamSubscription? _sub;

  static const defaults = <String, dynamic>{
    'ai_prompts_enabled': true,
    'seasonal_theme': 'default', // 'default' | 'winter'
    'journal_photos_enabled': true,
    'min_entries_for_ai': 5,
  };

  bool get aiPromptsEnabled => _rc?.getBool('ai_prompts_enabled') ?? true;
  String get seasonalTheme => _rc?.getString('seasonal_theme') ?? 'default';
  bool get journalPhotosEnabled => _rc?.getBool('journal_photos_enabled') ?? true;

  Future<void> init() async {
    final rc = _rc;
    if (rc == null) return;
    try {
      await rc.setConfigSettings(RemoteConfigSettings(
        fetchTimeout: const Duration(seconds: 10),
        minimumFetchInterval: kDebugMode ? Duration.zero : const Duration(hours: 1),
      ));
      await rc.setDefaults(defaults);
      await rc.fetchAndActivate();
    } catch (e) {
      debugPrint('Remote Config fetch failed, using defaults: $e');
    }
    _sub = rc.onConfigUpdated.listen((_) async {
      await rc.activate();
      notifyListeners();
    }, onError: (_) {});
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
