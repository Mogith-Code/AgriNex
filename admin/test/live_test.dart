import 'dart:convert';
import 'package:admin/admin_service.dart';
import 'package:admin/kit.dart';
import 'package:admin/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'screens_test.dart' show tap;

/// A small admin server.
class _Server {
  bool works = true;
  String? refuse;
  final sent = <(String, Map<String, dynamic>)>[];
  final data = <String, List<Map<String, dynamic>>>{
    'farmers': [
      {'uid': 'f1', 'name': 'Test Farmer', 'phone': '0771112222', 'district': 'Kandy', 'landAcres': 2.5, 'lastCrop': 'Carrot', 'plan': 'Smart Farm', 'renewsAt': '2027-01-26T06:00:00Z', 'deviceId': 'AGX-3001', 'fieldName': 'Field 1', 'joinedAt': '2026-12-01T06:00:00Z', 'suspended': false, 'sample': false},
      {'uid': 'f2', 'name': 'Sample Person', 'phone': '', 'district': 'Matale', 'landAcres': 1, 'lastCrop': '', 'plan': 'Free', 'renewsAt': null, 'deviceId': null, 'fieldName': 'Field 1', 'joinedAt': '2026-12-02T06:00:00Z', 'suspended': false, 'sample': true},
    ],
    'officers': [
      {'uid': 'o1', 'name': 'New Officer', 'phone': '0713334444', 'district': 'Kandy', 'areas': 'Kandy', 'qualification': 'Diploma', 'visitFee': 1200, 'status': 'pending', 'reason': '', 'rating': null, 'reviews': 0, 'visits': 0, 'earnings': 0, 'appliedAt': '2026-12-20T06:00:00Z', 'hasCertificate': false, 'sample': false},
    ],
    'payments': [],
    'crop-rules': [
      {'crop': 'Potato', 'family': 'Solanaceae', 'moisture': [40, 60], 'ph': [5.5, 6.6], 'avoidAfter': ['Tomato'], 'note': 'Follow with a legume', 'fertilizerText': '', 'treatmentText': '', 'source': 'x'},
    ],
    'alerts': [],
    'audit': [
      {'at': '2026-12-20T06:00:00Z', 'admin': 'Test Admin', 'action': 'Sent broadcast', 'area': 'Alerts', 'details': 'Rain', 'ip': '127.0.0.1'},
    ],
  };
  late final client = MockClient((r) async {
    http.Response json(Object? o, [int code = 200]) => http.Response.bytes(utf8.encode(jsonEncode(o)), code);
    if (!works) return json({}, 500);
    if (r.url.host == 'devices') return json({'ts': DateTime.now().millisecondsSinceEpoch, 'moisture': 47, 'ph': 6.4, 'airTemp': null, 'firmware': '1.9', 'pumpRuns': 2});
    final path = r.url.path.replaceFirst('/v1/admin/', '');
    if (r.method == 'GET') return json(data[path]);
    if (refuse != null) return json({'detail': refuse}, 409);
    sent.add((path, jsonDecode(r.body) as Map<String, dynamic>));
    if (path.endsWith('/suspend')) data['farmers']![0]['suspended'] = true;
    if (path.endsWith('/approve')) data['officers']![0]['status'] = 'active';
    return json({'reached': 1});
  });
}

