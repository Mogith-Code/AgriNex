import 'package:flutter/material.dart';
import '../kit/kit.dart';
import '../services/app_state.dart';
import '../services/dummy_data.dart';
import '../services/models.dart';

/// F57–F70: notifications, profile, plan, payments, help and empty states.
final Map<String, WidgetBuilder> accountScreens = {
  'F57': _notifications,
  'F58': _profile,
  'F59': _fields,
  'F60': (_) => _MyPlan(),
  'F60B': (_) => _MyPlan(askCancel: true),
  'F61': _changePlan,
  'F62': _group,
  'F63': _payments,
  'F64': _receipt,
  'F65': (_) => _Help(),
  'F66': _settings,
  'F67': (c) => _empty(c, 'Home', Ic.wifiOff, 'No internet', 'Check your connection and try again. Automatic watering still works on your device.', 'Try again', Tone.warn, () => reset(c, 'F19')),
  'F68': (c) => _empty(c, 'My plans', Ic.calendar, 'No crop plans yet', 'Create a 2–3 season plan to improve your soil and break disease cycles.', 'Create a crop plan', Tone.good, () => reset(c, 'F29')),
  'F69': (c) => _empty(c, 'Scan history', Ic.camera, 'No leaf scans yet', 'Take a clear photo of a sick leaf to get a quick result.', 'Scan a leaf', Tone.good, () => open(c, 'F47')),
  'F70': (c) => _empty(c, 'Field details', Ic.alert, 'Something went wrong', 'We could not load this page. Your saved farm data is safe.', 'Retry', Tone.danger, () => reset(c, 'F19')),
};

Widget _empty(BuildContext context, String nav, Ic icon, String title, String text, String action, Tone tone, VoidCallback tap) =>
    AppScreen(nav: NavBar(title: nav), center: true, children: [Hero2(icon, title, tone: tone, text: text), gap(24), Button(action, onTap: tap)]);

class UnreadDot extends StatelessWidget {
  const UnreadDot({super.key});
  @override
  Widget build(BuildContext context) => Semantics(label: 'Unread', child: Container(width: 10, height: 10, margin: const EdgeInsets.only(top: 6), decoration: const BoxDecoration(color: C.teal, shape: BoxShape.circle)));
}

Widget _notifications(BuildContext context) {
  AppRow n(Ic i, String t, String time, Tile tone, String to, [bool unread = false]) {
    final u = unread && !app.notificationsRead;
    return AppRow(icon: i, tile: tone, title: t, titleStyle: u ? T.headline : T.body, subtitle: time, chevron: false, top: true, trailing: u ? const UnreadDot() : null, onTap: () => open(context, to));
  }

  return AppScreen(
    nav: NavBar(title: 'Notifications', side: 156, right: TextAction('Mark all as read', onTap: () => app.update(() => app.notificationsRead = true))),
    children: [
      if (app.scans.any((s) => s.expert?.answer != null)) ...[
        Group(header: 'New', children: [
          for (final s in app.scans.where((s) => s.expert?.answer != null))
            AppRow(icon: Ic.user, tile: Tile.teal, title: 'Answer from an agriculture expert', titleStyle: T.headline, subtitle: s.name, chevron: false, top: true, onTap: () {
              app.update(() {
                app.openScan = s;
                app.leafImage = s.image;
                app.leafBytes = s.bytes;
              });
              open(context, 'F54');
            }),
        ]),
        gap(24),
      ],
      Group(header: 'Today', children: [
        n(Ic.wifiOff, 'Device offline', '9:40 AM · Home garden', Tile.danger, 'F28', true),
        n(Ic.humidity, 'High humidity: fungal disease risk', '8:20 AM · Field 1', Tile.warn, 'F21', true),
        n(Ic.droplet, 'Watering finished: 35 L used', '6:10 AM · Field 1', Tile.teal, 'F22', true),
        n(Ic.alert, 'Soil moisture low in Field 1', '5:58 AM · Field 1', Tile.warn, 'F27'),
      ]),
      gap(24),
      Group(header: 'Earlier', children: [
        n(Ic.user, 'Answer from an agriculture expert', 'Yesterday · Potato Early Blight', Tile.teal, 'F54', true),
        n(Ic.report, 'Your soil report is ready', 'Tuesday, 20 October · Renujaan Ravichandran', Tile.green, 'F45'),
        n(Ic.money, 'Payment received: LKR 1,500', 'Monday, 19 October · Smart Farm', Tile.green, 'F64'),
      ]),
    ],
  );
}

