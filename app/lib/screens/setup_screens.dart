import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:mobile_scanner/mobile_scanner.dart';
import '../kit/kit.dart';
import '../services/http_crops.dart' show ApiException;
import '../services/account.dart';
import '../services/app_state.dart';
import '../services/dummy_data.dart';
import '../services/dummy_services.dart';
import '../services/models.dart';
import 'crop_screens.dart' show num1;
import 'home_screens.dart' show lastSeenText;
import 'live_parts.dart';

/// F01–F18: splash, onboarding, sign-in, profile, plan, payment and device link.
final Map<String, WidgetBuilder> setupScreens = {
  'F01': (_) => _Splash(),
  'F02': (_) => _Onboarding(0),
  'F03': (_) => _Onboarding(1),
  'F04': (_) => _Onboarding(2),
  'F05': (_) => _Register(),
  'F06': (_) => _VerifyPhone(),
  'F07': (_) => _VerifyPhone(startWithError: true),
  'F08': (_) => SignIn(),
  'F09': _profile,
  'F10': _choosePlan,
  'F11': (_) => _Payment(),
  'F12': _paymentOk,
  'F13': _paymentFailed,
  'F14': _choosePath,
  'F15': _scanQr,
  'F16': (_) => _Wifi(),
  'F17': _nameField,
  'F18': _connected,
};

String errorText(Object e) => e is NotConnectedException || e is ApiException ? e.toString() : 'Something went wrong. Please try again.';

/// Phone numbers: 9 digits after +94.
bool validPhone(String p) => RegExp(r'^0?7\d{8}$').hasMatch(p.replaceAll(RegExp(r'\D'), ''));

void codeSentToast(BuildContext c) => toast(c, AppConfig.dummyAuth ? 'Demo mode: your code is ${DummyAuth.code}' : 'Code sent');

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
    _t = Timer(const Duration(milliseconds: 1800), () {
      if (mounted) app.signedIn ? reset(context, app.homeScreen) : swap(context, 'F02');
    });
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
          Center(
            child: Padding(
              padding: const EdgeInsets.only(top: 340),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3, color: C.forest, backgroundColor: C.line)),
                gap(12),
                Text('Preparing your farm', style: T.foot.ink2),
              ]),
            ),
          ),
        ]),
      );
}

class _Onboarding extends StatelessWidget {
  const _Onboarding(this.step);
  final int step;
  static const _pages = [
    (Ic.seedling, 'Know what to plant next', 'AgriNex reads your soil and tells you the best crop after every harvest.'),
    (Ic.droplet, 'Water automatically', 'Our field device turns the pump on when the soil is dry and off when it has enough water.'),
    (Ic.camera, 'Spot leaf disease early', 'Take a photo of a sick leaf and get the disease name and what to do.'),
  ];
  @override
  Widget build(BuildContext context) {
    final (icon, title, text) = _pages[step];
    final last = step == 2;
    return Scaffold(
      backgroundColor: C.bg,
      body: Column(children: [
        SizedBox(height: MediaQuery.paddingOf(context).top),
        Expanded(
          child: SingleChildScrollView(
            child: Column(children: [
              Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 0), child: _Art(step, icon)),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
                child: Column(children: [Text(title, style: T.title1, textAlign: TextAlign.center), gap(12), Text(text, style: T.body.ink2, textAlign: TextAlign.center)]),
              ),
            ]),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, MediaQuery.paddingOf(context).bottom + 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: spaced([
                for (var i = 0; i < 3; i++)
                  Container(width: i == step ? 24 : 8, height: 8, decoration: BoxDecoration(color: i == step ? C.forest : const Color(0xFFC8D5C4), borderRadius: BorderRadius.circular(4))),
              ], 8),
            ),
            gap(16),
            Button(last ? 'Get Started' : 'Next', onTap: () => open(context, last ? 'F05' : 'F0${step + 3}')),
            gap(8),
            Button('Skip', kind: Btn.text, onTap: () => open(context, 'F05')),
          ]),
        ),
      ]),
    );
  }
}

