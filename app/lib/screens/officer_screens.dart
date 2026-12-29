import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../kit/kit.dart';
import '../services/account.dart';
import '../services/app_state.dart';
import '../services/dummy_data.dart';
import '../services/leaf_photo.dart' show readPhoto;
import '../services/models.dart';
import 'account_screens.dart' show UnreadDot, noticesScreen;
import 'crop_screens.dart' show SoilForm, num1;
import 'entry_screens.dart' show OfficerAccountScreen, SignIn;
import 'home_screens.dart' show partOfDay;
import 'live_parts.dart';
import 'setup_screens.dart' show districts, validPhone;

/// O01–O13: the soil officer role.
final Map<String, WidgetBuilder> officerScreens = {
  'O01': (_) => _Apply(),
  'O01A': (_) => OfficerAccountScreen(),
  'O02': (_) => SignIn(officer: true),
  'O03': _waiting,
  'O04': (_) => LiveRefresh(child: Builder(builder: _home)),
  'O05': (c) => app.liveVisits ? noticesScreen(c) : _notifications(c),
  'O06': _request,
  'O07': (_) => LiveRefresh(child: _Visits()),
  'O08': (_) => _Upload(),
  'O09': _sent,
  'O10': (_) => _Reports(),
  'O11': (_) => _Reports(forceEmpty: true),
  'O12': (c) => app.liveVisits ? LiveRefresh(child: _Earnings()) : _earnings(c),
  'O13': _profile,
};

FarmerRequest get _farmer => app.openRequest ?? DummyData.requests.first;

/// Visits that are not in the past, the next one first.
List<FarmerRequest> get _upcoming {
  final t = app.now(), today = DateTime(t.year, t.month, t.day);
  return [for (final v in app.visits) if (!v.day.isBefore(today)) v];
}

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

/// O01. A signed-in officer uses the same form to change the areas and the fee.
class _Apply extends StatefulWidget {
  const _Apply();
  @override
  State<_Apply> createState() => _ApplyState();
}

class _ApplyState extends State<_Apply> {
  final _live = app.liveVisits, _me = app.me;
  late final _edit = _live && (_me?.active ?? false);
  late String _name = _live ? _me?.name ?? '' : 'Renujaan Ravichandran', _phone = _live ? '' : '71 234 5678', _district = _me?.district ?? 'Nuwara Eliya';
  late String _areas = _live ? _me?.areas ?? '' : 'Nuwara Eliya, Kandapola', _qualification = _live ? _me?.qualification ?? '' : 'Diploma in Agriculture', _fee = _me == null ? '1,500' : '${_me.fee}';
  bool _file = false;
  Uint8List? _certificate;
  Map<String, String> _errors = {};

  Future<void> _pickFile() async {
    if (!_live) return setState(() => _file = true);
    final f = await app.services.gallery();
    if (f == null || !mounted) return;
    final p = await readPhoto(await f.readAsBytes());
    if (!mounted) return;
    if (p == null) return toast(context, 'This file is not a photo. Please choose a JPG or PNG.');
    setState(() {
      _file = true;
      _certificate = p.bytes;
    });
  }

  Future<void> _submit() async {
    final fee = int.tryParse(_fee.replaceAll(',', '')) ?? 0;
    setState(() => _errors = {
          if (_name.trim().isEmpty) 'name': 'Enter your full name',
          if (!_edit && !validPhone(_phone)) 'phone': 'Enter a mobile number like 71 234 5678',
          if (_areas.trim().isEmpty) 'areas': 'Enter the areas you visit',
          if (_qualification.trim().isEmpty) 'qualification': 'Enter your qualification',
          if (fee <= 0 || fee > 20000) 'fee': 'Enter your visit fee in rupees, up to 20,000',
        });
    if (_errors.isNotEmpty) return;
    if (_edit) {
      final a = await app.services.visits!.edit(_areas.trim(), fee);
      app.update(() => app.me = a);
      if (mounted) {
        toast(context, 'Your details are saved');
        goBack(context);
      }
      return;
    }
    if (!_file) return toast(context, 'Please add your certificate first');
    if (_live) {
      if (AppConfig.phoneSignIn) {
        // The number is the account, so it must be proven first.
        final a = await provePhone(context, _phone);
        if (a == null) return;
        app.applicant = a;
      }
      if (app.applicant == null) {
        if (!mounted) return;
        toast(context, 'Please create your account first');
        return open(context, 'O01A');
      }
      final a = await app.services.visits!.apply(OfficerAccount(name: _name.trim(), phone: '0${_phone.replaceAll(RegExp(r'\D'), '').replaceFirst(RegExp('^0'), '')}', district: _district, areas: _areas.trim(), qualification: _qualification.trim(), fee: fee, status: 'pending'), _certificate!);
      await app.applied(a);
    }
    if (mounted) open(context, 'O03');
  }

