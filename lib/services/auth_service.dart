import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Wraps Firebase Auth and makes sure every signed-in user has a profile
/// document (users/{uid}) with role 'user' and their device timezone.
class AuthService extends ChangeNotifier {
  AuthService(this._auth, this._db) {
    _sub = _auth.authStateChanges().listen((u) async {
      _user = u;
      if (u != null) await _ensureProfile(u);
      _ready = true;
      notifyListeners();
    });
  }

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  late final StreamSubscription<User?> _sub;
  User? _user;
  bool _ready = false;
  bool _googleInitialized = false;

  User? get user => _user;
  bool get ready => _ready;
  bool get signedIn => _user != null;

  Future<void> _ensureProfile(User u) async {
    final ref = _db.doc('users/${u.uid}');
    String tz = 'UTC';
    try {
      tz = (await FlutterTimezone.getLocalTimezone()).identifier;
    } catch (_) {/* keep UTC */}
    try {
      final snap = await ref.get();
      if (!snap.exists) {
        await ref.set({
          'role': 'user',
          'displayName': u.displayName ?? u.email?.split('@').first ?? 'Friend',
          'timezone': tz,
          'createdAt': FieldValue.serverTimestamp(),
        });
      } else if (snap.data()?['timezone'] != tz) {
        await ref.update({'timezone': tz});
      }
    } catch (e) {
      debugPrint('profile setup failed: $e'); // offline: retried next launch
    }
  }

  Future<String?> signIn(String email, String password) =>
      _guard(() => _auth.signInWithEmailAndPassword(email: email.trim(), password: password));

  Future<String?> signUp(String email, String password) =>
      _guard(() => _auth.createUserWithEmailAndPassword(email: email.trim(), password: password));

  Future<String?> resetPassword(String email) => _guard(() => _auth.sendPasswordResetEmail(email: email.trim()));

  Future<String?> signInWithGoogle() => _guard(() async {
        final g = GoogleSignIn.instance;
        if (!_googleInitialized) {
          await g.initialize();
          _googleInitialized = true;
        }
        final account = await g.authenticate();
        final idToken = account.authentication.idToken;
        await _auth.signInWithCredential(GoogleAuthProvider.credential(idToken: idToken));
      });

  Future<void> signOut() async {
    await _auth.signOut();
    if (_googleInitialized) await GoogleSignIn.instance.signOut();
  }

  /// Runs an auth call and converts failures into a friendly message.
  Future<String?> _guard(Future<void> Function() action) async {
    try {
      await action();
      return null;
    } on FirebaseAuthException catch (e) {
      return authErrorMessage(e.code);
    } on GoogleSignInException catch (e) {
      return e.code == GoogleSignInExceptionCode.canceled ? 'Google sign-in was cancelled.' : 'Google sign-in failed.';
    } catch (e) {
      return 'Something went wrong. Check your connection and try again.';
    }
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}

String authErrorMessage(String code) => switch (code) {
      'invalid-email' => 'That email address is not valid.',
      'user-disabled' => 'This account has been disabled.',
      'user-not-found' || 'wrong-password' || 'invalid-credential' => 'Email or password is incorrect.',
      'email-already-in-use' => 'An account already exists for that email.',
      'weak-password' => 'Password must be at least 6 characters.',
      'too-many-requests' => 'Too many attempts. Try again in a few minutes.',
      'network-request-failed' => 'No connection. Check your network and try again.',
      'operation-not-allowed' => 'This sign-in method is not enabled for the project.',
      _ => 'Sign-in failed ($code).',
    };

/// Client-side checks before calling Firebase (invalid input path).
String? validateCredentials(String email, String password) {
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim())) return 'Enter a valid email.';
  if (password.length < 6) return 'Password must be at least 6 characters.';
  return null;
}
