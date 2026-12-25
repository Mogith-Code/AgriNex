import 'package:flutter/material.dart';
import '../kit/kit.dart';
import '../services/account.dart';
import '../services/app_state.dart';
import '../services/dummy_data.dart';
import '../services/http_visits.dart' show dayKey, visitDays;
import '../services/models.dart';
import 'home_screens.dart' show lastSeenText;
import 'analysing.dart';
import 'live_parts.dart';
import 'setup_screens.dart' show cropNames, errorText;

/// F29–F45: Right Crop, soil reports, rotation plans and officer booking.
final Map<String, WidgetBuilder> cropScreens = {
  'F29': _start,
  'F30': (_) => _Method(),
  'F31': (_) => _TypeValues(),
  'F32': _photo,
  'F33': _check,
  'F34': _analysing,
  'F35': (_) => _Results(),
  'F36': (_) => _Results(report: true),
  'F37': _detail,
  'F38': (_) => _Rotation(),
  'F39': _plans,
  'F40': _soilTest,
  'F41': (_) => _Officers(),
  'F42': (_) => LiveRefresh(child: _Book()),
  'F43': (_) => LiveRefresh(child: Builder(builder: _booked)),
  'F44': _hordi,
  'F45': _received,
};

String num1(double v) => v == v.roundToDouble() ? v.round().toString() : v.toString();

Widget _label(String t, {double top = 0}) => Padding(padding: EdgeInsets.only(top: top, bottom: 12), child: Text(t, style: T.headline));

/// Free = one advice per season. Then the app offers Soil Report.
Future<void> getAdvice(BuildContext context, {bool replace = false}) async {
  if (app.canGetAdvice) return replace ? swap(context, 'F34') : open(context, 'F34');
  await offerSoilReport(context, 'You have used your free crop advice', 'The Free plan has 1 advice per season.');
}

Future<void> offerSoilReport(BuildContext context, String title, String text) async {
  final yes = await confirm(context, title: title, message: '$text Soil Report has no limit, for ${money(planNamed('Soil Report').price)} a month.', cancel: 'Not now', ok: 'Upgrade');
  if (!yes || !context.mounted) return;
  app.update(() {
    app.chosenPlan = 'Soil Report';
    app.yearly = false;
  });
  open(context, 'F11');
}

Widget _start(BuildContext context) {
  final r = app.device.reading;
  final useReport = app.useReport || !app.hasDevice;
  return AppScreen(
    nav: const LargeTitle('Get crop advice'),
    tabBar: const AppTabBar(1),
    pinned: [
      Button('Get advice', onTap: () {
        app.update(() => app.useReport = useReport);
        getAdvice(context);
      }),
    ],
    children: [
      _label('Choose your soil data'),
      Choice(Ic.wifi, 'Use my device readings', app.hasDevice ? 'Moisture ${show(r.moisture, unit: '%')} · pH ${show(r.ph, digits: 1)} · updated ${lastSeenText()}' : 'Needs a device',
          active: !useReport, onTap: () => app.hasDevice ? app.update(() => app.useReport = false) : toast(context, 'Needs a device')),
      gap(12),
      Choice(Ic.report, 'Use a soil test report', 'Add N, P, K and other lab values', active: useReport, onTap: () {
        app.update(() => app.useReport = true);
        open(context, 'F30');
      }),
      _label('Season', top: 24),
      Segmented(const ['Yala', 'Maha'], app.season == 'Maha' ? 1 : 0, onChanged: (i) => app.update(() => app.season = i == 1 ? 'Maha' : 'Yala')),
      gap(24),
      Field('Last crop harvested', value: app.lastCrop, trailing: const AppIcon(Ic.chevron, size: 18), onTap: () async {
        final c = await pick(context, 'Last crop harvested', cropNames);
        if (c != null) app.update(() => app.lastCrop = c);
      }),
      gap(16),
      const Note('We avoid the same crop family to help break pest and disease cycles.'),
    ],
  );
}

class _Method extends StatefulWidget {
  const _Method();
  @override
  State<_Method> createState() => _MethodState();
}

class _MethodState extends State<_Method> {
  bool _photo = false;
  @override
  Widget build(BuildContext context) => AppScreen(
        nav: const NavBar(title: 'Add soil report'),
        pinned: [Button('Continue', onTap: () => !_photo ? open(context, 'F31') : app.plan == 'Free' ? offerSoilReport(context, 'Report upload is not in the Free plan', 'You can still type the values.') : open(context, 'F32'))],
        children: [
          Text('How will you add it?', style: T.title1),
          gap(8),
          Text('Choose the easiest way for you.', style: T.body.ink2),
          gap(24),
          Choice(Ic.report, 'Type the values', 'Copy N, P, K and other values from your report.', active: !_photo, onTap: () => setState(() => _photo = false)),
          gap(12),
          Choice(Ic.camera, 'Upload a photo', 'Take a clear photo. We will read the values.', active: _photo, onTap: () => setState(() => _photo = true)),
          gap(24),
          Group(children: [AppRow(icon: Ic.help, tile: Tile.teal, title: 'Need a soil test?', titleStyle: T.headline, subtitle: 'Book an officer or use the HORDI service.', onTap: () => open(context, 'F40'))]),
        ],
      );
}

/// Soil values typed by a farmer (F31) or an officer (O08), with range checks.
class SoilForm {
  SoilForm(SoilReport r) : values = {'n': num1(r.n), 'p': num1(r.p), 'k': num1(r.k), 'ph': num1(r.ph), 'ec': num1(r.ec), 'date': r.date, 'lab': r.lab};

