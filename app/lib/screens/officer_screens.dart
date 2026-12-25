import 'package:flutter/material.dart';
import '../kit/kit.dart';
import '../services/app_state.dart';
import '../services/dummy_data.dart';
import '../services/models.dart';
import 'account_screens.dart' show UnreadDot;
import 'crop_screens.dart' show SoilForm, num1;
import 'setup_screens.dart' show SignIn, districts;

/// O01–O13: the soil officer role.
final Map<String, WidgetBuilder> officerScreens = {
  'O01': (_) => _Apply(),
  'O02': (_) => SignIn(officer: true),
  'O03': _waiting,
  'O04': _home,
  'O05': _notifications,
  'O06': _request,
  'O07': (_) => _Visits(),
  'O08': (_) => _Upload(),
  'O09': _sent,
  'O10': (_) => _Reports(),
  'O11': (_) => _Reports(forceEmpty: true),
  'O12': _earnings,
  'O13': _profile,
};

FarmerRequest get _farmer => app.openRequest ?? DummyData.requests.first;

class _UploadBox extends StatelessWidget {
  const _UploadBox(this.title, this.text, {this.tall = false, required this.onTap});
  final String title, text;
  final bool tall;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Tap(
        onTap: onTap,
        child: CustomPaint(
          foregroundPainter: _Dashes(),
          child: Container(
            constraints: BoxConstraints(minHeight: tall ? 96 : 80),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(color: C.white, borderRadius: BorderRadius.circular(16)),
            child: Row(children: [const IconTile(Ic.upload, tone: Tile.teal), hgap(12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: T.headline), Text(text, style: T.foot.ink2)]))]),
          ),
        ),
      );
}

class _Dashes extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final paint = Paint()..color = const Color(0xFFB9CBB4)..style = PaintingStyle.stroke..strokeWidth = 2;
    final path = Path()..addRRect(RRect.fromRectAndRadius((Offset.zero & s).deflate(1), const Radius.circular(16)));
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 10) {
        canvas.drawPath(m.extractPath(d, d + 6), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class _Apply extends StatefulWidget {
  const _Apply();
  @override
  State<_Apply> createState() => _ApplyState();
}

class _ApplyState extends State<_Apply> {
  String _district = 'Nuwara Eliya', _fee = '1,500';
  bool _file = false;
  String? _feeError;
  @override
  Widget build(BuildContext context) => AppScreen(
        nav: const NavBar(title: 'Become a soil officer'),
        pinned: [
          Button('Submit', onTap: () {
            final fee = int.tryParse(_fee.replaceAll(',', '')) ?? 0;
            if (fee <= 0) return setState(() => _feeError = 'Enter your visit fee in rupees');
            if (!_file) return toast(context, 'Please add your certificate first');
            open(context, 'O03');
          }),
        ],
        children: [
          Text('Tell us about your work. AgriNex will review your details.', style: T.body.ink2),
          gap(24),
          const Field('Full name', value: 'Renujaan Ravichandran'),
          gap(16),
          const Field('Mobile number', value: '+94 71 234 5678', number: true),
          gap(16),
          Field('District', value: _district, trailing: const AppIcon(Ic.chevron, size: 18), onTap: () async {
            final d = await pick(context, 'District', districts);
            if (d != null) setState(() => _district = d);
          }),
          gap(16),
          const Field('Areas served', value: 'Nuwara Eliya, Kandapola'),
          gap(16),
          const Field('Qualification', value: 'Diploma in Agriculture'),
          gap(16),
          Text('Qualification certificate', style: T.foot),
          gap(8),
          _UploadBox(_file ? 'certificate-sample.pdf' : 'Upload certificate', _file ? 'Sample file added' : 'PDF, JPG or PNG', tall: true, onTap: () => setState(() => _file = true)),
          gap(16),
          Field('Visit fee', value: _fee, unit: 'LKR', number: true, error: _feeError, help: 'The farmer also pays a LKR 100 AgriNex booking fee.', onChanged: (v) => _fee = v),
        ],
      );
}

Widget _waiting(BuildContext context) => AppScreen(nav: const NavBar(title: 'Application'), center: true, children: [
      Center(
        child: SizedBox(
          width: 152,
          height: 144,
          child: Stack(alignment: Alignment.center, children: [
            Container(width: 144, height: 144, alignment: Alignment.center, decoration: const BoxDecoration(color: C.tint, shape: BoxShape.circle), child: const AppIcon(Ic.report, size: 64, stroke: 1.3)),
            Positioned(right: 0, bottom: 8, child: Container(width: 48, height: 48, alignment: Alignment.center, decoration: BoxDecoration(color: C.lime, shape: BoxShape.circle, border: Border.all(color: C.bg, width: 4)), child: const AppIcon(Ic.clock, size: 22))),
          ]),
        ),
      ),
      gap(24),
      const Center(child: Status(Tone.info, 'Application received')),
      gap(12),
      Text('Your account is being reviewed by AgriNex', style: T.title1, textAlign: TextAlign.center),
      gap(8),
      Text("We'll notify you within 2 days.", style: T.body.ink2, textAlign: TextAlign.center),
      gap(24),
      Group(children: [
        AppRow(icon: Ic.checkCircle, title: 'Details submitted', titleStyle: T.headline, subtitle: 'Renujaan Ravichandran · Nuwara Eliya', chevron: false),
        AppRow(icon: Ic.report, tile: Tile.teal, title: 'Certificate received', titleStyle: T.headline, subtitle: 'Diploma in Agriculture', chevron: false),
      ]),
      gap(24),
      Button('Contact support', kind: Btn.secondary, onTap: () => reset(context, 'O02')),
    ]);

class _RequestRow extends AppRow {
  _RequestRow(BuildContext context, FarmerRequest r)
      : super(
          leading: Avatar(name: r.name),
          title: r.name,
          titleStyle: T.headline,
          subtitleWidget: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            IconText(Ic.pin, '${r.area} · ${r.size}', size: 13),
            gap(2),
            IconText(Ic.calendar, 'Preferred: ${r.date}', size: 13, color: C.infoFg, style: T.foot.semi.c(C.infoFg)),
          ]),
          onTap: () {
            app.openRequest = r;
            open(context, 'O06');
          },
        );
}