class _Art extends StatelessWidget {
  const _Art(this.step, this.icon);
  final int step;
  final Ic icon;
  Widget _hill(Color c, double w, double h) => Container(width: w, height: h, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.all(Radius.elliptical(w / 2, h / 2))));
  @override
  Widget build(BuildContext context) => Container(
        height: 380,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(32), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFDDF2EE), Color(0xFFEAF6D6)])),
        child: Stack(children: [
          Positioned(left: 32, top: 40, child: Container(width: 56, height: 56, decoration: const BoxDecoration(color: Color(0x99F2A93B), shape: BoxShape.circle))),
          Positioned(left: -48, bottom: -64, child: _hill(const Color(0xFF8DCB72), 288, 192)),
          Positioned(right: -70, bottom: -80, child: _hill(const Color(0xFF5FA85D), 320, 208)),
          Positioned(top: 96, left: 0, right: 0, child: Center(child: Container(width: 128, height: 128, alignment: Alignment.center, decoration: const BoxDecoration(color: C.white, shape: BoxShape.circle), child: AppIcon(icon, size: 64, stroke: 1.4)))),
          if (step == 1) ...[
            Positioned(left: 56, bottom: 40, child: Container(width: 96, height: 80, decoration: const BoxDecoration(color: C.forest, borderRadius: BorderRadius.vertical(top: Radius.circular(12))))),
            Positioned(left: 102, bottom: 96, child: Container(width: 4, height: 40, color: C.teal)),
          ],
          if (step == 2) Positioned(right: 48, bottom: 32, child: Transform.rotate(angle: -.21, child: const AppIcon(Ic.leaf, size: 88, stroke: 1.4, color: C.lime))),
        ]),
      );
}

class _Register extends StatefulWidget {
  const _Register();
  @override
  State<_Register> createState() => _RegisterState();
}

class _RegisterState extends State<_Register> {
  String _phone = '';
  String? _error;
  bool _busy = false;

