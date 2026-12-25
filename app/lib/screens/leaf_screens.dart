import 'package:flutter/material.dart';
import '../kit/kit.dart';
import '../services/app_state.dart';
import '../services/dummy_data.dart';
import '../services/models.dart';
import 'analysing.dart';

/// F46–F56: Leaf Doctor.
final Map<String, WidgetBuilder> leafScreens = {
  'F46': _home,
  'F47': _camera,
  'F48': _photoCheck,
  'F49': _analysing,
  'F50': _disease,
  'F51': _healthy,
  'F52': _unsure,
  'F53': _sent,
  'F54': _answer,
  'F55': (_) => _History(),
  'F56': _limit,
};

(Tone, Ic?) _scanTone(String s) => switch (s) { 'Watching' => (Tone.warn, Ic.eye), 'Expert reviewing' => (Tone.info, null), _ => (Tone.good, null) };

/// Free plan: 5 scans a month.
void _scan(BuildContext context, String next) => open(context, !app.unlimitedScans && app.freeScansUsed >= 5 ? 'F56' : next);

Future<void> _gallery(BuildContext context) async {
  if (!app.unlimitedScans && app.freeScansUsed >= 5) return open(context, 'F56');
  const samples = {'Sample 1 · brown patches': Img.late, 'Sample 2 · dark ringed spots': Img.early, 'Sample 3 · green leaf': Img.healthy};
  final s = await pick(context, 'Choose a sample leaf photo', samples.keys.toList());
  if (s == null || !context.mounted) return;
  app.update(() => app.leafImage = samples[s]!);
  open(context, 'F48');
}

class _ScanRow extends AppRow {
  _ScanRow(BuildContext context, Scan s)
      : super(
          leading: Photo(s.image, width: 48, height: 48, radius: 10, label: 'Leaf scan'),
          title: s.name,
          titleStyle: T.headline,
          subtitle: s.when,
          trailing: Status(_scanTone(s.status).$1, s.status, icon: _scanTone(s.status).$2),
          onTap: () {
            app.update(() {
              app.leafImage = s.image;
              // Show the saved answer for this scan, not the last one.
              app.leaf = switch (s.screen) {
                'F50' => const LeafResult('Potato Late Blight', 91, fungal: true, source: 'demo'),
                'F51' => const LeafResult('Healthy leaf', 96, source: 'demo'),
                'F52' => s.name == 'Leaf spot'
                    ? const LeafResult('Leaf spot', 54, second: 'Potato Early Blight', secondConfidence: 39, fungal: true, source: 'demo')
                    : const LeafResult('Potato Early Blight', 54, second: 'Potato Late Blight', secondConfidence: 39, fungal: true, source: 'demo'),
                _ => app.leaf,
              };
            });
            open(context, s.screen);
          },
        );
}

Widget _home(BuildContext context) {
  final free = !app.unlimitedScans;
  return AppScreen(nav: const LargeTitle('Leaf Doctor'), tabBar: const AppTabBar(3), children: [
    Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: C.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: C.line)),
      child: Stack(children: [
        const Positioned(right: -32, bottom: -40, child: AppIcon(Ic.leaf, size: 180, stroke: 1.2, color: C.tint)),
        Padding(
          padding: const EdgeInsets.all(24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Align(alignment: Alignment.centerLeft, child: Status(Tone.good, free ? 'Free plan · 5 scans a month' : '${app.plan} plan · Unlimited scans', icon: Ic.leaf)),
            gap(12),
            Text('Check a sick leaf', style: T.title1),
            gap(8),
            ConstrainedBox(constraints: const BoxConstraints(maxWidth: 280), child: Text('Take one clear photo. Get a result on your phone.', style: T.body.ink2)),
            gap(24),
            Button('Scan a leaf', icon: Ic.camera, onTap: () {
              app.leafImage = Img.late;
              _scan(context, 'F47');
            }),
            gap(12),
            Button('Upload from gallery', kind: Btn.secondary, icon: Ic.gallery, onTap: () => _gallery(context)),
          ]),
        ),
      ]),
    ),
    gap(16),
    AppCard(
      onTap: () => open(context, free ? 'F56' : 'F60'),
      child: Row(children: [
        Container(width: 44, height: 44, alignment: Alignment.center, decoration: const BoxDecoration(color: C.goodBg, shape: BoxShape.circle), child: const AppIcon(Ic.checkCircle, color: C.goodFg)),
        hgap(12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(free ? '${(5 - app.freeScansUsed).clamp(0, 5)} free scans left' : 'Unlimited scans', style: T.headline),
            Text(free ? 'Resets on 1 November' : 'Included in ${app.plan} · ${app.scans.length} scans this month', style: T.foot.ink2),
          ]),
        ),
      ]),
    ),
    gap(8),
    SectionTitle('Recent scans', action: 'See all', onAction: () => open(context, app.scans.isEmpty ? 'F69' : 'F55')),
    if (app.scans.isEmpty) Text('Your scans will appear here.', style: T.body.ink2) else Group(children: [for (final s in app.scans.take(2)) _ScanRow(context, s)]),
  ]);
}