Widget _home(BuildContext context) {
  Widget stat(Ic i, String l, String v, Tile t) => Expanded(
      child: AppCard(
          pad: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [IconTile(i, tone: t, size: 36), gap(12), SizedBox(height: 28, child: Align(alignment: Alignment.centerLeft, child: FittedBox(child: Text(v, style: v.length > 4 ? T.headline : T.title2)))), Text(l, style: T.caption.ink2)])));
  return AppScreen(
    nav: LargeTitle(
      'Good morning, Renujaan',
      wrap: true,
      right: IconAction(Ic.bell, 'Notifications', badge: '3', onTap: () => open(context, 'O05')),
      child: Row(children: [const LogoMark(size: 28), hgap(8), Expanded(child: Text('AgriNex Soil Officer · Thursday, 22 October', style: T.sub.ink2))]),
    ),
    tabBar: const AppTabBar(0, officer: true),
    children: [
      Row(children: [stat(Ic.user, 'New requests', '${app.requests.length}', Tile.lime), hgap(8), stat(Ic.calendar, 'Upcoming visits', '2', Tile.teal), hgap(8), stat(Ic.money, 'This month', 'LKR 18,000', Tile.green)]),
      gap(8),
      SectionTitle('New requests', action: 'See all', onAction: () => open(context, 'O05')),
      if (app.requests.isEmpty) AppCard(child: Text('No new requests. We will notify you when a farmer asks for a test.', style: T.sub.ink2)) else Group(children: [for (final r in app.requests) _RequestRow(context, r)]),
      gap(16),
      ForestCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Next visit', style: T.foot.c(white80)),
          gap(8),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Mogith Chandrakumar · Field 1', style: T.headline.c(C.white)), Text('Saturday, 24 October · 11:00 AM', style: T.foot.c(white80))])),
            hgap(12),
            Pill('Directions', icon: Ic.navigate, bg: C.lime, chevron: false, radius: 12, onTap: () => reset(context, 'O07')),
          ]),
        ]),
      ),
    ],
  );
}

