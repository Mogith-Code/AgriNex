import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../kit/kit.dart';
import '../services/app_state.dart';
import '../services/dummy_services.dart';
import '../services/models.dart';
import '../services/services.dart';
import 'entry_scenes.dart';
import 'live_parts.dart';
import 'setup_screens.dart';

/// F01–F08C: splash, onboarding and sign-in with Google or email.
final Map<String, WidgetBuilder> entryScreens = {
  'F01': (_) => _Splash(),
  'F02': (_) => _Onboarding(0),
  'F03': (_) => _Onboarding(1),
  'F04': (_) => _Onboarding(2),
  'F05': (_) => AppConfig.phoneSignIn ? PhoneRegister() : _Register(),
  'F08': (_) => SignIn(),
  'F08A': (_) => SignIn(startWithError: true),
  'F08B': (_) => _Forgot(),
  'F08C': _checkEmail,
};

class _Splash extends StatefulWidget {
  const _Splash();
  @override
  State<_Splash> createState() => _SplashState();
}

class _SplashState extends State<_Splash> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    _t = Timer(const Duration(seconds: 2), () {
      if (!mounted) return;
      final to = app.homeScreen;
      to == 'F02' ? swap(context, to) : reset(context, to);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!app.signedIn) loadScenes(context);
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: C.white,
        body: Stack(alignment: Alignment.center, children: [
          const Center(child: FullLogo(size: 240)),
          Center(child: Transform.translate(offset: const Offset(0, 164), child: const SplashSeedling())),
          Center(child: Transform.translate(offset: const Offset(0, 237), child: Text('Preparing your farm', style: T.foot.ink2))),
        ]),
      );
}

/// F02–F04 are three pages of one screen, so the hills can move while the farmer swipes.
class _Onboarding extends StatefulWidget {
  const _Onboarding(this.step);
  final int step;
  @override
  State<_Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<_Onboarding> {
  static const _pages = [
    ('Know what to plant next', 'AgriNex reads your soil and tells you the best crop after every harvest.'),
    ('Water automatically', 'Our field device turns the pump on when the soil is dry and off when it has enough water.'),
    ('Spot leaf disease early', 'Take a photo of a sick leaf and get the disease name and what to do.'),
  ];
  late final _page = PageController(initialPage: widget.step);
  late int _step = widget.step;
  double _pulled = 0;

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  void _go(int to) => MediaQuery.disableAnimationsOf(context) ? _page.jumpToPage(to) : _page.animateToPage(to, duration: const Duration(milliseconds: 600), curve: Curves.easeOut);

  /// Swiping further on the last page opens the sign-up, as in the design.
  bool _pull(ScrollNotification n) {
    if (n.metrics.axis != Axis.horizontal) return false;
    if (n is ScrollStartNotification) _pulled = 0;
    if (n is OverscrollNotification && n.dragDetails != null && _step == 2) {
      final before = _pulled;
      _pulled += n.overscroll;
      if (before <= 60 && _pulled > 60) open(context, 'F05');
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context), last = _step == 2;
    final text = MediaQuery.textScalerOf(context).scale(1);
    // 560 of 956 in the design. A short phone or large letters need more room for the words.
    final room = screen.height - MediaQuery.paddingOf(context).bottom - 144 - 150 * text;
    final height = math.max(200.0, math.min(screen.height * sceneSize.height / 956, room)), scale = height / sceneSize.height;
    return PopScope(
      canPop: _step == widget.step || _step == 0,
      onPopInvokedWithResult: (done, _) => done ? null : _go(_step - 1),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: Scaffold(
          backgroundColor: C.bg,
          body: Column(children: [
            Expanded(
              child: Stack(children: [
                SceneBackground(page: _page, size: Size(screen.width, height)),
                NotificationListener<ScrollNotification>(
                  onNotification: _pull,
                  child: PageView(
                    controller: _page,
                    physics: const ClampingScrollPhysics(),
                    onPageChanged: (i) => setState(() => _step = i),
                    children: [
                      for (final (i, (title, words)) in _pages.indexed)
                        Stack(children: [
                          Positioned.fill(
                            top: height + 30 * scale,
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Text(title, style: T.title1, textAlign: TextAlign.center), gap(12), Text(words, style: T.body.ink2, textAlign: TextAlign.center)]),
                            ),
                          ),
                          Positioned(left: (screen.width - 440 * scale) / 2, top: 0, child: Scene(i, scale: scale)),
                        ]),
                    ],
                  ),
                ),
              ]),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.paddingOf(context).bottom + 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Semantics(
                  label: 'Page ${_step + 1} of 3',
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: spaced([
                      for (var i = 0; i < 3; i++)
                        AnimatedContainer(duration: const Duration(milliseconds: 300), width: i == _step ? 24 : 8, height: 8, decoration: BoxDecoration(color: i == _step ? C.forest : const Color(0xFFC8D5C4), borderRadius: BorderRadius.circular(4))),
                    ], 8),
                  ),
                ),
                gap(16),
                Button(last ? 'Get Started' : 'Next', onTap: () => last ? open(context, 'F05') : _go(_step + 1)),
                gap(8),
                Button('Skip', kind: Btn.text, onTap: () => open(context, 'F05')),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/* ---------- Sign-in parts ---------- */

/// Google's own logo, unchanged. Their rules do not allow other colours or shapes.
const _googleLogo = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">'
    '<path fill="#EA4335" d="M24 9.5c3.54 0 6.71 1.22 9.21 3.6l6.85-6.85C35.9 2.38 30.47 0 24 0 14.62 0 6.51 5.38 2.56 13.22l7.98 6.19C12.43 13.72 17.74 9.5 24 9.5z"/>'
    '<path fill="#4285F4" d="M46.98 24.55c0-1.57-.15-3.09-.38-4.55H24v9.02h12.94c-.58 2.96-2.26 5.48-4.78 7.18l7.73 6c4.51-4.18 7.09-10.36 7.09-17.65z"/>'
    '<path fill="#FBBC05" d="M10.53 28.59c-.48-1.45-.76-2.99-.76-4.59s.27-3.14.76-4.59l-7.98-6.19C.92 16.46 0 20.12 0 24c0 3.88.92 7.54 2.56 10.78l7.97-6.19z"/>'
    '<path fill="#34A853" d="M24 48c6.48 0 11.93-2.13 15.89-5.81l-7.73-6c-2.15 1.45-4.92 2.3-8.16 2.3-6.26 0-11.57-4.22-13.47-9.91l-7.98 6.19C6.51 42.62 14.62 48 24 48z"/></svg>';

class _GoogleButton extends StatelessWidget {
  const _GoogleButton({required this.onTap, required this.busy});
  final VoidCallback onTap;
  final bool busy;
  @override
  Widget build(BuildContext context) => Tap(
        onTap: busy ? null : onTap,
        child: Container(
          height: 52,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(color: C.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: C.fieldLine)),
          child: busy
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: C.forest))
              : Row(mainAxisSize: MainAxisSize.min, children: [const SvgBox(_googleLogo, width: 20, height: 20), hgap(12), Flexible(child: Text('Continue with Google', style: T.headline, maxLines: 1, overflow: TextOverflow.ellipsis))]),
        ),
      );
}

bool validEmail(String e) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e.trim());

