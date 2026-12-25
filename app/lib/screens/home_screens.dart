import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../kit/chart.dart';
import '../kit/kit.dart';
import '../services/account.dart' show dayName;
import '../services/app_state.dart';
import '../services/models.dart';
import 'live_parts.dart' show ActionButton;
import 'setup_screens.dart' show addDevice;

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

String get _fieldTitle => app.fieldTitle;

/// "morning". The design always shows the morning.
String partOfDay(DateTime t, {bool sample = false}) => sample || t.hour < 12 ? 'morning' : t.hour < 17 ? 'afternoon' : 'evening';

/// "2 min ago". The dummy device keeps the text from the design.
String lastSeenText() {
  final d = app.device, t = d.lastSeen;
  if (d.isDummy) return '2 min ago';
  if (t == null) return d.loading ? 'connecting…' : 'no data yet';
  final m = DateTime.now().difference(t).inMinutes;
  return m < 1 ? 'just now' : m < 60 ? '$m min ago' : m < 1440 ? '${m ~/ 60} h ago' : '${m ~/ 1440} days ago';
}

const _weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
String clockText(DateTime t) => '${(t.hour + 11) % 12 + 1}:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'AM' : 'PM'}';

/// Sends a command and tells the farmer when it did not work.
Future<bool> tell(BuildContext context, Future<CommandResult> command, {String? done}) async {
  final d = app.device;
  final r = await command;
  if (!context.mounted) return r == CommandResult.done;
  if (r == CommandResult.done && done != null) toast(context, done);
  if (r == CommandResult.noAnswer) toast(context, 'The device did not answer. Check its power and internet.');
  if (r == CommandResult.refused) {
    toast(context, d.reading.fault ? 'The pump did not start. The moisture probe has a problem.' : d.resting ? 'The pump is resting after a long run. Try again in 10 minutes.' : 'The pump did not start.');
  }
  return r == CommandResult.done;
}

Widget _header(BuildContext context) => LargeTitle(
      'Good ${partOfDay(app.now(), sample: app.sampleTime)}, ${app.firstName}',
      right: Transform.translate(offset: const Offset(8, 0), child: IconAction(Ic.bell, 'Notifications', badge: app.newNotices == 0 ? null : '${app.newNotices}', onTap: () => open(context, 'F57'))),
      child: Row(children: [
        const LogoMark(size: 28),
        hgap(8),
        Expanded(child: Text(dayName(app.now()), style: T.sub.ink2)),
        Transform.translate(offset: const Offset(8, 0), child: TextAction(app.fieldShort, style: T.sub, icon: Ic.chevron, onTap: () => pickField(context))),
      ]),
    );