Widget _notifications(BuildContext context) {
  AppRow n(Ic i, Tile t, String title, String sub, {bool unread = false, VoidCallback? onTap}) =>
      AppRow(icon: i, tile: t, title: title, titleStyle: unread ? T.headline : T.body, subtitle: sub, chevron: false, top: true, trailing: unread ? const UnreadDot() : null, onTap: onTap);
  return AppScreen(nav: const NavBar(title: 'Notifications'), children: [
    Group(header: 'Today', children: [
      n(Ic.user, Tile.lime, 'New request: Ruwan Silva', '9:15 AM · Nuwara Eliya · 3 acres · Sat 31 Oct', unread: true, onTap: () {
        app.openRequest = DummyData.requests.last;
        open(context, 'O06');
      }),
      n(Ic.calendar, Tile.teal, 'Booking reminder: visit on Saturday', '8:00 AM · Mogith Chandrakumar · Sat 24 Oct, 11:00 AM', unread: true, onTap: () => reset(context, 'O07')),
    ]),
    gap(24),
    Group(header: 'Earlier', children: [
      n(Ic.money, Tile.green, 'Payout sent: LKR 13,500', 'Thursday, 1 October · 9 visits in September'),
      n(Ic.checkCircle, Tile.green, 'Report viewed by Asvinitha Thevaraja', 'Tuesday, 20 October · Vegetable plot'),
    ]),
  ]);
}

const _days = {'Sat': 'Saturday', 'Mon': 'Monday', 'Wed': 'Wednesday'};
String _longDate(String d) {
  final [day, n, _] = d.split(' ');
  return '${_days[day] ?? day}, $n October';
}

Widget _request(BuildContext context) {
  final r = _farmer;
  void close(String message, String to) {
    app.update(() => app.requests = [for (final x in app.requests) if (x.name != r.name) x]);
    toast(context, message);
    reset(context, to);
  }

  return AppScreen(
    nav: const NavBar(title: 'Test request'),
    pinned: [
      Button('Accept', onTap: () => close('Accepted. The visit is in your calendar.', 'O07')),
      Button('Decline', kind: Btn.destructive, onTap: () => close('Request declined', 'O04')),
    ],
    children: [
      AppCard(
        child: Row(children: [
          Avatar(name: r.name, size: 48),
          hgap(12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(r.name, style: T.title3), Text('+94 77 ••• 4567', style: T.sub.ink2)])),
          Container(decoration: const BoxDecoration(color: C.goodBg, shape: BoxShape.circle), child: IconAction(Ic.phone, 'Call farmer', onTap: () => toast(context, 'You can call after you accept the request'))),
        ]),
      ),
      gap(16),
      MapTile(height: 192, label: '${r.field} · ${r.area}', action: 'Open map', onAction: () => toast(context, 'Maps come in a later phase')),
      gap(16),
      Group(children: [
        KV('Field size', r.size),
        const KV('Last crop', 'Potato'),
        KV('Preferred date', _longDate(r.date)),
        KV('Preferred time', r.time),
        const KV('Visit', 'LKR 1,500'),
        KV('Booking', money(bookingFee)),
        TotalKV('Farmer pays', money(1500 + bookingFee)),
      ]),
      gap(12),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text('The farmer pays ${money(1500 + bookingFee)} total. AgriNex keeps the ${money(bookingFee)} booking fee.', style: T.foot.ink2)),
    ],
  );
}

class _Visits extends StatefulWidget {
  const _Visits();
  @override
  State<_Visits> createState() => _VisitsState();
}

class _VisitsState extends State<_Visits> {
  int _day = 24;
  static const _booked = [24, 26];
  void _open(int i) {
    app.openRequest = DummyData.requests[i];
    open(context, 'O08');
  }

  @override
  Widget build(BuildContext context) {
    // October 2026 starts on a Thursday.
    final cells = [for (var i = 0; i < 3; i++) null, for (var n = 1; n <= 31; n++) n, null];
    Widget day(int? n) {
      if (n == null) return const SizedBox(height: 44);
      final on = n == _day, visit = _booked.contains(n);
      return Tap(
        label: '$n October${visit ? ', visit booked' : ''}',
        onTap: () => setState(() => _day = n),
        child: ExcludeSemantics(
          child: SizedBox(
            height: 44,
            child: Center(
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(shape: BoxShape.circle, color: on ? C.forest : visit ? C.tint : null),
                child: Stack(alignment: Alignment.center, children: [
                  Text('$n', style: (on || visit ? T.sub : T.sub).c(on ? C.white : C.ink)),
                  if (visit) Positioned(bottom: 2, child: Container(width: 4, height: 4, decoration: BoxDecoration(shape: BoxShape.circle, color: on ? C.lime : C.forest))),
                ]),
              ),
            ),
          ),
        ),
      );
    }

