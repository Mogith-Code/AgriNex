import 'package:flutter/material.dart';
import '../kit.dart';
import 'live.dart';

/// A01–A03: sign in, password reset and dashboard.

class _Split extends StatelessWidget {
  const _Split({required this.title, required this.text, this.stats = false, required this.form});
  final String title, text;
  final bool stats;
  final Widget form;
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: C.white,
        body: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(
            flex: 105,
            child: ClipRect(
              child: ColoredBox(
                color: C.forest,
                child: Stack(children: [
                  Positioned(left: -112, bottom: -144, child: Container(width: 650, height: 520, decoration: const BoxDecoration(color: Color(0x4D12808F), borderRadius: BorderRadius.all(Radius.elliptical(325, 260))))),
                  const Positioned(right: -128, top: 80, child: AppIcon(Ic.leaf, size: 560, stroke: .5, color: Color(0x26B4F03C))),
                  Padding(
                    padding: const EdgeInsets.all(64),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [const LogoMark(size: 64), hgap(16), Text('AgriNex', style: T.large.semi.c(C.white))]),
                      const Spacer(),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(title, style: T.display.c(C.white)),
                          gap(20),
                          Text(text, style: T.body.c(const Color(0xCCFFFFFF))),
                          if (stats) ...[
                            gap(40),
                            Row(children: [
                              for (final (v, l) in [('1,248', 'Farmers'), ('112', 'Devices'), ('18', 'Districts')])
                                Padding(padding: const EdgeInsets.only(right: 28), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(v, style: T.h1.c(C.lime)), Text(l, style: T.small.c(const Color(0xB3FFFFFF)))])),
                            ]),
                          ],
                        ]),
                      ),
                      const Spacer(flex: 2),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
          Expanded(flex: 95, child: Center(child: SingleChildScrollView(child: SizedBox(width: 440, child: form)))),
        ]),
      );
}

Widget _formHead(String title, String text) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Transform.translate(offset: const Offset(-8, 0), child: const FullLogo(size: 144)),
      gap(24),
      Text('ADMIN PORTAL', style: T.caption.c(C.infoFg).copyWith(letterSpacing: .6)),
      gap(12),
      Text(title, style: T.display),
      gap(8),
      Text(text, style: T.body.ink2),
      gap(36),
    ]);

class _Box extends StatelessWidget {
  const _Box(this.label, this.icon, this.controller, {this.obscure = false, this.trailing, this.onSubmit, this.error});
  final String label;
  final Ic icon;
  final TextEditingController controller;
  final bool obscure;
  final Widget? trailing;
  final VoidCallback? onSubmit;
  final String? error;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: T.small),
        gap(8),
        Container(
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: error == null ? C.fieldLine : C.danger, width: error == null ? 1 : 2)),
          child: Row(children: [
            AppIcon(icon, size: 20, color: C.ink2),
            hgap(12),
            Expanded(child: TextField(controller: controller, obscureText: obscure, onSubmitted: (_) => onSubmit?.call(), cursorColor: C.forest, style: T.body, decoration: InputDecoration.collapsed(hintText: label, hintStyle: T.body.ink2))),
            ?trailing,
          ]),
        ),
        if (error != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(error!, style: T.caption.c(C.dangerFg))),
      ]);
}

class Login extends StatefulWidget {
  const Login({super.key});
  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  final _email = TextEditingController(text: AppConfig.dummyAuth ? 'admin@agrinex.lk' : '');
  final _password = TextEditingController();
  bool _show = false;
  String? _error;

  Future<void> _signIn() async {
    if (!_email.text.contains('@')) return setState(() => _error = 'Enter your admin email');
    if (!AppConfig.dummyAuth) return toast(context, const NotConnectedException('Firebase sign-in').toString());
    if (admin.live) {
      await admin.refresh();
      if (!mounted) return;
      if (admin.failed) return toast(context, 'Could not reach the AgriNex server. Please try again.');
    }
    admin.signedIn = true;
    go(context, 'A03');
  }

  @override
  Widget build(BuildContext context) => _Split(
        title: 'Manage smarter farms across Sri Lanka.',
        text: 'Farmers, devices, soil officers and payments in one secure admin portal.',
        stats: AppConfig.dummyData && !admin.live,
        form: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _formHead('Welcome back', 'Sign in to manage AgriNex.'),
          _Box('Email address', Ic.user, _email, error: _error, onSubmit: _signIn),
          gap(20),
          _Box('Password', Ic.settings, _password, obscure: !_show, onSubmit: _signIn, trailing: Hit(onTap: () => setState(() => _show = !_show), child: Padding(padding: const EdgeInsets.all(8), child: Text(_show ? 'Hide' : 'Show', style: T.caption.c(C.teal))))),
          gap(8),
          Align(alignment: Alignment.centerRight, child: Hit(onTap: () => go(context, 'A02'), child: Padding(padding: const EdgeInsets.all(12), child: Text('Forgot password?', style: T.small.c(C.infoFg))))),
          gap(12),
          AButton('Sign in', height: 54, onTap: _signIn),
          gap(24),
          Text('Protected AgriNex administration system${AppConfig.dummyAuth ? '\nDemo mode: no password needed' : ''}', style: T.caption.ink2, textAlign: TextAlign.center),
        ]),
      );
}

class Forgot extends StatefulWidget {
  const Forgot({super.key});
  @override
  State<Forgot> createState() => _ForgotState();
}

class _ForgotState extends State<Forgot> {
  final _email = TextEditingController(text: AppConfig.dummyAuth ? 'mathujan@agrinex.lk' : '');
  @override
  Widget build(BuildContext context) => _Split(
        title: 'Reset your admin password.',
        text: 'We will email you a secure link. It works for 30 minutes.',
        form: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _formHead('Forgot password', 'Enter your admin email. We will send you a reset link.'),
          _Box('Email address', Ic.message, _email),
          gap(24),
          AButton('Send reset link', height: 54, onTap: () {
            toast(context, AppConfig.dummyAuth ? 'Demo mode: no email was sent' : const NotConnectedException('Firebase sign-in').toString());
            go(context, 'A01');
          }),
          gap(12),
          Hit(onTap: () => go(context, 'A01'), child: SizedBox(height: 48, child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [const AppIcon(Ic.chevronLeft, size: 18, stroke: 2.4), hgap(4), Text('Back to sign in', style: T.small)]))),
        ]),
      );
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
    if (admin.live) return const LiveDashboard();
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