Future<void> pickField(BuildContext context) async {
  final f = await pick(context, 'Choose a field', [app.fieldShort, if (app.demo) 'Home garden']);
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

/// The words of F67. [retry] runs while the button waits.
List<Widget> noInternet(Future<void> Function() retry) => [
      const Hero2(Ic.wifiOff, 'No internet', tone: Tone.warn, text: 'Check your connection and try again. Automatic watering still works on your device.'),
      gap(24),
      ActionButton('Try again', run: retry),
    ];

Widget _home(BuildContext context) {
  final r = app.device.reading;
  final d = app.device;
  if (d.noInternet) return AppScreen(nav: _header(context), tabBar: const AppTabBar(0), center: true, children: noInternet(d.refresh));
  final low = r.moisture < r.target.$1;
  final noPh = r.ph.isNaN, noProbe = r.fault || r.moisture.isNaN;
  (String?, Tone) state(bool missing, bool bad, String badWord) => missing ? (d.loading ? null : 'No reading', Tone.danger) : (bad ? badWord : 'Good', bad ? Tone.warn : Tone.good);
  final (soilWord, soilTone) = state(noProbe, low, 'Low');
  final (phWord, phTone) = state(noPh, r.ph < 5 || r.ph > 7.5, 'Check');
  final (humWord, humTone) = state(r.humidity.isNaN, r.humidity >= 75, 'High');
  return AppScreen(
    nav: _header(context),
    tabBar: const AppTabBar(0),
    children: [
      AppCard(
        onTap: () => open(context, !d.online && !d.loading ? 'F28' : r.fault ? 'F27' : 'F21'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(_fieldTitle, style: T.title3), Text('Last updated ${lastSeenText()}', style: T.foot.ink2)])),
            if (!d.online && !d.loading) const Status(Tone.warn, 'Offline', icon: Ic.wifiOff) else if (!d.loading) Status(r.pump ? Tone.on : Tone.neutral, 'Pump ${r.pump ? 'ON' : 'OFF'} · ${r.mode == 'auto' ? 'Auto mode' : 'Manual'}', icon: r.pump ? Ic.pump : null),
          ]),
          gap(16),
          FieldPair2(_Sensor(Ic.droplet, 'Soil moisture', show(r.moisture, unit: '%'), soilWord, soilTone), _Sensor(Ic.ph, 'Soil pH', show(r.ph, digits: 1), phWord, phTone)),
          gap(8),
          FieldPair2(_Sensor(Ic.thermometer, 'Soil temp.', show(r.soilTemp, unit: '°C')), _Sensor(Ic.thermometer, 'Air temp.', show(r.airTemp, unit: '°C'))),
          gap(8),
          _Sensor(Ic.humidity, 'Humidity', show(r.humidity, unit: '%'), humWord, humTone),
        ]),
      ),
      const SectionTitle('Farm tools'),
      const _Tiles(),
      gap(24),
      Group(children: [
        d.isDummy
            ? AppRow(icon: Ic.check, title: 'Watering finished', titleStyle: T.headline, subtitle: '35 L used at 6:10 AM', onTap: () => open(context, 'F22'))
            : AppRow(icon: r.pumpRuns > 0 ? Ic.check : Ic.droplet, title: r.pumpRuns > 0 ? 'Watered today' : 'No watering yet today', titleStyle: T.headline, subtitle: r.pumpRuns > 0 ? '${r.litresToday.round()} L used · ${r.pumpRuns} pump ${r.pumpRuns == 1 ? 'run' : 'runs'}' : 'The pump starts when the soil is dry', onTap: () => open(context, 'F22')),
      ]),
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
          Button('Get a device', kind: Btn.secondary, icon: Ic.wifi, onTap: () => addDevice(context)),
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
  static const _days = [1, 7, 30];
  List<HourSummary>? _past; // null = the dummy device, which uses the sample lines
  bool _loading = false, _failed = false;

  @override
  void initState() {
    super.initState();
    if (!app.device.isDummy) _load();
  }

  Future<void> _load() async {
    _past = const [];
    _loading = true;
    try {
      _past = await app.device.history(30);
    } catch (_) {
      _failed = true;
    }
    if (mounted) setState(() => _loading = false);
  }

  /// At most 24 points: the average of each part of the chosen time.
  static List<double> _line(List<HourSummary> all, int range, double Function(HourSummary) value) {
    final now = DateTime.now(), hours = _days[range] * 24, step = hours / 24;
    final parts = List.generate(24, (_) => <double>[]);
    for (final h in all) {
      final i = 23 - (now.difference(h.time).inMinutes / 60 / step).floor(), v = value(h);
      if (i >= 0 && i < 24 && !v.isNaN) parts[i].add(v);
    }
    return [for (final p in parts) if (p.isNotEmpty) p.reduce((a, b) => a + b) / p.length];
  }

  static List<String> _pastLabels(int range) {
    final now = DateTime.now(), whole = Duration(days: _days[range]);
    String text(DateTime t) => range == 0 ? clockText(t) : '${t.day} ${_months[t.month - 1].substring(0, 3)}';
    return [text(now.subtract(whole)), text(now.subtract(whole ~/ 2)), 'Now'];
  }

  @override
  Widget build(BuildContext context) {
    final r = app.device.reading;
    final past = _past;
    List<double> line(List<double> sample, double Function(HourSummary) pickValue, double now) => [...past == null ? sample : _line(past, _range, pickValue), if (!now.isNaN) now];
    final soil = past == null ? [..._series[_range], if (!r.moisture.isNaN) r.moisture] : line(const [], (h) => h.moisture, r.moisture);
    final week = past == null ? 123 + r.litresToday : r.litresToday + _litresBeforeToday(past);
    Widget small(String l, String v, List<double> a, double min, double max) => AppCard(
        pad: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(l, style: T.caption.ink2), Text(v, style: T.title3), gap(4), MiniChart(a, min: [min, ...a].reduce(math.min), max: [max, ...a].reduce(math.max), height: 40)]));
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
              Text(show(r.moisture, unit: '%'), style: T.title1),
            ]),
            gap(8),
            if (_failed) const Note('The history could not be loaded. Check your internet.', tone: NoteTone.warn, icon: Ic.alert) else if (soil.length < 2) SizedBox(height: 140, child: Center(child: Text(_loading ? 'Loading…' : 'No history yet', style: T.sub.ink2))) else MiniChart(soil, min: 20, max: 75, band: (r.target.$1.toDouble(), r.target.$2.toDouble()), height: 140),
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [for (final l in past == null ? _labels[_range] : _pastLabels(_range)) Text(l, style: T.caption.ink2)]),
          ]),
        ),
        gap(12),
        FieldPair2(small('Soil pH', show(r.ph, digits: 1), line(const [6.3, 6.4, 6.4], (h) => h.ph, r.ph), 5.8, 6.8), small('Soil temp.', show(r.soilTemp, unit: '°C'), line(const [19, 20, 22], (h) => h.soilTemp, r.soilTemp), 15, 26)),
        gap(8),
        FieldPair2(small('Air temp.', show(r.airTemp, unit: '°C'), line(const [20, 22, 25], (h) => h.airTemp, r.airTemp), 15, 30), small('Humidity', show(r.humidity, unit: '%'), line(const [82, 76, 74], (h) => h.humidity, r.humidity), 60, 95)),
        gap(12),
        Row(children: [stat('Water today', '${r.litresToday.round()} L'), hgap(8), stat('This week', '${week.round()} L', true), hgap(8), stat('Pump runs', '${r.pumpRuns} today', true)]),
      ],
    );
  }
}