  @override
  Widget build(BuildContext context) => AppScreen(
        nav: NavBar(title: _edit ? 'Edit details' : 'Become a soil officer'),
        pinned: [ActionButton(_edit ? 'Save' : 'Submit', run: _submit)],
        children: [
          Text(_edit ? 'To change your name, district or qualification, please contact AgriNex.' : 'Tell us about your work. AgriNex will review your details.', style: T.body.ink2),
          gap(24),
          if (!_edit) ...[
            Field('Full name', value: _name, error: _errors['name'], onChanged: (v) => _name = v),
            gap(16),
            if (_live) Field('Mobile number', prefix: '+94', value: _phone, number: true, error: _errors['phone'], onChanged: (v) => _phone = v) else const Field('Mobile number', value: '+94 71 234 5678', number: true),
            gap(16),
            Field('District', value: _district, trailing: const AppIcon(Ic.chevron, size: 18), onTap: () async {
              final d = await pick(context, 'District', districts);
              if (d != null) setState(() => _district = d);
            }),
            gap(16),
          ],
          Field('Areas served', value: _areas, error: _errors['areas'], onChanged: (v) => _areas = v),
          gap(16),
          if (!_edit) ...[
            Field('Qualification', value: _qualification, error: _errors['qualification'], onChanged: (v) => _qualification = v),
            gap(16),
            Text('Qualification certificate', style: T.foot),
            gap(8),
            _UploadBox(_file ? (_live ? 'Certificate added' : 'certificate-sample.pdf') : 'Upload certificate', _file ? (_live ? 'Tap to choose another photo' : 'Sample file added') : (_live ? 'Photo, JPG or PNG' : 'PDF, JPG or PNG'), tall: true, onTap: _pickFile),
            gap(16),
          ],
          Field('Visit fee', value: _fee, unit: 'LKR', number: true, error: _errors['fee'], help: 'The farmer also pays a LKR 100 AgriNex booking fee.', onChanged: (v) => _fee = v),
        ],
      );
}

Widget _waiting(BuildContext context) {
  final me = app.me;
  if (me != null && me.status == 'rejected') {
    return AppScreen(nav: const NavBar(title: 'Application'), center: true, children: [
      Hero2(Ic.report, 'Your application was not accepted', tone: Tone.warn, text: me.reason),
      gap(24),
      Button('Apply again', onTap: () => open(context, 'O01')),
      gap(8),
      Button('Back to sign in', kind: Btn.text, onTap: () => reset(context, 'O02')),
    ]);
  }
  return AppScreen(nav: const NavBar(title: 'Application'), center: true, children: [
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
        AppRow(icon: Ic.checkCircle, title: 'Details submitted', titleStyle: T.headline, subtitle: me == null ? 'Renujaan Ravichandran · Nuwara Eliya' : '${me.name} · ${me.district}', chevron: false),
        AppRow(icon: Ic.report, tile: Tile.teal, title: 'Certificate received', titleStyle: T.headline, subtitle: me?.qualification ?? 'Diploma in Agriculture', chevron: false),
      ]),
      gap(24),
      if (app.liveVisits) ...[
        ActionButton('Check again', run: () async {
          final to = app.applicant == null ? null : await app.enterOfficer(app.applicant!);
          if (!context.mounted) return;
          to == 'O04' ? reset(context, 'O04') : toast(context, 'Your application is still being reviewed');
        }),
        gap(8),
      ],
      Button('Contact support', kind: Btn.secondary, onTap: () => reset(context, 'O02')),
    ]);
}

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

/// Visit fees of the visits that got a report in the month of [d].
int _fees(DateTime d) => [for (final v in app.doneVisits) if (v.day.year == d.year && v.day.month == d.month) v.fee].fold(0, (a, b) => a + b);

