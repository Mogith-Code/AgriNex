import 'dart:async';
import 'package:agrinex_ui/agrinex_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'account.dart';
import 'http_crops.dart' show ApiException;
import 'services.dart';

Future<void>? _ready;

/// Starts Firebase with the values from `--dart-define` (see README). They are not secret.
Future<void> startFirebase() => _ready ??= () async {
      const key = String.fromEnvironment('FIREBASE_API_KEY'), appId = String.fromEnvironment('FIREBASE_APP_ID');
      const sender = String.fromEnvironment('FIREBASE_SENDER_ID'), project = String.fromEnvironment('FIREBASE_PROJECT_ID');
      if (key.isEmpty || appId.isEmpty || project.isEmpty) {
        _ready = null;
        throw const NotConnectedException('Firebase');
      }
      try {
        await Firebase.initializeApp(options: const FirebaseOptions(apiKey: key, appId: appId, messagingSenderId: sender, projectId: project));
      } catch (_) {
        _ready = null;
        rethrow;
      }
    }();

/// Google and email sign-in, and the SMS code for later.
class FirebaseSignIn implements AuthService {
  String? _id;
  int? _resend;
  ConfirmationResult? _web;
  PhoneAuthCredential? _auto;

  static String _full(String phone) {
    final d = phone.replaceAll(RegExp(r'\D'), '');
    return '+94${d.startsWith('0') ? d.substring(1) : d}';
  }

  static Exception _message(FirebaseAuthException e) => switch (e.code) {
        'invalid-credential' || 'wrong-password' || 'user-not-found' || 'invalid-email' => const WrongPassword(),
        _ => ApiException(_words(e.code)),
      };

  static String _words(String code) => switch (code) {
        'email-already-in-use' => 'This email already has an account. Please sign in.',
        'account-exists-with-different-credential' => 'This email already has an account. Please sign in with your password.',
        'weak-password' => 'Please choose a longer password.',
        'user-disabled' => 'This account is closed. Please contact AgriNex.',
        'operation-not-allowed' => 'This way to sign in is not switched on yet.',
        'invalid-phone-number' => 'This mobile number is not correct.',
        'too-many-requests' => 'Too many tries. Please wait a while and try again.',
        'network-request-failed' => 'Could not reach AgriNex. Check your internet and try again.',
        'session-expired' || 'code-expired' => 'This code is too old. Please ask for a new one.',
        _ => 'Sign-in did not work. Please try again.',
      };

  /// Runs one Firebase call and turns its error into words for the farmer.
  Future<X> _run<X>(Future<X> Function(FirebaseAuth auth) work) async {
    await startFirebase();
    try {
      return await work(FirebaseAuth.instance);
    } on FirebaseAuthException catch (e) {
      throw _message(e);
    }
  }

  static bool _googleReady = false;

  @override
  Future<Account?> google({bool newAccount = false, bool officer = false}) => _run((auth) async {
        if (kIsWeb) {
          try {
            await auth.signInWithPopup(GoogleAuthProvider());
          } on FirebaseAuthException catch (e) {
            if (e.code == 'popup-closed-by-user' || e.code == 'cancelled-popup-request') return null;
            rethrow;
          }
          return _account();
        }
        final google = GoogleSignIn.instance;
        try {
          if (!_googleReady) {
            // The ID of the *web* client. Android needs it to give us a token for Firebase.
            const server = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
            await google.initialize(serverClientId: server.isEmpty ? null : server);
            _googleReady = true;
          }
          final who = await google.authenticate();
          await auth.signInWithCredential(GoogleAuthProvider.credential(idToken: who.authentication.idToken));
        } on GoogleSignInException catch (e) {
          if (e.code == GoogleSignInExceptionCode.canceled) return null;
          throw const ApiException('Google sign-in did not work. Please try again or use your email.');
        }
        return _account();
      });

  @override
  Future<Account> signIn(String email, String password) => _run((auth) async {
        await auth.signInWithEmailAndPassword(email: email.trim(), password: password);
        return (await _account())!;
      });

  @override
  Future<Account> create(String email, String password) => _run((auth) async {
        final c = await auth.createUserWithEmailAndPassword(email: email.trim(), password: password);
        // The farmer can use the app at once. The link only proves the email.
        unawaited(c.user?.sendEmailVerification().catchError((_) {}));
        return (await _account())!;
      });