/// Today's water comes from the live message, so only earlier days are added here.
double _litresBeforeToday(List<HourSummary> all) {
  final now = DateTime.now(), today = DateTime(now.year, now.month, now.day), from = today.subtract(const Duration(days: 6));
  return all.where((h) => h.time.isBefore(today) && !h.time.isBefore(from)).fold(0, (a, h) => a + h.litres);
}

class _PumpHistory extends StatefulWidget {
  const _PumpHistory();
  @override
  State<_PumpHistory> createState() => _PumpHistoryState();
}

class _PumpHistoryState extends State<_PumpHistory> {
  late Future<List<HourSummary>> _load = app.device.history(7);

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: _load,
        builder: (context, s) {
          const nav = NavBar(title: 'Pump history');
          if (s.connectionState != ConnectionState.done) return const AppScreen(nav: nav, center: true, crossCenter: true, children: [CircularProgressIndicator(color: C.forest)]);
          if (s.hasError) {
            return AppScreen(nav: nav, center: true, children: [
              const Hero2(Ic.wifiOff, 'No internet', tone: Tone.warn, text: 'Check your connection and try again. Automatic watering still works on your device.'),
              gap(24),
              Button('Try again', onTap: () => setState(() => _load = app.device.history(7))),
            ]);
          }
          final now = DateTime.now(), runs = [for (final h in s.data!) ...h.runs]..sort((a, b) => b.start.compareTo(a.start));
          final litres = _litresBeforeToday(s.data!) + app.device.reading.litresToday;
          final byDay = <DateTime, List<PumpRun>>{};
          for (final r in runs) {
            byDay.putIfAbsent(DateTime(r.start.year, r.start.month, r.start.day), () => []).add(r);
          }
          String day(DateTime d) {
            final n = DateTime(now.year, now.month, now.day).difference(d).inHours / 24;
            return '${n.round() == 0 ? 'Today · ' : n.round() == 1 ? 'Yesterday · ' : ''}${_weekdays[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]}';
          }

          return AppScreen(nav: nav, children: [
            ForestCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('Water used this week', style: T.foot.c(white80)),
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [Expanded(child: Text('${litres.round()} L', style: T.large.c(C.lime))), Text('${runs.length} pump ${runs.length == 1 ? 'run' : 'runs'}', style: T.sub.c(C.white))]),
              ]),
            ),
            if (runs.isEmpty) ...[gap(48), Text('No pump runs yet', style: T.sub.ink2, textAlign: TextAlign.center)],
            for (final MapEntry(:key, :value) in byDay.entries) ...[
              gap(24),
              Group(header: day(key), children: [
                for (final r in value)
                  AppRow(
                    icon: r.manual ? Ic.user : Ic.droplet,
                    tile: Tile.teal,
                    title: '${clockText(r.start).split(' ').first}–${clockText(r.start.add(r.length))}',
                    titleStyle: T.headline,
                    subtitle: r.manual ? 'Manual' : 'Soil below target',
                    chevron: false,
                    value: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text('${r.litres.round()} L', style: T.headline), Text(r.length.inMinutes < 1 ? '${r.length.inSeconds} s' : '${r.length.inMinutes} min', style: T.foot.ink2)]),
                  ),
              ]),
            ],
            gap(16),
            Text('A new run is listed after the hour ends.', style: T.foot.ink2, textAlign: TextAlign.center),
          ]);
        },
      );
}