Widget _home(BuildContext context) {
  Widget stat(Ic i, String l, String v, Tile t) => Expanded(
      child: AppCard(
          pad: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [IconTile(i, tone: t, size: 36), gap(12), SizedBox(height: 28, child: Align(alignment: Alignment.centerLeft, child: FittedBox(child: Text(v, style: v.length > 4 ? T.headline : T.title2)))), Text(l, style: T.caption.ink2)])));
  final me = app.me, now = app.now(), next = _upcoming.firstOrNull;
  final part = partOfDay(now, sample: !app.liveVisits);
  return AppScreen(
    nav: LargeTitle(
      'Good $part, ${me?.name.split(' ').first ?? 'Renujaan'}',
      wrap: true,
      right: IconAction(Ic.bell, 'Notifications', badge: !app.liveVisits ? '3' : app.newNotices > 0 ? '${app.newNotices}' : null, onTap: () => open(context, 'O05')),
      child: Row(children: [const LogoMark(size: 28), hgap(8), Expanded(child: Text('AgriNex Soil Officer · ${dayName(now)}', style: T.sub.ink2))]),
    ),
    tabBar: const AppTabBar(0, officer: true),
    children: [
      Row(children: [stat(Ic.user, 'New requests', '${app.requests.length}', Tile.lime), hgap(8), stat(Ic.calendar, 'Upcoming visits', '${_upcoming.length}', Tile.teal), hgap(8), stat(Ic.money, 'This month', app.liveVisits ? money(_fees(now)) : 'LKR 18,000', Tile.green)]),
      gap(8),
      SectionTitle('New requests', action: 'See all', onAction: () => open(context, 'O05')),
      if (app.requests.isEmpty) AppCard(child: Text('No new requests. We will notify you when a farmer asks for a test.', style: T.sub.ink2)) else Group(children: [for (final r in app.requests) _RequestRow(context, r)]),
      gap(16),
      if (next != null)
        ForestCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Next visit', style: T.foot.c(white80)),
            gap(8),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${next.name} · ${next.field.split(', ').first}', style: T.headline.c(C.white)), Text('${dayName(next.day)} · ${next.time}', style: T.foot.c(white80))])),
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

Widget _request(BuildContext context) {
  final r = _farmer;
  Future<void> answer(bool accept) async {
    await app.answerRequest(r, accept: accept);
    if (!context.mounted) return;
    toast(context, accept ? 'Accepted. The visit is in your calendar.' : 'Request declined');
    reset(context, accept ? 'O07' : 'O04');
  }

  return AppScreen(
    nav: const NavBar(title: 'Test request'),
    pinned: [
      ActionButton('Accept', run: () => answer(true)),
      ActionButton('Decline', kind: Btn.destructive, run: () => answer(false)),
    ],
    children: [
      AppCard(
        child: Row(children: [
          Avatar(name: r.name, size: 48),
          hgap(12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(r.name, style: T.title3), Text(r.phone, style: T.sub.ink2)])),
          Container(decoration: const BoxDecoration(color: C.goodBg, shape: BoxShape.circle), child: IconAction(Ic.phone, 'Call farmer', onTap: () => toast(context, 'You can call after you accept the request'))),
        ]),
      ),
      gap(16),
      MapTile(height: 192, label: '${r.field} · ${r.area}', action: 'Open map', onAction: () => toast(context, 'Maps come in a later phase')),
      gap(16),
      Group(children: [
        KV('Field size', r.size),
        KV('Last crop', r.lastCrop.isEmpty ? '–' : r.lastCrop),
        KV('Preferred date', dayName(r.day)),
        KV('Preferred time', r.time),
        KV('Visit', money(r.fee)),
        KV('Booking', money(bookingFee)),
        TotalKV('Farmer pays', money(r.fee + bookingFee)),
      ]),
      if (r.notes.isNotEmpty) ...[gap(16), Note(r.notes, title: 'Note from the farmer')],
      gap(12),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text('The farmer pays ${money(r.fee + bookingFee)} total. AgriNex keeps the ${money(bookingFee)} booking fee.', style: T.foot.ink2)),
    ],
  );
}

class _Visits extends StatefulWidget {
  const _Visits();
  @override
  State<_Visits> createState() => _VisitsState();
}

class _VisitsState extends State<_Visits> {
  late final _today = app.now();
  late DateTime _day = _upcoming.firstOrNull?.day ?? DateTime(_today.year, _today.month, _today.day);

  void _open(FarmerRequest v) {
    app.openRequest = v;
    open(context, 'O08');
  }

  Future<void> _month() async {
    final months = [for (var i = 0; i < 3; i++) DateTime(_today.year, _today.month + i)];
    final m = await pick(context, 'Month', [for (final d in months) monthName(d)]);
    if (m == null) return;
    final first = months.firstWhere((d) => monthName(d) == m);
    setState(() => _day = app.visits.where((v) => v.day.year == first.year && v.day.month == first.month).firstOrNull?.day ?? first);
  }

