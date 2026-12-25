// ignore_for_file: prefer_const_constructors_in_immutables
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../kit.dart';

/* The parts of the admin panel that look different with real records:
   the design's charts need months of history, so real pages show only what the server knows.
   Widgets that read `admin` directly have no const constructor: a const widget would not
   redraw when new data comes in. */

const _plans = [('Soil Report', C.teal), ('Free', C.line), ('Smart Farm', C.forest), ('Farmer Group', C.lime)];

String _val(double? v, String unit, [int digits = 0]) => v == null ? '–' : '${v.toStringAsFixed(digits)}$unit';
bool _thisMonth(DateTime d) => d.year == DateTime.now().year && d.month == DateTime.now().month;
Iterable<PaymentRow> get _paid => admin.payments.where((p) => p.status == 'Paid' && _thisMonth(p.at));

class LiveCount extends StatelessWidget {
  const LiveCount(this.shown, this.all, this.what, {super.key});
  final int shown, all;
  final String what;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.all(16), child: Text('Showing $shown of $all $what', style: T.caption.ink2));
}

class _Bar extends StatelessWidget {
  const _Bar(this.name, this.value, this.most);
  final String name;
  final int value, most;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(children: [
          Row(children: [Expanded(child: Text(name, style: T.caption)), Text('$value', style: T.caption.w(FontWeight.w700))]),
          gap(4),
          Container(height: 8, alignment: Alignment.centerLeft, decoration: BoxDecoration(color: C.line, borderRadius: BorderRadius.circular(4)), child: FractionallySizedBox(widthFactor: most == 0 ? 0 : value / most, child: Container(decoration: BoxDecoration(color: C.teal, borderRadius: BorderRadius.circular(4))))),
        ]),
      );
}

class LiveDashboard extends StatelessWidget {
  LiveDashboard({super.key});
  @override
  Widget build(BuildContext context) {
    final f = admin.farmers, online = admin.devices.where((d) => d.status == 'Online').length, pending = admin.applications.where((a) => a.status == 'Pending approval').length;
    final districts = <String, int>{};
    for (final x in f) {
      districts[x.district] = (districts[x.district] ?? 0) + 1;
    }
    final by = districts.entries.toList()..sort((a, b) => b.value - a.value);
    int on(String plan) => f.where((x) => x.plan == plan).length;
    return Shell(active: 'Dashboard', title: 'Dashboard', subtitle: 'Sri Lanka overview', children: [
      Cols(space: 16, [
        Kpi(Ic.user, 'Registered farmers', thousands(f.length), '${f.where((x) => x.account == 'Suspended').length} suspended', C.goodBg, C.mid, trend: false),
        Kpi(Ic.wifi, 'Devices', '${admin.devices.length}', admin.readings == null ? 'No live data' : '$online online', C.infoBg, C.teal, trend: false),
        Kpi(Ic.money, 'Paid this month', lkr(_paid.fold(0, (a, p) => a + p.amount)), '${_paid.length} payments', const Color(0xFFF0F7DE), C.forest, trend: false),
        Kpi(Ic.star, 'Officer applications', '$pending', 'waiting', C.warnBg, C.warnFg, trend: false),
      ]),
      gap(20),
      Cols([
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const PanelTitle('Plans split', 'All registered farmers'),
            for (final (n, _) in _plans) _Bar(n, on(n), f.length),
          ]),
        ),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const PanelTitle('Farmers by district', 'All registered farmers'),
            if (by.isEmpty) Text('No farmers yet.', style: T.small.ink2),
            for (final e in by.take(6)) _Bar(e.key, e.value, f.length),
          ]),
        ),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            PanelTitle('Recent activity', 'Latest admin actions', right: Hit(onTap: () => go(context, 'A13'), child: Padding(padding: const EdgeInsets.all(8), child: Text('View all activity', style: T.caption.c(C.teal))))),
            if (admin.audit.isEmpty) Text('No actions yet.', style: T.small.ink2),
            for (final a in admin.audit.take(6)) Padding(padding: const EdgeInsets.only(bottom: 12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${a.action}: ${a.details}', style: T.small), Text('${a.when} · ${a.admin}', style: T.caption.ink2)])),
          ]),
        ),
      ]),
    ]);
  }
}

