import 'package:flutter/material.dart';
import '../kit.dart';
import 'live.dart';

/// A10–A13: plans and payments, crop rules, broadcasts and settings.
class PlansPayments extends StatefulWidget {
  const PlansPayments({super.key});
  @override
  State<PlansPayments> createState() => _PlansPaymentsState();
}

class _PlansPaymentsState extends State<PlansPayments> {
  String _status = 'All status';
  String _users(String plan, String sample) {
    if (!admin.live) return sample;
    final n = admin.farmers.where((f) => f.plan == plan).length;
    return '$n ${n == 1 ? 'farmer' : 'farmers'} · ${admin.farmers.isEmpty ? 0 : (n * 100 / admin.farmers.length).round()}%';
  }

  @override
  Widget build(BuildContext context) => Shell(
        active: 'Plans & Payments',
        title: 'Plans & Payments',
        subtitle: 'Manage subscriptions, prices and PayHere transactions',
        actions: AButton('Export transactions', icon: Ic.download, outline: true, onTap: () => toast(context, 'Export comes when PayHere is connected')),
        children: [
          Cols(space: 16, [
            for (final (n, p, u, f) in [('Free', '0', '486 farmers · 39%', '5 scans · 1 crop advice'), ('Soil Report', '150', '562 farmers · 45%', 'Unlimited reports and advice'), ('Smart Farm', '1,500', '112 farmers · 9%', 'Device · monitoring · watering'), ('Farmer Group', '1,000', '9 groups (88 farmers) · 7%', 'Shared plan for 10 farmers')])
              Panel(
                strong: n == 'Smart Farm',
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(n, style: T.h3), Text(_users(n, u), style: T.caption.ink2)])), if (n == 'Smart Farm' && !admin.live) const Tag('Top revenue', bg: C.lime, fg: C.forest)]),
                  gap(16),
                  Text.rich(TextSpan(text: 'LKR $p', style: T.h1, children: [TextSpan(text: ' / month', style: T.caption.ink2)])),
                  gap(12),
                  Text(f, style: T.small.ink2),
                  const Spacer(),
                  gap(16),
                  Container(decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: C.line)), child: Hit(onTap: () => toast(context, 'Prices are fixed in the project brief for now'), child: SizedBox(height: 38, child: Center(child: Text('Edit price & features', style: T.small))))),
                ]),
              ),
          ]),
          gap(20),
          if (admin.live) const LiveRevenue() else Cols(flex: const [13, 10], [
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const PanelTitle('Monthly revenue', 'By subscription plan · LKR', right: Drop('Last 6 months', ['Last 6 months'], height: 36)),
                const AspectRatio(aspectRatio: 520 / 160, child: SvgBox(_revenue, label: 'Revenue lines: Smart Farm highest, then Soil Report, then Farmer Group')),
                const Legend([('Smart Farm', C.forest), ('Soil Report', C.teal), ('Farmer Group', C.lime)]),
              ]),
            ),
            Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const PanelTitle('Revenue by plan', 'October 2026'),
                Row(children: [
                  Donut(const [(168, C.forest), (84.3, C.teal), (9, C.lime), (21, C.line)], Text('LKR\n282.3K', style: T.h3, textAlign: TextAlign.center)),
                  hgap(28),
                  Expanded(
                    child: Column(children: [
                      for (final (n, v) in [('Smart Farm', 'LKR 168K'), ('Soil Report', 'LKR 84.3K'), ('Farmer Group', 'LKR 9K'), ('Booking fees', 'LKR 21K'), ('Total', 'LKR 282.3K')]) Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(children: [Expanded(child: Text(n, style: T.small.ink2)), Text(v, style: T.small.w(FontWeight.w700))])),
                    ]),
                  ),
                ]),
                gap(16),
                Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: C.infoBg, borderRadius: BorderRadius.circular(12)), child: Text('210 soil officer bookings × LKR 100 booking fee = LKR 21,000', style: T.caption.c(C.infoFg))),
              ]),
            ),
          ]),
          gap(20),
          Panel(
            pad: 0,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 0), child: PanelTitle('Transactions', 'PayHere payments and refunds', right: Drop(_status, const ['All status', 'Paid', 'Failed', 'Refunded'], height: 40, onChanged: (v) => setState(() => _status = v)))),
              Grid(const ['Date', 'Farmer', 'Plan', 'Amount', 'PayHere reference', 'Status'], pad: 20, empty: 'No payments yet.', flex: const [9, 20, 14, 12, 18, 12], [
                for (final p in admin.payments)
                  if (_status == 'All status' || p.status == _status) [cell(dateText(p.at).substring(0, dateText(p.at).length - 5)), cell(p.farmer, bold: true), cell(p.plan), cell(lkr(p.amount), bold: true), cell(p.ref, grey: true), StatusChip(p.status)],
              ]),
            ]),
          ),
        ],
      );
}