  Widget _card(FarmerRequest v, {required bool first}) => AppCard(
        onTap: () => _open(v),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(v.name, style: T.title3), Text(first ? '${v.field} · ${v.size}' : '${v.field} · ${v.area} · ${v.size}', style: T.sub.ink2)])), Status(Tone.info, v.time)]),
          if (app.liveVisits) ...[gap(12), IconText(Ic.phone, v.phone, size: 15)],
          if (first) ...[
            gap(12),
            IconText(Ic.pin, app.liveVisits ? v.area : '${v.area} · 6 km away', size: 15),
            gap(16),
            Button('Get directions', kind: Btn.secondary, icon: Ic.navigate, onTap: () => toast(context, 'Maps come in a later phase')),
          ],
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final y = _day.year, m = _day.month, before = DateTime(y, m).weekday - 1, length = DateTime(y, m + 1, 0).day;
    final cells = [for (var i = 0; i < before; i++) null, for (var n = 1; n <= length; n++) n];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }
    final month = [for (final v in app.visits) if (v.day.year == y && v.day.month == m) v], list = [for (final v in month) if (!v.day.isBefore(_day)) v];
    Widget day(int? n) {
      if (n == null) return const SizedBox(height: 44);
      final on = n == _day.day, visit = month.any((v) => v.day.day == n);
      return Tap(
        label: '$n ${monthName(_day)}${visit ? ', visit booked' : ''}',
        onTap: () => setState(() => _day = DateTime(y, m, n)),
        child: ExcludeSemantics(
          child: SizedBox(
            height: 44,
            child: Center(
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(shape: BoxShape.circle, color: on ? C.forest : visit ? C.tint : null),
                child: Stack(alignment: Alignment.center, children: [
                  Text('$n', style: T.sub.c(on ? C.white : C.ink)),
                  if (visit) Positioned(bottom: 2, child: Container(width: 4, height: 4, decoration: BoxDecoration(shape: BoxShape.circle, color: on ? C.lime : C.forest))),
                ]),
              ),
            ),
          ),
        ),
      );
    }

    return AppScreen(
      nav: LargeTitle('Upcoming visits', right: Transform.translate(offset: const Offset(8, 0), child: TextAction(monthName(_day), icon: Ic.chevron, onTap: _month))),
      tabBar: const AppTabBar(1, officer: true),
      children: [
        AppCard(
          pad: const EdgeInsets.all(12),
          child: Column(children: [
            Row(children: [for (final d in ['M', 'T', 'W', 'T', 'F', 'S', 'S']) Expanded(child: Text(d, style: T.caption.ink2, textAlign: TextAlign.center))]),
            for (var w = 0; w < cells.length; w += 7) Row(children: [for (final n in cells.sublist(w, w + 7)) Expanded(child: day(n))]),
          ]),
        ),
        if (list.isEmpty) Padding(padding: const EdgeInsets.all(24), child: Text('No visits from ${dayName(_day)}.', style: T.body.ink2, textAlign: TextAlign.center)),
        for (var i = 0; i < list.length; i++) ...[
          if (i == 0 || list[i].day != list[i - 1].day) ...[gap(24), GroupLabel(fullDate(list[i].day).replaceFirst(', ', ' · '))] else gap(12),
          _card(list[i], first: i == 0),
        ],
      ],
    );
  }
}

String _fieldOf(FarmerRequest r) => r.field == 'Field 1' && !app.liveVisits ? 'Field 1 · Potato plot' : r.field.replaceFirst(', ', ' · ');

class _Upload extends StatefulWidget {
  const _Upload();
  @override
  State<_Upload> createState() => _UploadState();
}

class _UploadState extends State<_Upload> {
  final _f = app.liveVisits ? SoilForm.empty(app.now()) : SoilForm(const SoilReport());
  String _notes = app.liveVisits ? '' : 'Nitrogen is low. Add compost before planting. Plant green gram or beans this Maha.';
  bool _file = false;

  /// Only an accepted visit can get a report.
  late final FarmerRequest? _visit = !app.liveVisits ? _farmer : app.openRequest?.status == VisitStatus.accepted ? app.openRequest : app.visits.firstOrNull;