  /// For a soil officer: nothing is filled in, so no sample value can be sent by mistake.
  SoilForm.empty(DateTime day) : values = {for (final k in _limits.keys) k: '', 'date': mediumDate(day), 'lab': 'Soil officer'};
  final Map<String, String> values;
  Map<String, String> errors = {};
  static const _limits = {'n': (0, 1000), 'p': (0, 1000), 'k': (0, 2000), 'ph': (3, 10), 'ec': (0, 20)};

  bool check() {
    errors = {
      for (final MapEntry(key: k, value: (lo, hi)) in _limits.entries)
        if (double.tryParse(values[k]!) case final v when v == null || v < lo || v > hi) k: 'Enter $lo to $hi',
      for (final k in ['date', 'lab'])
        if (values[k]!.trim().isEmpty) k: 'Please fill this in',
    };
    return errors.isEmpty;
  }

  SoilReport get report => SoilReport(n: _d('n'), p: _d('p'), k: _d('k'), ph: _d('ph'), ec: _d('ec'), date: values['date']!, lab: values['lab']!);
  double _d(String k) => double.parse(values[k]!);

  Field field(String key, String label, {String? unit, String? help}) =>
      Field(label, value: values[key]!, unit: unit, help: help, error: errors[key], number: _limits.containsKey(key), onChanged: (v) => values[key] = v);
}

class _TypeValues extends StatefulWidget {
  const _TypeValues();
  @override
  State<_TypeValues> createState() => _TypeValuesState();
}

class _TypeValuesState extends State<_TypeValues> {
  final _f = SoilForm(app.report);
  @override
  Widget build(BuildContext context) => AppScreen(
        nav: const NavBar(title: 'Type report values'),
        steps: const StepBar(1, total: 2, note: 'Enter values'),
        pinned: [
          Button('Save values', onTap: () {
            setState(() {});
            if (!_f.check()) return toast(context, 'Please check the values in red');
            app.update(() => app.report = _f.report);
            open(context, 'F33');
          }),
        ],
        children: [
          const Note('Copy each value exactly as shown on your soil report.', icon: Ic.report),
          gap(16),
          FieldPair(_f.field('n', 'Nitrogen (N)', unit: 'kg/ha', help: 'Find N or Nitrogen'), _f.field('p', 'Phosphorus (P)', unit: 'kg/ha', help: 'Find P or Phosphorus')),
          gap(16),
          FieldPair(_f.field('k', 'Potassium (K)', unit: 'kg/ha', help: 'Find K or Potassium'), _f.field('ph', 'Soil pH', help: 'Find pH value')),
          gap(16),
          FieldPair(_f.field('ec', 'EC', unit: 'dS/m', help: 'Find EC or conductivity'), _f.field('date', 'Test date', help: 'Date on the report')),
          gap(16),
          _f.field('lab', 'Lab name', help: 'Name of the lab that tested your sample'),
          gap(16),
          if (app.hasDevice) const IconText(Ic.info, 'Your device readings will add moisture and temperature data.'),
        ],
      );
}

Widget _photo(BuildContext context) {
  final r = app.report;
  final rows = [('Nitrogen (N)', '${num1(r.n)} kg/ha'), ('Phosphorus (P)', '${num1(r.p)} kg/ha'), ('Potassium (K)', '${num1(r.k)} kg/ha'), ('pH', num1(r.ph)), ('EC', '${num1(r.ec)} dS/m')];
  final found = [('N', num1(r.n)), ('P', num1(r.p)), ('K', num1(r.k)), ('pH', num1(r.ph)), ('EC', num1(r.ec)), ('Lab', r.lab)];
  void sample() => toast(context, 'Demo mode: showing a sample report. Reading real photos comes later.');
  Widget cell((String, String) c) => Expanded(
        child: Tap(
          onTap: () => open(context, 'F31'),
          child: Container(
            constraints: const BoxConstraints(minHeight: 60),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: C.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: C.line)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(c.$1, style: T.caption.ink2), Text(c.$2, style: T.headline)]),
          ),
        ),
      );
  return AppScreen(
    nav: const NavBar(title: 'Upload soil report'),
    steps: const StepBar(1, total: 2, note: 'Add a photo'),
    pinned: [Button('Confirm values', onTap: () => open(context, 'F33'))],
    children: [
      FieldPair(Button('Take photo', kind: Btn.secondary, icon: Ic.camera, onTap: sample), Button('Gallery', kind: Btn.secondary, icon: Ic.gallery, onTap: sample)),
      gap(16),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: const Color(0xFFF0EEE6), borderRadius: BorderRadius.circular(16), border: Border.all(color: C.line)),
        child: Stack(children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(color: C.white, boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 8, offset: Offset(0, 2))]),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(padding: const EdgeInsets.only(right: 96), child: Text('HORTICULTURAL CROPS RESEARCH AND DEVELOPMENT INSTITUTE', style: T.caption)),
              gap(4),
              Text('Soil Science Division · Report for ${app.name} · ${r.date}', style: T.caption.ink2),
              gap(8),
              Container(height: 1, color: C.ink2),
              gap(8),
              for (final (k, v) in rows) Row(children: [Expanded(child: Text(k, style: T.caption)), Expanded(child: Text(v, style: T.caption.w(FontWeight.w700)))]),
            ]),
          ),
          const Positioned(right: 8, top: 8, child: Status(Tone.good, 'Photo clear')),
        ]),
      ),
      gap(24),
      Text('Check the values we found', style: T.headline),
      gap(12),
      Row(children: spaced([for (final c in found.take(3)) cell(c)], 8)),
      gap(8),
      Row(children: spaced([for (final c in found.skip(3)) cell(c)], 8)),
    ],
  );
}

