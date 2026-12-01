/// Build-time switches (pass with --dart-define).
///
///   USE_EMULATORS=true  Auth, Firestore, Storage and Functions run on the
///                       Firebase Local Emulator Suite (needed for Cloud
///                       Functions + Storage on the free Spark plan).
///   EMULATOR_HOST       10.0.2.2 for the Android emulator (default), or the
///                       computer's LAN IP for a physical phone.
class Env {
  static const bool useEmulators = bool.fromEnvironment('USE_EMULATORS');
  static const String emulatorHost = String.fromEnvironment('EMULATOR_HOST', defaultValue: '10.0.2.2');
}