Widget _profile(BuildContext context) => AppScreen(
      nav: LargeTitle('Profile', right: Transform.translate(offset: const Offset(8, 0), child: TextAction('Edit', onTap: () => _editName(context)))),
      tabBar: const AppTabBar(4),
      children: [
        AppCard(
          child: Row(children: [
            Avatar(src: AppConfig.dummyData ? Img.mogith : null, name: app.name, size: 72),
            hgap(16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                FittedBox(fit: BoxFit.scaleDown, child: Text(app.name, style: T.title2)),
                Text('+94 ${app.phone}', style: T.sub.ink2),
                Text('${app.district} · 2 fields · 1.2 acres', style: T.sub.ink2),
              ]),
            ),
          ]),
        ),
        gap(24),
        Group(children: [
          AppRow(icon: Ic.wifi, title: 'My fields and devices', value: const RowValue('2 fields'), onTap: () => open(context, 'F59')),
          AppRow(icon: Ic.star, title: 'My plan', value: RowValue(app.plan), onTap: () => open(context, 'F60')),
          AppRow(icon: Ic.money, title: 'Payment history', onTap: () => open(context, 'F63')),
          AppRow(icon: Ic.calendar, title: 'Saved crop plans', value: RowValue(app.hasCropPlans ? '2 plans' : ''), onTap: () => open(context, app.hasCropPlans ? 'F39' : 'F68')),
        ]),
        gap(24),
        Group(children: [
          AppRow(icon: Ic.help, title: 'Help and support', onTap: () => open(context, 'F65')),
          AppRow(icon: Ic.settings, title: 'Settings', onTap: () => open(context, 'F66')),
          AppRow(icon: Ic.logout, title: 'Sign out', danger: true, chevron: false, onTap: () {
            app.signOut();
            reset(context, 'F08');
          }),
        ]),
        gap(24),
        Text('AgriNex app · Version 1.8.4', style: T.foot.ink2, textAlign: TextAlign.center),
      ],
    );

void _editName(BuildContext context) => open(context, 'F09');

Widget _device(BuildContext context, String name, String sync, String to, {bool offline = false}) => Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Tap(
        onTap: () => open(context, to),
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: offline ? const Color(0xFFFFF5F4) : C.bg, borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            IconTile(offline ? Ic.wifiOff : Ic.wifi, tone: offline ? Tile.danger : Tile.forest),
            hgap(12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(name, style: T.headline), Text(sync, style: T.foot.c(offline ? C.dangerFg : C.ink2))])),
            const AppIcon(Ic.right, size: 18, stroke: 2.2, color: C.chevron),
          ]),
        ),
      ),
    );

Widget _fields(BuildContext context) {
  Widget head(String t, String s, Widget st) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: T.title3), Text(s, style: T.sub.ink2)])), st]);
  return AppScreen(nav: const NavBar(title: 'My fields and devices'), children: [
    AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        head('Field 1', 'Potato plot · 1 acre', app.hasDevice ? const Status(Tone.good, 'Online') : const Status(Tone.neutral, 'No device', icon: Ic.wifiOff)),
        if (app.hasDevice) _device(context, 'AGX-2041', 'Field 1 device · Last sync 2 min ago', 'F26'),
      ]),
    ),
    gap(16),
    AppCard(
      onTap: () => open(context, 'F70'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        head('Home garden', 'Vegetables · 0.2 acre', const Status(Tone.danger, 'Offline', icon: Ic.wifiOff)),
        _device(context, 'Garden device', 'Offline since 9:40 AM', 'F28', offline: true),
      ]),
    ),
    gap(24),
    Button('Add field', icon: Ic.plus, onTap: () => open(context, 'F17')),
    gap(12),
    Button('Add device', kind: Btn.secondary, icon: Ic.qr, onTap: () => open(context, 'F15')),
    gap(24),
    const Note('Automatic watering continues on an offline device.'),
  ]);
}

class _MyPlan extends StatefulWidget {
  const _MyPlan({this.askCancel = false});
  final bool askCancel;
  @override
  State<_MyPlan> createState() => _MyPlanState();
}

