import 'package:flutter/material.dart';
import '../kit/kit.dart';
import '../services/account.dart' hide clockTime, sameDay;
import '../services/app_state.dart';
import '../services/share.dart';
import '../services/dummy_data.dart';
import '../services/leaf_diseases.dart';
import '../services/models.dart';
import 'analysing.dart';
import 'home_screens.dart' show tell;
import 'leaf_camera.dart';
import 'setup_screens.dart' show errorText;

/// F46–F56: Leaf Doctor.
final Map<String, WidgetBuilder> leafScreens = {
  'F46': (_) => _Home(),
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

(Tone, Ic?) _scanTone(String s) => switch (s) { 'Watching' => (Tone.warn, Ic.eye), 'Expert reviewing' => (Tone.info, null), 'Answered' => (Tone.good, Ic.user), _ => (Tone.good, null) };

/// Free plan: 5 scans a month.
/// 1 November
String _reset() => dayName(nextMonth(app.now())).split(', ').last;

/// Asks which plant it is, then goes on. The demo knows only potato and does not ask.
Future<void> _choosePlant(BuildContext context, void Function() next) async {
  if (!app.scansLeft) return open(context, 'F56');
  final plants = app.services.leaf.plants;
  if (plants.isNotEmpty) {
    const other = 'Another plant';
    final name = await pick(context, 'Which plant is it?', [...plants.values, other]);
    if (name == null || !context.mounted) return;
    if (name == other) return toast(context, 'Leaf Doctor does not know this plant yet. Please ask your agriculture officer.');
    app.leafPlant = plants.entries.firstWhere((p) => p.value == name).key;
  }
  next();
}

Future<void> _gallery(BuildContext context) async {
  if (!app.scansLeft) return open(context, 'F56');
  const own = 'Choose from my photos';
  const samples = {'Sample 1 · brown patches': Img.late, 'Sample 2 · dark ringed spots': Img.early, 'Sample 3 · green leaf': Img.healthy};
  // Samples only make sense while there is no trained model.
  final s = AppConfig.dummyCamera || AppConfig.dummyLeaf ? await pick(context, AppConfig.dummyCamera ? 'Choose a sample leaf photo' : 'Choose a leaf photo', [if (!AppConfig.dummyCamera) own, ...samples.keys]) : own;
  if (s == null || !context.mounted) return;
  if (s == own) return _fromPhone(context);
  app.useSample(samples[s]!);
  open(context, 'F48');
}

Future<void> _fromPhone(BuildContext context) async {
  try {
    final f = await app.services.gallery();
    if (f == null || !context.mounted) return;
    if (await usePhoto(context, f) && context.mounted) open(context, 'F48');
  } catch (_) {
    if (context.mounted) toast(context, 'The gallery did not open. Please allow photos in your phone settings.');
  }
}

class _ScanRow extends AppRow {
  _ScanRow(BuildContext context, Scan s)
      : super(
          leading: Photo(s.image, bytes: s.bytes, width: 48, height: 48, radius: 10, label: 'Leaf scan'),
          title: s.name,
          titleStyle: T.headline,
          subtitle: s.when,
          trailing: Status(_scanTone(s.status).$1, s.status, icon: _scanTone(s.status).$2),
          onTap: () {
            app.update(() {
              app.leafImage = s.image;
              app.leafBytes = s.bytes;
              app.openScan = s.expert != null || s.screen == 'F53' ? s : null;
              // Show the saved answer for this scan, not the last one.
              app.leaf = s.result ?? switch (s.screen) {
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

class _Home extends StatefulWidget {
  const _Home();
  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  @override
  void initState() {
    super.initState();
    if (!AppConfig.dummyExpert) WidgetsBinding.instance.addPostFrameCallback((_) => app.refreshCases());
  }

  @override
  Widget build(BuildContext context) => _home(context);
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
              app.useSample(Img.late);
              _choosePlant(context, () => open(context, 'F47'));
            }),
            gap(12),
            Button('Upload from gallery', kind: Btn.secondary, icon: Ic.gallery, onTap: () => _choosePlant(context, () => _gallery(context))),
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
            Text(free ? '${app.freeScansLeft()} free scans left' : 'Unlimited scans', style: T.headline),
            Text(free ? 'Resets on ${_reset()}' : 'Included in ${app.plan} · ${app.scans.length} scans this month', style: T.foot.ink2),
          ]),
        ),
      ]),
    ),
    gap(8),
    SectionTitle('Recent scans', action: 'See all', onAction: () => open(context, app.scans.isEmpty ? 'F69' : 'F55')),
    if (app.scans.isEmpty) Text('Your scans will appear here.', style: T.body.ink2) else Group(children: [for (final s in app.scans.take(2)) _ScanRow(context, s)]),
  ]);
}