    return AppScreen(
      nav: LargeTitle('Upcoming visits', right: Transform.translate(offset: const Offset(8, 0), child: TextAction('October', icon: Ic.chevron, onTap: () => pick(context, 'Month', ['October'])))),
      tabBar: const AppTabBar(1, officer: true),
      children: [
        AppCard(
          pad: const EdgeInsets.all(12),
          child: Column(children: [
            Row(children: [for (final d in ['M', 'T', 'W', 'T', 'F', 'S', 'S']) Expanded(child: Text(d, style: T.caption.ink2, textAlign: TextAlign.center))]),
            for (var w = 0; w < cells.length; w += 7) Row(children: [for (final n in cells.sublist(w, w + 7)) Expanded(child: day(n))]),
          ]),
        ),
        gap(24),
        const GroupLabel('Saturday · 24 October 2026'),
        AppCard(
          onTap: () => _open(0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Mogith Chandrakumar', style: T.title3), Text('Field 1 · 1 acre', style: T.sub.ink2)])), const Status(Tone.info, '11:00 AM')]),
            gap(12),
            const IconText(Ic.pin, 'Nuwara Eliya · 6 km away', size: 15),
            gap(16),
            Button('Get directions', kind: Btn.secondary, icon: Ic.navigate, onTap: () => toast(context, 'Maps come in a later phase')),
          ]),
        ),
        gap(24),
        const GroupLabel('Monday · 26 October 2026'),
        AppCard(
          onTap: () => _open(1),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Asvinitha Thevaraja', style: T.title3), Text('Vegetable plot · Kandapola · 2 acres', style: T.sub.ink2)])), const Status(Tone.info, '9:00 AM')]),
        ),
      ],
    );
  }
}

String _fieldOf(FarmerRequest r) => r.field == 'Field 1' ? 'Field 1 · Potato plot' : r.field;

class _Upload extends StatefulWidget {
  const _Upload();
  @override
  State<_Upload> createState() => _UploadState();
}

class _UploadState extends State<_Upload> {
  final _f = SoilForm(const SoilReport());
  bool _file = false;
  @override
  Widget build(BuildContext context) {
    final r = _farmer;
    return AppScreen(
      nav: const NavBar(title: 'Upload soil report'),
      pinned: [
        Button('Send to farmer', onTap: () {
          setState(() {});
          if (!_f.check()) return toast(context, 'Please check the values in red');
          final s = _f.report;
          app.update(() {
            app.report = s;
            app.openRequest = r;
            app.sentReports = [SentReport(r.name, _fieldOf(r), 'Today', '${num1(s.n)} · ${num1(s.p)} · ${num1(s.k)}'), ...app.sentReports];
          });
          open(context, 'O09');
        }),
      ],
      children: [
        ForestCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Text('Send report to', style: T.foot.c(white80)), gap(4), Text(r.name, style: T.title3.c(C.white)), Text('${_fieldOf(r)} · ${r.size}', style: T.sub.c(white80))])),
        gap(16),
        Text('Enter values exactly as shown by the lab.', style: T.foot.ink2),
        gap(16),
        FieldPair(_f.field('n', 'Nitrogen (N)', unit: 'kg/ha'), _f.field('p', 'Phosphorus (P)', unit: 'kg/ha')),
        gap(16),
        FieldPair(_f.field('k', 'Potassium (K)', unit: 'kg/ha'), _f.field('ph', 'Soil pH')),
        gap(16),
        FieldPair(_f.field('ec', 'EC', unit: 'dS/m'), _f.field('date', 'Sample date')),
        gap(16),
        Text('Report file', style: T.foot),
        gap(8),
        _UploadBox(_file ? 'soil-report-sample.pdf' : 'Attach photo or PDF', _file ? 'Sample file added' : 'JPG, PNG or PDF', onTap: () => setState(() => _file = true)),
        gap(16),
        const Field('Notes for farmer', lines: 3, value: 'Nitrogen is low. Add compost before planting. Plant green gram or beans this Maha.'),
      ],
    );
  }
}

