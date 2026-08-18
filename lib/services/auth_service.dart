import 'package:firebase_auth/firebase_auth.dart';

/// A friendly, non-apologising message for an auth failure (Section 4).
/// Raw Firebase error codes never reach the user.
class AuthFailure implements Exception {
  const AuthFailure(this.message);
  final String message;

  factory AuthFailure.fromCode(String code) {
    switch (code) {
      case 'invalid-email':
        return const AuthFailure('That email address doesn\'t look right.');
      case 'user-disabled':
        return const AuthFailure(
          'This account has been disabled. Contact support to reopen it.',
        );
      case 'user-not-found':
        return const AuthFailure('No account found for this email.');
      case 'wrong-password':
      case 'invalid-credential':
        return const AuthFailure('Wrong password, try again.');
      case 'email-already-in-use':
        return const AuthFailure(
          'That email already has an account. Sign in instead.',
        );
      case 'weak-password':
        return const AuthFailure(
          'Use at least 6 characters for your password.',
        );
      case 'too-many-requests':
        return const AuthFailure(
          'Too many attempts. Wait a moment and try again.',
        );
      case 'network-request-failed':
        return const AuthFailure(
          'Can\'t reach the network. Check your connection and try again.',
        );
      default:
        return const AuthFailure('Something went wrong. Try again.');
    }
  }

  @override
  String toString() => message;
}

/// Wraps [FirebaseAuth] with email/password only (Section 4) and turns raw
/// exceptions into [AuthFailure]s the UI can show verbatim.
class AuthService {
  AuthService(this._auth);

  final FirebaseAuth _auth;

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  Future<void> signIn({required String email, required String password}) async {
    try {
      await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw AuthFailure.fromCode(e.code);
    } catch (_) {
      throw const AuthFailure('Something went wrong. Try again.');
    }
  }

  Future<void> register({
    required String email,
    required String password,
  }) async {
    try {
      await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw AuthFailure.fromCode(e.code);
    } catch (_) {
      throw const AuthFailure('Something went wrong. Try again.');
    }
  }

  Future<void> signOut() => _auth.signOut();
}
