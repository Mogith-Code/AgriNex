import 'package:flutter/material.dart';
import '../kit.dart';
import 'live.dart';

/// A04–A07: farmers, farmer drawer, devices and device detail.
class Farmers extends StatefulWidget {
  const Farmers({super.key, this.open = false});
  final bool open;
  @override
  State<Farmers> createState() => _FarmersState();
}

class _FarmersState extends State<Farmers> {
  String _q = '', _district = 'All districts', _plan = 'All plans', _status = 'All status', _device = 'All devices';
  bool _more = false;
  late Farmer? _picked = widget.open ? admin.farmers.firstOrNull : null;
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final list = admin.farmers
        .where((f) => '${f.name} ${f.phone}'.toLowerCase().contains(_q.toLowerCase()) && (_district == 'All districts' || f.district == _district) && (_plan == 'All plans' || f.plan == _plan) && (_status == 'All status' || f.account == _status) && (_device == 'All devices' || f.device == _device))
        .toList();
    return Shell(
      active: 'Farmers',
      title: 'Farmers',
      subtitle: admin.live ? '${thousands(admin.farmers.length)} registered ${admin.farmers.length == 1 ? 'account' : 'accounts'}' : '1,248 registered accounts across 18 districts',
      drawer: _picked == null ? null : _drawer(_current(_picked!)),
      onCloseDrawer: () => setState(() => _picked = null),
      children: [
        Panel(
          pad: 0,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                Flexible(child: SearchField('Search farmers', size: 14, onChanged: (v) => setState(() => _q = v))),
                hgap(12),
                Drop(_district, ['All districts', ...{for (final f in admin.farmers) f.district}], onChanged: (v) => setState(() => _district = v)),
                hgap(12),
                Drop(_plan, const ['All plans', 'Free', 'Soil Report', 'Smart Farm', 'Farmer Group'], onChanged: (v) => setState(() => _plan = v)),
                hgap(12),
                Drop(_status, const ['All status', 'Active', 'Suspended'], onChanged: (v) => setState(() => _status = v)),
                hgap(12),
                _more ? Drop(_device, const ['All devices', 'Online', 'Offline', 'No device'], onChanged: (v) => setState(() => _device = v)) : AButton('More filters', icon: Ic.filter, soft: true, onTap: () => setState(() => _more = true)),
                const Spacer(),
                AButton('Export CSV', icon: Ic.upload, outline: true, onTap: () => toast(context, 'Export comes when the real database is connected')),
              ]),
            ),
            Grid(
              const ['Farmer', 'Phone', 'District', 'Plan', 'Device', 'Joined', 'Account', ''],
              flex: const [21, 14, 11, 12, 13, 12, 13, 6],
              [
                for (final f in list)
                  [
                    Row(children: [Initials(f.name, soft: true), hgap(8), Expanded(child: admin.live ? personCell(f.name, f.sample) : cell(f.name, heavy: true))]),
                    cell(f.phone),
                    cell(f.district),
                    Tag(f.plan, fg: C.infoFg),
                    StatusChip(f.device),
                    cell(f.joined, grey: true),
                    StatusChip(f.account),
                    RowMenu(['View details', f.account == 'Active' ? 'Suspend account' : 'Activate account'], (v) => v == 'View details' ? setState(() => _picked = f) : _toggle(f)),
                  ],
              ],
              highlight: 0,
              onRow: (i) => setState(() {
                _picked = list[i];
                _tab = 0;
              }),
            ),
            admin.live ? LiveCount(list.length, admin.farmers.length, 'farmers') : Pages('Showing ${list.isEmpty ? 0 : 1}–${list.length} of 1,248', '179'),
          ]),
        ),
      ],
    );
  }

  /// The newest record of the farmer in the drawer.
  Farmer _current(Farmer f) => admin.farmers.where((x) => f.uid.isNotEmpty && x.uid == f.uid).firstOrNull ?? f;

  Future<void> _toggle(Farmer f) async {
    final suspend = f.account == 'Active';
    if (suspend && !await ask(context, 'Suspend ${f.name}?', 'They will not be able to sign in. Automatic watering on their device keeps working.', 'Suspend')) return;
    if (mounted) await attempt(context, () => admin.setSuspended(f, suspend));
  }

  Widget _drawer(Farmer f) {
    if (admin.live) return LiveFarmer(f, onClose: () => setState(() => _picked = null), onToggle: () => _toggle(f));
    final main = f.name == 'Mogith Chandrakumar';
    final price = {'Smart Farm': 'LKR 1,500', 'Soil Report': 'LKR 150', 'Farmer Group': 'LKR 1,000'}[f.plan] ?? 'LKR 0';
    Widget label(String t) => Padding(padding: const EdgeInsets.only(top: 20, bottom: 8), child: Text(t.toUpperCase(), style: T.caption.ink2.copyWith(letterSpacing: .6)));
    Widget box(Widget c) => Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: C.line)), child: c);
    Widget field(String t, String s, String st) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: T.small), Text(s, style: T.caption.ink2)])), StatusChip(st)]);
    Widget event(Ic i, String t, String d) => Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
        child: Row(children: [
          Container(width: 36, height: 36, alignment: Alignment.center, decoration: BoxDecoration(color: C.softTile, borderRadius: BorderRadius.circular(12)), child: AppIcon(i, size: 18)),
          hgap(12),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: T.small), Text(d, style: T.caption.ink2)]),
        ]));
    final events = main ? [event(Ic.money, 'Payment received', 'LKR 1,500 · 19 Oct'), event(Ic.seedling, 'Crop advice', 'Green gram · 92% match'), event(Ic.leaf, 'Leaf Doctor scan', 'Potato Late Blight · 91%')] : <Widget>[];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      DrawerHead('Farmer details', () => setState(() => _picked = null)),
      gap(20),
      Row(children: [
        Initials(f.name, size: 64),
        hgap(16),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(f.name, style: T.h2), Text('${f.phone} · ${f.district}', style: T.small.ink2), gap(4), StatusChip(f.account)])),
      ]),
      gap(20),
      Cols(space: 8, [
        for (final (k, v) in [('Fields', main ? '2 · 1.2 acres' : '1'), ('Devices', main ? '2' : f.device == 'No device' ? '0' : '1'), ('Joined', f.joined)])
          Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(12)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(k, style: T.caption.ink2), gap(4), Text(v, style: T.small)])),
      ]),
      gap(20),
      Tabs(const ['Overview', 'Payments', 'Advice', 'Scans'], _tab, (i) => setState(() => _tab = i), space: 20),
      if (_tab == 0) ...[
        label('Fields & devices'),
        box(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          field(main ? 'Field 1 · Potato plot' : 'Field 1', main ? '1 acre · AGX-2041' : f.district, f.device),
          if (f.device == 'Online' && main) ...[
            gap(12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(12)),
              child: Row(children: [for (final (k, v) in [('Moisture', '42%'), ('pH', '6.4'), ('Soil temp.', '21°C'), ('Air temp.', '24°C'), ('Humidity', '78%')]) Expanded(child: Column(children: [Text(k, style: T.caption.ink2), Text(v, style: T.small)]))]),
            ),
          ],
        ])),
        if (main) ...[gap(12), box(field('Home garden', '0.2 acre · Garden device · since 9:40 AM', 'Offline'))],
        label('Subscription'),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: C.forest, borderRadius: BorderRadius.circular(16)),
          child: Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(f.plan, style: T.h3.c(C.white)), Text(price == 'LKR 0' ? 'No payment due' : 'Renews 19 Nov 2026', style: T.caption.c(const Color(0xB3FFFFFF)))])), Text(price, style: T.h3.c(C.lime))]),
        ),
        label('Recent activity'),
      ] else
        gap(12),
      ...switch (_tab) { 0 => events, _ => events.skip(_tab - 1).take(1) },
      if (events.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 12), child: Text('No activity yet.', style: T.small.ink2)),
      gap(24),
      Row(children: [
        Expanded(
          child: Container(
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: C.danger)),
            child: Hit(onTap: () => _toggle(f), child: SizedBox(height: 50, child: Center(child: Text(f.account == 'Active' ? 'Suspend account' : 'Activate account', style: T.button.c(C.dangerFg))))),
          ),
        ),
        hgap(12),
        Expanded(
          child: AButton('Reset device', height: 52, onTap: () {
            if (f.device != 'Online') return toast(context, 'The device must be online to reset it');
            admin.update(() => admin.log('Reset device', 'Devices', f.name));
            toast(context, AppConfig.dummyDevice ? 'Demo mode: no real device was reset' : 'Reset sent');
          }),
        ),
      ]),
    ]);
  }
}