class _MyPlanState extends State<_MyPlan> {
  @override
  void initState() {
    super.initState();
    if (widget.askCancel) WidgetsBinding.instance.addPostFrameCallback((_) => _cancel());
  }

  Future<void> _cancel() async {
    final yes = await confirm(context, title: 'Cancel your plan?', message: 'Your device must be returned if you cancel.', cancel: 'Keep plan', ok: 'Cancel plan', destructive: true, boldCancel: true);
    if (!yes || !mounted) return;
    app.update(() {
      app.plan = 'Free';
      app.hasDevice = false;
    });
    reset(context, 'F58');
  }

  @override
  Widget build(BuildContext context) {
    final p = planNamed(app.plan);
    final smart = p.name == 'Smart Farm';
    final features = smart
        ? const ['AgriNex device for one field', 'Live field monitoring', 'Automatic watering', 'Unlimited Leaf Doctor', 'Crop and fertilizer advice', 'Smart alerts']
        : [for (final (f, yes) in p.features) if (yes) f];
    return AppScreen(nav: const NavBar(title: 'My plan'), children: [
      Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: C.forest, borderRadius: BorderRadius.circular(24)),
        child: Stack(children: [
          const Positioned(right: -24, bottom: -40, child: AppIcon(Ic.leaf, size: 170, stroke: 1, color: Color(0x26B4F03C))),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Status(Tone.on, 'Current plan'),
              gap(16),
              Text(p.name, style: T.title1.c(C.white)),
              gap(4),
              Text.rich(TextSpan(text: money(p.price), style: T.title2.c(C.lime), children: [TextSpan(text: ' / month', style: T.sub.c(white80))])),
              if (p.price > 0) ...[gap(12), Text('Renews on 19 Nov 2026', style: T.foot.c(white80))],
            ]),
          ),
        ]),
      ),
      gap(24),
      AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Text('Your features', style: T.title3), gap(12), CheckList(features)])),
      gap(24),
      Button('Change plan', onTap: () => open(context, 'F61')),
      if (p.price > 0) ...[gap(12), Button('Cancel plan', kind: Btn.destructive, onTap: _cancel)],
      if (smart) ...[gap(12), Text('Your device must be returned if you cancel.', style: T.foot.ink2, textAlign: TextAlign.center)],
    ]);
  }
}

Widget _changePlan(BuildContext context) {
  // The design opens with one other plan already picked.
  final picked = app.chosenPlan != app.plan ? app.chosenPlan : (app.plan == 'Soil Report' ? 'Smart Farm' : 'Soil Report');
  return AppScreen(nav: const NavBar(title: 'Change plan'), children: [
    Text('Compare plans. Tap a plan to switch.', style: T.sub.ink2),
    gap(16),
    for (final p in plans) ...[
      AppCard(
        selected: p.name == app.plan,
        onTap: () => app.update(() => app.chosenPlan = p.name),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            RadioCheck(p.name == picked),
            hgap(12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [Text(p.name, style: T.headline), if (p.name == app.plan) const Status(Tone.on, 'Current plan')]),
                gap(4),
                Text(p.long, style: T.foot.ink2),
              ]),
            ),
            hgap(8),
            SizedBox(width: 92, child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text(money(p.price), style: T.headline), Text('/ month', style: T.caption.ink2)])),
          ]),
          gap(12),
          Container(height: 1, color: C.line),
          gap(12),
          ...spaced([
            for (final (f, yes) in p.features)
              Semantics(
                label: yes ? 'included' : 'not included',
                child: Row(children: [AppIcon(yes ? Ic.check : Ic.minus, size: 18, stroke: 2.6, color: yes ? C.mid : const Color(0xFF9AA59D)), hgap(8), Expanded(child: Text(f, style: yes ? T.sub : T.sub.ink2))]),
              ),
          ], 8),
          if (p.name == picked) ...[
            gap(16),
            Button('Switch to ${p.name}', onTap: () {
              app.update(() {
                app.chosenPlan = p.name;
                app.yearly = false;
              });
              if (p.price == 0) {
                open(context, 'F60B');
              } else {
                open(context, 'F11');
              }
            }),
          ],
          if (p.name == 'Farmer Group') ...[gap(8), Button('Preview group dashboard', kind: Btn.text, onTap: () => open(context, 'F62'))],
        ]),
      ),
      gap(12),
    ],
  ]);
}