Widget _check(BuildContext context) {
  final r = app.report;
  return AppScreen(
    nav: const NavBar(title: 'Check and save'),
    steps: const StepBar(2, total: 2, note: 'Check and save'),
    pinned: [
      Button('Save report', onTap: () {
        app.update(() => app.useReport = true);
        getAdvice(context);
      }),
    ],
    children: [
      Text('Check that these match your report.', style: T.body.ink2),
      gap(24),
      Padding(
        padding: const EdgeInsets.only(left: 16, right: 8, bottom: 8),
        child: Row(children: [Expanded(child: Text('REPORT VALUES', style: T.foot.ink2)), TextAction('Edit', style: T.headline, onTap: () => goBack(context))]),
      ),
      Group(children: [
        KV('Nitrogen (N)', '${num1(r.n)} kg/ha'),
        KV('Phosphorus (P)', '${num1(r.p)} kg/ha'),
        KV('Potassium (K)', '${num1(r.k)} kg/ha'),
        KV('Soil pH', num1(r.ph)),
        KV('EC', '${num1(r.ec)} dS/m'),
        KV('Test date', r.date),
        KV('Lab', r.lab),
      ]),
      gap(16),
      if (app.hasDevice) const Note('We will add your device readings for moisture and temperature.'),
    ],
  );
}

Widget _analysing(BuildContext context) => Analysing(
      run: app.analyseCrops,
      next: () => app.useReport ? 'F36' : 'F35',
      child: Column(children: [
        const SizedBox(
          width: 176,
          height: 176,
          child: Stack(alignment: Alignment.center, children: [
            Positioned.fill(child: CircularProgressIndicator(strokeWidth: 4, color: C.forest)),
            SizedBox(width: 160, height: 160, child: DecoratedBox(decoration: BoxDecoration(color: C.tint, shape: BoxShape.circle), child: Center(child: AppIcon(Ic.seedling, size: 72, stroke: 1.3, color: C.mid)))),
          ]),
        ),
        gap(16),
        Text('Finding the best crops for your soil…', style: T.title1, textAlign: TextAlign.center),
        gap(12),
        Text('We are checking your soil, season and last crop.', style: T.body.ink2, textAlign: TextAlign.center),
        gap(24),
        Row(mainAxisSize: MainAxisSize.min, children: spaced([for (var i = 0; i < 3; i++) Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: i == 1 ? C.forest : C.line))], 8)),
        gap(24),
        Text('This may take a few seconds.', style: T.foot.ink2),
      ]),
    );

class _Results extends StatefulWidget {
  const _Results({this.report = false});
  final bool report;
  @override
  State<_Results> createState() => _ResultsState();
}

class _ResultsState extends State<_Results> {
  @override
  void initState() {
    super.initState();
    // Opened from a link with no saved result: ask for one.
    if (app.advice == null) WidgetsBinding.instance.addPostFrameCallback((_) => app.analyseCrops().catchError((_) {}));
  }

  @override
  Widget build(BuildContext context) {
    final a = app.advice;
    if (a == null) {
      return const AppScreen(nav: NavBar(title: 'Your best crops'), center: true, children: [Center(child: CircularProgressIndicator(color: C.forest))]);
    }
    return AppScreen(nav: const NavBar(title: 'Your best crops'), children: [
      _SoilToday(report: widget.report),
      gap(24),
      DemoTag(show: a.source != 'trained'),
      GroupLabel('Ranked for ${app.season}'),
      for (var i = 0; i < a.crops.length; i++) ...[if (i > 0) gap(12), _CropCard(i + 1, a.crops[i])],
      gap(16),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Status(Tone.danger, 'Crops to avoid'),
          gap(8),
          Text(a.avoid.join(' · '), style: T.title3),
          gap(4),
          Text(a.avoidReason, style: T.foot.ink2),
        ]),
      ),
    ]);
  }
}

class _SoilToday extends StatelessWidget {
  const _SoilToday({required this.report});
  final bool report;
  @override
  Widget build(BuildContext context) {
    final r = app.device.reading;
    final low = r.moisture < r.target.$1;
    final ph = report ? app.report.ph : r.ph;
    final items = [
      ('pH', ph.isNaN ? '–' : num1(ph), ph >= 5.5 && ph <= 7 ? 'Good' : 'Check', ph >= 5.5 && ph <= 7),
      if (report) ('Nitrogen', app.report.n < 20 ? 'Low' : 'Good', app.report.n < 20 ? 'Add needed' : 'Good', app.report.n >= 20),
      if (app.hasDevice) ('Moisture', show(r.moisture, unit: '%'), r.moisture.isNaN ? 'No reading' : low ? 'Low' : 'Good', !low && !r.moisture.isNaN),
    ];
    return ForestCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Text('Your soil today', style: T.headline.c(C.white)),
          hgap(8),
          Expanded(child: Text(report ? '${app.report.lab} report · ${app.report.date}' : 'Device ${app.deviceId} · ${lastSeenText()}', style: T.caption.c(white80), textAlign: TextAlign.right, maxLines: 1, overflow: TextOverflow.ellipsis)),
        ]),
        gap(12),
        Row(
          children: spaced([
            for (final (l, v, st, ok) in items)
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: const Color(0x1AFFFFFF), borderRadius: BorderRadius.circular(12)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(l, style: T.caption.c(white80)),
                    Text(v, style: T.title3.c(C.lime)),
                    gap(4),
                    Row(children: [AppIcon(ok ? Ic.checkCircle : Ic.alert, size: 13, stroke: 2.2, color: C.white), hgap(4), Flexible(child: Text(st, style: T.caption.c(C.white)))]),
                  ]),
                ),
              ),
          ], 8),
        ),
        if (!report) ...[gap(12), IconText(Ic.report, 'Add a soil report to include N, P, K', color: C.white, style: T.foot.c(const Color(0xE6FFFFFF)))],
      ]),
    );
  }
}