Widget _camera(BuildContext context) => AppConfig.dummyCamera
    ? _cameraFrame(context, Opacity(opacity: .75, child: Photo(app.leafImage, label: 'Camera view of leaf')), flash: const _Flash(), take: () => open(context, 'F48'))
    : LiveCamera(
        onPhoto: (f) async {
          if (await usePhoto(context, f) && context.mounted) swap(context, 'F48');
        },
        builder: (context, view, a) => _cameraFrame(context, view, flash: _FlashButton(on: a.flashOn, onTap: a.flash), take: a.take, busy: a.busy, frame: a.ready),
      );

Widget _cameraFrame(BuildContext context, Widget view, {required Widget flash, required VoidCallback? take, bool busy = false, bool frame = true}) => Scaffold(
      backgroundColor: const Color(0xFF18271E),
      body: Stack(children: [
        Positioned.fill(child: view),
        Positioned.fill(child: Container(color: const Color(0x40000000))),
        Column(children: [
          SizedBox(height: MediaQuery.paddingOf(context).top),
          NavBar(title: app.services.leaf.plants.isEmpty ? 'Scan a leaf' : '${leafPlants[app.leafPlant]} leaf', light: true, right: flash),
          Expanded(
            // Not over the message when there is no picture.
            child: !frame ? const SizedBox() : Center(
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
              onTap: take,
              child: Container(width: 78, height: 78, padding: const EdgeInsets.all(4), decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: C.white, width: 4)), child: busy ? const CircularProgressIndicator(color: C.white) : DecoratedBox(decoration: BoxDecoration(color: take == null ? const Color(0x66FFFFFF) : C.white, shape: BoxShape.circle))),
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
  Widget build(BuildContext context) => _FlashButton(on: _on, onTap: () => setState(() => _on = !_on));
}

class _FlashButton extends StatelessWidget {
  const _FlashButton({required this.on, required this.onTap});
  final bool on;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Tap(
      label: on ? 'Flash on' : 'Flash off',
      onTap: onTap,
      child: SizedBox(height: 44, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Row(mainAxisSize: MainAxisSize.min, children: [const AppIcon(Ic.flash, size: 20, color: C.white), hgap(4), Text(on ? 'On' : 'Off', style: T.foot.c(C.white))]))));
}

Widget _photoCheck(BuildContext context) => AppScreen(
      nav: const NavBar(title: 'Check your photo'),
      pinned: [Button('Use photo', icon: Ic.check, onTap: () => open(context, 'F49')), Button('Retake', kind: Btn.secondary, icon: Ic.camera, onTap: () => swap(context, 'F47'))],
      children: [
        Stack(children: [Photo(app.leafImage, bytes: app.leafBytes, width: double.infinity, height: 520, radius: 24, label: 'Leaf photo preview'), Positioned(left: 12, top: 12, child: app.photoProblem == null ? const Status(Tone.good, 'Clear photo') : Status(Tone.warn, app.photoProblem!.label))]),
        gap(12),
        app.photoProblem == null
            ? IconText(Ic.check, 'One leaf, good light, no blur', color: C.mid, size: 18, center: true, style: T.sub.ink2)
            : Note(app.photoProblem!.tip, tone: NoteTone.warn, icon: Ic.alert),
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
            Photo(app.leafImage, bytes: app.leafBytes, width: 256, height: 320, radius: 30, label: 'Leaf being checked'),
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
  final marked = app.leafBytes == null && r.source != 'trained';
  final steps = diseaseNamed(r.name)?.steps ?? generalSteps;
  final humidity = app.device.reading.humidity;
  // A real device says itself whether it waters less.
  final less = app.device.isDummy ? app.reduceWatering : app.device.lessWater;
  return AppScreen(nav: const NavBar(title: 'Leaf Doctor result'), children: [
    LayoutBuilder(
      builder: (_, box) => Stack(children: [
        Photo(app.leafImage, bytes: app.leafBytes, width: double.infinity, height: 300, radius: 16, alignment: Alignment.topCenter, label: marked ? 'Leaf with the affected area highlighted' : 'Your leaf photo'),
        // The model names the disease; it does not find the place. So only the sample photo has a mark.
        if (marked) Positioned(left: box.maxWidth * .11, top: 21, child: Container(width: box.maxWidth * .36, height: 102, decoration: BoxDecoration(color: const Color(0x1AD9534F), border: Border.all(color: C.danger, width: 2), borderRadius: BorderRadius.all(Radius.elliptical(box.maxWidth * .18, 51))))),
        if (marked) Positioned(left: 12, bottom: 12, child: _tag('Affected areas highlighted')),
      ]),
    ),
    gap(16),
    DemoTag(show: r.source != 'trained'),
    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Disease found · ${r.confidence}% confidence', style: T.foot.ink2), gap(4), Text(r.name, style: T.title1)])),
      // The model does not measure how bad it is.
      if (r.source != 'trained') ...[hgap(12), const Status(Tone.warn, 'Moderate')],
    ]),
    gap(16),
    _tips('What to do now', steps),
    if (r.source == 'trained') ...[gap(8), Text('General advice. Your agriculture officer knows what is best for your field.', style: T.foot.ink2)],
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
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('High fungal risk in ${app.fieldShort}', style: T.headline), gap(4), Text(less ? 'Humidity is ${humidity.round()}%. AgriNex will reduce watering for 2 days.' : 'Humidity is ${humidity.round()}%. Turn on to reduce watering for 2 days.', style: T.foot)])),
          hgap(12),
          Toggle(less, label: 'Reduce watering', onChanged: (v) {
            app.update(() => app.reduceWatering = v);
            tell(context, app.device.setLessWater(v));
          }),
        ]),
      ),
    ],
    gap(24),
    Button('Save to history', onTap: () {
      app.saveScan();
      open(context, 'F55');
    }),
    gap(12),
    Button('Ask an expert', kind: Btn.secondary, icon: Ic.user, onTap: () => _ask(context)),
    gap(12),
    Button('Share', kind: Btn.text, icon: Ic.share, onTap: () => share(context, () => shareText('AgriNex Leaf Doctor: ${r.name}, ${r.confidence}% confidence${r.source == 'trained' ? '' : ' (demo result)'}.\nWhat to do now:\n${steps.map((x) => '- $x').join('\n')}'))),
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
      Stack(children: [Photo(r.source == 'trained' ? app.leafImage : Img.healthy, bytes: app.leafBytes, width: double.infinity, height: 192, radius: 16, label: 'Healthy ${r.plant.toLowerCase()} leaf'), Positioned(left: 12, bottom: 12, child: Status(Tone.good, '${r.confidence}% healthy'))]),
      gap(16),
      _checks('Keep it healthy', const ['Water the soil, not the leaves', 'Check new leaves each week', 'Keep enough space between plants']),
    ],
  );
}