Widget _group(BuildContext context) {
  Widget stat(String l, String v) => Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(l, style: T.foot.c(white80)), FittedBox(child: Text(v, style: T.title3.c(C.white)))]));
  const members = DummyData.members;
  return AppScreen(
    nav: const NavBar(title: 'Farmer Group'),
    pinned: [Button('Invite member', icon: Ic.plus, onTap: () => toast(context, 'The group is full: 10 of 10 members'))],
    children: [
      ForestCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Farmer Group plan · LKR 1,000 / month', style: T.foot.c(white80)),
          gap(4),
          Text("Kandapola Farmers' Society", style: T.title2.c(C.white)),
          gap(16),
          Container(height: 1, color: const Color(0x26FFFFFF)),
          gap(16),
          Row(children: [stat('Members', '${members.length} of 10'), hgap(8), stat('Reports', '${members.fold(0, (a, m) => a + m.$2)}'), hgap(8), stat('Leader', 'Sivakumar R.')]),
        ]),
      ),
      gap(16),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Latest group soil advice', style: T.title3), Text('Monday, 19 October 2026 · from 7 new reports', style: T.foot.ink2)])),
            hgap(12),
            const Status(Tone.warn, 'Low N'),
          ]),
          gap(12),
          Text('Nitrogen is low in 6 of 10 fields. Plant green gram or beans this Maha, and add compost before planting.', style: T.body),
        ]),
      ),
      gap(24),
      Group(header: 'Members · ${members.length}', children: [
        for (final (n, r) in members) AppRow(leading: Avatar(name: n, size: 40), title: n, subtitle: '$r soil ${r == 1 ? 'report' : 'reports'}', chevron: false),
      ]),
    ],
  );
}

Widget _payments(BuildContext context) {
  const rows = [('19 Oct 2026', true), ('19 Sep 2026', true), ('20 Aug 2026', true), ('19 Aug 2026', false), ('19 Jul 2026', true)];
  return AppScreen(nav: const NavBar(title: 'Payment history'), children: [
    ForestCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Text('Paid in last 3 months', style: T.foot.c(white80)), gap(4), Text('LKR 4,500', style: T.large.c(C.lime))])),
    gap(24),
    Group(header: '2026', children: [
      for (final (d, ok) in rows)
        AppRow(
          icon: Ic.money,
          title: 'Smart Farm',
          titleStyle: T.headline,
          subtitle: d,
          value: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text('LKR 1,500', style: T.headline), gap(4), ok ? const Status(Tone.good, 'Paid') : const Status(Tone.danger, 'Failed')]),
          onTap: () => ok ? open(context, 'F64') : toast(context, 'This payment failed, so there is no receipt.'),
        ),
    ]),
    gap(12),
    Text('Tap a payment to view its receipt.', style: T.foot.ink2, textAlign: TextAlign.center),
  ]);
}

Widget _receipt(BuildContext context) => AppScreen(nav: const NavBar(title: 'Receipt'), children: [
      AppCard(
        child: Column(children: [
          Container(width: 56, height: 56, alignment: Alignment.center, decoration: const BoxDecoration(color: C.goodBg, shape: BoxShape.circle), child: const AppIcon(Ic.check, size: 28, stroke: 2.4, color: C.goodFg)),
          gap(12),
          const Status(Tone.good, 'Payment successful'),
          gap(8),
          Text('LKR 1,500', style: T.title1),
          Text('Smart Farm · Monthly', style: T.sub.ink2),
        ]),
      ),
      gap(16),
      Group(children: [
        const KV('Receipt number', 'AGR-104829'),
        const KV('Payment date', 'Monday, 19 October 2026'),
        const KV('Paid by', 'Card ending 4821'),
        const KV('PayHere reference', 'PH-839201847'),
        const KV('Plan period', '19 Oct – 18 Nov 2026'),
        const KV('Tax', 'LKR 0'),
        TotalKV('Total', 'LKR 1,500'),
      ]),
      gap(24),
      Button('Download receipt', icon: Ic.download, onTap: () => toast(context, 'Receipt files come in a later phase')),
      gap(8),
      Button('Share receipt', kind: Btn.text, icon: Ic.share, onTap: () => toast(context, 'Sharing comes in a later phase')),
      gap(8),
      const IconText(Ic.lock, 'Secure payment by PayHere', size: 14, center: true),
    ]);

