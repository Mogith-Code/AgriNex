import 'dart:async';
import 'package:agrinex_ui/agrinex_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

/// Words for the admin, e.g. "Wrong email or password".
class SignInError implements Exception {
  const SignInError(this.message);
  final String message;
  @override
  String toString() => message;
}

const wrongPassword = SignInError('Wrong email or password');

/// Email and password only. Admin accounts are made by the team, so there is no sign-up.
abstract class AdminAuth {
  /// Throws a [SignInError].
  Future<void> signIn(String email, String password);

  /// Quiet when nobody has this email.
  Future<void> resetPassword(String email);

  /// True when this browser is still signed in as an admin.
  Future<bool> restore();
  Future<void> signOut();

  /// Tells our backend who is calling.
  Future<Map<String, String>> headers();
}

/// DUMMY sign-in. Nothing is checked; an empty form is fine too.
class DummyAdminAuth implements AdminAuth {
  @override
  Future<void> signIn(String email, String password) => Future.delayed(const Duration(milliseconds: 400));
  @override
  Future<void> resetPassword(String email) => Future.delayed(const Duration(milliseconds: 400));
  @override
  Future<bool> restore() async => false;
  @override
  Future<void> signOut() async {}

  /// The development server believes who we say we are.
  @override
  Future<Map<String, String>> headers() async => const {'X-Dev-User': 'admin-1', 'X-Dev-Role': 'admin'};
}

class FirebaseAdminAuth implements AdminAuth {
  static Future<void>? _ready;

  /// The values come from `--dart-define` (see README). They are not secret.
  static Future<FirebaseAuth> _auth() async {
    await (_ready ??= () async {
      const key = String.fromEnvironment('FIREBASE_API_KEY'), appId = String.fromEnvironment('FIREBASE_APP_ID');
      const sender = String.fromEnvironment('FIREBASE_SENDER_ID'), project = String.fromEnvironment('FIREBASE_PROJECT_ID');
      try {
        if (key.isEmpty || appId.isEmpty || project.isEmpty) throw SignInError(const NotConnectedException('Firebase').toString());
        // The reset link and sign-in pages of Firebase live at this address.
        await Firebase.initializeApp(options: const FirebaseOptions(apiKey: key, appId: appId, messagingSenderId: sender, projectId: project, authDomain: '$project.firebaseapp.com'));
      } catch (_) {
        _ready = null;
        rethrow;
      }
    }());
    return FirebaseAuth.instance;
  }

  static SignInError _message(FirebaseAuthException e) => switch (e.code) {
        'invalid-credential' || 'wrong-password' || 'user-not-found' || 'invalid-email' => wrongPassword,
        'too-many-requests' => const SignInError('Too many tries. Please wait a while and try again.'),
        'network-request-failed' => const SignInError('No internet. Please check your connection.'),
        'user-disabled' => const SignInError('This account is closed.'),
        _ => const SignInError('Sign-in did not work. Please try again.'),
      };

  /// Only the team can give the role `admin` (tool/firebase_people.py). The backend checks it again on every request.
  static Future<bool> _isAdmin(User? u) async => u != null && (await u.getIdTokenResult(true)).claims?['role'] == 'admin';

  @override
  Future<void> signIn(String email, String password) async {
    final auth = await _auth();
    try {
      final c = await auth.signInWithEmailAndPassword(email: email.trim(), password: password);
      if (await _isAdmin(c.user)) return;
    } on FirebaseAuthException catch (e) {
      throw _message(e);
    }
    await auth.signOut();
    throw const SignInError('This account is not an admin');
  }

  @override
  Future<void> resetPassword(String email) async {
    try {
      await (await _auth()).sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      if (_message(e) != wrongPassword) throw _message(e);
    }
  }

  @override
  Future<bool> restore() async {
    try {
      final auth = await _auth();
      return await _isAdmin(await auth.authStateChanges().first);
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> signOut() async => (await _auth()).signOut();

  @override
  Future<Map<String, String>> headers() async {
    final t = await (await _auth()).currentUser?.getIdToken();
    return {if (t != null) 'Authorization': 'Bearer $t'};
  }
}