Widget _camera(BuildContext context) => Scaffold(
      backgroundColor: const Color(0xFF18271E),
      body: Stack(children: [
        Positioned.fill(child: Opacity(opacity: .75, child: Photo(app.leafImage, label: 'Camera view of leaf'))),
        Positioned.fill(child: Container(color: const Color(0x40000000))),
        Column(children: [
          SizedBox(height: MediaQuery.paddingOf(context).top),
          const NavBar(title: 'Scan a leaf', light: true, right: _Flash()),
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: 320 / 460,
                child: Container(
                  margin: const EdgeInsets.all(12),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(border: Border.all(color: C.lime, width: 4), borderRadius: const BorderRadius.only(topLeft: Radius.elliptical(165, 290), topRight: Radius.elliptical(150, 200), bottomRight: Radius.elliptical(170, 240), bottomLeft: Radius.elliptical(140, 155))),
                  child: Transform.rotate(angle: -.785, child: Container(width: 112, height: 2, color: C.lime)),
                ),
              ),
            ),
          ),
          Container(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), decoration: BoxDecoration(color: const Color(0x80000000), borderRadius: BorderRadius.circular(20)), child: Text('One leaf · Fill the frame · Good light · No blur', style: T.sub.c(C.white))),
          gap(24),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Tap(label: 'Choose from gallery', onTap: () => _gallery(context), child: Container(width: 48, height: 48, alignment: Alignment.center, decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(12)), child: const AppIcon(Ic.gallery, color: C.white))),
            hgap(56),
            Tap(
              label: 'Take photo',
              onTap: () => open(context, 'F48'),
              child: Container(width: 78, height: 78, padding: const EdgeInsets.all(4), decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: C.white, width: 4)), child: const DecoratedBox(decoration: BoxDecoration(color: C.white, shape: BoxShape.circle))),
            ),
            hgap(104),
          ]),
          SizedBox(height: MediaQuery.paddingOf(context).bottom + 16),
        ]),
      ]),
    );

class _Flash extends StatefulWidget {
  const _Flash();
  @override
  State<_Flash> createState() => _FlashState();
}

class _FlashState extends State<_Flash> {
  bool _on = false;
  @override
  Widget build(BuildContext context) => Tap(
      label: _on ? 'Flash on' : 'Flash off',
      onTap: () => setState(() => _on = !_on),
      child: SizedBox(height: 44, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Row(mainAxisSize: MainAxisSize.min, children: [const AppIcon(Ic.flash, size: 20, color: C.white), hgap(4), Text(_on ? 'On' : 'Off', style: T.foot.c(C.white))]))));
}

Widget _photoCheck(BuildContext context) => AppScreen(
      nav: const NavBar(title: 'Check your photo'),
      pinned: [Button('Use photo', icon: Ic.check, onTap: () => open(context, 'F49')), Button('Retake', kind: Btn.secondary, icon: Ic.camera, onTap: () => swap(context, 'F47'))],
      children: [
        Stack(children: [Photo(app.leafImage, width: double.infinity, height: 520, radius: 24, label: 'Leaf photo preview'), const Positioned(left: 12, top: 12, child: Status(Tone.good, 'Clear photo'))]),
        gap(12),
        IconText(Ic.check, 'One leaf, good light, no blur', color: C.mid, size: 18, center: true, style: T.sub.ink2),
      ],
    );