  Future<void> _send() async {
    if (!validPhone(_phone)) return setState(() => _error = 'Enter a mobile number like 77 123 4567');
    setState(() => _busy = true);
    try {
      await app.services.auth.sendCode(_phone);
      if (!mounted) return;
      app.update(() {
        app.phone = _phone;
        app.codeError = false;
      });
      if (app.services.auth.verifiedByPhone) {
        final role = await app.services.auth.verify(_phone, '');
        if (mounted) _entered(context, role, newAccount: true);
        return;
      }
      codeSentToast(context);
      open(context, 'F06');
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AppScreen(
        tone: ScreenTone.white,
        nav: const NavBar(),
        pinned: [Button('Send code', onTap: _send, busy: _busy), LinkLine('Already have an account?', 'Sign in', onTap: () => open(context, 'F08'))],
        children: [
          const AuthHeader('Create your account', 'Use your mobile number to get started.'),
          gap(24),
          Field('Mobile number', prefix: '+94', placeholder: '77 123 4567', number: true, error: _error, onChanged: (v) => setState(() {
                _phone = v;
                _error = null;
              })),
          gap(16),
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

/// Opens the right screen after the code was correct.
void _entered(BuildContext context, Role? role, {bool newAccount = false}) {
  if (role == null || !context.mounted) return;
  final known = app.enter(role, app.phone);
  if (role == Role.officer) return reset(context, 'O04');
  if (known && !newAccount) return reset(context, app.homeScreen);
  app.update(() => app.settingUp = true);
  reset(context, 'F09');
}

/// Counts down from 45 seconds, then lets the person ask for a new code.
class _Resend extends StatefulWidget {
  const _Resend();
  @override
  State<_Resend> createState() => _ResendState();
}

class _ResendState extends State<_Resend> {
  int _left = 45;
  late Timer _t;
  void _start() => _t = Timer.periodic(const Duration(seconds: 1), (t) {
        setState(() => _left--);
        if (_left <= 0) t.cancel();
      });
  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _left > 0
      ? SizedBox(height: 44, child: Align(alignment: Alignment.centerLeft, child: Text.rich(TextSpan(text: 'Resend code in ', style: T.sub.ink2, children: [TextSpan(text: '0:${_left.toString().padLeft(2, '0')}', style: T.sub.semi)]))))
      : Align(
          alignment: Alignment.centerLeft,
          child: Transform.translate(
            offset: const Offset(-8, 0),
            child: TextAction('Send a new code', style: T.sub, onTap: () async {
              try {
                await app.services.auth.sendCode(app.phone);
                if (!context.mounted) return;
                codeSentToast(context);
                setState(() => _left = 45);
                _start();
              } catch (e) {
                if (context.mounted) toast(context, errorText(e));
              }
            }),
          ),
        );
}

class _VerifyPhone extends StatefulWidget {
  const _VerifyPhone({this.startWithError = false});
  final bool startWithError;
  @override
  State<_VerifyPhone> createState() => _VerifyPhoneState();
}

class _VerifyPhoneState extends State<_VerifyPhone> {
  late String _code = widget.startWithError ? '482910' : '';
  late bool _error = widget.startWithError;
  bool _busy = false;

  Future<void> _verify() async {
    if (_code.length < 6) return setState(() => _error = true);
    setState(() => _busy = true);
    try {
      final role = await app.services.auth.verify(app.phone, _code);
      if (!mounted) return;
      if (role == null) return setState(() => _error = true);
      _entered(context, role, newAccount: true);
    } catch (e) {
      if (mounted) toast(context, errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AppScreen(
        nav: const NavBar(),
        pinned: [Button('Verify', onTap: _verify, busy: _busy)],
        children: [
          const Align(alignment: Alignment.centerLeft, child: IconTile(Ic.message, tone: Tile.teal, size: 56)),
          gap(24),
          Text('Enter the 6-digit code', style: T.title1),
          gap(8),
          Text.rich(TextSpan(text: 'Sent to ', style: T.body.ink2, children: [TextSpan(text: '+94 ${app.phone}', style: T.headline)])),
          gap(24),
          Otp(value: _code, error: _error, onChanged: (v) => setState(() {
                _code = v;
                _error = false;
              })),
          if (_error) ...[gap(12), const ErrorLine('Wrong code, try again')],
          gap(12),
          const _Resend(),
        ],
      );
}

/// Shared by the farmer (F08) and the soil officer (O02).
class SignIn extends StatefulWidget {
  const SignIn({super.key, this.officer = false});
  final bool officer;
  @override
  State<SignIn> createState() => _SignInState();
}

class _SignInState extends State<SignIn> {
  late String _phone = AppConfig.dummyAuth ? (widget.officer ? '71 234 5678' : '77 123 4567') : '';
  String _code = '';
  String? _phoneError, _codeError;
  bool _busy = false;

  Future<void> _send() async {
    if (!validPhone(_phone)) return setState(() => _phoneError = 'Enter a mobile number like 77 123 4567');
    try {
      await app.services.auth.sendCode(_phone);
      if (!mounted) return;
      if (app.services.auth.verifiedByPhone) return await _signIn();
      codeSentToast(context);
    } catch (e) {
      if (mounted) toast(context, errorText(e));
    }
  }

  Future<void> _signIn() async {
    if (!validPhone(_phone)) return setState(() => _phoneError = 'Enter a mobile number like 77 123 4567');
    if (_code.length < 6 && !app.services.auth.verifiedByPhone) return setState(() => _codeError = 'Enter the 6-digit code we sent you');
    setState(() => _busy = true);
    try {
      final role = await app.services.auth.verify(_phone, _code);
      if (!mounted) return;
      if (role == null) return setState(() => _codeError = 'Wrong code, try again');
      if (app.liveVisits && (widget.officer || role == Role.officer)) {
        app.phone = _phone;
        final to = await app.enterOfficer(_phone);
        if (!mounted) return;
        if (to == null) return setState(() => _phoneError = 'This number is not an approved soil officer');
        return reset(context, to);
      }
      if (widget.officer && role != Role.officer) return setState(() => _phoneError = 'This number is not an approved soil officer');
      app.phone = _phone;
      _entered(context, role);
    } catch (e) {
      if (mounted) toast(context, errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AppScreen(
        tone: ScreenTone.white,
        nav: const NavBar(),
        pinned: [
          Button('Sign in', onTap: _signIn, busy: _busy),
          widget.officer ? LinkLine('New soil officer?', 'Apply to join', onTap: () => open(context, 'O01')) : LinkLine('New to AgriNex?', 'Create account', onTap: () => open(context, 'F05')),
        ],
        children: [
          AuthHeader('Welcome back', widget.officer ? 'Sign in to see your farm visits and requests.' : 'Sign in to see your fields.'),
          gap(24),
          Field('Mobile number', prefix: '+94', value: _phone, number: true, error: _phoneError, onChanged: (v) => setState(() {
                _phone = v;
                _phoneError = null;
              })),
          gap(16),
          Text('6-digit code', style: T.foot),
          gap(8),
          Otp(error: _codeError != null, onChanged: (v) => setState(() {
                _code = v;
                _codeError = null;
              })),
          if (_codeError != null) ...[gap(8), ErrorLine(_codeError!)],
          gap(8),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Transform.translate(offset: const Offset(-8, 0), child: TextAction('Send a new code', style: T.sub, onTap: _send)),
            // Not in Figma: the design has no link from the farmer app to the officer app.
            if (!widget.officer) Transform.translate(offset: const Offset(8, 0), child: TextAction('I am a soil officer', style: T.sub.c(C.infoFg), onTap: () => open(context, 'O02'))),
          ]),
        ],
      );
}

const districts = ['Nuwara Eliya', 'Badulla', 'Kandy', 'Matale', 'Kegalle', 'Ratnapura', 'Kurunegala', 'Anuradhapura', 'Polonnaruwa', 'Ampara', 'Jaffna', 'Colombo', 'Galle'];
const cropNames = ['Potato', 'Carrot', 'Cabbage', 'Beans', 'Leeks', 'Tomato', 'Maize', 'Green gram'];

Widget _profile(BuildContext context) => AppScreen(
      nav: const NavBar(title: 'Set up your profile'),
      steps: const StepBar(1),
      pinned: [
        Button('Continue', onTap: () {
          if (app.name.trim().isEmpty) return toast(context, 'Please enter your name');
          if (app.landAcres <= 0 || app.landAcres > 1000) return toast(context, 'Please enter your land size in acres');
          app.update(() {});
          app.syncProfile();
          // From "Edit" on the profile there is no setup to continue.
          app.settingUp || !app.signedIn ? open(context, 'F10') : goBack(context);
        }),
      ],
      children: [
        Field('Full name', value: app.name, onChanged: (v) => app.name = v),
        gap(16),
        Field('District', value: app.district, icon: Ic.pin, onTap: () async {
          final d = await pick(context, 'District', districts);
          if (d != null) app.update(() => app.district = d);
        }),
        gap(16),
        // The sample farmer has two fields. A new farmer starts with one.
        if (app.demo) const Field('Land size', value: '1.2 acres', help: 'Field 1 (1 acre) and Home garden (0.2 acre)') else Field('Land size', value: num1(app.landAcres), unit: 'acres', number: true, onChanged: (v) => app.landAcres = double.tryParse(v.trim()) ?? 0),
        gap(16),
        Text('Main crops', style: T.foot),
        gap(8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final x in {'Potato', 'Carrot', 'Cabbage', 'Beans', 'Leeks', ...app.mainCrops})
            Pill(x,
                chevron: false,
                selected: true,
                icon: app.mainCrops.contains(x) ? Ic.check : null,
                bg: app.mainCrops.contains(x) ? C.forest : C.white,
                fg: app.mainCrops.contains(x) ? C.white : C.ink,
                border: !app.mainCrops.contains(x),
                onTap: () => app.update(() => app.mainCrops.contains(x) ? app.mainCrops.remove(x) : app.mainCrops.add(x))),
          Pill('+ Add', chevron: false, bg: C.white, fg: C.ink, border: true, onTap: () async {
            final d = await pick(context, 'Add a crop', cropNames);
            if (d != null) app.update(() => app.mainCrops.add(d));
          }),
        ]),
        gap(16),
        Field('Last crop harvested', value: app.lastCrop, icon: Ic.seedling, onTap: () async {
          final d = await pick(context, 'Last crop harvested', cropNames);
          if (d != null) app.update(() => app.lastCrop = d);
        }),
      ],
    );

Widget _choosePlan(BuildContext context) => AppScreen(
      nav: const NavBar(title: 'Choose a plan'),
      steps: const StepBar(2),
      pinned: [Button('Continue with ${app.chosenPlan}', onTap: () => startPlan(context, 'F14'))],
      children: [
        Segmented(const ['Monthly', 'Yearly'], app.yearly ? 1 : 0, onChanged: (i) => app.update(() => app.yearly = i == 1)),
        gap(4),
        Text('Yearly: 12 months for the price of 10', style: T.foot.ink2, textAlign: TextAlign.center),
        gap(16),
        ...spaced([
          for (final p in plans)
            AppCard(
              selected: p.name == app.chosenPlan,
              onTap: () => app.update(() => app.chosenPlan = p.name),
              child: Row(children: [
                RadioCheck(p.name == app.chosenPlan),
                hgap(12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      Text(p.name, style: T.headline),
                      if (p.name == 'Smart Farm') const LimeTag('Most popular'),
                    ]),
                    gap(4),
                    Text(p.short, style: T.foot.ink2),
                  ]),
                ),
                hgap(8),
                PriceText(p),
              ]),
            ),
        ], 12),
      ],
    );

/// Free needs no payment. Paid plans go to the payment screen.
void startPlan(BuildContext context, String after) {
  if (planNamed(app.chosenPlan).price == 0) {
    open(context, after);
  } else {
    open(context, 'F11');
  }
}

class PriceText extends StatelessWidget {
  const PriceText(this.plan, {super.key});
  final Plan plan;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 96,
        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          FittedBox(child: Text(money(plan.amount(yearly: app.yearly)), style: T.headline)),
          Text(app.yearly ? '/ year' : '/ month', style: T.caption.ink2),
        ]),
      );
}

