import 'package:flutter/material.dart';
import '../kit/chart.dart';
import '../kit/kit.dart';
import '../services/app_state.dart';

/// F19–F28: home, live monitoring, watering and device.
final Map<String, WidgetBuilder> homeScreens = {
  'F19': (c) => app.hasDevice ? _home(c) : _homeNoDevice(c),
  'F20': _homeNoDevice,
  'F21': (_) => _Live(),
  'F22': _pumpHistory,
  'F23': (_) => _Watering(),
  'F24': (_) => _Watering(ask: true),
  'F25': (_) => _PumpRunning(),
  'F26': (_) => _Device(),
  'F26B': (_) => _Device(askRemove: true),
  'F27': (_) => _Device(fault: true),
  'F28': _offline,
};

const _fieldTitle = 'Field 1 · Potato plot';

Widget _header(BuildContext context) => LargeTitle(
      'Good morning, ${app.firstName}',
      right: Transform.translate(offset: const Offset(8, 0), child: IconAction(Ic.bell, 'Notifications', badge: app.notificationsRead ? null : '3', onTap: () => open(context, 'F57'))),
      child: Row(children: [
        const LogoMark(size: 28),
        hgap(8),
        Expanded(child: Text('Thursday, 22 October', style: T.sub.ink2)),
        Transform.translate(offset: const Offset(8, 0), child: TextAction('Field 1', style: T.sub, icon: Ic.chevron, onTap: () => pickField(context))),
      ]),
    );

Future<void> pickField(BuildContext context) async {
  final f = await pick(context, 'Choose a field', ['Field 1', 'Home garden']);
  if (f == 'Home garden' && context.mounted) open(context, 'F28');
}

class _Sensor extends StatelessWidget {
  const _Sensor(this.icon, this.label, this.value, [this.status, this.tone = Tone.good]);
  final Ic icon;
  final String label, value;
  final String? status;
  final Tone tone;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        constraints: const BoxConstraints(minHeight: 78),
        decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [AppIcon(icon, size: 18, color: C.teal), hgap(8), Flexible(child: Text(label, style: T.foot.ink2, maxLines: 1, overflow: TextOverflow.ellipsis))]),
          gap(8),
          Row(children: [Expanded(child: Text(value, style: T.title2)), if (status != null) Status(tone, status!)]),
        ]),
      );
}

class _Tiles extends StatelessWidget {
  const _Tiles({this.noDevice = false});
  final bool noDevice;
  static const _tiles = [(Ic.seedling, 'Right Crop', Tile.green, 'F29', false), (Ic.droplet, 'Smart Watering', Tile.teal, 'F23', true), (Ic.grid, 'Live Monitoring', Tile.forest, 'F21', true), (Ic.camera, 'Leaf Doctor', Tile.lime, 'F46', false)];
  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: spaced([
            for (final (icon, title, tone, to, needs) in _tiles)
              Expanded(
                child: Tap(
                  onTap: () => noDevice && needs ? toast(context, '$title: Needs a device') : (to == 'F21' ? open(context, to) : reset(context, to)),
                  child: Opacity(
                    opacity: noDevice && needs ? .5 : 1,
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 112),
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                      decoration: BoxDecoration(color: C.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: C.line)),
                      child: Stack(children: [
                        if (noDevice && needs) const Positioned(right: 4, top: 0, child: AppIcon(Ic.lock, size: 14, stroke: 2.2)),
                        Center(
                          child: Column(mainAxisSize: MainAxisSize.min, children: [
                            IconTile(icon, tone: tone, size: 44),
                            gap(8),
                            Text(title, style: T.caption, textAlign: TextAlign.center),
                            if (noDevice && needs) Text('Needs a device', style: T.caption, textAlign: TextAlign.center),
                          ]),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
          ], 8),
        ),
      );
}

Widget _home(BuildContext context) {
  final r = app.device.reading;
  final low = r.moisture < r.target.$1;
  return AppScreen(
    nav: _header(context),
    tabBar: const AppTabBar(0),
    children: [
      AppCard(
        onTap: () => open(context, 'F21'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(_fieldTitle, style: T.title3), Text('Last updated 2 min ago', style: T.foot.ink2)])),
            Status(r.pump ? Tone.on : Tone.neutral, 'Pump ${r.pump ? 'ON' : 'OFF'} · ${r.mode == 'auto' ? 'Auto mode' : 'Manual'}', icon: r.pump ? Ic.pump : null),
          ]),
          gap(16),
          FieldPair2(_Sensor(Ic.droplet, 'Soil moisture', '${r.moisture.round()}%', low ? 'Low' : 'Good', low ? Tone.warn : Tone.good), _Sensor(Ic.ph, 'Soil pH', r.ph.toStringAsFixed(1), 'Good')),
          gap(8),
          FieldPair2(_Sensor(Ic.thermometer, 'Soil temp.', '${r.soilTemp.round()}°C'), _Sensor(Ic.thermometer, 'Air temp.', '${r.airTemp.round()}°C')),
          gap(8),
          _Sensor(Ic.humidity, 'Humidity', '${r.humidity.round()}%', r.humidity >= 75 ? 'High' : 'Good', r.humidity >= 75 ? Tone.warn : Tone.good),
        ]),
      ),
      const SectionTitle('Farm tools'),
      const _Tiles(),
      gap(24),
      Group(children: [AppRow(icon: Ic.check, title: 'Watering finished', titleStyle: T.headline, subtitle: '35 L used at 6:10 AM', onTap: () => open(context, 'F22'))]),
    ],
  );
}