const _revenue = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 520 160"><path d="M25 20H505M25 60H505M25 100H505M25 140H505" stroke="#DDE7DA"/><path d="M25 60L105 55L185 49L265 43L345 37L425 33L505 29" fill="none" stroke="#16402A" stroke-width="4"/><path d="M25 100L105 97L185 94L265 91L345 88L425 86L505 84" fill="none" stroke="#12808F" stroke-width="3"/><path d="M25 136L105 136L185 135L265 135L345 135L425 134L505 134" fill="none" stroke="#B4F03C" stroke-width="5"/></svg>';

String _n(double v) => v == v.roundToDouble() && v >= 10 ? v.round().toString() : v.toString();

class CropRules extends StatefulWidget {
  const CropRules({super.key});
  @override
  State<CropRules> createState() => _CropRulesState();
}

class _CropRulesState extends State<CropRules> {
  String _q = '', _family = 'All families';
  CropRule? _rule;
  bool _isNew = false;
  final _c = {for (final k in ['crop', 'family', 'mMin', 'mMax', 'phMin', 'phMax', 'avoid', 'note', 'fert', 'treat']) k: TextEditingController()};

  @override
  void initState() {
    super.initState();
    _edit(admin.rules.firstOrNull);
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _edit(CropRule? r, {bool isNew = false}) {
    _rule = r;
    _isNew = isNew;
    if (r == null) return;
    final v = {'crop': r.crop, 'family': r.family, 'mMin': '${_n(r.mMin)}%', 'mMax': '${_n(r.mMax)}%', 'phMin': r.phMin.toStringAsFixed(1), 'phMax': r.phMax.toStringAsFixed(1), 'avoid': r.avoid, 'note': r.longNote.isEmpty ? r.note : r.longNote, 'fert': r.fertilizer, 'treat': r.treatment};
    v.forEach((k, x) => _c[k]!.text = x);
  }

  Future<void> _save() async {
    final r = _rule!;
    double? num(String k) => double.tryParse(_c[k]!.text.replaceAll('%', '').trim());
    final a = num('mMin'), b = num('mMax'), p = num('phMin'), q = num('phMax');
    if (a == null || b == null || a < 0 || b > 100 || a >= b) return toast(context, 'Moisture must be 0–100 and the minimum must be below the maximum');
    if (p == null || q == null || p < 3 || q > 10 || p >= q) return toast(context, 'pH must be 3–10 and the minimum must be below the maximum');
    final name = _c['crop']!.text.trim();
    if (name.isEmpty || _c['family']!.text.trim().isEmpty) return toast(context, 'Please enter the crop name and family');
    if (admin.rules.any((x) => x != r && x.crop.toLowerCase() == name.toLowerCase())) return toast(context, '$name already has a rule');
    final note = _c['note']!.text.trim();
    final next = CropRule(name, _c['family']!.text.trim(), a, b, p, q, _c['avoid']!.text.trim(), _isNew || admin.live ? note : r.note, longNote: note, fertilizer: _c['fert']!.text.trim(), treatment: _c['treat']!.text.trim());
    // The table changes only after the server has it.
    if (!await attempt(context, () => admin.saveRule(admin.live ? next : r.like(next), isNew: _isNew)) || !mounted) return;
    setState(() {
      _isNew = false;
      _rule = admin.rules.where((x) => x.crop.toLowerCase() == name.toLowerCase()).firstOrNull ?? r;
    });
    toast(context, '$name saved');
  }

  @override
  Widget build(BuildContext context) {
    final list = admin.rules.where((r) => r.crop.toLowerCase().contains(_q.toLowerCase()) && (_family == 'All families' || r.family == _family)).toList();
    Text small(String t, {bool grey = false}) => Text(t, style: grey ? T.caption.ink2 : T.caption);
    final table = Panel(
      pad: 0,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            Flexible(child: SearchField('Search crops', width: 288, onChanged: (v) => setState(() => _q = v))),
            hgap(12),
            Drop(_family, ['All families', ...{for (final r in admin.rules) r.family}], onChanged: (v) => setState(() => _family = v)),
            const Spacer(),
            AButton('Add crop', icon: Ic.plus, onTap: () => setState(() => _edit(CropRule('', '', 40, 60, 5.5, 7, '', ''), isNew: true))),
          ]),
        ),
        Grid(
          const ['Crop', 'Family', 'Moisture', 'pH range', 'Avoid after it', 'Rotation note'],
          pad: 12,
          rowPad: 14,
          flex: const [10, 11, 9, 9, 15, 17],
          highlight: _rule == null ? null : list.indexOf(_rule!),
          onRow: (i) => setState(() => _edit(list[i])),
          [for (final r in list) [Text(r.crop, style: T.caption.semi), small(r.family), small('${_n(r.mMin)}–${_n(r.mMax)}%'), small('${r.phMin.toStringAsFixed(1)}–${r.phMax.toStringAsFixed(1)}'), small(r.avoid), small(r.note, grey: true)]],
        ),
      ]),
    );
    final r = _rule;
    return Shell(active: 'Crop Rules', title: 'Crop Rules', subtitle: 'Recommendation logic, rotation rules and farmer advice', children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: table),
        if (r != null) ...[
          hgap(20),
          SizedBox(
            width: 430,
            child: Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(_isNew ? 'Add a crop' : 'Edit ${r.crop}', style: T.h3), Text(_isNew ? 'New rule' : '${r.family} family', style: T.caption.ink2)])),
                  Hit(label: 'Close editor', radius: 20, onTap: () => setState(() => _edit(null)), child: Container(width: 40, height: 40, alignment: Alignment.center, decoration: const BoxDecoration(color: C.bg, shape: BoxShape.circle), child: const AppIcon(Ic.close))),
                ]),
                gap(20),
                if (_isNew) ...[Cols(space: 12, stretch: false, [Input('Crop name', controller: _c['crop'], caption: true, height: 44), Input('Family', controller: _c['family'], caption: true, height: 44)]), gap(12)],
                Cols(space: 12, stretch: false, [Input('Moisture min', controller: _c['mMin'], caption: true, height: 44), Input('Moisture max', controller: _c['mMax'], caption: true, height: 44)]),
                gap(12),
                Cols(space: 12, stretch: false, [Input('pH minimum', controller: _c['phMin'], caption: true, height: 44), Input('pH maximum', controller: _c['phMax'], caption: true, height: 44)]),
                gap(16),
                Input('Crops to avoid after ${_isNew ? 'it' : r.crop}', controller: _c['avoid'], caption: true, height: 44),
                gap(16),
                Input('Rotation notes', controller: _c['note'], caption: true, lines: 2),
                gap(16),
                Input('Fertilizer advice', controller: _c['fert'], lines: 3, toolbar: true),
                gap(16),
                Input('Treatment advice', controller: _c['treat'], lines: 3, toolbar: true),
                gap(20),
                Row(mainAxisAlignment: MainAxisAlignment.end, children: [AButton('Cancel', outline: true, onTap: () => setState(() => _edit(_isNew ? null : r))), hgap(8), AButton('Save changes', onTap: _save)]),
              ]),
            ),
          ),
        ],
      ]),
    ]);
  }
}