class LimeTag extends StatelessWidget {
  const LimeTag(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2), decoration: BoxDecoration(color: C.lime, borderRadius: BorderRadius.circular(12)), child: Text(text, style: T.caption));
}

class _Payment extends StatefulWidget {
  const _Payment();
  @override
  State<_Payment> createState() => _PaymentState();
}

class _PaymentState extends State<_Payment> {
  bool _busy = false;
  @override
  void dispose() {
    app.services.payments.stopWaiting();
    super.dispose();
  }

  Future<void> _pay() async {
    setState(() => _busy = true);
    try {
      final ok = await app.pay();
      if (mounted) open(context, ok ? 'F12' : 'F13');
    } catch (e) {
      if (mounted) toast(context, errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AppScreen(
        nav: const NavBar(title: 'Payment'),
        pinned: [
          Button('Pay ${money(app.payAmount)}', onTap: _pay, busy: _busy),
          if (_busy && app.services.payments.opensPage) Button('Stop waiting', kind: Btn.text, onTap: app.services.payments.stopWaiting),
        ],
        children: [
          Group(header: 'Order summary', children: [
            KV('', money(app.payAmount), keyWidget: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(app.chosenPlan, style: T.headline), Text(app.yearly ? 'Yearly plan' : 'Monthly plan', style: T.foot.ink2)])),
            KV('Total', money(app.payAmount), valueStyle: T.title3),
          ]),
          if (_busy && app.services.payments.opensPage) ...[gap(16), const Note('Pay on the PayHere page, then come back to the app.')],
          const SectionTitle('Payment method'),
          ...spaced([
            for (final (icon, name, text) in const [(Ic.card, 'Card', 'Visa or Mastercard'), (Ic.smartphone, 'Mobile wallet', 'Pay with your phone')])
              AppCard(
                selected: app.payMethod == name,
                onTap: () => app.update(() => app.payMethod = name),
                child: Row(children: [
                  IconTile(icon),
                  hgap(12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(name, style: T.headline), Text(text, style: T.foot.ink2)])),
                  RadioCheck(app.payMethod == name),
                ]),
              ),
          ], 12),
          gap(16),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(color: C.tint, borderRadius: BorderRadius.circular(12)),
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [const AppIcon(Ic.lock, size: 18), hgap(8), Text.rich(TextSpan(text: 'Secure checkout by ', style: T.foot, children: [TextSpan(text: 'PayHere', style: T.foot)]))]),
          ),
          if (AppConfig.dummyPayments) ...[gap(12), Text('Demo mode: no real money is taken.', style: T.foot.ink2, textAlign: TextAlign.center)],
        ],
      );
}