class _CropCard extends StatelessWidget {
  const _CropCard(this.rank, this.crop);
  final int rank;
  final CropResult crop;
  @override
  Widget build(BuildContext context) => Tap(
        onTap: () {
          app.openCrop = crop.name;
          open(context, 'F37');
        },
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: C.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: C.line)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Stack(children: [
                _CropPhoto(crop.name, crop.image, width: 112, height: 112),
                Positioned(left: 8, top: 8, child: Container(width: 28, height: 28, alignment: Alignment.center, decoration: const BoxDecoration(color: C.lime, shape: BoxShape.circle), child: Text('$rank', style: T.foot))),
              ]),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [Expanded(child: Text(crop.name, style: T.title3)), Text('${crop.score}%', style: T.headline.c(C.mid))]),
                    gap(8),
                    Bar(crop.score / 100),
                    gap(4),
                    Text('Soil match', style: T.caption.ink2),
                    gap(4),
                    Row(children: [Text('Why this crop?', style: T.sub), hgap(4), const AppIcon(Ic.right, size: 14, stroke: 2.4)]),
                  ]),
                ),
              ),
            ]),
            Container(height: 1, color: C.line),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Column(children: [for (final r in crop.reasons) Padding(padding: const EdgeInsets.symmetric(vertical: 2), child: Row(children: [const AppIcon(Ic.check, size: 15, stroke: 2.4, color: C.mid), hgap(8), Expanded(child: Text(r, style: T.foot))]))]),
            ),
          ]),
        ),
      );
}

/// The crop's photo, or a soft tile when the design has no photo of it.
class _CropPhoto extends StatelessWidget {
  const _CropPhoto(this.name, this.image, {required this.width, required this.height, this.radius = 0});
  final String name;
  final String? image;
  final double width, height, radius;
  @override
  Widget build(BuildContext context) => image != null
      ? Photo(image!, width: width, height: height, radius: radius, label: '$name crop')
      : Container(width: width, height: height, alignment: Alignment.center, decoration: BoxDecoration(color: C.tint, borderRadius: BorderRadius.circular(radius)), child: AppIcon(Ic.seedling, size: height * .4, color: C.mid));
}

Widget _detail(BuildContext context) {
  final d = app.services.crops.detail(app.openCrop);
  if (d == null) {
    return AppScreen(nav: NavBar(title: app.openCrop), pinned: [Button('Get crop advice', onTap: () => reset(context, 'F29'))], children: const [Note('Get crop advice first to see this crop.')]);
  }
  final match = [...?app.advice?.crops].where((c) => c.name == app.openCrop).firstOrNull;
  final image = match?.image ?? switch (app.openCrop) { 'Maize' => Img.maize, 'Beans' => Img.beans, 'Green gram' => Img.greenGram, _ => null };
  Widget fact(Ic i, String v, String l) => Expanded(
      child: AppCard(pad: const EdgeInsets.symmetric(horizontal: 4, vertical: 12), child: Column(children: [AppIcon(i, size: 22, color: C.teal), gap(4), FittedBox(child: Text(v, style: T.headline)), Text(l, style: T.caption.ink2)])));
  return AppScreen(nav: NavBar(title: app.openCrop), children: [
    Stack(children: [
      _CropPhoto(app.openCrop, image, width: double.infinity, height: 224, radius: 16),
      if (match != null) Positioned(left: 12, bottom: 12, child: Status(Tone.on, '${match.score}% match')),
    ]),
    gap(16),
    Row(children: [fact(Ic.calendar, d.days, 'Growing'), hgap(8), fact(Ic.droplet, d.water, 'Water need'), hgap(8), fact(Ic.money, d.returns, 'Expected return')]),
    const SectionTitle('Why it helps your field'),
    CheckList(d.helps),
    // Not in Figma: honest points that do not fit, from the real advice only.
    for (final w in d.watch) Padding(padding: const EdgeInsets.only(top: 12), child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const AppIcon(Ic.alert, size: 20, color: C.warn), hgap(12), Expanded(child: Text(w, style: T.body))])),
    gap(24),
    AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('Fertilizer plan · 1 acre', style: T.title3),
        gap(8),
        for (var i = 0; i < d.fertilizer.length; i++)
          Container(
            constraints: const BoxConstraints(minHeight: 44),
            decoration: i == d.fertilizer.length - 1 ? null : const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
            child: Row(children: [
              Expanded(child: Text(d.fertilizer[i].$1, style: T.sub.ink2)),
              Expanded(child: Text(d.fertilizer[i].$2, style: T.sub.semi)),
              Expanded(child: Text(d.fertilizer[i].$3, style: T.sub.semi, textAlign: TextAlign.right)),
            ]),
          ),
      ]),
    ),
    if (app.advice != null && app.advice!.source != 'demo') Padding(padding: const EdgeInsets.only(top: 12), child: Text('Amounts from the Department of Agriculture. Ask your officer to adjust them to your soil test.', style: T.foot.ink2)),
    const SectionTitle('Planting tips'),
    Text(d.tips, style: T.body.ink2),
    gap(24),
    // Not in Figma: the design has no link from a crop to its rotation plan (F38).
    Button('Make a rotation plan', kind: Btn.secondary, icon: Ic.calendar, onTap: () => open(context, 'F38')),
  ]);
}