class _Help extends StatefulWidget {
  const _Help();
  @override
  State<_Help> createState() => _HelpState();
}

class _HelpState extends State<_Help> {
  String _q = '';
  static const _faq = {
    'How do I connect my device?': 'Open Profile, then My fields and devices, then Add device. Scan the QR code on the device box and choose your Wi-Fi.',
    'How do I add a soil report?': 'Open Crops and choose "Use a soil test report". Type the values from your report, check them and save.',
    'What does pH mean?': 'pH shows how acidic the soil is. Most vegetables grow well between 5.5 and 7.',
  };
  @override
  Widget build(BuildContext context) {
    final list = _faq.keys.where((q) => q.toLowerCase().contains(_q.toLowerCase())).toList();
    Widget video(Ic i, String t, String d) => Tap(
          onTap: () => toast(context, 'Videos are not ready yet'),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: C.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: C.line)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(
                height: 96,
                decoration: BoxDecoration(color: C.tint, borderRadius: BorderRadius.circular(12)),
                child: Stack(children: [
                  Center(child: AppIcon(i, size: 32)),
                  Positioned(right: 8, bottom: 8, child: Container(width: 28, height: 28, alignment: Alignment.center, decoration: const BoxDecoration(color: C.forest, shape: BoxShape.circle), child: const Icon(Icons.play_arrow, size: 18, color: C.white))),
                ]),
              ),
              gap(12),
              SizedBox(height: 44, child: Text(t, style: T.headline)),
              Text('$d video', style: T.foot.ink2),
            ]),
          ),
        );
    return AppScreen(nav: const NavBar(title: 'Help and support'), children: [
      ForestCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('How can we help?', style: T.title2.c(C.white)),
          gap(4),
          Text('Find a quick answer or contact our team.', style: T.sub.c(white80)),
          gap(16),
          SearchBox('Search for help', color: C.white, onChanged: (v) => setState(() => _q = v)),
        ]),
      ),
      const SectionTitle('Common questions'),
      if (list.isEmpty) Text('No answer found. Contact support below.', style: T.body.ink2) else Group(children: [for (final q in list) AppRow(title: q, onTap: () => confirm(context, title: q, message: _faq[q], cancel: 'Close', ok: 'OK'))]),
      const SectionTitle('Short video tutorials'),
      FieldPair(video(Ic.wifi, 'Connect your device', '2 min'), video(Ic.camera, 'Scan a sick leaf', '1 min')),
      gap(24),
      Button('Contact support', icon: Ic.help, onTap: () => toast(context, 'Our team is open daily, 7:00 AM to 7:00 PM')),
      gap(12),
      Text('Open daily · 7:00 AM to 7:00 PM', style: T.foot.ink2, textAlign: TextAlign.center),
    ]);
  }
}

Widget _settings(BuildContext context) {
  const icons = {'Watering alerts': Ic.droplet, 'Soil warnings': Ic.alert, 'Device offline': Ic.wifi, 'Disease risk': Ic.leaf, 'Payment updates': Ic.money};
  return AppScreen(nav: const NavBar(title: 'Settings'), children: [
    Group(header: 'Notifications', children: [
      for (final e in app.alerts.entries) AppRow(icon: icons[e.key], tile: Tile.teal, title: e.key, trailing: Toggle(e.value, label: e.key, onChanged: (v) => app.update(() => app.alerts[e.key] = v))),
    ]),
    gap(24),
    Group(header: 'App settings', children: [
      AppRow(icon: Ic.message, title: 'Language', value: const RowValue('English'), onTap: () => pick(context, 'Language', ['English'])),
      AppRow(icon: Ic.settings, title: 'Units', value: const RowValue('Metric · °C'), onTap: () => pick(context, 'Units', ['Metric · °C'])),
      AppRow(icon: Ic.lock, title: 'Privacy', onTap: () => open(context, 'F65')),
      AppRow(icon: Ic.info, title: 'About AgriNex', value: const RowValue('v1.8.4'), onTap: () => open(context, 'F65')),
    ]),
    gap(24),
    const Note('Critical device and pump alerts always stay on.'),
  ]);
}