Widget _paymentOk(BuildContext context) => AppScreen(center: true, children: [
      Hero2(Ic.check, 'Payment successful', text: 'Your ${app.plan} plan is active.'),
      gap(24),
      Group(header: 'Receipt', children: [KV('Receipt number', app.receipt?.receipt ?? '–'), KV('Date', app.receipt == null ? '–' : fullDate(app.receipt!.at)), KV('Amount', money(app.receipt?.amount ?? app.payAmount))]),
      gap(24),
      // After setup a farmer only needs the device steps when Smart Farm is new.
      Button('Continue', onTap: () => app.settingUp || !app.signedIn || (app.plan == 'Smart Farm' && !app.hasDevice) ? reset(context, 'F14') : reset(context, 'F60')),
    ]);

Widget _paymentFailed(BuildContext context) => AppScreen(nav: const NavBar(title: 'Payment'), center: true, children: [
      Hero2(Ic.close, 'Payment failed', tone: Tone.danger, text: app.payError.contains('No answer') ? 'We do not know yet if your payment went through.' : 'Your payment did not go through. No money was taken.'),
      gap(24),
      Note(app.payError.contains('No answer') ? 'Look at your payment history in a few minutes before you pay again.' : 'Try again or use another payment method.', tone: NoteTone.warn, icon: Ic.alert, title: app.payError.isEmpty ? 'Card was declined' : app.payError),
      gap(24),
      Button('Retry payment', onTap: () {
        // The demo wallet always fails, so a retry uses the card.
        if (AppConfig.dummyPayments) app.update(() => app.payMethod = 'Card');
        swap(context, 'F11');
      }),
      gap(8),
      Button('Change payment method', kind: Btn.text, onTap: () => swap(context, 'F11')),
    ]);

