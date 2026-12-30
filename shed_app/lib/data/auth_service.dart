import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../app/config.dart';
import 'models.dart';

/// Proves who the user is. The role and profile always come from the backend.
abstract class AuthService {
  bool get isConfigured;

  /// Must finish before any other call. Returns true if a user is already signed in.
  Future<bool> init();

  /// Returns false when the user closes the Google window without choosing an account.
  Future<bool> signInWithGoogle();

  Future<void> signOut();

  /// Current Firebase ID token (refreshed automatically), or null when signed out.
  Future<String?> idToken();
}

class FirebaseAuthService implements AuthService {
  bool _ready = false;

  @override
  bool get isConfigured => FirebaseConfig.isConfigured;

  @override
  Future<bool> init() async {
    if (!isConfigured) return false;
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: FirebaseConfig.apiKey,
        appId: FirebaseConfig.appId,
        messagingSenderId: FirebaseConfig.messagingSenderId,
        projectId: FirebaseConfig.projectId,
        authDomain: '${FirebaseConfig.projectId}.firebaseapp.com',
      ),
    );
    if (!kIsWeb) {
      await GoogleSignIn.instance.initialize(serverClientId: FirebaseConfig.googleWebClientId);
    }
    _ready = true;
    // On web the saved user is only known once the first event arrives.
    return await FirebaseAuth.instance.authStateChanges().first != null;
  }

  @override
  Future<bool> signInWithGoogle() async {
    if (!_ready) {
      throw const RepositoryException('Google sign-in is not available right now.', code: 'AUTH_INIT');
    }
    try {
      if (kIsWeb) {
        await FirebaseAuth.instance.signInWithPopup(
          GoogleAuthProvider()..setCustomParameters({'prompt': 'select_account'}),
        );
      } else {
        final account = await GoogleSignIn.instance.authenticate();
        await FirebaseAuth.instance.signInWithCredential(
          GoogleAuthProvider.credential(idToken: account.authentication.idToken),
        );
      }
      return true;
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return false;
      debugPrint('Google sign-in failed: ${e.code} ${e.description}');
      throw const RepositoryException('Google sign-in failed. Please try again.', code: 'GOOGLE');
    } on FirebaseAuthException catch (e) {
      if (e.code == 'popup-closed-by-user' || e.code == 'cancelled-popup-request') return false;
      debugPrint('Firebase sign-in failed: ${e.code} ${e.message}');
      throw RepositoryException(
        switch (e.code) {
          'network-request-failed' => 'No internet connection. Please try again.',
          'popup-blocked' => 'Your browser blocked the Google window. Allow pop-ups and try again.',
          'user-disabled' => 'This account is disabled. Please contact SheD support.',
          _ => 'Google sign-in failed. Please try again.',
        },
        code: e.code,
      );
    }
  }

  @override
  Future<void> signOut() async {
    if (!_ready) return;
    await FirebaseAuth.instance.signOut();
    if (!kIsWeb) await GoogleSignIn.instance.signOut();
  }

  @override
  Future<String?> idToken() async =>
      _ready ? FirebaseAuth.instance.currentUser?.getIdToken() : null;
}

final authServiceProvider = Provider<AuthService>((ref) => FirebaseAuthService());