  @override
  Future<void> resetPassword(String email) async {
    try {
      await _run((auth) => auth.sendPasswordResetEmail(email: email.trim()));
    } on WrongPassword {
      // Nobody has this email. The screen says the same words, so it tells strangers nothing.
    }
  }

  @override
  bool get verifiedByPhone => _auto != null;

  @override
  Future<void> sendCode(String phone) async {
    await startFirebase();
    final auth = FirebaseAuth.instance;
    _auto = null;
    try {
      if (kIsWeb) {
        _web = await auth.signInWithPhoneNumber(_full(phone));
        return;
      }
      final sent = Completer<void>();
      void done() => sent.isCompleted ? null : sent.complete();
      await auth.verifyPhoneNumber(
        phoneNumber: _full(phone),
        forceResendingToken: _resend,
        codeSent: (id, resend) {
          _id = id;
          _resend = resend;
          done();
        },
        // Some Android phones prove the number without a message.
        verificationCompleted: (c) {
          _auto = c;
          done();
        },
        verificationFailed: (e) => sent.isCompleted ? null : sent.completeError(e),
        codeAutoRetrievalTimeout: (id) => _id = id,
      );
      await sent.future;
    } on FirebaseAuthException catch (e) {
      throw _message(e);
    }
  }

  @override
  Future<Account?> verify(String phone, String code) async {
    await startFirebase();
    try {
      if (_web case final w?) {
        await w.confirm(code);
      } else if (_auto ?? (_id == null ? null : PhoneAuthProvider.credential(verificationId: _id!, smsCode: code)) case final c?) {
        await FirebaseAuth.instance.signInWithCredential(c);
      } else {
        throw const ApiException('Please ask for a code first.');
      }
      _auto = null;
      return await _account();
    } on FirebaseAuthException catch (e) {
      if (e.code == 'invalid-verification-code') return null;
      throw _message(e);
    }
  }

  /// The role is set by the backend. The app cannot choose it.
  Future<Account?> _account() async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return null;
    final t = await u.getIdTokenResult();
    return Account(u.uid, role: roleNamed(t.claims?['role'] as String?), name: u.displayName ?? '', phone: (u.phoneNumber ?? '').replaceFirst('+94', ''), email: u.email ?? '');
  }

  @override
  Future<Account?> restore() async {
    await startFirebase();
    // The first event says who is signed in on this phone.
    return await FirebaseAuth.instance.authStateChanges().first == null ? null : _account();
  }

  @override
  Future<Map<String, String>> headers() async {
    final t = await token();
    return {if (t != null) 'Authorization': 'Bearer $t'};
  }

  @override
  Future<String?> token() async {
    await startFirebase();
    return FirebaseAuth.instance.currentUser?.getIdToken();
  }

  @override
  Future<void> signOut() async {
    _id = _web = _auto = null;
    await FirebaseAuth.instance.signOut();
    // So the next person can choose another Google account.
    if (_googleReady) await GoogleSignIn.instance.signOut();
  }
}

/// Push messages to this phone.
class FirebasePush implements PushService {
  final _subs = <StreamSubscription<Object?>>[];

  @override
  Future<String?> start({required VoidCallback onMessage, required void Function(String id) onOpen, required void Function(String token) onNewToken}) async {
    await startFirebase();
    final fcm = FirebaseMessaging.instance;
    final allowed = await fcm.requestPermission();
    if (allowed.authorizationStatus == AuthorizationStatus.denied) return null;
    for (final s in _subs) {
      s.cancel();
    }
    void opened(RemoteMessage m) {
      if (m.data['id'] case final String id) onOpen(id);
    }

    _subs
      ..clear()
      ..add(FirebaseMessaging.onMessage.listen((_) => onMessage()))
      ..add(FirebaseMessaging.onMessageOpenedApp.listen(opened))
      // The backend sends to a token. The newer "installation id" needs a setting in both phone projects.
      // ignore: deprecated_member_use
      ..add(fcm.onTokenRefresh.listen(onNewToken));
    final first = await fcm.getInitialMessage();
    if (first != null) opened(first);
    // ignore: deprecated_member_use
    return fcm.getToken();
  }
}