/// Two tiles with an 8 px gap.
class FieldPair2 extends StatelessWidget {
  const FieldPair2(this.a, this.b, {super.key});
  final Widget a, b;
  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), hgap(8), Expanded(child: b)]);
}

Widget _homeNoDevice(BuildContext context) => AppScreen(nav: _header(context), tabBar: const AppTabBar(0), children: [
      AppCard(
        pad: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Center(child: Container(width: 64, height: 64, alignment: Alignment.center, decoration: const BoxDecoration(color: C.tint, shape: BoxShape.circle), child: const AppIcon(Ic.wifi, size: 32))),
          gap(16),
          Text('No device connected', style: T.title3, textAlign: TextAlign.center),
          gap(8),
          Text('Add a soil report to get crop advice, or connect a device for live readings.', style: T.sub.ink2, textAlign: TextAlign.center),
          gap(24),
          Button('Add a soil report', icon: Ic.report, onTap: () => open(context, 'F30')),
          gap(12),
          Button('Get a device', kind: Btn.secondary, icon: Ic.wifi, onTap: () => open(context, 'F15')),
        ]),
      ),
      const SectionTitle('Farm tools'),
      const _Tiles(noDevice: true),
      gap(16),
      Note('Upload a new report after each harvest.', title: 'Your ${app.plan == 'Smart Farm' ? 'Soil Report' : app.plan} plan is active'),
    ]);

class _Live extends StatefulWidget {
  const _Live();
  @override
  State<_Live> createState() => _LiveState();
}