class Devices extends StatefulWidget {
  const Devices({super.key});
  @override
  State<Devices> createState() => _DevicesState();
}

class _DevicesState extends State<Devices> {
  String _q = '', _district = 'All districts';
  bool _offline = false, _map = false;
  @override
  Widget build(BuildContext context) {
    final list = admin.devices.where((d) => '${d.id} ${d.farmer}'.toLowerCase().contains(_q.toLowerCase()) && (_district == 'All districts' || d.district == _district) && (!_offline || d.status == 'Offline')).toList();
    Widget view(String t, Ic i, bool on, VoidCallback tap) => DecoratedBox(
        decoration: BoxDecoration(color: on ? C.white : null, borderRadius: BorderRadius.circular(9)),
        child: Hit(radius: 9, onTap: tap, child: Container(height: 36, padding: const EdgeInsets.symmetric(horizontal: 12), child: Row(children: [AppIcon(i, size: 16), hgap(8), Text(t, style: on ? T.small : T.small)]))));
    return Shell(active: 'Devices', title: 'Devices', subtitle: admin.live ? '${admin.devices.length} devices · ${admin.devices.where((d) => d.status == 'Online').length} online' : '112 devices · 104 online · 8 need attention', children: [
      if (admin.live) const LiveDeviceKpis() else const Cols(space: 16, [
        Kpi(Ic.wifi, 'Online now', '104', '92.9%', C.goodBg, C.mid),
        Kpi(Ic.alert, 'Offline devices', '8', '3 new today', C.warnBg, C.warnFg),
        Kpi(Ic.settings, 'Firmware current', '98', '14 to update', C.infoBg, C.teal),
      ]),
      gap(16),
      Panel(
        pad: 0,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              SearchField('Search device ID or farmer', width: 300, onChanged: (v) => setState(() => _q = v)),
              hgap(12),
              Drop(_district, ['All districts', ...{for (final d in admin.devices) d.district}], onChanged: (v) => setState(() => _district = v)),
              hgap(12),
              DecoratedBox(
                decoration: BoxDecoration(color: _offline ? C.dangerBg : C.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: _offline ? C.dangerBg : C.line)),
                child: Hit(onTap: () => setState(() => _offline = !_offline), child: Container(height: 42, padding: const EdgeInsets.symmetric(horizontal: 12), child: Row(children: [AppIcon(Ic.wifiOff, size: 16, color: _offline ? C.dangerFg : C.forest), hgap(8), Text('Offline only', style: T.small.c(_offline ? C.dangerFg : C.forest))]))),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(color: C.softTile, borderRadius: BorderRadius.circular(12)),
                child: Row(children: [view('Table', Ic.report, !_map, () => setState(() => _map = false)), view('Map', Ic.pin, _map, () => setState(() => _map = true))]),
              ),
            ]),
          ),
          if (_map)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Wrap(spacing: 12, runSpacing: 12, children: [
                for (final d in list) Container(width: 260, padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(12)), child: Row(children: [const AppIcon(Ic.pin, size: 18, color: C.teal), hgap(8), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(d.district, style: T.small), Text(d.id, style: T.caption.ink2)])), StatusChip(d.status)])),
              ]),
            )
          else
            Grid(
              const ['Device ID', 'Farmer', 'Field', 'Status', 'Last reading', 'Soil moisture', 'Pump runs', 'Firmware', ''],
              flex: const [10, 18, 12, 11, 11, 11, 9, 9, 4],
              rowPad: 14,
              onRow: (i) {
                if (admin.live) {
                  admin.openDevice = list[i];
                  return go(context, 'A07');
                }
                list[i].id == 'AGX-2041' ? go(context, 'A07') : toast(context, 'Only AGX-2041 has sample detail data');
              },
              [
                for (final d in list)
                  [cell(d.id, bold: true, color: C.teal), cell(d.farmer, bold: true), cell(d.field, grey: true), StatusChip(d.status), cell(d.last, grey: true), cell(d.moisture, heavy: true), cell(d.runs), Tag(d.firmware, bg: C.neutralBg, fg: C.forest), const AppIcon(Ic.right, size: 16)],
              ],
            ),
          admin.live ? LiveCount(list.length, admin.devices.length, 'devices') : Pages('Showing ${list.isEmpty ? 0 : 1}–${list.length} of 112', '19'),
        ]),
      ),
    ]);
  }
}