class _Rotation extends StatefulWidget {
  const _Rotation();
  @override
  State<_Rotation> createState() => _RotationState();
}

class _RotationState extends State<_Rotation> {
  bool _targets = true;
  List<PlanSeason> get _plan => app.advice?.plan ?? app.savedPlan ?? (AppConfig.dummyCrops ? DummyData.plan : const []);
  static Ic _icon(String crop) => switch (crop) { 'Maize' => Ic.grain, 'Potato' => Ic.leaf, _ => Ic.seedling };
  @override
  Widget build(BuildContext context) {
    final plan = _plan;
    if (plan.isEmpty) {
      return AppScreen(nav: const NavBar(title: '3-season rotation'), pinned: [Button('Get crop advice', onTap: () => reset(context, 'F29'))], children: const [Note('Get crop advice first. We make the plan from it.')]);
    }
    return AppScreen(
        nav: const NavBar(title: '3-season rotation'),
        pinned: [
          Button('Save plan', onTap: () {
            if (_targets && app.hasDevice) app.device.setTarget(plan.first.target.$1, plan.first.target.$2);
            app.update(() {
              app.hasCropPlans = true;
              if (app.advice != null && app.advice!.source != 'demo') app.savedPlan = plan;
            });
            open(context, 'F39');
          }),
        ],
        children: [
          Text('A simple plan to improve soil and break disease cycles.', style: T.body.ink2),
          gap(24),
          for (var i = 0; i < plan.length; i++)
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Column(children: [
                Container(width: 44, height: 44, alignment: Alignment.center, decoration: BoxDecoration(color: i == 0 ? C.lime : C.forest, shape: BoxShape.circle), child: Text('${i + 1}', style: T.headline.c(i == 0 ? C.forest : C.white))),
                if (i < plan.length - 1) Container(width: 2, height: 64, color: C.line),
              ]),
              hgap(16),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Season ${i + 1} · ${plan[i].season}', style: T.foot.ink2), gap(4), Text(plan[i].crop, style: T.title2), gap(4), Text(plan[i].reason, style: T.sub.ink2)]),
                ),
              ),
              IconTile(_icon(plan[i].crop), size: 44),
            ]),
          Group(children: [
            AppRow(title: 'Set watering targets', titleStyle: T.headline, subtitle: app.hasDevice ? 'Use ${plan.first.crop} settings on your device' : 'Needs a device', trailing: Toggle(_targets && app.hasDevice, label: 'Set watering targets', onChanged: app.hasDevice ? (v) => setState(() => _targets = v) : null)),
          ]),
        ],
      );
  }
}

Widget _plans(BuildContext context) {
  final saved = app.savedPlan;
  final crops = [for (final p in saved ?? DummyData.plan) p.crop];
  return AppScreen(
    nav: const NavBar(title: 'My plans'),
    pinned: [Button('Create a new plan', icon: Ic.plus, onTap: () => reset(context, 'F29'))],
    children: [
      AppCard(
        selected: true,
        onTap: () => open(context, 'F38'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Field 1 · Potato plot', style: T.foot.ink2), gap(4), Text(saved == null ? 'Soil recovery plan' : '3-season rotation', style: T.title3)])),
            const Status(Tone.good, 'Active'),
          ]),
          gap(24),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (var i = 0; i < 3; i++) ...[
              SizedBox(
                width: 80,
                child: Column(children: [
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: i == 0 ? C.forest : C.white, border: i == 0 ? null : Border.all(color: C.line, width: 2)),
                    child: i == 0 ? const AppIcon(Ic.seedling, size: 20, color: C.lime) : Text('${i + 1}', style: T.headline),
                  ),
                  gap(4),
                  Text(crops[i], style: T.caption, textAlign: TextAlign.center),
                ]),
              ),
              if (i < 2) Expanded(child: Container(height: 2, margin: const EdgeInsets.only(top: 20), color: i == 0 ? C.forest : C.line)),
            ],
          ]),
          gap(16),
          Row(children: [Expanded(child: Text('Season 1 of 3', style: T.foot)), Text(saved == null ? '18% complete' : 'Just started', style: T.foot.semi)]),
          gap(8),
          Bar(saved == null ? .18 : 0),
        ]),
      ),
      if (saved == null) ...[
      gap(16),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Home garden', style: T.foot.ink2),
          gap(4),
          Text('Vegetable rotation', style: T.title3),
          gap(12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final x in ['Beans', 'Cabbage', 'Carrot']) Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), decoration: BoxDecoration(color: C.tint, borderRadius: BorderRadius.circular(14)), child: Text(x, style: T.foot)),
          ]),
          gap(16),
          const IconText(Ic.calendar, 'Starts Maha 2026', size: 15),
        ]),
      ),
      ],
    ],
  );
}

