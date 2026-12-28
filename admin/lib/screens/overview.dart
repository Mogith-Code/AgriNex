import 'package:flutter/material.dart';
import '../admin_auth.dart' show SignInError;
import '../kit.dart';
import 'live.dart';

/// A01–A03: sign in, password reset and dashboard.

/// The hills of the design, in four pictures. They slide into place when the page opens.
class _Backdrop extends StatelessWidget {
  const _Backdrop();
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        // The picture is 2000 × 1100. It keeps that size and grows only on very large screens.
        final s = [1.0, box.maxWidth / 2000, box.maxHeight / 1100].reduce((a, b) => a > b ? a : b);
        final left = (box.maxWidth - 2000 * s) / 2, top = (box.maxHeight - 1100 * s) / 2;
        Widget at(double x, double y, double w, double h, Widget child) => Positioned(left: left + x * s, top: top + y * s, width: w * s, height: h * s, child: child);
        Widget pic(String name) => Image.asset('assets/scenes/$name.webp', fit: BoxFit.fill, excludeFromSemantics: true, gaplessPlayback: true);
        return TweenAnimationBuilder<double>(
          tween: Tween(begin: MediaQuery.disableAnimationsOf(context) ? 1 : 0, end: 1),
          duration: const Duration(milliseconds: 1500),
          curve: Curves.easeOut,
          builder: (_, t, _) {
            final mist = Color.fromRGBO(255, 255, 255, .35 + .25 * t);
            return Stack(children: [
              at(0, 0, 2000, 1100, pic('sky')),
              at(-3, 473 + 14 * (1 - t), 2006, 630, pic('hills_far')),
              at(0, 552, 2000, 276, DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [const Color(0x00FFFFFF), mist, mist, const Color(0x00FFFFFF)], stops: const [0, .35, .65, 1])))),
              at(0, 671 + 28 * (1 - t), 2000, 429, pic('hills_near')),
              at(0, 347 + 46 * (1 - t), 2000, 753, pic('leaves')),
            ]);
          },
        );
      });
}

/// A01 and A02: one card in the middle of the picture.
class _AuthPage extends StatelessWidget {
  const _AuthPage(this.title, this.text, this.children);
  final String title, text;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: C.softTile,
        body: Stack(children: [
          const Positioned.fill(child: _Backdrop()),
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Container(
                width: 440,
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [C.tint, C.white]),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: C.line),
                  boxShadow: const [BoxShadow(color: Color(0x2E0F331F), blurRadius: 60, offset: Offset(0, 24)), BoxShadow(color: Color(0x140F331F), blurRadius: 6, offset: Offset(0, 2))],
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      width: 64,
                      height: 64,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: C.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: C.line), boxShadow: const [BoxShadow(color: Color(0x140F331F), blurRadius: 6, offset: Offset(0, 2))]),
                      child: const LogoMark(size: 48),
                    ),
                  ),
                  gap(24),
                  Text(title, style: T.title1),
                  gap(8),
                  Text(text, style: T.sub.ink2.copyWith(height: 22 / 15)),
                  gap(20),
                  ...children,
                ]),
              ),
            ),
          ),
        ]),
      );
}

class _Box extends StatefulWidget {
  const _Box(this.label, this.icon, this.controller, {required this.hint, this.obscure = false, this.trailing, this.onSubmit, this.error, required this.autofill});
  final String label, hint, autofill;
  final Ic icon;
  final TextEditingController controller;
  final bool obscure;
  final Widget? trailing;
  final VoidCallback? onSubmit;
  final String? error;
  @override
  State<_Box> createState() => _BoxState();
}

class _BoxState extends State<_Box> {
  final _focus = FocusNode();
  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget, bad = w.error != null, on = _focus.hasFocus;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(w.label, style: T.foot.semi),
      gap(8),
      Container(
        height: 52,
        padding: const EdgeInsets.only(left: 16, right: 12),
        decoration: BoxDecoration(color: C.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: bad ? C.danger : on ? C.forest : C.fieldLine, width: bad || on ? 2 : 1)),
        child: Row(children: [
          AppIcon(w.icon, size: 20, color: C.ink2),
          hgap(10),
          Expanded(
            child: TextField(
              controller: w.controller,
              focusNode: _focus,
              obscureText: w.obscure,
              autofillHints: [w.autofill],
              onSubmitted: (_) => w.onSubmit?.call(),
              cursorColor: C.forest,
              style: T.body,
              decoration: InputDecoration.collapsed(hintText: w.hint, hintStyle: T.body.c(const Color(0xFF6F7B73))),
            ),
          ),
          ?w.trailing,
        ]),
      ),
      if (bad)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Semantics(liveRegion: true, child: Row(children: [const AppIcon(Ic.alert, size: 16, color: C.dangerFg), hgap(6), Expanded(child: Text(w.error!, style: T.foot.c(C.dangerFg)))])),
        ),
    ]);
  }
}