Widget _analysing(BuildContext context) => Analysing(
      run: app.analyseLeaf,
      next: () => app.leaf!.screen,
      child: Column(children: [
        SizedBox(
          width: 256,
          height: 348,
          child: Stack(alignment: Alignment.topCenter, children: [
            Photo(app.leafImage, width: 256, height: 320, radius: 30, label: 'Leaf being checked'),
            Positioned(left: 20, top: 20, child: Container(width: 216, height: 280, decoration: BoxDecoration(borderRadius: BorderRadius.circular(24), border: Border.all(color: const Color(0xB3B4F03C), width: 2)))),
            Positioned(left: 0, right: 0, top: 160, child: Container(height: 4, decoration: const BoxDecoration(color: C.lime, boxShadow: [BoxShadow(color: Color(0xBFB4F03C), blurRadius: 20, spreadRadius: 4)]))),
            Positioned(bottom: 0, child: Container(width: 56, height: 56, alignment: Alignment.center, decoration: BoxDecoration(color: C.forest, shape: BoxShape.circle, border: Border.all(color: C.bg, width: 4)), child: const AppIcon(Ic.leaf, size: 26, color: C.lime))),
          ]),
        ),
        gap(24),
        Text('Checking your leaf…', style: T.title1, textAlign: TextAlign.center),
        gap(8),
        Text('The AI works on your phone. No internet needed.', style: T.body.ink2, textAlign: TextAlign.center),
        gap(24),
        SizedBox(width: 192, child: ClipRRect(borderRadius: BorderRadius.circular(4), child: const LinearProgressIndicator(minHeight: 8, color: C.forest, backgroundColor: C.line))),
      ]),
    );

Widget _tag(String t) => Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), decoration: BoxDecoration(color: const Color(0xF2FFFFFF), borderRadius: BorderRadius.circular(14)), child: Text(t, style: T.foot.c(C.dangerFg)));

Widget _tips(String title, List<String> steps) => AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, style: T.title3),
        gap(12),
        ...spaced([for (var i = 0; i < steps.length; i++) NumberTip(i + 1, steps[i])], 12),
      ]),
    );

Widget _checks(String title, List<String> items) => AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Text(title, style: T.title3), gap(12), CheckList(items)]));

Widget _disease(BuildContext context) {
  final r = app.leaf ?? const LeafResult('Potato Late Blight', 91, fungal: true, source: 'demo');
  final humidity = app.device.reading.humidity;
  return AppScreen(nav: const NavBar(title: 'Leaf Doctor result'), children: [
    LayoutBuilder(
      builder: (_, box) => Stack(children: [
        Photo(app.leafImage, width: double.infinity, height: 300, radius: 16, alignment: Alignment.topCenter, label: 'Leaf with the affected area highlighted'),
        Positioned(left: box.maxWidth * .11, top: 21, child: Container(width: box.maxWidth * .36, height: 102, decoration: BoxDecoration(color: const Color(0x1AD9534F), border: Border.all(color: C.danger, width: 2), borderRadius: BorderRadius.all(Radius.elliptical(box.maxWidth * .18, 51))))),
        Positioned(left: 12, bottom: 12, child: _tag('Affected areas highlighted')),
      ]),
    ),
    gap(16),
    DemoTag(show: r.source != 'trained'),
    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Disease found · ${r.confidence}% confidence', style: T.foot.ink2), gap(4), Text(r.name, style: T.title1)])),
      hgap(12),
      const Status(Tone.warn, 'Moderate'),
    ]),
    gap(16),
    _tips('What to do now', const ['Remove infected leaves and keep them away from the field.', 'Avoid overhead watering. Keep leaves dry.', 'Apply a recommended fungicide as advised by your agriculture officer.']),
    gap(16),
    _checks('Prevention', const ['Check nearby plants every day', 'Give plants more space for airflow', 'Clean tools after use']),
    // Business rule: humidity 75 % or more and a fungal disease.
    if (app.hasDevice && r.fungal && humidity >= 75) ...[
      gap(16),
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: C.infoNote, borderRadius: BorderRadius.circular(16)),
        child: Row(children: [
          const AppIcon(Ic.humidity, color: C.infoFg),
          hgap(12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('High fungal risk in Field 1', style: T.headline), gap(4), Text('Humidity is ${humidity.round()}%. AgriNex will reduce watering for 2 days.', style: T.foot)])),
          hgap(12),
          Toggle(app.reduceWatering, label: 'Reduce watering', onChanged: (v) => app.update(() => app.reduceWatering = v)),
        ]),
      ),
    ],
    gap(24),
    Button('Save to history', onTap: () {
      app.saveScan();
      open(context, 'F55');
    }),
    gap(12),
    Button('Ask an expert', kind: Btn.secondary, icon: Ic.user, onTap: () => open(context, 'F53')),
    gap(12),
    Button('Share', kind: Btn.text, icon: Ic.share, onTap: () => toast(context, 'Sharing comes in a later phase')),
  ]);
}