void main() {
  late _Server server;
  setUp(() => server = _Server());

  Future<void> show(WidgetTester tester, String id, {Size size = const Size(1440, 1024)}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    admin = AdminState(remote: AdminService(url: 'http://x', devicesUrl: 'http://devices', client: server.client));
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTouch;
    await tester.pumpWidget(AdminApp(key: UniqueKey(), home: id));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> done(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  }

  for (final id in screens.keys) {
    testWidgets('$id has no layout errors and no sample label with real data', (tester) async {
      await show(tester, id, size: const Size(1280, 720));
      expect(tester.takeException(), isNull);
      if (id != 'A09') expect(find.text('Sample data'), findsNothing);
      expect(find.text('Mogith Chandrakumar'), findsNothing);
      await done(tester);
    });
  }

  test('texts', () {
    expect([phoneText('0771112222'), phoneText('+94771112222'), phoneText(''), lkr(282300), lkr(0), thousands(1248)], ['+94 77 111 2222', '+94 77 111 2222', '–', 'LKR 282,300', 'LKR 0', '1,248']);
    expect([agoText(const Duration(seconds: 5)), agoText(const Duration(minutes: 5)), agoText(const Duration(hours: 30))], ['Just now', '5 min ago', '1 day ago']);
  });

  testWidgets('pages opened directly redraw when the data comes', (tester) async {
    Finder kpi(String label, String value) => find.descendant(of: find.widgetWithText(Kpi, label), matching: find.text(value));
    await show(tester, 'A03');
    expect(kpi('Registered farmers', '2'), findsOneWidget);
    expect(kpi('Officer applications', '1'), findsOneWidget);
    await show(tester, 'A06');
    expect(kpi('Online now', '1'), findsOneWidget);
    await show(tester, 'A07');
    expect(find.text('47%'), findsOneWidget);
    server.data['payments']!.add({'id': 'p1', 'uid': 'f1', 'farmer': 'Test Farmer', 'plan': 'Smart Farm', 'amount': 1500, 'status': 'paid', 'payhereRef': 'X', 'at': DateTime.now().toUtc().toIso8601String()});
    await show(tester, 'A10');
    expect(find.text('LKR 1,500'), findsNWidgets(3), reason: 'table row, plan and total');
    await done(tester);
  });

  testWidgets('suspend a farmer after a question', (tester) async {
    await show(tester, 'A04');
    expect(find.text('Sample'), findsOneWidget);
    expect(find.text('Online'), findsOneWidget);
    await tap(tester, find.text('Test Farmer'));
    expect(find.text('Paid until 26 Jan 2027'), findsOneWidget);
    await tap(tester, find.text('Suspend account'));
    expect(server.sent, isEmpty);
    await tap(tester, find.text('Suspend'));
    expect(server.sent.single.$1, 'farmers/f1/suspend');
    expect(find.text('Activate account'), findsOneWidget, reason: 'the open drawer shows the new state');
    await done(tester);
  });

  testWidgets('approve an officer, and show why the server says no', (tester) async {
    await show(tester, 'A08');
    await tap(tester, find.text('New Officer'));
    expect(find.text('LKR 1,200'), findsOneWidget);
    expect(find.text('No certificate was sent'), findsOneWidget);
    server.refuse = 'This application was already answered.';
    await tap(tester, find.text('Approve'));
    expect(find.text(server.refuse!), findsOneWidget);
    expect(admin.applications.single.status, 'Pending approval');
    server.refuse = null;
    await tap(tester, find.text('Approve'));
    expect(admin.applications.single.status, 'Active');
    expect(admin.activeOfficers.single.name, 'New Officer');
    await done(tester);
  });

  testWidgets('a crop rule changes only after the server has it', (tester) async {
    await show(tester, 'A11');
    await tap(tester, find.text('Potato'));
    await tester.enterText(find.descendant(of: find.widgetWithText(Input, 'Moisture min'), matching: find.byType(EditableText)), '45');
    server.refuse = 'No';
    await tap(tester, find.text('Save changes'));
    expect(admin.rules.single.mMin, 40);
    server.refuse = null;
    await tap(tester, find.text('Save changes'));
    expect(server.sent.single.$1, 'crop-rules');
    expect(server.sent.single.$2['moisture'], [45, 60]);
    expect(server.sent.single.$2['avoidAfter'], ['Tomato']);
    await done(tester);
  });

  testWidgets('a broadcast counts real farmers', (tester) async {
    await show(tester, 'A12');
    expect(find.text('2 farmers'), findsOneWidget);
    await tester.enterText(find.byType(EditableText).at(1), 'Rain');
    await tester.enterText(find.byType(EditableText).at(2), 'Check your drains.');
    await tap(tester, find.text('Selected plan'));
    expect(find.text('1 farmer'), findsOneWidget);
    await tap(tester, find.text('Send alert now'));
    await tap(tester, find.text('Send'));
    expect(server.sent.single.$1, 'broadcast');
    expect(server.sent.single.$2, {'title': 'Rain', 'message': 'Check your drains.', 'type': 'Weather', 'target': 'plan', 'value': 'Smart Farm'});
    expect(find.text('Sent to 1 farmer'), findsOneWidget);
    await done(tester);
  });

  testWidgets('a device shows its real reading', (tester) async {
    await show(tester, 'A06');
    await tap(tester, find.text('AGX-3001'));
    expect(find.text('47%'), findsOneWidget);
    expect(find.text('–'), findsWidgets, reason: 'a missing sensor is not guessed');
    expect(find.text('Restart device'), findsNothing);
    await done(tester);
  });

  testWidgets('the last data stays when the server is away', (tester) async {
    await show(tester, 'A04');
    server.works = false;
    await tester.pump(const Duration(seconds: 16));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('Could not reach the server'), findsOneWidget);
    expect(find.text('Test Farmer'), findsOneWidget);
    await done(tester);
  });
}