Widget _choosePath(BuildContext context) => AppScreen(nav: const NavBar(title: 'Finish setup'), steps: const StepBar(3), children: [
      Text('Do you have an AgriNex device?', style: T.title1),
      gap(8),
      Text('Choose how you will send soil data.', style: T.body.ink2),
      gap(24),
      Choice(Ic.wifi, 'Yes, connect my device', 'Scan the QR code and see live field data.', active: true, chevron: true, onTap: () => addDevice(context)),
      gap(12),
      Choice(Ic.report, "No, I'll use a soil test report", 'Upload a report from a soil officer.', chevron: true, onTap: () {
        app.update(() {
          app.hasDevice = false;
          app.useReport = true;
          app.settingUp = false;
        });
        reset(context, 'F20');
      }),
      gap(24),
      Text('You can add a device later.', style: T.foot.ink2, textAlign: TextAlign.center),
    ]);

/// The rented device is part of Smart Farm.
Future<void> addDevice(BuildContext context) async {
  app.addingField = false;
  if (app.plan == 'Smart Farm') return open(context, 'F15');
  final yes = await confirm(context, title: 'Smart Farm plan needed', message: 'The field device is part of Smart Farm, ${money(planNamed('Smart Farm').price)} a month.', cancel: 'Not now', ok: 'See plan');
  if (!yes || !context.mounted) return;
  app.update(() => app.chosenPlan = 'Smart Farm');
  open(context, 'F61');
}

/// The scanner needs a phone. In a browser the frame is tapped.
final bool _realQr = !AppConfig.dummyCamera && !kIsWeb;

/// The device number in an AgriNex QR code, or null for any other code.
String? deviceIdFrom(String? code) => RegExp(r'\bAGX-\d{4,6}\b').stringMatch(code ?? '');

class _QrCamera extends StatefulWidget {
  const _QrCamera();
  @override
  State<_QrCamera> createState() => _QrCameraState();
}

class _QrCameraState extends State<_QrCamera> {
  final _scanner = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  bool _done = false;

  @override
  void dispose() {
    _scanner.dispose();
    super.dispose();
  }

  void _found(BarcodeCapture c) {
    if (_done || c.barcodes.isEmpty) return;
    final id = c.barcodes.map((b) => deviceIdFrom(b.rawValue)).nonNulls.firstOrNull;
    if (id == null) return toast(context, 'This is not an AgriNex device code.');
    _done = true;
    app.update(() => app.deviceId = id);
    app.device.use(id);
    swap(context, 'F16');
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: MobileScanner(
          controller: _scanner,
          onDetect: _found,
          errorBuilder: (_, _) => Center(child: Text('Allow the camera in your phone settings to scan the code.', style: T.sub.c(C.white), textAlign: TextAlign.center)),
        ),
      );
}