Widget _unsure(BuildContext context) {
  final r = app.leaf != null && !app.leaf!.sure ? app.leaf! : const LeafResult('Potato Early Blight', 54, second: 'Potato Late Blight', secondConfidence: 39, source: 'demo');
  final guesses = [(r.name, r.confidence), (r.second, r.secondConfidence)];
  return AppScreen(
    nav: const NavBar(title: 'Leaf Doctor result'),
    pinned: [Button('Ask an expert', onTap: () => _ask(context)), Button('Retake photo', kind: Btn.secondary, onTap: () => swap(context, 'F47'))],
    children: [
      gap(8),
      Hero2(Ic.help, "We're not sure", tone: Tone.warn, text: r.checked ? (r.fits ? 'Confidence ${r.confidence}%. The signs match more than one disease.' : 'This does not look like a clear ${r.plant.toLowerCase()} leaf. Take a new photo of one leaf in good light.') : 'Leaf Doctor is not trained yet, so it cannot name the disease on your own photo.'),
      gap(24),
      DemoTag(show: r.source != 'trained'),
      if (!r.checked) Photo(app.leafImage, bytes: app.leafBytes, width: double.infinity, height: 240, radius: 16, label: 'Your leaf photo'),
      if (r.checked && r.fits) for (var i = 0; i < 2; i++) ...[
        if (i > 0) gap(12),
        AppCard(
          border: i == 0 ? C.warn : null,
          child: Row(children: [
            Container(width: 44, height: 44, alignment: Alignment.center, decoration: const BoxDecoration(color: C.warnBg, shape: BoxShape.circle), child: Text('${i + 1}', style: T.title3.c(C.warnFg))),
            hgap(12),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(guesses[i].$1, style: T.headline), Text(guesses[i].$1 == healthyLeaf ? 'No signs of disease' : diseaseNamed(guesses[i].$1)?.sign ?? '', style: T.foot.ink2)])),
            Text('${guesses[i].$2}%', style: T.headline),
          ]),
        ),
      ],
      gap(16),
      const Note('An agriculture expert can check your photo and send a clear answer.', icon: Ic.user),
    ],
  );
}