Widget _sent(BuildContext context) {
  final r = _farmer, s = app.report;
  return AppScreen(center: true, children: [
    Hero2(Ic.check, 'Report sent to ${r.name}', text: '${r.name.split(' ').first} can now see crop and fertilizer advice.'),
    gap(24),
    Group(header: 'Report summary', children: [
      KV('Field', _fieldOf(r)),
      KV('Sample date', _fullDate(s.date)),
      const KV('Sent on', 'Tuesday, 20 October 2026'),
      KV('N · P · K', '${num1(s.n)} · ${num1(s.p)} · ${num1(s.k)} kg/ha'),
      KV('pH · EC', '${num1(s.ph)} · ${num1(s.ec)} dS/m'),
    ]),
    gap(24),
    Button('Done', onTap: () => reset(context, 'O10')),
    gap(8),
    Button('View sent report', kind: Btn.text, onTap: () => reset(context, 'O10')),
  ]);
}

class _Reports extends StatefulWidget {
  const _Reports({this.forceEmpty = false});
  final bool forceEmpty;
  @override
  State<_Reports> createState() => _ReportsState();
}

class _ReportsState extends State<_Reports> {
  String _q = '';
  @override
  Widget build(BuildContext context) {
    final all = widget.forceEmpty ? const <SentReport>[] : app.sentReports;
    final list = all.where((r) => '${r.name} ${r.field}'.toLowerCase().contains(_q.toLowerCase())).toList();
    final title = LargeTitle('Reports', child: SearchBox('Search farmer or field', onChanged: (v) => setState(() => _q = v)));
    if (all.isEmpty) {
      return AppScreen(nav: title, tabBar: const AppTabBar(2, officer: true), center: true, children: [
        const Hero2(Ic.report, 'No reports sent yet', text: 'Reports you send to farmers will appear here.'),
        gap(24),
        Button('Upload a soil report', icon: Ic.upload, onTap: () => open(context, 'O08')),
      ]);
    }
    return AppScreen(nav: title, tabBar: const AppTabBar(2, officer: true), children: [
      if (list.isEmpty)
        Padding(padding: const EdgeInsets.all(24), child: Text('No reports match.', style: T.body.ink2, textAlign: TextAlign.center))
      else
        Group(header: 'Sent in October · ${list.length}', children: [
          for (final r in list)
            AppRow(
              leading: Avatar(name: r.name, size: 40),
              title: r.name,
              titleStyle: T.headline,
              subtitleWidget: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [gap(2), Text('${r.field} · ${r.date}', style: T.foot.ink2), gap(2), Text('N · P · K  ${r.npk} kg/ha', style: T.foot.semi)]),
              onTap: () {
                final [n, p, k] = r.npk.split(' · ').map(double.parse).toList();
                app.openRequest = FarmerRequest(r.name, '', '', '', r.field, '');
                app.report = SoilReport(n: n, p: p, k: k);
                open(context, 'O09');
              },
            ),
        ]),
      gap(12),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text('118 reports sent since March 2026.', style: T.foot.ink2)),
    ]);
  }
}