Widget _scanQr(BuildContext context) => AppScreen(
      tone: ScreenTone.dark,
      crossCenter: true,
      backdrop: const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF243C2D), Color(0xFF52745D), Color(0xFF19271F)]))),
      nav: const NavBar(title: 'Scan device', light: true),
      steps: const StepBar(1, light: true),
      pinned: [Button('Where is the QR code?', kind: Btn.light, icon: Ic.help, onTap: () => confirm(context, title: 'Where is the QR code?', message: 'It is on the side of the device box, next to the power switch.', cancel: 'Close', ok: 'OK'))],
      children: [
        gap(24),
        Tap(
          label: 'Scan the QR code',
          onTap: _realQr ? null : () => open(context, 'F16'),
          child: Container(
            width: 288,
            height: 288,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(color: const Color(0x1A000000), borderRadius: BorderRadius.circular(28), border: Border.all(color: const Color(0x4DFFFFFF))),
            child: Stack(alignment: Alignment.center, children: [
              if (_realQr) const Positioned.fill(child: _QrCamera()),
              Positioned.fill(child: CustomPaint(painter: _CornerPainter())),
              if (!_realQr) Container(width: 112, height: 112, alignment: Alignment.center, decoration: BoxDecoration(color: C.white, borderRadius: BorderRadius.circular(12)), child: const AppIcon(Ic.qr, size: 72, stroke: 1.3)),
              Container(height: 2, margin: const EdgeInsets.symmetric(horizontal: 20), decoration: const BoxDecoration(color: C.lime, boxShadow: [BoxShadow(color: C.lime, blurRadius: 12)])),
            ]),
          ),
        ),
        gap(24),
        Text('Scan the QR code on your AgriNex device', style: T.title2.c(C.white), textAlign: TextAlign.center),
        gap(8),
        Text('Hold the code inside the frame.', style: T.sub.c(white80), textAlign: TextAlign.center),
        if (!_realQr) Text('Demo mode: tap the frame to scan.', style: T.foot.c(white80), textAlign: TextAlign.center),
      ],
    );

class _CornerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()..color = C.lime..style = PaintingStyle.stroke..strokeWidth = 4;
    const l = 64.0, r = 16.0;
    for (final (x, y, dx, dy) in [(0.0, 0.0, 1.0, 1.0), (s.width, 0.0, -1.0, 1.0), (0.0, s.height, 1.0, -1.0), (s.width, s.height, -1.0, -1.0)]) {
      canvas.drawPath(Path()..moveTo(x, y + l * dy)..lineTo(x, y + r * dy)..quadraticBezierTo(x, y, x + r * dx, y)..lineTo(x + l * dx, y), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class _Wifi extends StatefulWidget {
  const _Wifi();
  @override
  State<_Wifi> createState() => _WifiState();
}

class _WifiState extends State<_Wifi> {
  bool _show = true;
  int _network = 0;
  String _password = AppConfig.dummyDevice ? 'GreenField-42' : '';
  List<(String, int)> _networks = const [];
  bool _loading = true, _joining = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    var found = <(String, int)>[];
    try {
      found = await app.services.setup.networks();
    } catch (_) {
      // Shown below as "not found".
    }
    if (mounted) {
      setState(() {
        _networks = found;
        _network = 0;
        _loading = false;
      });
    }
  }

  Future<void> _connect() async {
    if (_networks.isEmpty) return toast(context, 'Choose a network first');
    if (_password.length < 8) return toast(context, 'The Wi-Fi password needs at least 8 characters');
    setState(() => _joining = true);
    var ok = false;
    try {
      ok = await app.services.setup.connect(_networks[_network].$1, _password);
    } catch (_) {
      // Same message as a wrong password.
    }
    if (!mounted) return;
    setState(() => _joining = false);
    ok ? open(context, 'F17') : toast(context, 'The device could not join this Wi-Fi. Check the password.');
  }

  @override
  Widget build(BuildContext context) => AppScreen(
        nav: const NavBar(title: 'Connect to Wi-Fi'),
        steps: const StepBar(2),
        pinned: [Button('Connect', busy: _joining, onTap: _connect)],
        children: [
          const Align(alignment: Alignment.centerLeft, child: IconTile(Ic.wifi, tone: Tile.teal, size: 56)),
          gap(16),
          Text('Choose a network', style: T.title2),
          gap(4),
          Text('The device needs Wi-Fi to send field data.', style: T.sub.ink2),
          gap(16),
          if (_loading) const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator(color: C.forest))),
          if (!_loading && _networks.isEmpty) ...[
            Note('Open Wi-Fi in your phone settings and join “AgriNex-${app.deviceId}”. Then come back and try again.', tone: NoteTone.warn, icon: Ic.alert, title: 'Device not found'),
            gap(12),
            Button('Try again', kind: Btn.secondary, onTap: () {
              setState(() => _loading = true);
              _load();
            }),
          ],
          if (_networks.isNotEmpty) Group(children: [
            for (var i = 0; i < _networks.length; i++)
              AppRow(
                leading: AppIcon(Ic.wifi, size: 22, color: i == _network ? C.forest : C.ink2),
                title: _networks[i].$1,
                titleStyle: i == _network ? T.headline : T.body,
                subtitle: _networks[i].$2 > -60 ? 'Strong signal' : _networks[i].$2 > -75 ? 'Good signal' : 'Weak signal',
                chevron: false,
                trailing: i == _network ? const AppIcon(Ic.check, size: 20, stroke: 2.6) : null,
                onTap: () => setState(() => _network = i),
              ),
          ]),
          gap(24),
          Field('Wi-Fi password', value: _password, icon: Ic.lock, obscure: !_show, onChanged: (v) => _password = v, trailing: const AppIcon(Ic.eye, size: 20, color: C.ink2)),
          gap(12),
          Group(children: [AppRow(title: 'Show password', trailing: Toggle(_show, label: 'Show password', onChanged: (v) => setState(() => _show = v)))]),
        ],
      );
}