/// The dark button of the card. [busy] is its text while we wait.
class _Main extends StatelessWidget {
  const _Main(this.text, {this.busy, required this.onTap});
  final String text;
  final String? busy;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(color: busy == null ? C.forest : const Color(0xFF5B7868), borderRadius: BorderRadius.circular(14)),
        child: Hit(
          radius: 14,
          onTap: busy == null ? onTap : () {},
          hover: const Color(0x1AFFFFFF),
          child: SizedBox(
            height: 52,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              if (busy != null) ...[const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.5, color: C.lime)), hgap(8)],
              Text(busy ?? text, style: T.headline.c(C.white)),
            ]),
          ),
        ),
      );
}

Widget _link(String text, VoidCallback onTap) => Hit(onTap: onTap, child: Container(height: 44, padding: const EdgeInsets.symmetric(horizontal: 8), alignment: Alignment.center, child: Text(text, style: T.sub.semi)));

bool _validEmail(String e) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e.trim());

class Login extends StatefulWidget {
  const Login({super.key});
  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  final _email = TextEditingController(), _password = TextEditingController();
  bool _show = false, _busy = false;
  String? _emailError, _error;

  @override
  void initState() {
    super.initState();
    if (!AppConfig.dummyAuth) _restore();
  }

  /// Opens the dashboard when this browser is still signed in.
  Future<void> _restore() async {
    setState(() => _busy = true);
    final ok = await admin.restore();
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) go(context, 'A03');
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (_busy) return;
    if (!AppConfig.dummyAuth) {
      setState(() {
        _emailError = _validEmail(_email.text) ? null : 'Enter your admin email';
        _error = _password.text.isEmpty ? 'Enter your password' : null;
      });
      if (_emailError != null || _error != null) return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await admin.signIn(_email.text, _password.text);
      if (mounted) go(context, 'A03');
    } on SignInError catch (e) {
      if (mounted) setState(() => _error = '$e');
    } catch (_) {
      if (mounted) setState(() => _error = 'Sign-in did not work. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => _AuthPage('Welcome back', 'Sign in to manage AgriNex.', [
        AutofillGroup(
          child: Column(children: [
            _Box('Email address', Ic.mail, _email, hint: 'admin@agrinex.lk', autofill: AutofillHints.email, error: _emailError, onSubmit: _signIn),
            gap(16),
            _Box('Password', Ic.lock, _password,
                hint: 'Enter your password',
                autofill: AutofillHints.password,
                obscure: !_show,
                error: _error,
                onSubmit: _signIn,
                trailing: Hit(onTap: () => setState(() => _show = !_show), label: _show ? 'Hide password' : 'Show password', child: Container(height: 44, padding: const EdgeInsets.symmetric(horizontal: 8), alignment: Alignment.center, child: Text(_show ? 'Hide' : 'Show', style: T.sub.semi.c(C.teal))))),
          ]),
        ),
        gap(16),
        Align(alignment: Alignment.centerRight, child: Transform.translate(offset: const Offset(8, 0), child: IntrinsicWidth(child: _link('Forgot password?', () => go(context, 'A02'))))),
        gap(20),
        _Main('Sign in', busy: _busy ? 'Signing in…' : null, onTap: _signIn),
        gap(20),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [const AppIcon(Ic.shield, size: 14, stroke: 2, color: C.ink2), hgap(6), Flexible(child: Text('Protected AgriNex administration system', style: T.foot.ink2))]),
        if (AppConfig.dummyAuth) Text('Demo mode: no password needed', style: T.foot.ink2, textAlign: TextAlign.center),
      ]);
}

class Forgot extends StatefulWidget {
  const Forgot({super.key});
  @override
  State<Forgot> createState() => _ForgotState();
}