  @override
  Widget build(BuildContext context) {
    final r = _visit;
    if (r == null) {
      return AppScreen(nav: const NavBar(title: 'Upload soil report'), center: true, children: [
        const Hero2(Ic.calendar, 'No visit to report on', tone: Tone.info, text: 'Accept a request first. Then you can send the soil report for that visit.'),
        gap(24),
        Button('See requests', onTap: () => reset(context, 'O04')),
      ]);
    }
    return AppScreen(
      nav: const NavBar(title: 'Upload soil report'),
      pinned: [
        ActionButton('Send to farmer', run: () async {
          setState(() {});
          if (!_f.check()) return toast(context, 'Please check the values in red');
          await app.sendReport(r, _fieldOf(r), _f.report, _notes.trim());
          if (context.mounted) swap(context, 'O09');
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
        _UploadBox(_file ? 'soil-report-sample.pdf' : 'Attach photo or PDF', _file ? 'Sample file added' : 'JPG, PNG or PDF', onTap: () => app.liveVisits ? toast(context, 'Files can be added when cloud storage is connected') : setState(() => _file = true)),
        gap(16),
        Field('Notes for farmer', lines: 3, value: _notes, maxLength: 1000, onChanged: (v) => _notes = v),
      ],
    );
  }
}

Widget _sent(BuildContext context) {
  final r = app.openReport ?? DummyData.sentReports[1], s = r.values;
  return AppScreen(center: true, children: [
    Hero2(Ic.check, 'Report sent to ${r.name}', text: '${r.name.split(' ').first} can now see crop and fertilizer advice.'),
    gap(24),
    Group(header: 'Report summary', children: [
      KV('Field', r.field.replaceFirst(', ', ' · ')),
      KV('Sample date', _fullDate(s.date)),
      KV('Sent on', fullDate(r.at)),
      KV('N · P · K', '${_npk(s)} kg/ha'),
      KV('pH · EC', '${num1(s.ph)} · ${num1(s.ec)} dS/m'),
    ]),
    gap(24),
    Button('Done', onTap: () => reset(context, 'O10')),
    gap(8),
    Button('View sent report', kind: Btn.text, onTap: () => reset(context, 'O10')),
  ]);
}

String _npk(SoilReport s) => '${num1(s.n)} · ${num1(s.p)} · ${num1(s.k)}';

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
    final months = {for (final r in list) DateTime(r.at.year, r.at.month)};
    List<SentReport> of(DateTime m) => [for (final r in list) if (r.at.year == m.year && r.at.month == m.month) r];
    final title = LargeTitle('Reports', child: SearchBox('Search farmer or field', onChanged: (v) => setState(() => _q = v)));
    if (all.isEmpty) {
      return AppScreen(nav: title, tabBar: const AppTabBar(2, officer: true), center: true, children: [
        const Hero2(Ic.report, 'No reports sent yet', text: 'Reports you send to farmers will appear here.'),
        gap(24),
        Button('Upload a soil report', icon: Ic.upload, onTap: () => open(context, 'O08')),
      ]);
    }
    return AppScreen(nav: title, tabBar: const AppTabBar(2, officer: true), children: [
      if (list.isEmpty) Padding(padding: const EdgeInsets.all(24), child: Text('No reports match.', style: T.body.ink2, textAlign: TextAlign.center)),
      for (final (i, m) in months.indexed) ...[
        if (i > 0) gap(24),
        Group(header: 'Sent in ${monthName(m)} · ${of(m).length}', children: [
          for (final r in of(m))
            AppRow(
              leading: Avatar(name: r.name, size: 40),
              title: r.name,
              titleStyle: T.headline,
              subtitleWidget: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [gap(2), Text('${r.field.replaceFirst(', ', ' · ')} · ${sameDay(r.at, app.now()) ? 'Today' : weekDate(r.at)}', style: T.foot.ink2), gap(2), Text('N · P · K  ${_npk(r.values)} kg/ha', style: T.foot.semi)]),
              onTap: () {
                app.openReport = r;
                open(context, 'O09');
              },
            ),
        ]),
      ],
      gap(12),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(app.liveVisits ? '${all.length} ${all.length == 1 ? 'report' : 'reports'} sent.' : '118 reports sent since March 2026.', style: T.foot.ink2)),
    ]);
  }
}

/// O12 with real visits. Payouts are not shown: nothing pays them yet.
class _Earnings extends StatefulWidget {
  const _Earnings();
  @override
  State<_Earnings> createState() => _EarningsState();
}