Widget _pumpHistory(BuildContext context) {
  if (!app.device.isDummy) return const _PumpHistory();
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
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    if (widget.ask) WidgetsBinding.instance.addPostFrameCallback((_) => _ask());
  }

  Future<void> _ask() async {
    final yes = await confirm(context, icon: Ic.pump, title: 'Turn the pump on for 10 minutes?', message: _fieldTitle, cancel: 'Cancel', ok: 'Start');
    if (!yes || !mounted) return;
    setState(() => _sending = true);
    final ok = await tell(context, app.device.waterNow());
    if (!mounted) return;
    setState(() => _sending = false);
    if (ok) open(context, 'F25');
  }

  @override
  Widget build(BuildContext context) {
    final r = app.device.reading;
    if (!app.hasDevice) {
      return AppScreen(nav: const LargeTitle('Smart watering'), tabBar: const AppTabBar(2), center: true, children: [
        const Hero2(Ic.lock, 'Needs a device', tone: Tone.info, text: 'Connect an AgriNex device to water your field automatically.'),
        gap(24),
        Button('Get a device', icon: Ic.wifi, onTap: () => addDevice(context)),
      ]);
    }
    final v = _drag ?? RangeValues(r.target.$1.toDouble(), r.target.$2.toDouble());
    return AppScreen(nav: const LargeTitle('Smart watering'), tabBar: const AppTabBar(2), children: [
      Group(children: [AppRow(title: 'Auto mode', titleStyle: T.headline, subtitle: 'Device waters when soil is dry', trailing: Toggle(r.mode == 'auto', label: 'Auto mode', onChanged: (on) => tell(context, app.device.setAuto(on))))]),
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
              if (context.mounted) await tell(context, app.device.setTarget(targets[c]!.$1, targets[c]!.$2));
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
                  tell(context, app.device.setTarget(v.start.round(), v.end.round()));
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
      Button(_sending ? 'Asking the device…' : r.pump ? 'See pump running' : 'Water now', icon: Ic.droplet, onTap: _sending ? null : r.pump ? () => open(context, 'F25') : _ask),
      gap(12),
      Button('Stop pump', kind: Btn.destructive, icon: Ic.close, onTap: () {
        tell(context, app.device.stop(), done: 'Pump is off. Turn on Auto mode to water again.');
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
            ? Button('Stop pump', kind: Btn.destructive, icon: Ic.close, onTap: () async {
                if (await tell(context, d.stop()) && context.mounted) goBack(context);
              })
            : Button('Back to Smart watering', onTap: () => reset(context, 'F23')),
      ],
      children: [
        gap(16),
        SizedBox(
          width: 224,
          height: 224,
          child: Stack(alignment: Alignment.center, children: [
            Positioned.fill(child: Padding(padding: const EdgeInsets.all(6), child: CircularProgressIndicator(value: on ? (left.inSeconds / (d.reading.mode == 'auto' ? 1200 : 600)).clamp(0, 1).toDouble() : 0, strokeWidth: 12, color: C.forest, backgroundColor: C.line))),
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
            Row(children: [Expanded(child: Text('Soil moisture', style: T.sub.ink2)), Text('${show(d.startMoisture, unit: '%')} → ${show(now, unit: '%')}', style: T.headline)]),
            gap(12),
            Bar(now.isNaN ? 0 : now / 100),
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

  Future<void> _test() async {
    final d = app.device;
    if (d.isDummy) return swap(context, 'F26');
    // Auto again tells the device that the farmer has checked the field.
    final ok = d.reading.mode == 'auto' ? await tell(context, d.setAuto(true)) : true;
    await d.refresh();
    if (!mounted || !ok) return;
    d.reading.fault ? toast(context, 'The probe still has a problem.') : swap(context, 'F26');
  }

  Future<void> _remove() async {
    final yes = await confirm(context, title: 'Remove this device?', message: '${app.fieldShort} will stop sending live readings and automatic watering will stop.', cancel: 'Cancel', ok: 'Remove', destructive: true);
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
    final d = app.device, r = d.reading;
    final fault = r.fault || (widget.fault && d.isDummy);
    // A full run that changed nothing: the probe gives a number, but it cannot be trusted.
    final stuck = r.fault && !r.moisture.isNaN;
    final missing = [fault, r.ph.isNaN, r.soilTemp.isNaN, r.airTemp.isNaN, r.humidity.isNaN, false];
    final known = d.lastSeen != null || d.isDummy;
    final signal = d.rssi;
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
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${app.fieldShort} Device', style: T.title3.c(C.white)), Text('ESP32 · AGX-2041', style: T.foot.c(white80))])),
              fault ? const Status(Tone.warn, 'Sensor fault') : d.online ? const Status(Tone.good, 'Online') : Status(Tone.warn, d.loading ? 'Connecting' : 'Offline', icon: Ic.wifiOff),
            ]),
            gap(16),
            Container(height: 1, color: const Color(0x26FFFFFF)),
            gap(16),
            Row(children: [info('Wi-Fi signal', signal == null || !d.online ? '–' : signal > -60 ? 'Strong' : signal > -75 ? 'Good' : 'Weak'), info('Last sync', lastSeenText())]),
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
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(stuck ? 'Soil moisture does not change' : 'Soil moisture: no reading', style: T.headline.c(C.dangerFg)), gap(4), Text(stuck ? 'Watering paused for safety. Check the probe, the pipe and the water supply.' : 'Watering paused for safety. Check the moisture probe cable.', style: T.sub)])),
            ]),
          ),
        ],
        gap(24),
        Group(header: 'Sensor health', children: [
          for (var i = 0; i < _sensors.length; i++)
            AppRow(icon: _sensors[i].$1, tile: known && missing[i] ? Tile.danger : Tile.teal, title: _sensors[i].$2, trailing: !known ? const Status(Tone.neutral, 'Waiting') : missing[i] ? Status(Tone.danger, stuck && i == 0 ? 'Not changing' : 'No reading') : const Status(Tone.good, 'OK')),
        ]),
        gap(24),
        Group(children: [KV('Firmware version', d.isDummy ? '${d.firmware} · Up to date' : d.firmware)]),
        gap(24),
        if (fault) ...[Button('Run sensor test', icon: Ic.settings, onTap: _test), gap(12)],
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
              !app.device.isDummy && app.device.online ? const Status(Tone.good, 'Online') : const Status(Tone.warn, 'Offline', icon: Ic.wifiOff),
              gap(8),
              Text(app.device.isDummy ? 'Garden device is offline since 9:40 AM' : app.device.online ? '${app.fieldShort} device is online' : '${app.fieldShort} device is offline${app.device.lastSeen == null ? '' : ' since ${clockText(app.device.lastSeen!)}'}', style: T.title3),
              gap(4),
              Text(app.device.isDummy ? 'Home garden · 0.2 acre. Live readings are not available.' : app.device.online ? 'Live readings are coming in.' : 'Live readings are not available.', style: T.sub.ink2),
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
      Button('Check connection', icon: Ic.wifi, onTap: () async {
        await app.device.refresh();
        if (context.mounted) open(context, 'F26');
      }),
      gap(24),
      const Note('Watering rules run on the device. They keep working while it is offline.', title: 'Automatic watering continues'),
      gap(16),
      LinkLine('Need help?', 'Call AgriNex support', onTap: () => open(context, 'F65')),
    ]);