class _LiveState extends State<_Live> {
  int _range = 0;
  static const _series = [
    [54.0, 51.0, 47.0, 42.0, 39.0, 55.0, 50.0, 46.0],
    [48.0, 44.0, 52.0, 47.0, 58.0, 51.0],
    [45.0, 57.0, 43.0, 55.0, 49.0, 41.0, 58.0, 50.0],
  ];
  static const _labels = [
    ['12 AM', '12 PM', 'Now'],
    ['16 Oct', '19 Oct', 'Now'],
    ['22 Sep', '7 Oct', 'Now'],
  ];
  @override
  Widget build(BuildContext context) {
    final r = app.device.reading;
    Widget small(String l, String v, List<double> a, double min, double max) => AppCard(
        pad: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(l, style: T.caption.ink2), Text(v, style: T.title3), gap(4), MiniChart(a, min: min, max: max, height: 40)]));
    Widget stat(String l, String v, [bool link = false]) => Expanded(
        child: Tap(
            onTap: link ? () => open(context, 'F22') : null,
            child: ForestCard(pad: 12, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(l, style: T.caption.c(white80)), gap(4), FittedBox(child: Text(v, style: T.title3.c(C.lime)))]))));
    return AppScreen(
      nav: NavBar(title: 'Live monitoring', side: 104, right: Padding(padding: const EdgeInsets.only(right: 8), child: app.device.online ? const Status(Tone.good, 'Online') : const Status(Tone.warn, 'Offline', icon: Ic.wifiOff))),
      children: [
        Align(alignment: Alignment.centerLeft, child: Transform.translate(offset: const Offset(-8, 0), child: TextAction(_fieldTitle, icon: Ic.chevron, onTap: () => pickField(context)))),
        gap(4),
        Segmented(const ['24 hours', '7 days', '30 days'], _range, onChanged: (i) => setState(() => _range = i)),
        gap(12),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Soil moisture', style: T.title3), Text('Target ${r.target.$1}–${r.target.$2}%', style: T.foot.ink2)])),
              Text('${r.moisture.round()}%', style: T.title1),
            ]),
            gap(8),
            MiniChart([..._series[_range], r.moisture], min: 20, max: 75, band: (r.target.$1.toDouble(), r.target.$2.toDouble()), height: 140),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [for (final l in _labels[_range]) Text(l, style: T.caption.ink2)]),
          ]),
        ),
        gap(12),
        FieldPair2(small('Soil pH', r.ph.toStringAsFixed(1), const [6.3, 6.4, 6.4, 6.4], 5.8, 6.8), small('Soil temp.', '${r.soilTemp.round()}°C', const [19, 20, 22, 21], 15, 26)),
        gap(8),
        FieldPair2(small('Air temp.', '${r.airTemp.round()}°C', const [20, 22, 25, 24], 15, 30), small('Humidity', '${r.humidity.round()}%', const [82, 76, 74, 78], 60, 95)),
        gap(12),
        Row(children: [stat('Water today', '${r.litresToday.round()} L'), hgap(8), stat('This week', '${123 + r.litresToday.round()} L', true), hgap(8), stat('Pump runs', '${r.pumpRuns} today', true)]),
      ],
    );
  }
}

Widget _pumpHistory(BuildContext context) {
  const days = [
    ('Today · Thursday, 22 October', '6:00–6:10 AM', '10 min', '35 L', false),
    ('Yesterday · Wednesday, 21 October', '6:04–6:12 AM', '8 min', '30 L', false),
    ('Tuesday, 20 October', '6:10–6:18 AM', '8 min', '28 L', false),
    ('Monday, 19 October', '7:15–7:20 PM', '5 min', '18 L', true),
    ('Sunday, 18 October', '6:02–6:16 AM', '14 min', '47 L', false),
  ];
  return AppScreen(
    nav: NavBar(title: 'Pump history', right: IconAction(Ic.calendar, 'Choose dates', onTap: () => pick(context, 'Choose dates', ['This week', 'Last week', 'This month']))),
    children: [
      ForestCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Water used this week', style: T.foot.c(white80)),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [Expanded(child: Text('158 L', style: T.large.c(C.lime))), Text('5 pump runs', style: T.sub.c(C.white))]),
        ]),
      ),
      for (final (day, time, min, litres, manual) in days) ...[
        gap(24),
        Group(header: day, children: [
          AppRow(
            icon: manual ? Ic.user : Ic.droplet,
            tile: Tile.teal,
            title: time,
            titleStyle: T.headline,
            subtitle: manual ? 'Manual' : 'Soil below target',
            chevron: false,
            value: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text(litres, style: T.headline), Text(min, style: T.foot.ink2)]),
          ),
        ]),
      ],
    ],
  );
}

class _Watering extends StatefulWidget {
  const _Watering({this.ask = false});
  final bool ask;
  @override
  State<_Watering> createState() => _WateringState();
}

class _WateringState extends State<_Watering> {
  String _crop = 'Potato';
  RangeValues? _drag;

  @override
  void initState() {
    super.initState();
    if (widget.ask) WidgetsBinding.instance.addPostFrameCallback((_) => _ask());
  }