class _ForgotState extends State<Forgot> {
  final _email = TextEditingController();
  bool _busy = false, _sent = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_busy) return;
    if (!_validEmail(_email.text)) return setState(() => _error = 'Enter your admin email');
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await admin.auth.resetPassword(_email.text);
      if (!mounted) return;
      setState(() => _sent = true);
      if (AppConfig.dummyAuth) toast(context, 'Demo mode: no email was sent');
    } on SignInError catch (e) {
      if (mounted) setState(() => _error = '$e');
    } catch (_) {
      if (mounted) setState(() => _error = 'The email could not be sent. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => _AuthPage('Forgot password', 'Enter your admin email. We will email you a secure link.', [
        _Box('Email address', Ic.mail, _email, hint: 'admin@agrinex.lk', autofill: AutofillHints.email, error: _error, onSubmit: _send),
        if (_sent) ...[
          gap(16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(color: C.infoBg, borderRadius: BorderRadius.circular(12)),
            child: Semantics(liveRegion: true, child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const AppIcon(Ic.mail, size: 20, stroke: 2, color: C.infoFg), hgap(10), Expanded(child: Text('If this email has an account, a reset link is on its way.', style: T.sub.c(C.infoFg).copyWith(fontWeight: FontWeight.w500)))])),
          ),
        ],
        gap(20),
        _Main(_sent ? 'Send again' : 'Send reset link', busy: _busy ? 'Sending…' : null, onTap: _send),
        gap(20),
        Center(child: IntrinsicWidth(child: _link('Back to sign in', () => go(context, 'A01')))),
      ]);
}

class Dashboard extends StatefulWidget {
  const Dashboard({super.key});
  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  String _range = 'Last 12 months';
  static const _signups = <double>[24, 31, 28, 42, 48, 55, 64, 72, 68, 79, 86, 92];
  static const _districts = [('Jaffna', 138.0, 42.0, '86'), ('Anuradhapura', 112.0, 143.0, '142'), ('Kurunegala', 88.0, 222.0, '186'), ('Kandy', 139.0, 254.0, '204'), ('Colombo', 66.0, 306.0, '238'), ('Nuwara Eliya', 132.0, 330.0, '164'), ('Ampara', 186.0, 292.0, '121'), ('Galle', 105.0, 385.0, '107')];

