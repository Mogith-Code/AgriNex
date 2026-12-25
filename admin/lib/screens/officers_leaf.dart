import 'dart:async';
import 'package:flutter/material.dart';
import '../kit.dart';
import 'live.dart';

/// A08: officer applications. A09: low-confidence Leaf Doctor scans.
class Officers extends StatefulWidget {
  const Officers({super.key});
  @override
  State<Officers> createState() => _OfficersState();
}

class _OfficersState extends State<Officers> {
  static const _tabs = ['Pending approval', 'Active', 'Rejected'];
  int _tab = 0;
  String _q = '', _district = 'All districts';
  final _reason = TextEditingController();
  late Application? _picked = admin.applications.where((a) => a.status == _tabs[0]).firstOrNull;

  int _count(int i) => admin.applications.where((a) => a.status == _tabs[i]).length + (AppConfig.dummyData && !admin.live ? const [0, 42, 7][i] : 0);

  Future<void> _decide(bool approve) async {
    final a = _picked!;
    if (!approve && _reason.text.trim().isEmpty) return toast(context, 'Please add a reason before you reject');
    if (!await attempt(context, () => admin.decide(a, approve: approve, reason: _reason.text.trim())) || !mounted) return;
    toast(context, approve ? '${a.name} is approved' : '${a.name} is rejected');
    setState(() {
      _picked = null;
      _reason.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final list = admin.applications.where((a) => a.status == _tabs[_tab] && a.name.toLowerCase().contains(_q.toLowerCase()) && (_district == 'All districts' || a.district == _district)).toList();
    void open(Application a) => setState(() => _picked = a);
    return Shell(
      active: 'Soil Officers',
      title: 'Soil Officers',
      subtitle: 'Review applications and manage approved field officers',
      drawerWidth: 500,
      onCloseDrawer: () => setState(() => _picked = null),
      drawer: _picked == null ? null : _drawer(_picked!),
      children: [
        Tabs(_tabs, _tab, (i) => setState(() => _tab = i), counts: [for (var i = 0; i < 3; i++) '${_count(i)}']),
        gap(20),
        Panel(
          pad: 0,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [SearchField('Search officers', onChanged: (v) => setState(() => _q = v)), hgap(12), Drop(_district, ['All districts', ...{for (final a in admin.applications) a.district}], onChanged: (v) => setState(() => _district = v))]),
            ),
            Grid(
              const ['Officer', 'District', 'Qualification', 'Applied date', 'Documents', ''],
              flex: const [20, 13, 22, 13, 15, 6],
              pad: 20,
              highlight: 0,
              empty: _tab == 0 ? 'No applications are waiting.' : admin.live ? 'No officers here yet.' : 'Officers you decide on in this session show here.',
              onRow: (i) => open(list[i]),
              [
                for (final a in list) [admin.live ? personCell(a.name, a.sample) : cell(a.name, bold: true), cell(a.district), cell(a.qualification), cell(a.date, grey: true), cell('View documents', color: C.teal), RowMenu(const ['Review'], (_) => open(a))],
              ],
            ),
          ]),
        ),
        gap(20),
        Panel(
          pad: 0,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 0), child: PanelTitle('Active officers', 'Performance and earnings', right: Hit(onTap: () => setState(() => _tab = 1), child: Padding(padding: const EdgeInsets.all(8), child: Text('View all ${_count(1)}', style: T.small.c(C.teal)))))),
            Grid(const ['Officer', 'Areas served', 'Rating', 'Visits completed', 'Earnings this month', 'Status'], pad: 20, flex: const [18, 20, 11, 13, 15, 11], [
              for (final o in admin.activeOfficers)
                [
                  admin.live ? personCell(o.name, o.sample) : cell(o.name, bold: true),
                  cell(o.areas),
                  Row(children: [const AppIcon(Ic.star, size: 14, color: C.warn, filled: true), hgap(4), cell(o.rating, color: C.warnFg)]),
                  cell(o.visits),
                  cell(o.earnings, bold: true),
                  const StatusChip('Active'),
                ],
            ]),
          ]),
        ),
      ],
    );
  }

  Widget _drawer(Application a) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        DrawerHead('Review application', () => setState(() => _picked = null)),
        gap(20),
        Row(children: [Initials(a.name, size: 64), hgap(16), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(a.name, style: T.h2), Text('${a.district} · Applied ${a.date}', style: T.small.ink2)]))]),
        gap(20),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: C.line)),
          child: Column(children: [
            for (final (k, v) in [('Phone', a.phone), ('Qualification', a.qualification), ('Areas served', a.areas), ('Visit fee', lkr(a.fee))])
              Container(padding: const EdgeInsets.symmetric(vertical: 10), decoration: BoxDecoration(border: k == 'Visit fee' ? null : const Border(bottom: BorderSide(color: C.line))), child: Row(children: [Expanded(child: Text(k, style: T.small.ink2)), Text(v, style: T.small.w(FontWeight.w700))])),
          ]),
        ),
        gap(20),
        Text('Qualification certificate', style: T.small),
        gap(8),
        if (admin.live) CertificatePhoto(a, key: ValueKey(a.uid)) else Container(
          height: 224,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: const Color(0xFFF2F0E7), borderRadius: BorderRadius.circular(16), border: Border.all(color: C.line)),
          child: Transform.rotate(
            angle: -.017,
            child: Container(
              padding: const EdgeInsets.all(20),
              color: C.white,
              child: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [Text('SAMPLE CERTIFICATE', style: T.caption), Text(a.qualification, style: T.small), Text(a.name, style: T.h3), Text('Sample only – not a real document', style: T.caption.ink2)]),
            ),
          ),
        ),
        gap(20),
        if (a.status == 'Pending approval') ...[
          Input('Reason for rejection', controller: _reason, lines: 3, hint: 'Add a reason if you reject this application.'),
          gap(24),
          Row(children: [Expanded(child: AButton('Reject', danger: true, onTap: () => _decide(false))), hgap(12), Expanded(child: AButton('Approve', icon: Ic.check, onTap: () => _decide(true)))]),
        ] else ...[
          Align(alignment: Alignment.centerLeft, child: StatusChip(a.status)),
          if (a.reason.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text('Reason: ${a.reason}', style: T.small)),
        ],
      ]);
}