  Future<void> _ask() async {
    final yes = await confirm(context, icon: Ic.pump, title: 'Turn the pump on for 10 minutes?', message: _fieldTitle, cancel: 'Cancel', ok: 'Start');
    if (!yes || !mounted) return;
    app.device.waterNow();
    if (app.device.reading.pump) {
      open(context, 'F25');
    } else {
      toast(context, 'The pump did not start. It may be resting or offline.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = app.device.reading;
    if (!app.hasDevice) {
      return AppScreen(nav: const LargeTitle('Smart watering'), tabBar: const AppTabBar(2), center: true, children: [
        const Hero2(Ic.lock, 'Needs a device', tone: Tone.info, text: 'Connect an AgriNex device to water your field automatically.'),
        gap(24),
        Button('Get a device', icon: Ic.wifi, onTap: () => open(context, 'F15')),
      ]);
    }
    final v = _drag ?? RangeValues(r.target.$1.toDouble(), r.target.$2.toDouble());
    return AppScreen(nav: const LargeTitle('Smart watering'), tabBar: const AppTabBar(2), children: [
      Group(children: [AppRow(title: 'Auto mode', titleStyle: T.headline, subtitle: 'Device waters when soil is dry', trailing: Toggle(r.mode == 'auto', label: 'Auto mode', onChanged: app.device.setAuto))]),
      gap(16),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Crop', style: T.foot),
          gap(8),
          Tap(
            onTap: () async {
              const targets = {'Potato': (40, 60), 'Green gram': (35, 55), 'Maize': (45, 65), 'Cabbage': (55, 70), 'Carrot': (45, 65)};
              final c = await pick(context, 'Crop', targets.keys.toList());
              if (c == null) return;
              setState(() => _crop = c);
              app.device.setTarget(targets[c]!.$1, targets[c]!.$2);
            },
            child: Container(
              height: 52,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: C.fieldLine)),
              child: Row(children: [const AppIcon(Ic.seedling, size: 20, color: C.mid), hgap(8), Expanded(child: Text(_crop, style: T.body)), const AppIcon(Ic.chevron, size: 18)]),
            ),
          ),
          gap(24),
          Row(children: [Expanded(child: Text('Moisture target', style: T.headline)), Text('${v.start.round()}–${v.end.round()}%', style: T.headline)]),
          gap(4),
          SliderTheme(
            data: SliderThemeData(
              trackHeight: 8,
              activeTrackColor: C.forest,
              inactiveTrackColor: C.line,
              overlayShape: SliderComponentShape.noOverlay,
              rangeThumbShape: const _Thumb(),
              rangeTrackShape: const RoundedRectRangeSliderTrackShape(),
            ),
            child: SizedBox(
              height: 40,
              child: RangeSlider(
                values: v,
                max: 100,
                divisions: 100,
                semanticFormatterCallback: (x) => '${x.round()}%',
                onChanged: (x) {
                  // Keep a gap so the pump does not switch on and off all the time.
                  if (x.end - x.start >= 5) setState(() => _drag = x);
                },
                onChangeEnd: (x) {
                  app.device.setTarget(v.start.round(), v.end.round());
                  setState(() => _drag = null);
                },
              ),
            ),
          ),
          SizedBox(
            height: 18,
            child: Stack(fit: StackFit.expand, children: [
              for (final x in [if (v.start > 10) 0.0, v.start, v.end, if (v.end < 88) 100.0]) Align(alignment: Alignment(x / 50 - 1, 0), child: Text('${x.round()}%', style: T.caption.ink2)),
            ]),
          ),
          gap(16),
          Container(height: 1, color: C.line),
          gap(16),
          Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Maximum pump run time', style: T.headline), Text('Stops even if soil is still dry', style: T.foot.ink2)])),
            hgap(12),
            Pill('20 minutes', radius: 12, onTap: () => toast(context, 'The device never runs the pump for more than 20 minutes.')),
          ]),
        ]),
      ),
      gap(24),
      Button(r.pump ? 'See pump running' : 'Water now', icon: Ic.droplet, onTap: r.pump ? () => open(context, 'F25') : _ask),
      gap(12),
      Button('Stop pump', kind: Btn.destructive, icon: Ic.close, onTap: () {
        app.device.stop();
        toast(context, 'Pump is off. Turn on Auto mode to water again.');
      }),
      gap(24),
      const Note('Watering rules run on your device, so it keeps working even without internet.', title: 'Works without internet'),
    ]);
  }
}