Widget _soilTest(BuildContext context) => AppScreen(nav: const NavBar(title: 'Get a soil test'), children: [
      Text('Choose how to test your soil', style: T.title1),
      gap(8),
      Text('Both options give N, P, K and pH values.', style: T.body.ink2),
      gap(24),
      AppCard(
        selected: true,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Align(alignment: Alignment.centerLeft, child: IconTile(Ic.user, tone: Tile.forest, size: 52)),
          gap(16),
          Text('Book a soil officer', style: T.title3),
          gap(8),
          Text('An officer visits your field, takes a sample and uploads the report to the app.', style: T.sub.ink2),
          gap(16),
          Button('Find an officer', onTap: () => open(context, 'F41')),
        ]),
      ),
      gap(16),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Align(alignment: Alignment.centerLeft, child: IconTile(Ic.report, tone: Tile.teal, size: 52)),
          gap(16),
          Row(children: [Expanded(child: Text('HORDI soil test', style: T.title3)), Text('Rs 290 / sample', style: T.headline.c(C.infoFg))]),
          gap(8),
          Text('Department of Agriculture service. Results take about 3 weeks.', style: T.sub.ink2),
          gap(16),
          Button('See how it works', kind: Btn.secondary, onTap: () => open(context, 'F44')),
        ]),
      ),
      // Not in Figma: the way back to a visit that was booked.
      if (app.myVisits.isNotEmpty) ...[
        gap(24),
        Group(header: 'Your visits', children: [
          for (final v in app.myVisits.take(5))
            AppRow(icon: Ic.calendar, tile: Tile.teal, title: v.officer, titleStyle: T.headline, subtitle: '${v.date}, ${v.time} · ${_visitWord(v.status)}', onTap: () {
              app.openVisit = v;
              open(context, 'F43');
            }),
        ]),
      ],
    ]);

class _Officers extends StatefulWidget {
  const _Officers();
  @override
  State<_Officers> createState() => _OfficersState();
}

class _OfficersState extends State<_Officers> {
  String _q = '';
  String? _area;
  bool _loading = app.liveVisits;
  String _error = '';

  @override
  void initState() {
    super.initState();
    if (_loading) WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      await app.loadOfficers();
    } catch (e) {
      _error = errorText(e);
    }
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const AppScreen(nav: NavBar(title: 'Soil officers'), center: true, children: [Center(child: CircularProgressIndicator(color: C.forest))]);
    if (_error.isNotEmpty) return AppScreen(nav: const NavBar(title: 'Soil officers'), center: true, children: [Hero2(Ic.wifiOff, 'Could not load the officers', tone: Tone.warn, text: _error), gap(24), Button('Try again', onTap: _load)]);
    final list = app.officers.where((o) => o.name.toLowerCase().contains(_q.toLowerCase()) && (_area == null || o.area == _area)).toList();
    Future<void> filter() async {
      final a = await pick(context, 'Area', ['All areas', ...{for (final o in app.officers) o.area}]);
      if (a != null) setState(() => _area = a == 'All areas' ? null : a);
    }

    return AppScreen(nav: const NavBar(title: 'Soil officers'), children: [
      Row(children: [Expanded(child: SearchBox('Search officer', onChanged: (v) => setState(() => _q = v))), hgap(8), IconAction(Ic.filter, 'Filters', onTap: filter)]),
      gap(12),
      Align(alignment: Alignment.centerLeft, child: Pill(_area ?? (app.liveVisits ? 'All areas' : 'Nuwara Eliya'), icon: Ic.pin, onTap: filter)),
      gap(12),
      Text(list.isEmpty ? 'No officers found. Try another name or area.' : '${list.length} ${list.length == 1 ? 'officer' : 'officers'} available${app.liveVisits ? '' : ' near you'}', style: T.foot.ink2),
      gap(12),
      for (var i = 0; i < list.length; i++) ...[if (i > 0) gap(12), _OfficerCard(list[i])],
    ]);
  }
}

class _OfficerCard extends StatelessWidget {
  const _OfficerCard(this.o);
  final Officer o;
  @override
  Widget build(BuildContext context) => AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Avatar(src: o.photo, name: o.name, size: 56),
            hgap(12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: Text(o.name, style: T.headline)), hgap(8), const Status(Tone.good, 'Active')]),
                IconText(Ic.pin, o.area, size: 14),
                Row(children: [const AppIcon(Ic.star, size: 15, color: C.warn, filled: true), hgap(4), Text(o.rating, style: T.foot.semi), Text(' (${o.reviews} reviews)', style: T.foot.ink2)]),
              ]),
            ),
          ]),
          gap(12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(12)),
            child: Text.rich(TextSpan(style: T.sub, children: [const TextSpan(text: 'Visit '), TextSpan(text: money(o.fee), style: T.sub.semi), const TextSpan(text: ' + booking '), TextSpan(text: money(bookingFee), style: T.sub.semi)])),
          ),
          gap(12),
          Container(height: 1, color: C.line),
          gap(12),
          Row(children: [
            const AppIcon(Ic.calendar, size: 15, color: C.ink2),
            hgap(4),
            Expanded(child: Text.rich(TextSpan(text: 'Next: ', style: T.foot.ink2, children: [TextSpan(text: o.next, style: T.foot.semi)]))),
            Tap(
              onTap: () {
                app.officer = o;
                app.openVisit = null;
                if (app.liveVisits) {
                  final free = _days(o).where((d) => _times(o, d).isNotEmpty).firstOrNull;
                  if (free == null) return toast(context, 'This officer has no free time in the next 30 days');
                  app.visitDay = free;
                  app.visitTime = _times(o, free).first;
                }
                open(context, 'F42');
              },
              child: Container(height: 44, alignment: Alignment.center, padding: const EdgeInsets.symmetric(horizontal: 24), decoration: BoxDecoration(color: C.tint, borderRadius: BorderRadius.circular(12)), child: Text('Book', style: T.headline)),
            ),
          ]),
        ]),
      );
}