Widget _nameField(BuildContext context) => AppScreen(
      nav: const NavBar(title: 'Name your field'),
      steps: const StepBar(3),
      pinned: [
        ActionButton('Save field', run: () async {
          if (app.fieldName.trim().isEmpty) return toast(context, 'Please enter a field name');
          if (app.addingField) {
            // One field for now. A list of fields needs the database.
            app.addingField = false;
            toast(context, 'More fields can be saved when the database is connected');
            return goBack(context);
          }
          await app.linkDevice();
          app.update(() {
            app.hasDevice = true;
            app.settingUp = false;
            app.useReport = false;
          });
          if (context.mounted) open(context, 'F18');
        }),
      ],
      children: [
        Field('Field name', value: app.fieldName, onChanged: (v) => app.fieldName = v),
        gap(24),
        Text('Field location', style: T.foot),
        gap(8),
        MapTile(height: 288, action: 'Use my location', actionIcon: Ic.navigate, onAction: () => toast(context, 'Location set to Nuwara Eliya')),
        gap(12),
        IconText(Ic.pin, 'Nuwara Eliya, Central Province', size: 18, style: T.sub.ink2),
      ],
    );

Widget _connected(BuildContext context) {
  final r = app.device.reading;
  Widget tile(Ic i, String l, String v) => Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [AppIcon(i, size: 20, color: C.teal), gap(8), Text(l, style: T.foot.ink2), Text(v, style: T.title2)]));
  return AppScreen(center: true, children: [
    Hero2(Ic.wifi, 'Device connected: ${app.fieldShort}', text: 'Live field data is coming in.'),
    gap(24),
    AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('First live readings', style: T.title3), Text('${app.deviceId} · ${app.device.isDummy ? 'Updated just now' : 'Updated ${lastSeenText()}'}', style: T.foot.ink2)])), app.device.online ? const Status(Tone.good, 'Online') : const Status(Tone.neutral, 'Waiting')]),
        gap(16),
        FieldPair(tile(Ic.droplet, 'Soil moisture', show(r.moisture, unit: '%')), tile(Ic.ph, 'Soil pH', show(r.ph, digits: 1))),
        gap(12),
        FieldPair(tile(Ic.thermometer, 'Soil temp.', show(r.soilTemp, unit: '°C')), tile(Ic.thermometer, 'Air temp.', show(r.airTemp, unit: '°C'))),
        gap(12),
        tile(Ic.humidity, 'Humidity', show(r.humidity, unit: '%')),
      ]),
    ),
    gap(24),
    Button('Go to Home', onTap: () => reset(context, 'F19')),
  ]);
}