Widget _healthy(BuildContext context) {
  final r = app.leaf ?? const LeafResult('Healthy leaf', 96, source: 'demo');
  return AppScreen(
    nav: const NavBar(title: 'Leaf Doctor result'),
    pinned: [
      Button('Save to history', onTap: () {
        app.saveScan();
        open(context, 'F55');
      }),
    ],
    children: [
      gap(8),
      const Hero2(Ic.check, 'Your leaf looks healthy', text: 'We did not find signs of disease.'),
      gap(24),
      DemoTag(show: r.source != 'trained'),
      Stack(children: [const Photo(Img.healthy, width: double.infinity, height: 192, radius: 16, label: 'Healthy potato leaf'), Positioned(left: 12, bottom: 12, child: Status(Tone.good, '${r.confidence}% healthy'))]),
      gap(16),
      _checks('Keep it healthy', const ['Water the soil, not the leaves', 'Check new leaves each week', 'Keep enough space between plants']),
    ],
  );
}

Widget _unsure(BuildContext context) {
  final r = app.leaf != null && !app.leaf!.sure ? app.leaf! : const LeafResult('Potato Early Blight', 54, second: 'Potato Late Blight', secondConfidence: 39, source: 'demo');
  const signs = {'Potato Early Blight': 'Spots have dark rings', 'Potato Late Blight': 'Brown marks near leaf edge', 'Leaf spot': 'Small round brown spots'};
  final guesses = [(r.name, r.confidence), (r.second, r.secondConfidence)];
  return AppScreen(
    nav: const NavBar(title: 'Leaf Doctor result'),
    pinned: [Button('Ask an expert', onTap: () => open(context, 'F53')), Button('Retake photo', kind: Btn.secondary, onTap: () => swap(context, 'F47'))],
    children: [
      gap(8),
      Hero2(Ic.help, "We're not sure", tone: Tone.warn, text: 'Confidence ${r.confidence}%. The signs match more than one disease.'),
      gap(24),
      DemoTag(show: r.source != 'trained'),
      for (var i = 0; i < 2; i++) ...[
        if (i > 0) gap(12),
        AppCard(
          border: i == 0 ? C.warn : null,
          child: Row(children: [
            Container(width: 44, height: 44, alignment: Alignment.center, decoration: const BoxDecoration(color: C.warnBg, shape: BoxShape.circle), child: Text('${i + 1}', style: T.title3.c(C.warnFg))),
            hgap(12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(guesses[i].$1, style: T.headline), Text(signs[guesses[i].$1] ?? '', style: T.foot.ink2)])),
            Text('${guesses[i].$2}%', style: T.headline),
          ]),
        ),
      ],
      gap(16),
      const Note('An agriculture expert can check your photo and send a clear answer.', icon: Ic.user),
    ],
  );
}

Widget _sent(BuildContext context) => AppScreen(center: true, children: [
      const Hero2(Ic.user, 'Sent to an agriculture expert', tone: Tone.info, badge: Ic.check, text: "You'll get an answer in the app."),
      gap(24),
      AppCard(
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Photo(app.leaf == null ? Img.early : app.leafImage, width: 56, height: 56, radius: 10, label: 'Leaf scan'),
          hgap(12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Potato leaf · Field 1', style: T.headline), Text('Sent today at 9:41 AM', style: T.foot.ink2), gap(8), const Status(Tone.info, 'Expert reviewing')])),
        ]),
      ),
      gap(16),
      Text('We will send a notification when the answer is ready.', style: T.foot.ink2, textAlign: TextAlign.center),
      gap(24),
      Button('Back to Leaf Doctor', onTap: () => reset(context, 'F46')),
    ]);