/// The share menu may be missing, for example in some browsers.
Future<void> share(BuildContext context, Future<void> Function() go) async {
  try {
    await go();
  } catch (_) {
    if (context.mounted) toast(context, 'Sharing did not open on this phone.');
  }
}

var _asking = false;

/// Sends the photo, then shows F53.
Future<void> _ask(BuildContext context) async {
  if (_asking) return;
  _asking = true;
  try {
    if (!AppConfig.dummyExpert) toast(context, 'Sending your photo…');
    await app.askExpert();
    if (context.mounted) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      open(context, 'F53');
    }
  } catch (e) {
    if (context.mounted) toast(context, errorText(e));
  } finally {
    _asking = false;
  }
}

String _clock(DateTime d) => '${(d.hour + 11) % 12 + 1}:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
String _day(DateTime d) => DateUtils.isSameDay(d, DateTime.now()) ? 'today' : shortDate(d);

Widget _sent(BuildContext context) {
  final e = app.openScan?.expert;
  if (e?.answer != null) return _answer(context);
  return AppScreen(center: true, children: [
      const Hero2(Ic.user, 'Sent to an agriculture expert', tone: Tone.info, badge: Ic.check, text: "You'll get an answer in the app."),
      gap(24),
      AppCard(
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Photo(app.leaf == null && app.leafBytes == null ? Img.early : app.leafImage, bytes: app.leafBytes, width: 56, height: 56, radius: 10, label: 'Leaf scan'),
          hgap(12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${app.leaf?.plant ?? 'Potato'} leaf · ${app.fieldShort}', style: T.headline), Text(e == null ? 'Sent today at 9:41 AM' : 'Sent ${_day(e.sentAt)} at ${_clock(e.sentAt)}', style: T.foot.ink2), gap(8), const Status(Tone.info, 'Expert reviewing')])),
        ]),
      ),
      gap(16),
      Text('We will send a notification when the answer is ready.', style: T.foot.ink2, textAlign: TextAlign.center),
      gap(24),
      Button('Back to Leaf Doctor', onTap: () => reset(context, 'F46')),
    ]);
}