/// Google button, "or", email and password. The screens around it only differ in words.
mixin _AccountForm<W extends StatefulWidget> on State<W> {
  String email = '', password = '';
  String? emailError, passwordError;
  bool busy = false, googleBusy = false, _shown = false;

  /// New accounts need 8 characters. An old password can be shorter, so the sign-in does not check it.
  bool get creating;
  Future<void> entered(Account a, {required bool google});

  Future<void> _run(bool google, Future<Account?> Function() ask) async {
    if (busy || googleBusy) return;
    setState(() {
      google ? googleBusy = true : busy = true;
      emailError = passwordError = null;
    });
    try {
      final a = await ask();
      if (a != null && mounted) await entered(a, google: google);
    } on WrongPassword catch (e) {
      if (mounted) setState(() => passwordError = '$e');
      if (mounted && AppConfig.dummyAuth) toast(context, 'Demo mode: use any password with 8 characters');
    } catch (e) {
      if (mounted) toast(context, errorText(e));
    } finally {
      if (mounted) setState(() => busy = googleBusy = false);
    }
  }

  void withGoogle({bool officer = false}) => _run(true, () => app.services.auth.google(newAccount: creating, officer: officer));

  void withEmail() {
    setState(() {
      emailError = validEmail(email) ? null : 'Enter an email like you@example.com';
      passwordError = creating && password.length < 8 ? 'Use at least 8 characters' : password.isEmpty ? 'Enter your password' : null;
    });
    if (emailError != null || passwordError != null) return;
    final auth = app.services.auth;
    _run(false, () => creating ? auth.create(email, password) : auth.signIn(email, password));
  }

  List<Widget> form({bool officer = false}) => [
        _GoogleButton(onTap: () => withGoogle(officer: officer), busy: googleBusy),
        gap(16),
        Row(children: [const Expanded(child: Divider(color: C.line, height: 20)), Padding(padding: const EdgeInsets.symmetric(horizontal: 14), child: Text('or', style: T.foot.ink2)), const Expanded(child: Divider(color: C.line, height: 20))]),
        gap(16),
        AutofillGroup(
          child: Column(children: [
            Field('Email', strong: true, next: true, value: email, placeholder: 'you@example.com', type: TextInputType.emailAddress, hints: const [AutofillHints.email], error: emailError, onChanged: (v) => setState(() {
                  email = v;
                  emailError = null;
                })),
            gap(16),
            Field('Password',
                strong: true,
                value: password,
                placeholder: 'Enter your password',
                obscure: !_shown,
                onSubmit: withEmail,
                hints: [creating ? AutofillHints.newPassword : AutofillHints.password],
                help: creating ? 'At least 8 characters' : null,
                error: passwordError,
                trailing: Tap(onTap: () => setState(() => _shown = !_shown), label: _shown ? 'Hide password' : 'Show password', child: Container(height: 44, alignment: Alignment.center, padding: const EdgeInsets.only(left: 8, right: 4), child: Text(_shown ? 'Hide' : 'Show', style: T.sub.semi.c(C.teal)))),
                onChanged: (v) => setState(() {
                      password = v;
                      passwordError = null;
                    })),
          ]),
        ),
      ];
}