class DeviceDetail extends StatefulWidget {
  const DeviceDetail({super.key});
  @override
  State<DeviceDetail> createState() => _DeviceDetailState();
}

class _DeviceDetailState extends State<DeviceDetail> {
  int _tab = 0;
  static const _series = <List<double>>[
    [54, 51, 47, 44, 40, 38, 55, 52, 49, 46, 44, 42],
    [63, 63, 64, 64, 64, 64, 65, 64, 64, 64, 64, 64],
    [18, 18, 19, 20, 22, 24, 25, 25, 24, 22, 21, 21],
    [84, 85, 84, 80, 76, 72, 70, 71, 74, 76, 77, 78],
  ];
  void _remote(String action) {
    admin.update(() => admin.log(action, 'Devices', 'AGX-2041'));
    toast(context, AppConfig.dummyDevice ? 'Demo mode: no command was sent to a real device' : '$action sent');
  }

  Widget _action(String t, Ic i) => Container(
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: C.line)),
      child: Hit(onTap: () => _remote(t), child: Container(height: 62, padding: const EdgeInsets.symmetric(horizontal: 12), child: Row(children: [AppIcon(i), hgap(8), Text(t, style: T.small)]))));

  @override
  Widget build(BuildContext context) => admin.live ? const LiveDevice() : Shell(active: 'Devices', title: 'AGX-2041 · Field 1', subtitle: 'Mogith Chandrakumar · Nuwara Eliya · Last reading 2 minutes ago', children: [
        Row(children: [
          const StatusChip('Online'),
          hgap(12),
          Text('Wi-Fi strong · Firmware v1.8.4', style: T.small.ink2),
          const Spacer(),
          AButton('Restart device', icon: Ic.settings, soft: true, onTap: () => _remote('Restarted device')),
          hgap(8),
          AButton('Update firmware', icon: Ic.upload, onTap: () => toast(context, 'v1.8.4 is already the newest version')),
        ]),
        gap(20),
        Cols(space: 12, [
          for (final (i, l, v, s) in [(Ic.droplet, 'Soil moisture', '42%', 'Good'), (Ic.ph, 'Soil pH', '6.4', 'Good'), (Ic.thermometer, 'Soil temp.', '21°C', 'Normal'), (Ic.thermometer, 'Air temp.', '24°C', 'Normal'), (Ic.humidity, 'Humidity', '78%', 'High')])
            Panel(
              pad: 16,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [AppIcon(i, size: 19, color: C.teal), hgap(8), Text(l, style: T.caption.ink2)]),
                gap(12),
                Row(children: [Expanded(child: Text(v, style: T.h1)), AppIcon(s == 'High' ? Ic.alert : Ic.checkCircle, size: 14, stroke: 2.2, color: s == 'High' ? C.warnFg : C.goodFg), hgap(4), Text(s, style: T.caption.c(s == 'High' ? C.warnFg : C.goodFg))]),
              ]),
            ),
        ]),
        gap(20),
        Cols(flex: const [145, 100], [
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const PanelTitle('Live sensor readings', 'Last 24 hours', right: Drop('24 hours', ['24 hours'], height: 36)),
              Tabs(const ['Moisture', 'pH', 'Temperature', 'Humidity'], _tab, (i) => setState(() => _tab = i), space: 20),
              gap(20),
              // pH is drawn × 10 so all four use one scale.
              if (_tab == 0) LineChart(_series[0], band: const (40, 60), label: 'Soil moisture over 24 hours') else LineChart(_series[_tab], label: 'Readings over 24 hours'),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [for (final x in ['12 AM', '4 AM', '8 AM', '12 PM', '4 PM', '8 PM', 'Now']) Text(x, style: T.caption.ink2)]),
            ]),
          ),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const PanelTitle('Sensor health', 'Hardware checks'),
              for (final (i, l) in [(Ic.droplet, 'Soil moisture'), (Ic.ph, 'Soil pH'), (Ic.thermometer, 'Soil temperature'), (Ic.thermometer, 'Air temperature'), (Ic.humidity, 'Air humidity'), (Ic.pump, 'Pump relay')])
                Container(
                  height: 44,
                  decoration: BoxDecoration(border: l == 'Pump relay' ? null : const Border(bottom: BorderSide(color: C.line))),
                  child: Row(children: [AppIcon(i, size: 18, color: C.teal), hgap(12), Expanded(child: Text(l, style: T.small)), const AppIcon(Ic.check, size: 14, color: C.mid), hgap(4), Text('OK', style: T.caption.c(C.mid))]),
                ),
            ]),
          ),
        ]),
        gap(20),
        Cols(flex: const [145, 100], [
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const PanelTitle('Pump log', 'Today · 1 run · 35 L · automatic rules run on device'),
              Grid(const ['Started', 'Duration', 'Water', 'Reason', 'Status'], pad: 8, flex: const [10, 10, 8, 16, 10], [
                [cell('6:00 AM', bold: true), cell('10 min'), cell('35 L'), cell('Soil below target'), const StatusChip('Done')],
              ]),
            ]),
          ),
          Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const PanelTitle('Remote actions', 'Use only when needed'),
              Cols(space: 12, [_action('Recalibrate', Ic.settings), _action('Test pump', Ic.pump)]),
              gap(12),
              Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: C.warnBg, borderRadius: BorderRadius.circular(12)), child: Text('Remote actions need the device to be online.', style: T.caption.c(C.warnFg))),
            ]),
          ),
        ]),
      ]);
}