  @override
  Widget build(BuildContext context) {
    if (admin.live) return LiveDashboard();
    final year = _range == 'Last 12 months';
    return Shell(active: 'Dashboard', title: 'Dashboard', subtitle: 'Sri Lanka overview · Updated 5 minutes ago', children: [
      const Cols(space: 16, [
        Kpi(Ic.user, 'Registered farmers', '1,248', '+86 this month', C.goodBg, C.mid),
        Kpi(Ic.wifi, 'Devices · 104 online, 8 offline', '112', '104 online', C.infoBg, C.teal),
        Kpi(Ic.money, 'Monthly revenue · October', 'LKR 282,300', '+6.8%', Color(0xFFF0F7DE), C.forest),
        Kpi(Ic.leaf, 'Leaf Doctor scans', '2,430', '+18.2%', C.warnBg, C.warnFg),
      ]),
      gap(20),
      Cols(flex: const [14, 10], [
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            PanelTitle('New sign-ups', 'Farmers joining each month', right: Drop(_range, const ['Last 12 months', 'Last 6 months'], height: 36, onChanged: (v) => setState(() => _range = v))),
            LineChart(year ? _signups : _signups.sublist(6), label: 'New farmers each month, rising'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [for (final x in year ? ['Nov', 'Jan', 'Mar', 'May', 'Jul', 'Sep', 'Oct'] : ['May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct']) Text(x, style: T.caption.ink2)]),
            ),
          ]),
        ),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const PanelTitle('Revenue by plan', 'LKR thousands · last 6 months'),
            const _Stacked(),
            gap(12),
            const Legend([('Soil Report', C.teal), ('Smart Farm', C.forest), ('Farmer Group', C.lime)]),
          ]),
        ),
      ]),
      gap(20),
      Cols(flex: const [10, 10, 11], [
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const PanelTitle('Top detected diseases', 'Leaf Doctor · October'),
            for (final (n, v) in [('Potato Late Blight', 642), ('Early Blight', 418), ('Leaf Spot', 316), ('Powdery Mildew', 244), ('Bacterial Wilt', 180)])
              Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(children: [
                  Row(children: [Expanded(child: Text(n, style: T.caption)), Text('$v', style: T.caption.w(FontWeight.w700))]),
                  gap(4),
                  Container(height: 8, alignment: Alignment.centerLeft, decoration: BoxDecoration(color: C.line, borderRadius: BorderRadius.circular(4)), child: FractionallySizedBox(widthFactor: v / 642, child: Container(decoration: BoxDecoration(color: C.teal, borderRadius: BorderRadius.circular(4))))),
                ]),
              ),
          ]),
        ),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const PanelTitle('Plans split', 'Current active farmers'),
            Center(child: Donut(const [(45, C.teal), (39, C.line), (9, C.forest), (7, C.lime)], Column(mainAxisSize: MainAxisSize.min, children: [Text('1,248', style: T.h2), Text('Farmers', style: T.caption.ink2)]))),
            gap(20),
            for (final (n, v, c, col) in [('Soil Report', '45%', '562', C.teal), ('Free', '39%', '486', C.line), ('Smart Farm', '9%', '112', C.forest), ('Farmer Group', '7%', '88', C.lime)])
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(children: [Container(width: 12, height: 12, decoration: BoxDecoration(color: col, borderRadius: BorderRadius.circular(4))), hgap(8), Expanded(child: Text(n, style: T.small.ink2)), SizedBox(width: 48, child: Text(v, style: T.small.w(FontWeight.w700))), Text(c, style: T.caption.ink2)]),
              ),
          ]),
        ),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const PanelTitle('Farmers by district', 'Active accounts · Sri Lanka'),
            Center(
              child: SizedBox(
                width: 300,
                height: 420,
                child: Stack(clipBehavior: Clip.none, children: [
                  const Center(child: SvgBox(_map, width: 233, height: 420)),
                  for (final (n, l, t, v) in _districts)
                    Positioned(
                      left: l,
                      top: t,
                      child: Row(children: [
                        Container(width: 16, height: 16, decoration: const BoxDecoration(color: C.teal, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x3312808F), spreadRadius: 4)])),
                        hgap(6),
                        Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: C.forest, borderRadius: BorderRadius.circular(4)), child: Text('$n · $v', style: T.caption.c(C.white))),
                      ]),
                    ),
                ]),
              ),
            ),
          ]),
        ),
      ]),
      gap(20),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          PanelTitle('Recent activity', 'Latest account, payment and device events', right: Hit(onTap: () => go(context, 'A13'), child: Padding(padding: const EdgeInsets.all(8), child: Text('View all activity', style: T.caption.c(C.teal))))),
          Cols(space: 12, [
            for (final (i, t, d, tm, to) in [
              (Ic.user, 'New farmer sign-up', 'Kavindu Senanayake · Kandy', '2 min', 'A04'),
              (Ic.star, 'Officer application', 'Chamari Jayawardena · Badulla', '18 min', 'A08'),
              (Ic.money, 'Failed payment', 'LKR 1,500 · Ruwan J.', '32 min', 'A10'),
              (Ic.wifi, 'Device offline', 'Garden device · Home garden', '45 min', 'A06'),
              (Ic.report, 'Soil report sent', 'Renujaan R. → Mogith C.', '2 days', 'A08'),
            ])
              Hit(
                onTap: () => go(context, to),
                child: Ink(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(12)),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(width: 32, height: 32, alignment: Alignment.center, decoration: BoxDecoration(color: C.softTile, borderRadius: BorderRadius.circular(9)), child: AppIcon(i, size: 16)),
                    hgap(8),
                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: T.caption), Text(d, style: T.caption.ink2, maxLines: 1, overflow: TextOverflow.ellipsis), Text(tm, style: T.caption.ink2)])),
                  ]),
                ),
              ),
          ]),
        ]),
      ),
    ]);
  }
}

class _Stacked extends StatelessWidget {
  const _Stacked();
  static const _v = [('May', 61.0, 121.0, 6.0), ('Jun', 65.0, 129.0, 7.0), ('Jul', 70.0, 138.0, 7.0), ('Aug', 74.0, 147.0, 8.0), ('Sep', 79.0, 156.0, 8.0), ('Oct', 84.3, 168.0, 9.0)];
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 184,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final (m, soil, smart, group) in _v)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(7)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Container(height: group * .55, color: C.lime), Container(height: smart * .55, color: C.forest), Container(height: soil * .55, color: C.teal)]),
                  ),
                  gap(8),
                  Text(m, style: T.caption.ink2, textAlign: TextAlign.center),
                ]),
              ),
            ),
        ]),
      );
}

const _map = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 250 450"><path d="M126 10C99 44 103 78 91 112c-11 31-25 47-26 83-2 55-23 101-11 152 9 38 35 78 75 90 29-17 48-61 57-96 13-50 4-95-7-142-9-39-21-64-27-102-5-34-7-67-26-87Z" fill="#E8F1E4" stroke="#16402A" stroke-width="3"/><path d="M91 112c34 9 53 36 76 70M65 195c35 2 79 27 114 4M56 273c36-1 88 19 128 5M54 347c43-8 83 12 113 28M115 26c15 28 8 75 1 105M116 131c-8 54 3 108 14 144M130 275c-14 50-5 103-1 162" fill="none" stroke="#B9CBB4"/></svg>';