class Broadcasts extends StatefulWidget {
  const Broadcasts({super.key});
  @override
  State<Broadcasts> createState() => _BroadcastsState();
}

class _BroadcastsState extends State<Broadcasts> {
  final _title = TextEditingController(text: admin.live ? '' : 'Heavy rain expected');
  final _message = TextEditingController(text: admin.live ? '' : 'Heavy rain is expected tomorrow. Check field drains. Smart watering will pause when rain is detected.');
  String _type = 'Weather', _when = 'Send now', _district = 'Nuwara Eliya', _plan = 'Smart Farm';
  int _target = 0;
  static const _districts = {'Nuwara Eliya': 164, 'Kandy': 204, 'Colombo': 238, 'Kurunegala': 186, 'Anuradhapura': 142, 'Ampara': 121, 'Galle': 107, 'Jaffna': 86};
  static const _plans = {'Free': 486, 'Soil Report': 562, 'Smart Farm': 112, 'Farmer Group': 88};

  static int _count(bool Function(Farmer f) test) => admin.farmers.where((f) => f.account == 'Active' && test(f)).length;
  int get _reach => admin.live
      ? _count((f) => switch (_target) { 0 => true, 1 => f.district == _district, _ => f.plan == _plan })
      : switch (_target) { 0 => 1248, 1 => _districts[_district]!, _ => _plans[_plan]! };
  String get _reachText => thousands(_reach);
  String get _targetText => switch (_target) { 0 => 'All farmers', 1 => _district, _ => _plan };