Widget _earnings(BuildContext context) {
  Widget stat(String l, String v) => Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(l, style: T.foot.c(white80)), Text(v, style: T.title3.c(C.white))]));
  const rows = [('Ruwan Silva', 'Wed 21 Oct', true), ('Mogith Chandrakumar', 'Mon 19 Oct', false), ('Pradeep Senanayake', 'Sat 17 Oct', true), ('Kumari Ratnayake', 'Wed 14 Oct', true)];
  return AppScreen(
    nav: LargeTitle('Earnings', right: Transform.translate(offset: const Offset(8, 0), child: TextAction('October', icon: Ic.chevron, onTap: () => pick(context, 'Month', ['October'])))),
    tabBar: const AppTabBar(3, officer: true),
    children: [
      ForestCard(
        pad: 24,
        radius: 24,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Earnings this month', style: T.foot.c(white80)),
          gap(4),
          Text(money(12 * 1500), style: T.large.c(C.lime)),
          gap(4),
          Text('12 visits × LKR 1,500', style: T.foot.c(white80)),
          gap(16),
          Container(height: 1, color: const Color(0x26FFFFFF)),
          gap(16),
          Row(children: [stat('Completed visits', '12'), stat('Next payout', '1 Nov')]),
        ]),
      ),
      gap(16),
      const Note('AgriNex booking fees are paid by farmers and are not taken from your visit fee.'),
      gap(8),
      SectionTitle('Completed visits', action: 'View all', onAction: () => reset(context, 'O10')),
      Group(children: [
        for (final (n, d, paid) in rows)
          AppRow(icon: Ic.money, title: n, titleStyle: T.headline, subtitle: d, chevron: false, value: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text('LKR 1,500', style: T.headline), gap(4), paid ? const Status(Tone.good, 'Paid') : const Status(Tone.info, 'Processing')])),
      ]),
    ],
  );
}

Widget _profile(BuildContext context) {
  void edit() => open(context, 'O01');
  return AppScreen(
    nav: LargeTitle('Officer profile', right: Transform.translate(offset: const Offset(8, 0), child: TextAction('Edit details', onTap: edit))),
    tabBar: const AppTabBar(4, officer: true),
    children: [
      AppCard(
        child: Row(children: [
          const Avatar(src: Img.renujaan, size: 72),
          hgap(16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(fit: BoxFit.scaleDown, child: Text('Renujaan Ravichandran', style: T.title2)),
              gap(4),
              const Status(Tone.good, 'Verified soil officer'),
              gap(4),
              Row(children: [const AppIcon(Ic.star, size: 16, color: C.warn, filled: true), hgap(4), Text('4.8 ', style: T.sub.semi), Text('· 86 reviews', style: T.sub.ink2)]),
            ]),
          ),
        ]),
      ),
      gap(16),
      Row(children: spaced([for (final (l, v) in [('Visits', '124'), ('Reports', '118'), ('Rating', '4.8')]) Expanded(child: AppCard(pad: const EdgeInsets.all(12), child: Column(children: [Text(v, style: T.title2), Text(l, style: T.caption.ink2)])))], 8)),
      gap(24),
      const Group(header: 'Professional details', children: [
        KV('Status', 'Active · since March 2026'),
        KV('Phone', '+94 71 234 5678'),
        KV('Qualification', 'Diploma in Agriculture'),
        KV('District', 'Nuwara Eliya'),
        KV('Areas served', 'Nuwara Eliya, Kandapola'),
        KV('Visit fee', 'LKR 1,500'),
      ]),
      const SectionTitle('Recent reviews'),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Expanded(child: Text('Mogith Chandrakumar', style: T.headline)), Semantics(label: '5 out of 5 stars', child: Row(children: [for (var i = 0; i < 5; i++) const AppIcon(Ic.star, size: 16, color: C.warn, filled: true)]))]),
          gap(8),
          Text('“Very clear advice. The report came quickly.”', style: T.body.ink2),
          gap(8),
          Text('Tuesday, 20 October 2026', style: T.foot.ink2),
        ]),
      ),
      gap(24),
      Button('Edit profile details', kind: Btn.secondary, onTap: edit),
      gap(12),
      // Not in Figma: the officer design has no way to sign out.
      Button('Sign out', kind: Btn.text, onTap: () async {
        await app.signOut();
        if (context.mounted) reset(context, 'O02');
      }),
    ],
  );
}

/// '19 Oct 2026' becomes 'Monday, 19 October 2026'. Other text stays as it is.
String _fullDate(String t) {
  const days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  const months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
  final p = t.trim().split(RegExp(r'\s+'));
  if (p.length != 3 || p[1].length < 3) return t;
  final d = int.tryParse(p[0]), y = int.tryParse(p[2]), m = months.indexWhere((x) => x.toLowerCase().startsWith(p[1].toLowerCase()));
  if (d == null || y == null || m < 0) return t;
  return '${days[DateTime(y, m + 1, d).weekday - 1]}, $d ${months[m]} $y';
}