Future<void> _followUp(BuildContext context) async {
  if (app.openScan?.expert == null) return open(context, 'F53');
  final text = TextEditingController();
  final q = await showDialog<String>(
    context: context,
    useRootNavigator: false,
    builder: (c) => AlertDialog(
      backgroundColor: C.white,
      title: Text('Ask a follow-up', style: T.title3),
      content: TextField(controller: text, autofocus: true, maxLines: 4, minLines: 2, maxLength: 500, style: T.body, decoration: const InputDecoration(hintText: 'Write your question', border: OutlineInputBorder())),
      actions: [TextAction('Cancel', onTap: () => Navigator.pop(c)), TextAction('Send', style: T.headline, onTap: () => Navigator.pop(c, text.text.trim()))],
    ),
  );
  if (q == null || q.isEmpty || !context.mounted) return;
  try {
    await app.askAgain(q);
    if (context.mounted) swap(context, 'F53');
  } catch (e) {
    if (context.mounted) toast(context, errorText(e));
  }
}

Widget _realAnswer(BuildContext context, ExpertCase e, ExpertAnswer a) => AppScreen(
      nav: const NavBar(title: 'Expert answer'),
      pinned: [Button('Got it', onTap: () => reset(context, 'F46')), Button('Ask a follow-up', kind: Btn.secondary, onTap: () => _followUp(context))],
      children: [
        Text('Answer from an agriculture expert', style: T.title2),
        gap(4),
        Text('${app.fieldShort} · Sent ${_day(e.sentAt)} · Answered ${_day(a.at)}', style: T.sub.ink2),
        gap(16),
        Photo(app.leafImage, bytes: app.leafBytes, width: double.infinity, height: 300, radius: 16, label: 'Your leaf photo'),
        gap(16),
        Align(alignment: Alignment.centerLeft, child: a.disease == 'Not a disease' ? const Status(Tone.good, 'Not a disease') : Status(Tone.good, 'Confirmed: ${a.disease}')),
        gap(16),
        AppCard(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Text('What to do', style: T.title3), gap(12), Text(a.advice, style: T.body)])),
        gap(16),
        const IconText(Ic.checkCircle, 'Reviewed by AgriNex expert team', color: C.mid),
      ],
    );

Widget _answer(BuildContext context) {
  final e = app.openScan?.expert;
  return e?.answer == null ? _sampleAnswer(context) : _realAnswer(context, e!, e.answer!);
}

Widget _sampleAnswer(BuildContext context) => AppScreen(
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
          Pill(app.fieldShort, bg: C.forest, fg: C.white, onTap: () => pick(context, 'Choose a field', [app.fieldShort])),
          hgap(8),
          Pill(_status, bg: C.white, fg: C.ink, border: true, onTap: () async {
            final s = await pick(context, 'Status', ['All status', 'Watching', 'Expert reviewing', if (all.any((s) => s.status == 'Answered')) 'Answered', 'Treated']);
            if (s != null) setState(() => _status = s);
          }),
        ]),
        gap(24),
        if (list.isEmpty)
          Padding(padding: const EdgeInsets.symmetric(vertical: 24), child: Text('No scans match.', style: T.body.ink2, textAlign: TextAlign.center))
        else
          Group(header: '${AppConfig.dummyData ? 'October 2026' : 'Your scans'} · ${list.length} ${list.length == 1 ? 'scan' : 'scans'}', children: [for (final s in list) _ScanRow(context, s)]),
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
      Hero2(Ic.camera, "You've used ${freeScansPerMonth - app.freeScansLeft()} of $freeScansPerMonth free scans this month", tone: Tone.warn, text: 'Free scans reset on ${_reset()}.'),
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