  Future<void> _send() async {
    if (_title.text.trim().isEmpty || _message.text.trim().isEmpty) return toast(context, 'Please add a title and a message');
    if (!await ask(context, 'Send this alert?', '"${_title.text}" goes to $_targetText ($_reachText ${_reach == 1 ? 'farmer' : 'farmers'}).', 'Send')) return;
    if (!mounted) return;
    if (admin.live) {
      var n = 0;
      final ok = await attempt(context, () async => n = await admin.broadcast(title: _title.text.trim(), message: _message.text.trim(), type: _type, target: const ['all', 'district', 'plan'][_target], value: _target == 0 ? '' : _targetText));
      if (ok && mounted) toast(context, 'Sent to $n ${n == 1 ? 'farmer' : 'farmers'}');
      return;
    }
    admin.update(() {
      admin.alerts.insert(0, Alert('Just now', _title.text, _type, _targetText, '0', '–', _when == 'Send now' ? 'Demo only' : 'Scheduled'));
      admin.log('Sent broadcast', 'Alerts', _title.text);
    });
    toast(context, 'Demo mode: no farmer was messaged');
  }

  @override
  Widget build(BuildContext context) => Shell(active: 'Broadcast Alerts', title: 'Broadcast Alerts', subtitle: 'Send important weather, disease and service updates', children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('Compose alert', style: T.h3),
                gap(20),
                Cols(space: 16, stretch: false, [Input('Alert title', boldLabel: true, controller: _title, onChanged: (_) => setState(() {})), _drop('Alert type', _type, const ['Weather', 'Disease', 'Service', 'General'], (v) => _type = v)]),
                gap(16),
                Input('Message', boldLabel: true, controller: _message, lines: 4, onChanged: (_) => setState(() {})),
                gap(20),
                Text('Send to', style: T.small.semi),
                gap(8),
                Cols(space: 12, [
                  for (final (i, ic, t) in [(0, Ic.user, 'All farmers'), (1, Ic.pin, 'Selected districts'), (2, Ic.star, 'Selected plan')])
                    DecoratedBox(
                      decoration: BoxDecoration(color: i == _target ? const Color(0xFFF0F7DE) : C.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: i == _target ? C.forest : C.line, width: i == _target ? 2 : 1)),
                      child: Hit(onTap: () => setState(() => _target = i), child: Container(height: 62, padding: const EdgeInsets.symmetric(horizontal: 12), child: Row(children: [AppIcon(ic, size: 20), hgap(12), Expanded(child: Text(t, style: T.small.semi))]))),
                    ),
                ]),
                if (_target == 1) ...[gap(16), _drop('District', _district, _districts.keys.toList(), (v) => _district = v)],
                if (_target == 2) ...[gap(16), _drop('Plan', _plan, _plans.keys.toList(), (v) => _plan = v)],
                gap(20),
                Cols(space: 16, stretch: false, [
                  _drop('Schedule', _when, ['Send now', if (!admin.live) 'Tomorrow 6:00 AM'], (v) => _when = v),
                  Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Text('Farmers reached', style: T.small.semi), gap(8), Container(height: 48, padding: const EdgeInsets.symmetric(horizontal: 12), alignment: Alignment.centerLeft, decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(12)), child: Text('$_reachText ${_reach == 1 ? 'farmer' : 'farmers'}', style: T.small.semi))]),
                ]),
                gap(24),
                Row(mainAxisAlignment: MainAxisAlignment.end, children: [AButton('Save draft', strong: true, outline: true, onTap: () => toast(context, 'Draft kept until you leave this page')), hgap(12), AButton('Send alert now', strong: true, icon: Ic.bell, onTap: _send)]),
              ]),
            ),
          ),
          hgap(20),
          SizedBox(width: 390, child: Panel(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Phone preview', style: T.h3), gap(16), Center(child: _phone())]))),
        ]),
        gap(20),
        Panel(
          pad: 0,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(padding: const EdgeInsets.all(16), child: Text('Sent history', style: T.h3)),
            Grid(const ['Sent', 'Title', 'Type', 'Target', 'Reached', 'Opened', 'Status'], pad: 20, empty: 'No alerts sent yet.', flex: const [15, 24, 10, 13, 10, 10, 13], [
              for (final a in admin.alerts) [cell(a.sent, grey: true), cell(a.title, bold: true), cell(a.type), cell(a.target), cell(a.reached), cell(a.opened), StatusChip(a.status)],
            ]),
          ]),
        ),
      ]);

  Widget _drop(String label, String value, List<String> items, void Function(String) set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Text(label, style: T.small.semi), gap(8), Drop(value, items, height: 48, fill: true, onChanged: (v) => setState(() => set(v)))]);

  Widget _phone() => Container(
        width: 290,
        height: 540,
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(40), border: Border.all(color: C.line), boxShadow: const [BoxShadow(color: Color(0x2916402A), blurRadius: 40, offset: Offset(0, 12))]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text('9:41', style: T.caption.semi)),
          gap(16),
          Row(children: [const LogoMark(size: 32), hgap(8), Text('AgriNex', style: T.small.semi)]),
          gap(20),
          Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: C.white, borderRadius: BorderRadius.circular(16), boxShadow: const [BoxShadow(color: Color(0x0F16402A), blurRadius: 12, offset: Offset(0, 2))]),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: const BoxDecoration(border: Border(left: BorderSide(color: C.teal, width: 4))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(width: 36, height: 36, alignment: Alignment.center, decoration: BoxDecoration(color: C.infoBg, borderRadius: BorderRadius.circular(12)), child: const AppIcon(Ic.bell, size: 19, color: C.teal)),
                gap(12),
                Text(_title.text, style: T.small.semi),
                gap(4),
                Text(_message.text, style: T.caption.ink2, maxLines: 12, overflow: TextOverflow.ellipsis),
                gap(12),
                Text('Now · $_type alert', style: T.caption.ink2),
              ]),
            ),
          ),
        ]),
      );
}

