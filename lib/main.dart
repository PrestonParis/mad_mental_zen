import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'config/env.dart';
import 'firebase_options.dart';
import 'services/app_services.dart';
import 'services/auth_service.dart';
import 'services/notification_service.dart';
import 'services/remote_config_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Crashlytics: report uncaught Flutter and platform errors.
  FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
  PlatformDispatcher.instance.onError = (error, stack) {
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
    return true;
  };

  final auth = FirebaseAuth.instance;
  final db = FirebaseFirestore.instance;
  FirebaseStorage? storage;

  if (Env.useEmulators) {
    // Auth, Firestore, Storage and the Cloud Functions triggers run locally
    // (Spark plan). Analytics, Crashlytics, Remote Config and FCM always use
    // the real Firebase project.
    await auth.useAuthEmulator(Env.emulatorHost, 9099);
    db.useFirestoreEmulator(Env.emulatorHost, 8080);
    storage = FirebaseStorage.instance;
    await storage.useStorageEmulator(Env.emulatorHost, 9199);
  }
  // Offline persistence: entries written offline sync when back online.
  db.settings = const Settings(persistenceEnabled: true);

  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  final notifications = NotificationService(FirebaseMessaging.instance);
  await notifications.init();

  final remoteConfig = RemoteConfigService(FirebaseRemoteConfig.instance);
  unawaited(remoteConfig.init());

  final services = AppServices(
    db: db,
    storage: storage,
    analytics: FirebaseAnalytics.instance,
    notifications: notifications,
  );

  if (kDebugMode) debugPrint('Mental Zen starting (emulators: ${Env.useEmulators})');

  runApp(MultiProvider(
    providers: [
      Provider.value(value: services),
      ChangeNotifierProvider(create: (_) => AuthService(auth, db)),
      ChangeNotifierProvider.value(value: remoteConfig),
    ],
    child: const MentalZenApp(),
  ));
}
