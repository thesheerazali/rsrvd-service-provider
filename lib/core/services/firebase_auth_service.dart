import 'package:firebase_auth/firebase_auth.dart';

import 'app_log.dart';

/// Thin Firebase Auth wrapper used by [UserRepository].
class FirebaseAuthService {
  FirebaseAuthService({FirebaseAuth? auth}) : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;
  static const String _tag = 'AUTH';

  User? get currentUser => _auth.currentUser;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  Future<UserCredential> signUp({
    required String email,
    required String password,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    AppLog.i('signUp uid=${cred.user?.uid}', tag: _tag);
    return cred;
  }

  Future<UserCredential> signIn({
    required String email,
    required String password,
  }) async {
    final cred = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    AppLog.i('signIn uid=${cred.user?.uid}', tag: _tag);
    return cred;
  }

  Future<void> signOut() async {
    await _auth.signOut();
    AppLog.i('signOut', tag: _tag);
  }

  /// Maps Firebase Auth errors to short user-facing copy keys / messages.
  static String messageFor(Object error) {
    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'email-already-in-use':
          return 'auth_email_in_use';
        case 'invalid-email':
          return 'auth_invalid_email';
        case 'weak-password':
          return 'auth_weak_password';
        case 'user-not-found':
        case 'wrong-password':
        case 'invalid-credential':
          return 'auth_invalid_credentials';
        case 'too-many-requests':
          return 'auth_too_many_requests';
        case 'network-request-failed':
          return 'auth_network_error';
        default:
          return 'auth_failed';
      }
    }
    return 'auth_failed';
  }
}