Widget _answer(BuildContext context) => AppScreen(
      nav: const NavBar(title: 'Expert answer'),
      pinned: [Button('Got it', onTap: () => reset(context, 'F46')), Button('Ask a follow-up', kind: Btn.secondary, onTap: () => open(context, 'F53'))],
      children: [
        Text('Answer from an agriculture expert', style: T.title2),
        gap(4),
        Text('Potato leaf · Field 1 · Scanned Tue 20 Oct · Answered Wed 21 Oct 2026', style: T.sub.ink2),
        gap(16),
        Stack(children: [const Photo(Img.early, width: double.infinity, height: 300, radius: 16, alignment: Alignment.topCenter, label: 'Potato leaf with dark ringed early blight spots'), Positioned(left: 12, bottom: 12, child: _tag('Dark ringed spots'))]),
        gap(16),
        const Align(alignment: Alignment.centerLeft, child: Status(Tone.good, 'Confirmed: Potato Early Blight')),
        gap(16),
        _tips('What to do', const ['Remove badly affected leaves and keep them away from the field.', 'Keep leaves dry. Water the soil in the morning, not the leaves.', 'Ask your agriculture officer about a suitable fungicide.']),
        gap(16),
        const IconText(Ic.checkCircle, 'Reviewed by AgriNex expert team', color: C.mid),
      ],
    );

class _History extends StatefulWidget {
  const _History();
  @override
  State<_History> createState() => _HistoryState();
}

class _HistoryState extends State<_History> {
  String _status = 'All status', _q = '';
  bool _search = false;
  @override
  Widget build(BuildContext context) {
    final all = app.scans;
    final list = all.where((s) => (_status == 'All status' || s.status == _status) && s.name.toLowerCase().contains(_q.toLowerCase())).toList();
    int count(bool Function(Scan) f) => all.where(f).length;
    Widget box(String l, int v, Tone t, [Ic? i]) => Expanded(
        child: Container(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12), decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(12)), child: Column(children: [Text('$v', style: T.title2), FittedBox(child: Status(t, l, icon: i))])));
    return AppScreen(
      nav: NavBar(title: 'Scan history', right: IconAction(Ic.search, 'Search scans', onTap: () => setState(() {
            _search = !_search;
            _q = '';
          }))),
      children: [
        if (_search) ...[SearchBox('Search scans', onChanged: (v) => setState(() => _q = v)), gap(12)],
        Row(children: [
          Pill('Field 1', bg: C.forest, fg: C.white, onTap: () => pick(context, 'Choose a field', ['Field 1'])),
          hgap(8),
          Pill(_status, bg: C.white, fg: C.ink, border: true, onTap: () async {
            final s = await pick(context, 'Status', ['All status', 'Watching', 'Expert reviewing', 'Treated']);
            if (s != null) setState(() => _status = s);
          }),
        ]),
        gap(24),
        if (list.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Text('No scans match.', style: T.body.ink2, textAlign: TextAlign.center))
        else
          Group(header: 'October 2026 · ${list.length} ${list.length == 1 ? 'scan' : 'scans'}', children: [for (final s in list) _ScanRow(context, s)]),
        gap(24),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Field health this month', style: T.headline),
            gap(12),
            Row(children: [box('Healthy', count((s) => s.name == 'Healthy leaf'), Tone.good), hgap(8), box('Watching', count((s) => s.status == 'Watching'), Tone.warn, Ic.eye), hgap(8), box('Expert', count((s) => s.status == 'Expert reviewing'), Tone.info)]),
          ]),
        ),
      ],
    );
  }
}

Widget _limit(BuildContext context) => AppScreen(nav: const NavBar(title: 'Leaf Doctor'), center: true, children: [
      const Hero2(Ic.camera, "You've used 5 of 5 free scans this month", tone: Tone.warn, text: 'Free scans reset on 1 November.'),
      gap(24),
      AppCard(
        selected: true,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), decoration: BoxDecoration(color: C.lime, borderRadius: BorderRadius.circular(12)), child: Text('Unlimited Leaf Doctor', style: T.caption)),
          gap(12),
          Text('Soil Report plan', style: T.title3),
          gap(4),
          Text.rich(TextSpan(text: money(planNamed('Soil Report').price), style: T.title1, children: [TextSpan(text: ' / month', style: T.sub.ink2)])),
          gap(12),
          const CheckList(['Unlimited leaf scans', 'Unlimited crop advice', 'Fertilizer advice from reports']),
        ]),
      ),
      gap(24),
      Button('Upgrade to Soil Report – ${money(planNamed('Soil Report').price)}', onTap: () {
        app.update(() {
          app.chosenPlan = 'Soil Report';
          app.yearly = false;
        });
        open(context, 'F11');
      }),
      gap(8),
      Button('Not now', kind: Btn.text, onTap: () => reset(context, 'F46')),
    ]);