class _EarningsState extends State<_Earnings> {
  late DateTime _month = DateTime(app.now().year, app.now().month);
  @override
  Widget build(BuildContext context) {
    final list = [for (final v in app.doneVisits.reversed) if (v.day.year == _month.year && v.day.month == _month.month) v];
    return AppScreen(
      nav: LargeTitle('Earnings', right: Transform.translate(offset: const Offset(8, 0), child: TextAction(monthName(_month), icon: Ic.chevron, onTap: () async {
        final t = app.now(), months = [for (var i = 0; i < 6; i++) DateTime(t.year, t.month - i)];
        final m = await pick(context, 'Month', [for (final d in months) monthName(d)]);
        if (m != null) setState(() => _month = months.firstWhere((d) => monthName(d) == m));
      }))),
      tabBar: const AppTabBar(3, officer: true),
      children: [
        ForestCard(
          pad: 24,
          radius: 24,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Visit fees in ${monthName(_month)}', style: T.foot.c(white80)),
            gap(4),
            Text(money(_fees(_month)), style: T.large.c(C.lime)),
            gap(4),
            Text('${list.length} completed ${list.length == 1 ? 'visit' : 'visits'}', style: T.foot.c(white80)),
          ]),
        ),
        gap(16),
        const Note('AgriNex booking fees are paid by farmers and are not taken from your visit fee.'),
        gap(8),
        SectionTitle('Completed visits', action: 'View all', onAction: () => reset(context, 'O10')),
        if (list.isEmpty) AppCard(child: Text('A visit counts after you send its soil report.', style: T.sub.ink2)) else Group(children: [for (final v in list) AppRow(icon: Ic.money, title: v.name, titleStyle: T.headline, subtitle: v.date, chevron: false, value: Text(money(v.fee), style: T.headline))]),
      ],
    );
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
  final me = app.me, sample = !app.liveVisits;
  final rating = sample ? '4.8' : me?.rating == null ? 'New' : '${me!.rating}';
  return AppScreen(
    nav: LargeTitle('Officer profile', right: Transform.translate(offset: const Offset(8, 0), child: TextAction('Edit details', onTap: edit))),
    tabBar: const AppTabBar(4, officer: true),
    children: [
      AppCard(
        child: Row(children: [
          Avatar(src: sample ? Img.renujaan : null, name: me?.name ?? '', size: 72),
          hgap(16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(fit: BoxFit.scaleDown, child: Text(me?.name ?? 'Renujaan Ravichandran', style: T.title2)),
              gap(4),
              const Status(Tone.good, 'Verified soil officer'),
              gap(4),
              Row(children: [const AppIcon(Ic.star, size: 16, color: C.warn, filled: true), hgap(4), Text('$rating ', style: T.sub.semi), Text('· ${me?.reviews ?? 86} reviews', style: T.sub.ink2)]),
            ]),
          ),
        ]),
      ),
      gap(16),
      Row(children: spaced([for (final (l, v) in [('Visits', '${me?.visits ?? 124}'), ('Reports', sample ? '118' : '${app.sentReports.length}'), ('Rating', rating)]) Expanded(child: AppCard(pad: const EdgeInsets.all(12), child: Column(children: [Text(v, style: T.title2), Text(l, style: T.caption.ink2)])))], 8)),
      gap(24),
      Group(header: 'Professional details', children: [
        KV('Status', me?.since == null ? 'Active · since March 2026' : 'Active · since ${monthName(me!.since!)} ${me.since!.year}'),
        KV('Phone', me == null ? '+94 71 234 5678' : '+94 ${me.phone.replaceFirst(RegExp(r'^(0|\+94)'), '')}'),
        KV('Qualification', me?.qualification ?? 'Diploma in Agriculture'),
        KV('District', me?.district ?? 'Nuwara Eliya'),
        KV('Areas served', me?.areas ?? 'Nuwara Eliya, Kandapola'),
        KV('Visit fee', money(me?.fee ?? 1500)),
      ]),
      // Farmers cannot write reviews yet, so real officers have none.
      if (sample) ...[const SectionTitle('Recent reviews'),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Expanded(child: Text('Mogith Chandrakumar', style: T.headline)), Semantics(label: '5 out of 5 stars', child: Row(children: [for (var i = 0; i < 5; i++) const AppIcon(Ic.star, size: 16, color: C.warn, filled: true)]))]),
            gap(8),
            Text('“Very clear advice. The report came quickly.”', style: T.body.ink2),
            gap(8),
            Text('Tuesday, 20 October 2026', style: T.foot.ink2),
          ]),
        ),
      ],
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