const _notOfficer = 'This account is not an approved soil officer';

/// Opens the right screen after the sign-in. Returns a message when this person cannot go in.
Future<String?> enterWith(BuildContext context, Account a, {bool officer = false, bool newAccount = false}) async {
  if (app.liveVisits && (officer || a.role == Role.officer)) {
    final to = await app.enterOfficer(a);
    if (to == null) {
      app.applicant = null;
      await app.services.auth.signOut();
    }
    if (to != null && context.mounted) reset(context, to);
    return to == null ? _notOfficer : null;
  }
  if (officer && a.role != Role.officer) {
    await app.services.auth.signOut();
    return _notOfficer;
  }
  final known = app.enter(a.role, a.phone, id: a.id, name: a.name);
  if (a.role == Role.officer) {
    if (context.mounted) reset(context, 'O04');
    return null;
  }
  if (!known) {
    try {
      if (await app.loadProfile()) {
        if (context.mounted) reset(context, app.homeScreen);
        return null;
      }
    } catch (_) {
      // Without an answer we do not know if there is a profile. An empty one must not replace it.
      await app.signOut();
      rethrow;
    }
  }
  if (!context.mounted) return null;
  if (known && !newAccount) {
    reset(context, app.homeScreen);
    return null;
  }
  app.update(() => app.settingUp = true);
  reset(context, 'F09');
  return null;
}

/// F05
class _Register extends StatefulWidget {
  const _Register();
  @override
  State<_Register> createState() => _RegisterState();
}

class _RegisterState extends State<_Register> with _AccountForm {
  @override
  bool get creating => true;

  // With the real Google sign-in the person may already have an account. Then Home opens.
  @override
  Future<void> entered(Account a, {required bool google}) => enterWith(context, a, newAccount: !google || AppConfig.dummyAuth);

  @override
  Widget build(BuildContext context) => AppScreen(
        tone: ScreenTone.white,
        nav: const NavBar(),
        pinned: [Button('Create account', onTap: withEmail, busy: busy), LinkLine('Already have an account?', 'Sign in', onTap: () => open(context, 'F08'))],
        children: [
          const AuthHeader('Create your account', 'Use Google or your email to get started.'),
          gap(24),
          ...form(),
          gap(32),
          Text.rich(TextSpan(style: T.foot.ink2, children: const [
            TextSpan(text: 'By continuing, you agree to our '),
            TextSpan(text: 'Terms', style: TextStyle(decoration: TextDecoration.underline)),
            TextSpan(text: ' and '),
            TextSpan(text: 'Privacy Policy', style: TextStyle(decoration: TextDecoration.underline)),
            TextSpan(text: '.'),
          ])),
        ],
      );
}

/// True when "Forgot password?" was opened by a soil officer, so "Back to sign in" returns to O02.
bool _officerForgot = false;

/// Shared by the farmer (F08) and the soil officer (O02).
class SignIn extends StatelessWidget {
  const SignIn({super.key, this.officer = false, this.startWithError = false});
  final bool officer, startWithError;
  @override
  Widget build(BuildContext context) => AppConfig.phoneSignIn ? PhoneSignIn(officer: officer) : _EmailSignIn(officer, startWithError);
}