Officer _officer() => app.officer ?? DummyData.officers.first;

/// The sample shows the 4 days of the design. Real bookings: 2 to 30 days from today.
List<DateTime> _days(Officer o) => app.liveVisits ? [...visitDays(app.now())] : [for (var d = 24; d <= 27; d++) DateTime(2026, 10, d)];
List<String> _times(Officer o, DateTime d) => [for (final t in visitTimes) if (!o.taken.contains('${dayKey(d)} $t')) t];
String _fieldText() => app.fieldName.replaceFirst(', ', ' · ');
String _visitWord(VisitStatus s) => switch (s) { VisitStatus.requested => 'Waiting for the officer', VisitStatus.accepted => 'Accepted', VisitStatus.declined => 'Declined', VisitStatus.cancelled => 'Cancelled', VisitStatus.done => 'Report ready' };

class _Book extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final o = _officer(), days = _days(o), free = _times(o, app.visitDay);
    Widget box(Widget child, bool on, double h, VoidCallback tap) => Tap(onTap: tap, child: Container(height: h, alignment: Alignment.center, decoration: BoxDecoration(color: on ? C.forest : C.white, borderRadius: BorderRadius.circular(12), border: on ? null : Border.all(color: C.line)), child: child));
    Widget day(DateTime d) {
      final on = sameDay(d, app.visitDay), text = weekDate(d).split(' ');
      return box(Column(mainAxisSize: MainAxisSize.min, children: [Text(text[0], style: T.caption.c(on ? C.white : C.ink)), Text(text[1], style: T.title3.c(on ? C.white : C.ink))]), on, 64, () {
        final t = _times(o, d);
        if (t.isEmpty) return toast(context, 'This day is fully booked');
        app.update(() {
          app.visitDay = d;
          if (!t.contains(app.visitTime)) app.visitTime = t.first;
        });
      });
    }

    return AppScreen(
      nav: NavBar(title: 'Book ${o.name.split(' ').first}'),
      pinned: [
        ActionButton('Confirm booking', run: () async {
          await app.book();
          if (context.mounted) open(context, 'F43');
        }),
      ],
      children: [
        AppCard(
          child: Row(children: [
            Avatar(src: o.photo, name: o.name, size: 56),
            hgap(12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(o.name, style: T.title3), Row(children: [Text('Soil officer · ', style: T.sub.ink2), const AppIcon(Ic.star, size: 14, color: C.warn, filled: true), Text(' ${o.rating}${o.rating == 'New' ? '' : ' rating'}', style: T.sub.ink2)])])),
          ]),
        ),
        _label(app.liveVisits ? 'Choose date · ${monthName(app.visitDay)}' : 'Choose date', top: 24),
        if (app.liveVisits)
          SizedBox(height: 64, child: ListView.separated(scrollDirection: Axis.horizontal, itemCount: days.length, separatorBuilder: (_, _) => hgap(8), itemBuilder: (_, i) => SizedBox(width: 72, child: day(days[i]))))
        else
          Row(children: spaced([for (final d in days) Expanded(child: day(d))], 8)),
        _label('Choose time', top: 24),
        Row(
          children: spaced([
            for (final t in visitTimes)
              Expanded(child: box(Text(t, style: T.sub.c(!free.contains(t) ? const Color(0xFFA9B3AB) : t == app.visitTime ? C.white : C.ink)), t == app.visitTime && free.contains(t), 44, () => free.contains(t) ? app.update(() => app.visitTime = t) : toast(context, 'This time is already booked'))),
          ], 8),
        ),
        _label('Field location', top: 24),
        MapTile(height: 120, label: '${_fieldText().split(' · ').first} · ${app.district}'),
        gap(24),
        Field('Notes for the officer', value: app.visitNotes, maxLength: 500, onChanged: (v) => app.visitNotes = v),
        gap(24),
        Group(header: 'Fees', children: [KV('Visit', money(o.fee)), KV('Booking', money(bookingFee)), TotalKV('Total', money(o.fee + bookingFee))]),
      ],
    );
  }
}