class _Thumb extends RangeSliderThumbShape {
  const _Thumb();
  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) => const Size(32, 32);
  @override
  void paint(PaintingContext context, Offset center, {required Animation<double> activationAnimation, required Animation<double> enableAnimation, bool isDiscrete = false, bool isEnabled = false, bool? isOnTop, required SliderThemeData sliderTheme, TextDirection? textDirection, Thumb? thumb, bool? isPressed}) {
    context.canvas
      ..drawCircle(center + const Offset(0, 3), 16, Paint()..color = const Color(0x2E000000)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4))
      ..drawCircle(center, 16, Paint()..color = C.white);
  }
}

class _PumpRunning extends StatefulWidget {
  const _PumpRunning();
  @override
  State<_PumpRunning> createState() => _PumpRunningState();
}

class _PumpRunningState extends State<_PumpRunning> {
  @override
  Widget build(BuildContext context) {
    final d = app.device;
    final on = d.reading.pump;
    final left = d.left;
    final now = d.reading.moisture;
    String two(int n) => n.toString().padLeft(2, '0');
    return AppScreen(
      nav: const NavBar(title: 'Watering now'),
      crossCenter: true,
      pinned: [
        on
            ? Button('Stop pump', kind: Btn.destructive, icon: Ic.close, onTap: () {
                d.stop();
                goBack(context);
              })
            : Button('Back to Smart watering', onTap: () => reset(context, 'F23')),
      ],
      children: [
        gap(16),
        SizedBox(
          width: 224,
          height: 224,
          child: Stack(alignment: Alignment.center, children: [
            Positioned.fill(child: Padding(padding: const EdgeInsets.all(6), child: CircularProgressIndicator(value: on ? left.inSeconds / 600 : 0, strokeWidth: 12, color: C.forest, backgroundColor: C.line))),
            Column(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 48, height: 48, alignment: Alignment.center, decoration: const BoxDecoration(color: C.forest, shape: BoxShape.circle), child: const AppIcon(Ic.pump, size: 26, color: C.lime)),
              gap(12),
              Text(on ? '${two(left.inMinutes)}:${two(left.inSeconds % 60)}' : '00:00', style: T.large.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
              Text('minutes left', style: T.foot.ink2),
            ]),
          ]),
        ),
        gap(24),
        on ? const Status(Tone.on, 'Pump ON', icon: Ic.pump) : const Status(Tone.neutral, 'Pump OFF'),
        gap(12),
        Text(_fieldTitle, style: T.title3),
        gap(4),
        Text('${d.litresThisRun.toStringAsFixed(d.litresThisRun < 10 ? 1 : 0)} L used so far', style: T.sub.ink2),
        gap(24),
        AppCard(
          child: Column(children: [
            Row(children: [Expanded(child: Text('Soil moisture', style: T.sub.ink2)), Text('${d.startMoisture.round()}% → ${now.round()}%', style: T.headline)]),
            gap(12),
            Bar(now / 100),
          ]),
        ),
        gap(16),
        Text('Watering continues if your phone goes offline.', style: T.foot.ink2),
      ],
    );
  }
}

class _Device extends StatefulWidget {
  const _Device({this.fault = false, this.askRemove = false});
  final bool fault, askRemove;
  @override
  State<_Device> createState() => _DeviceState();
}

class _DeviceState extends State<_Device> {
  static const _sensors = [(Ic.droplet, 'Soil moisture'), (Ic.ph, 'Soil pH'), (Ic.thermometer, 'Soil temperature'), (Ic.thermometer, 'Air temperature'), (Ic.humidity, 'Air humidity'), (Ic.pump, 'Pump control')];
  @override
  void initState() {
    super.initState();
    if (widget.askRemove) WidgetsBinding.instance.addPostFrameCallback((_) => _remove());
  }

  Future<void> _remove() async {
    final yes = await confirm(context, title: 'Remove this device?', message: 'Field 1 will stop sending live readings and automatic watering will stop.', cancel: 'Cancel', ok: 'Remove', destructive: true);
    if (!yes || !mounted) return;
    app.device.stop();
    app.update(() {
      app.hasDevice = false;
      app.useReport = true;
    });
    swap(context, 'F59');
  }