class _EmailSignIn extends StatefulWidget {
  const _EmailSignIn(this.officer, this.startWithError);
  final bool officer, startWithError;
  @override
  State<_EmailSignIn> createState() => _EmailSignInState();
}

class _EmailSignInState extends State<_EmailSignIn> with _AccountForm {
  @override
  void initState() {
    super.initState();
    if (!widget.startWithError) return;
    // F08A in the design.
    email = DummyAuth.farmerEmail;
    password = '0123456789';
    passwordError = '${const WrongPassword()}';
  }

  @override
  bool get creating => false;

  @override
  Future<void> entered(Account a, {required bool google}) async {
    final no = await enterWith(context, a, officer: widget.officer);
    if (no != null && mounted) google ? toast(context, no) : setState(() => emailError = no);
  }

  @override
  Widget build(BuildContext context) => AppScreen(
        tone: ScreenTone.white,
        nav: const NavBar(),
        pinned: [
          Button('Sign in', onTap: withEmail, busy: busy),
          if (widget.officer)
            LinkLine('New soil officer?', 'Apply to join', onTap: () => open(context, 'O01A'))
          else ...[
            LinkLine('New to AgriNex?', 'Create account', onTap: () => open(context, 'F05')),
            Center(child: TextAction('I am a soil officer', style: T.sub.semi.c(C.teal), onTap: () => open(context, 'O02'))),
          ],
        ],
        children: [
          AuthHeader('Welcome back', widget.officer ? 'Sign in to see your farm visits and requests.' : 'Sign in to see your fields.'),
          gap(24),
          ...form(officer: widget.officer),
          gap(16),
          // Not in Figma on O02, but an officer can forget the password too.
          Align(
            alignment: Alignment.centerRight,
            child: Transform.translate(
              offset: const Offset(8, 0),
              child: IntrinsicWidth(
                child: TextAction('Forgot password?', style: T.sub.semi, onTap: () {
                  _officerForgot = widget.officer;
                  open(context, 'F08B');
                }),
              ),
            ),
          ),
        ],
      );
}

/// F08B
class _Forgot extends StatefulWidget {
  const _Forgot();
  @override
  State<_Forgot> createState() => _ForgotState();
}

class _ForgotState extends State<_Forgot> {
  String _email = '';
  String? _error;

  Future<void> _send() async {
    if (!validEmail(_email)) return setState(() => _error = 'Enter an email like you@example.com');
    await app.services.auth.resetPassword(_email);
    if (!mounted) return;
    open(context, 'F08C');
    if (AppConfig.dummyAuth) toast(context, 'Demo mode: no email was sent');
  }

  @override
  Widget build(BuildContext context) => AppScreen(
        tone: ScreenTone.white,
        nav: const NavBar(),
        pinned: [ActionButton('Send reset link', run: _send)],
        children: [
          const AuthHeader('Forgot password', 'Enter your email. We will send you a link to set a new password.'),
          gap(24),
          Field('Email', strong: true, onSubmit: _send, placeholder: 'you@example.com', type: TextInputType.emailAddress, hints: const [AutofillHints.email], error: _error, onChanged: (v) => setState(() {
                _email = v;
                _error = null;
              })),
        ],
      );
}

/// F08C. The words are the same when nobody has this email.
Widget _checkEmail(BuildContext context) => AppScreen(
      tone: ScreenTone.white,
      nav: const NavBar(),
      center: true,
      pinned: [Button('Back to sign in', onTap: () => reset(context, _officerForgot ? 'O02' : 'F08'))],
      children: const [Hero2(Ic.mail, 'Check your email', tone: Tone.info, text: 'If this email has an account, a reset link is on its way.')],
    );

/// O01A: the account comes first, then the application (O01).
class OfficerAccountScreen extends StatefulWidget {
  const OfficerAccountScreen({super.key});
  @override
  State<OfficerAccountScreen> createState() => _OfficerAccountScreenState();
}

class _OfficerAccountScreenState extends State<OfficerAccountScreen> with _AccountForm {
  @override
  bool get creating => true;

  @override
  Future<void> entered(Account a, {required bool google}) async {
    // With Google this person may have applied before.
    final to = app.liveVisits ? await app.enterOfficer(a) : null;
    if (!mounted) return;
    app.applicant = a;
    to == null ? open(context, 'O01') : reset(context, to);
  }

  @override
  Widget build(BuildContext context) => AppScreen(
        tone: ScreenTone.white,
        nav: const NavBar(),
        pinned: [Button('Continue', onTap: withEmail, busy: busy)],
        children: [const AuthHeader('Create your officer account', 'Use Google or your email. Then tell us about your work.'), gap(24), ...form(officer: true)],
      );
}