Widget _booked(BuildContext context) {
  final v = app.openVisit, o = _officer(), name = v?.officer ?? o.name, first = name.split(' ').first, fee = v?.fee ?? o.fee, s = v?.status ?? VisitStatus.accepted;
  final (icon, title, text, tone) = switch (s) {
    VisitStatus.requested => (Ic.clock, 'Booking sent', '$first will answer soon. We will send you a notification.', Tone.info),
    VisitStatus.accepted => (Ic.check, 'Booking confirmed', '$first will visit your field.', Tone.good),
    VisitStatus.declined => (Ic.calendar, '$first cannot visit', 'Please choose another officer or day.', Tone.warn),
    VisitStatus.cancelled => (Ic.calendar, 'Booking cancelled', '$first will not visit your field.', Tone.warn),
    VisitStatus.done => (Ic.report, 'Your soil report is ready', '$first sent your soil values.', Tone.good),
  };
  return AppScreen(center: true, children: [
    Hero2(icon, title, text: text, tone: tone),
    gap(24),
    Group(children: [
      KV('Officer', name),
      KV('Date', fullDate(v?.day ?? app.visitDay)),
      KV('Time', v?.time ?? app.visitTime),
      KV('Field', (v?.field ?? app.fieldName).replaceFirst(', ', ' · ')),
      KV('Visit', money(fee)),
      KV('Booking', money(bookingFee)),
      TotalKV('Total', money(fee + bookingFee)),
    ]),
    gap(24),
    if (s == VisitStatus.done) ...[
      Button('See the report', onTap: () {
        app.newReport = app.myReports.where((r) => r.officer == name).firstOrNull ?? app.newReport;
        open(context, 'F45');
      }),
      gap(8),
    ],
    if (s == VisitStatus.declined) ...[Button('Find another officer', onTap: () => swap(context, 'F41')), gap(8)],
    Button('Done', kind: s == VisitStatus.done || s == VisitStatus.declined ? Btn.secondary : Btn.primary, onTap: () => reset(context, app.hasDevice ? 'F19' : 'F20')),
    gap(8),
    if (v == null || s == VisitStatus.accepted) Button('Add to calendar', kind: Btn.text, icon: Ic.calendar, onTap: () => toast(context, 'Calendar link comes in a later phase')),
    if (v != null && (s == VisitStatus.requested || s == VisitStatus.accepted))
      ActionButton('Cancel booking', kind: Btn.destructive, run: () async {
        final yes = await confirm(context, title: 'Cancel this visit?', message: '$first will be told that you cancelled.', cancel: 'Keep it', ok: 'Cancel visit', destructive: true);
        if (yes) await app.cancelVisit();
      }),
  ]);
}

Widget _hordi(BuildContext context) {
  const steps = [
    ('Choose 5–10 spots', 'Walk across the field in a zigzag.'),
    ('Dig 15 cm deep', 'Remove leaves and collect soil from each spot.'),
    ('Mix the soil', 'Mix well and keep about 500 g.'),
    ('Label the bag', 'Write your name, field and crop.'),
    ('Take or send it', 'Deliver the sample to HORDI.'),
  ];
  return AppScreen(
    nav: const NavBar(title: 'HORDI soil test'),
    pinned: [Button('I have my report, upload it', icon: Ic.upload, onTap: () => open(context, 'F30'))],
    children: [
      ForestCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Department of Agriculture', style: T.foot.c(white80)),
          gap(4),
          Text('Rs 290 per sample', style: T.title2.c(C.white)),
          gap(4),
          Text('Results in about 3 weeks', style: T.sub.c(white80)),
        ]),
      ),
      gap(24),
      Text('How to collect your sample', style: T.title2),
      gap(16),
      for (var i = 0; i < 5; i++)
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Column(children: [
              Container(width: 36, height: 36, alignment: Alignment.center, decoration: const BoxDecoration(color: C.forest, shape: BoxShape.circle), child: Text('${i + 1}', style: T.headline.c(C.lime))),
              if (i < 4) Expanded(child: Container(width: 1, constraints: const BoxConstraints(minHeight: 24), color: C.line)),
            ]),
            hgap(12),
            Expanded(child: Padding(padding: const EdgeInsets.only(bottom: 16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(steps[i].$1, style: T.headline), Text(steps[i].$2, style: T.foot.ink2)]))),
          ]),
        ),
      gap(8),
      Group(children: [AppRow(icon: Ic.pin, tile: Tile.teal, title: 'HORDI, Gannoruwa, Peradeniya', titleStyle: T.headline, subtitle: 'Soil Science Division · 081 238 8011', chevron: false)]),
    ],
  );
}

Widget _received(BuildContext context) {
  final n = app.newReport, r = n?.values ?? app.report;
  return AppScreen(center: true, children: [
    Hero2(Ic.report, 'Your soil report from ${n?.officer ?? 'Renujaan Ravichandran'} is ready', badge: Ic.check, eyebrow: 'Report ready', text: n == null ? 'We found the best crops for Field 1 using your new soil values.' : 'Use the new soil values to find the best crops for ${n.field}.'),
    gap(24),
    AppCard(
      child: Column(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(n?.field.replaceFirst(', ', ' · ') ?? 'Field 1 · Potato plot', style: T.headline), Text(n == null ? 'Tested 19 October 2026 · Sent Tue 20 Oct' : 'Tested ${n.values.date} · Sent ${weekDate(n.at)}', style: T.foot.ink2)])),
          const Status(Tone.good, 'Complete'),
        ]),
        gap(16),
        Row(
          children: spaced([
            for (final (k, v) in [('N', r.n), ('P', r.p), ('K', r.k), ('pH', r.ph)])
              Expanded(child: Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(12)), child: Column(children: [Text(k, style: T.caption.ink2), Text(num1(v), style: T.headline)]))),
          ], 8),
        ),
      ]),
    ),
    if (n != null && n.notes.isNotEmpty) ...[gap(16), Note(n.notes, title: 'Notes from ${n.officer.split(' ').first}')],
    gap(24),
    Button('See crop advice', onTap: () async {
      app.update(() {
        app.useReport = true;
        app.report = r;
      });
      getAdvice(context, replace: true);
    }),
  ]);
}