class AdminSettings extends StatefulWidget {
  const AdminSettings({super.key});
  @override
  State<AdminSettings> createState() => _AdminSettingsState();
}

class _AdminSettingsState extends State<AdminSettings> {
  String _who = 'All users';
  static const _users = [('Mathujan Vimalaraja', 'mathujan@agrinex.lk', 'Super admin', 'Active'), ('Nuwan Karunaratne', 'nuwan@agrinex.lk', 'Support', 'Active'), ('Hasini Wijesinghe', 'hasini@agrinex.lk', 'Content editor', 'Active'), ('Ravi Mendis', 'ravi@agrinex.lk', 'Support', 'Invited')];
  static const _rights = [('Farmers & devices', true, true, false), ('Plans & payments', true, false, false), ('Crop rules & advice', true, false, true), ('Leaf Doctor review', true, true, true), ('Broadcast alerts', true, false, true), ('Admin settings', true, false, false)];
  void _later() => toast(context, 'Admin accounts are managed when Firebase is connected');

  @override
  Widget build(BuildContext context) {
    Widget tick(bool v) => Center(child: v ? const AppIcon(Ic.check, size: 17, color: C.mid) : Text('—', style: T.small.ink2));
    Widget line(List<Widget> cells, {Color? color, bool top = true}) => Container(
        color: color,
        foregroundDecoration: top ? const BoxDecoration(border: Border(top: BorderSide(color: C.line))) : null,
        padding: const EdgeInsets.all(12),
        child: Row(children: [for (var i = 0; i < 4; i++) Expanded(flex: i == 0 ? 15 : 10, child: cells[i])]));
    final log = admin.audit.where((a) => _who == 'All users' || a.admin == _who).toList();
    return Shell(active: 'Settings', title: 'Settings', subtitle: 'Admin users, roles, security and system activity', children: [
      Cols(flex: const [100, 115], [
        Panel(
          pad: 0,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(padding: const EdgeInsets.fromLTRB(20, 20, 20, 4), child: PanelTitle('Admin users', 'Manage access and roles', right: AButton('Add admin', strong: true, icon: Ic.plus, onTap: _later))),
            if (admin.live)
              Padding(padding: const EdgeInsets.all(20), child: Text('Admin accounts are managed when Firebase is connected.', style: T.small.ink2))
            else
            for (final (n, e, r, s) in _users)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(border: Border(top: BorderSide(color: C.line))),
                child: Row(children: [
                  Initials(n, size: 39),
                  hgap(12),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(n, style: T.small.semi, maxLines: 1, overflow: TextOverflow.ellipsis), Text(e, style: T.caption.ink2)])),
                  Tag(r),
                  hgap(12),
                  StatusChip(s),
                  RowMenu(const ['Change role', 'Remove access'], (_) => _later()),
                ]),
              ),
          ]),
        ),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const PanelTitle('Role permissions', 'What each role can manage'),
            line(color: C.bg, top: false, [for (final h in ['Permission', 'Super admin', 'Support', 'Content editor']) Text(h, style: T.caption.w(FontWeight.w500).ink2, textAlign: h == 'Permission' ? null : TextAlign.center)]),
            for (final (p, a, b, c) in _rights) line([Text(p, style: T.small), tick(a), tick(b), tick(c)]),
          ]),
        ),
      ]),
      gap(20),
      Panel(
        pad: 0,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
            child: PanelTitle('Audit log', 'Recent administrator actions', right: Row(children: [Drop(_who, ['All users', ...{for (final a in admin.audit) a.admin}], onChanged: (v) => setState(() => _who = v)), hgap(8), AButton('Export log', strong: true, outline: true, onTap: () => toast(context, 'Export comes when the real database is connected'))])),
          ),
          Grid(const ['Date & time', 'Admin', 'Action', 'Area', 'Details', 'IP address'], pad: 20, empty: 'No actions yet.', flex: const [14, 17, 15, 13, 19, 12], [
            for (final a in log) [cell(a.when, grey: true), cell(a.admin, bold: true), cell(a.action), Tag(a.area, bg: C.neutralBg, fg: C.forest), cell(a.details), cell(a.ip, grey: true)],
          ]),
        ]),
      ),
    ]);
  }
}