class LiveFarmer extends StatefulWidget {
  const LiveFarmer(this.f, {super.key, required this.onClose, required this.onToggle});
  final Farmer f;
  final VoidCallback onClose, onToggle;
  @override
  State<LiveFarmer> createState() => _LiveFarmerState();
}

class _LiveFarmerState extends State<LiveFarmer> {
  int _tab = 0;
  @override
  Widget build(BuildContext context) {
    final f = widget.f, r = admin.readings?[f.deviceId], mine = [for (final p in admin.payments) if (p.uid == f.uid) p];
    Widget label(String t) => Padding(padding: const EdgeInsets.only(top: 20, bottom: 8), child: Text(t.toUpperCase(), style: T.caption.ink2.copyWith(letterSpacing: .6)));
    Widget row(String k, String v) => Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Row(children: [Expanded(child: Text(k, style: T.small.ink2)), Text(v, style: T.small)]));
    final price = {'Smart Farm': 1500, 'Soil Report': 150, 'Farmer Group': 1000}[f.plan] ?? 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      DrawerHead('Farmer details', widget.onClose),
      gap(20),
      Row(children: [
        Initials(f.name, size: 64),
        hgap(16),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(f.name, style: T.h2), Text('${f.phone} · ${f.district}', style: T.small.ink2), gap(4), Row(children: [StatusChip(f.account), if (f.sample) ...[hgap(8), const Tag('Sample account', bg: C.warnBg, fg: C.warnFg)]])])),
      ]),
      gap(20),
      Tabs(const ['Overview', 'Payments'], _tab, (i) => setState(() => _tab = i), space: 20),
      if (_tab == 0) ...[
        label('Field & device'),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: C.line)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [Expanded(child: Text(f.field, style: T.small)), StatusChip(f.device)]),
            gap(8),
            row('Land size', '${_val(f.acres, '', f.acres == f.acres.roundToDouble() ? 0 : 1)} acres'),
            row('Last crop', f.lastCrop.isEmpty ? '–' : f.lastCrop),
            row('Device', f.deviceId ?? '–'),
            if (r != null) row('Soil moisture · pH', '${_val(r.moisture, '%')} · ${_val(r.ph, '', 1)}'),
            row('Joined', f.joined),
          ]),
        ),
        label('Subscription'),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: C.forest, borderRadius: BorderRadius.circular(16)),
          child: Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(f.plan, style: T.h3.c(C.white)), Text(f.renews == null ? 'No payment due' : 'Paid until ${f.renews}', style: T.caption.c(const Color(0xB3FFFFFF)))])), Text(lkr(price), style: T.h3.c(C.lime))]),
        ),
      ] else ...[
        gap(12),
        if (mine.isEmpty) Text('No payments yet.', style: T.small.ink2),
        for (final p in mine) Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${p.plan} · ${lkr(p.amount)}', style: T.small), Text(dateText(p.at), style: T.caption.ink2)])), StatusChip(p.status)])),
      ],
      gap(24),
      Container(
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: C.danger)),
        child: Hit(onTap: widget.onToggle, child: SizedBox(height: 50, child: Center(child: Text(f.account == 'Active' ? 'Suspend account' : 'Activate account', style: T.button.c(C.dangerFg))))),
      ),
    ]);
  }
}

class LiveDeviceKpis extends StatelessWidget {
  LiveDeviceKpis({super.key});
  @override
  Widget build(BuildContext context) {
    final d = admin.devices, on = d.where((x) => x.status == 'Online').length, faults = admin.readings?.values.where((r) => r.online && r.fault).length ?? 0;
    final known = admin.readings != null;
    return Cols(space: 16, [
      Kpi(Ic.wifi, 'Online now', known ? '$on' : '–', known && d.isNotEmpty ? '${(on * 100 / d.length).round()}%' : 'No live data', C.goodBg, C.mid, trend: false),
      Kpi(Ic.alert, 'Offline devices', known ? '${d.length - on}' : '–', known ? 'of ${d.length}' : 'No live data', C.warnBg, C.warnFg, trend: false),
      Kpi(Ic.settings, 'Sensor faults', known ? '$faults' : '–', 'watering paused', C.infoBg, C.teal, trend: false),
    ]);
  }
}