  @override
  Widget build(BuildContext context) {
    final fault = widget.fault || app.device.reading.fault;
    Widget info(String l, String v) => Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(l, style: T.foot.c(white80)), Text(v, style: T.headline.c(C.white))]));
    return AppScreen(
      nav: NavBar(title: 'Device details', right: IconAction(Ic.settings, 'Device settings', onTap: () => pick(context, 'Device settings', ['Rename device', 'Change Wi-Fi']).then((v) {
            if (v == 'Change Wi-Fi' && context.mounted) open(context, 'F16');
            if (v == 'Rename device' && context.mounted) open(context, 'F17');
          }))),
      children: [
        ForestCard(
          child: Column(children: [
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(width: 48, height: 48, alignment: Alignment.center, decoration: BoxDecoration(color: const Color(0x1AFFFFFF), borderRadius: BorderRadius.circular(12)), child: const AppIcon(Ic.wifi, size: 26, color: C.lime)),
              hgap(12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Field 1 Device', style: T.title3.c(C.white)), Text('ESP32 · AGX-2041', style: T.foot.c(white80))])),
              fault ? const Status(Tone.warn, 'Sensor fault') : const Status(Tone.good, 'Online'),
            ]),
            gap(16),
            Container(height: 1, color: const Color(0x26FFFFFF)),
            gap(16),
            Row(children: [info('Wi-Fi signal', 'Strong'), info('Last sync', '2 min ago')]),
          ]),
        ),
        if (fault) ...[
          gap(16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: const Color(0xFFFDF0EF), borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xFFF3C9C6))),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const AppIcon(Ic.alert, size: 22, color: C.dangerFg),
              hgap(12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Soil moisture: no reading', style: T.headline.c(C.dangerFg)), gap(4), Text('Watering paused for safety. Check the moisture probe cable.', style: T.sub)])),
            ]),
          ),
        ],
        gap(24),
        Group(header: 'Sensor health', children: [
          for (var i = 0; i < _sensors.length; i++)
            AppRow(icon: _sensors[i].$1, tile: fault && i == 0 ? Tile.danger : Tile.teal, title: _sensors[i].$2, trailing: fault && i == 0 ? const Status(Tone.danger, 'No reading') : const Status(Tone.good, 'OK')),
        ]),
        gap(24),
        const Group(children: [KV('Firmware version', 'v1.8.4 · Up to date')]),
        gap(24),
        if (fault) ...[Button('Run sensor test', icon: Ic.settings, onTap: () => swap(context, 'F26')), gap(12)],
        Button('Recalibrate sensors', kind: Btn.secondary, onTap: () => toast(context, 'Put the probe in dry air, then in water. The device saves both readings.')),
        gap(12),
        Button('Remove device', kind: Btn.destructive, onTap: _remove),
      ],
    );
  }
}

Widget _offline(BuildContext context) => AppScreen(nav: const NavBar(title: 'Device status'), children: [
      AppCard(
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const IconTile(Ic.wifiOff, tone: Tile.warn, size: 48),
          hgap(12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Status(Tone.warn, 'Offline', icon: Ic.wifiOff),
              gap(8),
              Text('Garden device is offline since 9:40 AM', style: T.title3),
              gap(4),
              Text('Home garden · 0.2 acre. Live readings are not available.', style: T.sub.ink2),
            ]),
          ),
        ]),
      ),
      gap(16),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Try these steps', style: T.title3),
          gap(16),
          const NumberTip(1, 'Check device power', text: 'Make sure the green light is on.'),
          gap(16),
          const NumberTip(2, 'Check Wi-Fi', text: 'Restart the farm router if needed.'),
          gap(16),
          const NumberTip(3, 'Move the router closer', text: 'Keep it away from metal walls.'),
        ]),
      ),
      gap(16),
      Button('Check connection', icon: Ic.wifi, onTap: () => open(context, 'F26')),
      gap(24),
      const Note('Watering rules run on the device. They keep working while it is offline.', title: 'Automatic watering continues'),
      gap(16),
      LinkLine('Need help?', 'Call AgriNex support', onTap: () => open(context, 'F65')),
    ]);