class LeafReview extends StatefulWidget {
  const LeafReview({super.key});
  @override
  State<LeafReview> createState() => _LeafReviewState();
}

class _LeafReviewState extends State<LeafReview> {
  static const _names = ['Potato Early Blight', 'Potato Late Blight', 'Leaf Spot', 'Powdery Mildew', 'Bacterial Wilt', 'Not a disease'];
  late ReviewScan? _scan = admin.scans.firstOrNull;
  late String _answer = _scan?.disease ?? '';
  String _q = '', _district = 'All districts', _sort = 'Oldest first';
  static const _advice = 'Remove badly affected leaves. Keep leaves dry and ask your agriculture officer about a suitable fungicide.';
  final _text = TextEditingController(text: _advice);
  Timer? _timer;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    if (admin.reviews == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    _timer = Timer.periodic(const Duration(seconds: 10), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _text.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final first = admin.scans.isEmpty;
    await admin.loadReviews();
    // Open the first one, and close one that somebody else has answered.
    if (mounted && (first || (_scan != null && !admin.scans.contains(_scan)))) _open(admin.scans.firstOrNull);
  }

  Future<void> _send(ReviewScan s) async {
    if (_text.text.trim().isEmpty) return toast(context, 'Please write some advice first');
    if (_answer == 'No AI guess') return toast(context, 'Please choose the correct disease first');
    if (_sending) return;
    _sending = true;
    try {
      await admin.sendAnswer(s, _answer, _text.text.trim());
      if (!mounted) return;
      toast(context, s.id == null ? 'Demo mode: answer saved, nothing was sent' : 'Answer sent');
      _open(admin.scans.firstOrNull);
    } catch (_) {
      if (mounted) toast(context, 'The answer was not sent. Please try again.');
    } finally {
      _sending = false;
    }
  }

  void _open(ReviewScan? s) => setState(() {
        _scan = s;
        _answer = s?.disease ?? '';
        // Without an AI guess the expert writes the advice.
        _text.text = s?.disease == 'No AI guess' ? '' : _advice;
      });

  @override
  Widget build(BuildContext context) {
    var list = admin.scans.where((s) => '${s.farmer} ${s.disease}'.toLowerCase().contains(_q.toLowerCase()) && (_district == 'All districts' || s.district == _district)).toList();
    // The design shows the opened scan first, so "Oldest first" keeps its order.
    if (_sort == 'Newest first') list = list..sort((a, b) => b.order.compareTo(a.order));
    return Shell(
      active: 'Leaf Doctor Review',
      sample: admin.reviews == null,
      title: 'Leaf Doctor Review',
      subtitle: '${admin.scansWaiting} low-confidence scans need expert review',
      dim: false,
      drawerWidth: 540,
      onCloseDrawer: () => _open(null),
      drawer: _scan == null ? null : _drawer(_scan!),
      children: [
        Padding(
          padding: EdgeInsets.only(right: _scan == null ? 0 : 532),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Flexible(child: SearchField('Search farmer or disease', onChanged: (v) => setState(() => _q = v))),
              hgap(12),
              Drop(_district, ['All districts', ...{for (final s in admin.scans) s.district}], onChanged: (v) => setState(() => _district = v)),
              hgap(12),
              Drop(_sort, const ['Oldest first', 'Newest first'], onChanged: (v) => setState(() => _sort = v)),
            ]),
            gap(20),
            if (admin.reviewsFailed) ...[Panel(child: Text('Could not load the scans. Trying again…', style: T.small.ink2)), gap(16)],
            if (list.isEmpty && !admin.reviewsFailed) Panel(child: Text('No scans are waiting for review.', style: T.small.ink2)),
            LayoutBuilder(
              builder: (_, box) {
                final n = _scan != null ? 3 : (box.maxWidth / 230).floor().clamp(2, 5);
                return Wrap(spacing: 16, runSpacing: 16, children: [
                  for (final s in list)
                    SizedBox(
                      width: (box.maxWidth - 16 * (n - 1)) / n - .01,
                      child: Panel(
                        pad: 0,
                        strong: s == _scan,
                        child: Hit(
                          onTap: () => _open(s),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                            Stack(children: [Photo(s.image, bytes: s.bytes, height: 144, width: double.infinity, label: 'Flagged leaf'), Positioned(right: 8, top: 8, child: Tag(s.confidence, bg: C.warnBg, fg: C.warnFg))]),
                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text('AI guess', style: T.caption.ink2),
                                Text(s.disease, style: T.small, maxLines: 1, overflow: TextOverflow.ellipsis),
                                gap(8),
                                Row(children: [Expanded(child: Text(s.district, style: T.caption.ink2)), Text(s.date, style: T.caption.ink2)]),
                              ]),
                            ),
                          ]),
                        ),
                      ),
                    ),
                ]);
              },
            ),
          ]),
        ),
      ],
    );
  }

  Widget _drawer(ReviewScan s) {
    Widget choice(String t, String value) {
      final on = _answer == value;
      return DecoratedBox(
        decoration: BoxDecoration(color: on ? C.infoBg : C.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: on ? C.infoBg : C.line)),
        child: Hit(onTap: () => setState(() => _answer = value), child: SizedBox(height: 42, child: Center(child: Text(t, style: on ? T.caption.c(C.infoFg) : T.caption)))),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      DrawerHead('Review scan', () => _open(null)),
      gap(20),
      Stack(children: [Photo(s.image, bytes: s.bytes, height: 256, width: double.infinity, radius: 16, label: 'Flagged leaf photo'), Positioned(left: 12, top: 12, child: Tag(s.disease == 'No AI guess' ? 'Not checked by AI' : '${s.confidence} confidence', bg: C.warnBg, fg: C.warnFg))]),
      gap(16),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('AI guess', style: T.caption.ink2), Text(s.disease, style: T.h2)])),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text('Farmer', style: T.caption.ink2), Text('${s.farmer} · ${s.district}', style: T.small)]),
      ]),
      if (s.question.isNotEmpty) ...[gap(16), Text('Question from the farmer', style: T.caption.ink2), Text(s.question, style: T.small)],
      gap(20),
      Text('Correct disease', style: T.small),
      gap(8),
      Drop(_answer, _names.contains(_answer) ? _names : [_answer, ..._names], fill: true, height: 48, onChanged: (v) => setState(() => _answer = v)),
      gap(12),
      Cols(space: 8, [if (s.disease == 'No AI guess') choice('Potato Early Blight', 'Potato Early Blight') else choice('Confirm AI result', s.disease), choice('Potato Late Blight', 'Potato Late Blight')]),
      gap(8),
      Cols(space: 8, [choice('Leaf Spot', 'Leaf Spot'), choice('Not a disease', 'Not a disease')]),
      gap(20),
      Input('Expert advice', controller: _text, lines: 4, toolbar: true),
      gap(24),
      Align(
        alignment: Alignment.centerLeft,
        child: AButton('Send answer to farmer', icon: Ic.upload, onTap: () => _send(s)),
      ),
    ]);
  }
}