/// A07 with the newest reading of a real device.
class LiveDevice extends StatelessWidget {
  LiveDevice({super.key});
  @override
  Widget build(BuildContext context) {
    final asked = admin.openDevice, d = admin.devices.where((x) => asked == null || x.id == asked.id).firstOrNull ?? asked;
    if (d == null) return Shell(active: 'Devices', title: 'Device', subtitle: 'No device', children: [Panel(child: Text(admin.loaded ? 'No device is linked to a farmer yet.' : 'Loading…', style: T.small.ink2))]);
    final r = admin.readings?[d.id];
    Widget line(String k, String v) => Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Row(children: [Expanded(child: Text(k, style: T.small.ink2)), Text(v, style: T.small)]));
    return Shell(active: 'Devices', title: '${d.id} · ${d.field}', subtitle: '${d.farmer} · ${d.district} · Last reading ${d.last.toLowerCase()}', children: [
      Row(children: [StatusChip(d.status), hgap(12), Text('Firmware ${d.firmware}${r?.rssi == null ? '' : ' · Wi-Fi ${r!.rssi} dBm'}', style: T.small.ink2)]),
      gap(20),
      if (r == null)
        Panel(child: Text(admin.readings == null ? 'The device database is not connected. Set RTDB_URL and DUMMY_DEVICE=false.' : 'This device has not sent a reading yet.', style: T.small.ink2))
      else ...[
        if (r.fault) ...[Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: C.dangerBg, borderRadius: BorderRadius.circular(12)), child: Text('The moisture sensor has a problem. The device paused watering.', style: T.small.c(C.dangerFg))), gap(16)],
        Cols(space: 12, [
          for (final (i, l, v) in [(Ic.droplet, 'Soil moisture', _val(r.moisture, '%')), (Ic.ph, 'Soil pH', _val(r.ph, '', 1)), (Ic.thermometer, 'Soil temp.', _val(r.soilTemp, '°C')), (Ic.thermometer, 'Air temp.', _val(r.airTemp, '°C')), (Ic.humidity, 'Humidity', _val(r.humidity, '%'))])
            Panel(pad: 16, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Row(children: [AppIcon(i, size: 19, color: C.teal), hgap(8), Expanded(child: Text(l, style: T.caption.ink2))]), gap(12), Text(v, style: T.h1)])),
        ]),
        gap(20),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const PanelTitle('Pump today', 'Automatic rules run on the device'),
            line('Pump', r.pump ? 'Running' : 'Off'),
            line('Runs today', '${r.runs}'),
            line('Water today', _val(r.litres, ' L')),
          ]),
        ),
      ],
    ]);
  }
}

/// A08: the certificate the officer sent.
class CertificatePhoto extends StatefulWidget {
  const CertificatePhoto(this.a, {super.key});
  final Application a;
  @override
  State<CertificatePhoto> createState() => _CertificatePhotoState();
}

class _CertificatePhotoState extends State<CertificatePhoto> {
  late final Future<Uint8List>? _photo = widget.a.hasCertificate ? admin.remote!.certificate(widget.a.uid) : null;
  @override
  Widget build(BuildContext context) => Container(
        height: 224,
        alignment: Alignment.center,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(16), border: Border.all(color: C.line)),
        child: _photo == null
            ? Text(widget.a.sample ? 'Sample account without a certificate' : 'No certificate was sent', style: T.small.ink2)
            : FutureBuilder(
                future: _photo,
                builder: (_, s) => s.hasData ? InteractiveViewer(child: Image.memory(s.data!, fit: BoxFit.contain, width: double.infinity, semanticLabel: 'Certificate')) : Text(s.hasError ? 'The certificate could not be loaded' : 'Loading…', style: T.small.ink2),
              ),
      );
}

class LiveRevenue extends StatelessWidget {
  LiveRevenue({super.key});
  @override
  Widget build(BuildContext context) {
    int sum(String plan) => _paid.where((p) => p.plan == plan).fold(0, (a, p) => a + p.amount);
    final total = _paid.fold(0, (a, p) => a + p.amount);
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const PanelTitle('Revenue by plan', 'Paid this month. Booking fees are not collected yet.'),
        for (final (n, _) in _plans) if (n != 'Free') Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(children: [Expanded(child: Text(n, style: T.small.ink2)), Text(lkr(sum(n)), style: T.small.w(FontWeight.w700))])),
        Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Row(children: [Expanded(child: Text('Total', style: T.small.ink2)), Text(lkr(total), style: T.small.w(FontWeight.w700))])),
      ]),
    );
  }
}
