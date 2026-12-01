import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_storage/firebase_storage.dart';

import 'analytics_service.dart';
import 'journal_repository.dart';
import 'mood_repository.dart';
import 'notification_service.dart';
import 'profile_repository.dart';
import 'resources_repository.dart';

/// Everything the screens need, created once in main.dart.
class AppServices {
  AppServices({
    required FirebaseFirestore db,
    required FirebaseStorage? storage,
    required FirebaseAnalytics analytics,
    required this.notifications,
  })  : moods = MoodRepository(db),
        journal = JournalRepository(db, storage),
        resources = ResourcesRepository(db),
        profile = ProfileRepository(db),
        analytics = AnalyticsService(analytics);

  final MoodRepository moods;
  final JournalRepository journal;
  final ResourcesRepository resources;
  final ProfileRepository profile;
  final AnalyticsService analytics;
  final NotificationService notifications;
}
