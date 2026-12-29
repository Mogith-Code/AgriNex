import 'dart:convert';
import 'dart:typed_data';
import 'package:app/main.dart';
import 'package:app/services/account.dart';
import 'package:app/services/app_state.dart';
import 'package:app/services/http_visits.dart';
import 'package:app/services/local_store.dart';
import 'package:app/services/models.dart';
import 'package:app/services/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'screens_test.dart' show current, finish, tap;

/// A small server with one officer and one farmer.
class _Server {
  Map<String, dynamic>? officer;
  final bookings = <Map<String, dynamic>>[], reports = <Map<String, dynamic>>[], calls = <String>[];
  String? refuse;
  Map<String, dynamic>? profile;
  int refuseStatus = 409;
  bool internet = true;

  static Map<String, dynamic> person({String status = 'active'}) => {
        'uid': 'o1', 'name': 'Test Officer', 'phone': '0712345678', 'district': 'Kandy', 'areas': 'Kandy, Matale', 'qualification': 'Diploma', 'visitFee': 1700, 'status': status, 'reason': status == 'rejected' ? 'Not readable' : '',
        'rating': null, 'reviews': 0, 'visits': 0, 'appliedAt': '2026-12-01T06:00:00Z', 'photo': '', 'taken': ['2026-12-28 9:00 AM', '2026-12-29 9:00 AM', '2026-12-29 11:00 AM', '2026-12-29 2:00 PM'],
      };
  Map<String, dynamic> visit({String status = 'requested'}) => {
        'id': 'b1', 'status': status, 'officerUid': 'o1', 'officerName': 'Test Officer', 'farmerName': 'Test Farmer', 'farmerPhone': '+94 77 ••• 0000', 'district': 'Kandy', 'lastCrop': 'Carrot', 'day': '2026-12-28', 'time': '11:00 AM',
        'fieldName': 'Field 1', 'fieldAcres': 2.5, 'notes': 'Bring boots', 'visitFee': 1700, 'bookingFee': 100, 'createdAt': '2026-12-26T06:00:00Z',
      };

  late final client = MockClient((r) async {
    final path = r.url.path;
    calls.add('${r.method} $path');
    if (!internet) throw http.ClientException('no internet');
    http.Response json(Object? o, [int code = 200]) => http.Response.bytes(utf8.encode(jsonEncode(o)), code);
    if (refuse != null && r.method == 'POST') return json({'detail': refuse}, refuseStatus);
    final body = r.body.isEmpty ? const <String, dynamic>{} : jsonDecode(r.body) as Map<String, dynamic>;
    if (path == '/v1/officer/me') return officer == null ? json({'detail': 'none'}, 404) : json(officer);
    if (path == '/v1/officers') return json([person()]);
    if (path == '/v1/profile' && r.method == 'GET') return profile == null ? http.Response('{"detail":"none"}', 404) : json(profile!);
    if (path == '/v1/profile' || path == '/v1/device') return http.Response('', 204);
    if (path == '/v1/bookings' && r.method == 'POST') {
      bookings.add({...visit(), 'day': body['day'], 'time': body['time'], 'notes': body['notes']});
      return json(bookings.last, 201);
    }
    if (path.endsWith('/bookings')) return json(bookings);
    if (path.endsWith('/reports')) return json(reports);
    final act = path.split('/').last;
    if (act == 'report') {
      bookings.single['status'] = 'done';
      reports.add({...body, 'id': 'r1', 'bookingId': 'b1', 'officerName': 'Test Officer', 'farmerName': 'Test Farmer', 'fieldName': 'Field 1', 'fieldAcres': 2.5, 'sentAt': '2026-12-28T06:00:00Z'});
      return json(reports.last, 201);
    }
    if (act == 'apply') return json(officer = {...person(status: 'pending'), 'name': body['name']}, 201);
    if (act == 'profile') return json(officer = {...officer!, ...body});
    bookings.single['status'] = {'accept': 'accepted', 'decline': 'declined', 'cancel': 'cancelled'}[act];
    return json(bookings.single);
  });
}

void main() {
  late _Server server;
  final today = DateTime(2026, 12, 26, 9);
  setUp(() => server = _Server());

  Services services() => Services(visits: HttpVisits(url: 'http://x', headers: () async => {}, client: server.client, clock: () => today));
  Future<void> open(WidgetTester tester, String id, {Role? role}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(440, 956);
    addTearDown(tester.view.reset);
    app = AppState(services: services(), store: MemoryStore(), clock: () => today);
    if (role == Role.officer) {
      app.enter(Role.officer, '71 234 5678');
    } else if (role == Role.farmer) {
      app.enter(Role.farmer, '77 999 0000');
      app.update(() {
        app.name = 'Test Farmer';
        app.landAcres = 2.5;
        app.settingUp = false;
      });
    }
    await tester.pumpWidget(AgriNexApp(key: UniqueKey(), home: id));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  test('days, sizes and free times', () async {
    expect((visitDays(today).first, visitDays(today).last), (DateTime(2026, 12, 28), DateTime(2027, 1, 25)));
    expect([acresText(1), acresText(2.5), dayKey(DateTime(2027, 1, 5)), weekDate(DateTime(2026, 10, 24))], ['1 acre', '2.5 acres', '2027-01-05', 'Sat 24 Oct']);
    final o = (await services().visits!.officers()).single;
    expect([o.next, o.rating, o.photo, o.fee], ['Mon 28 Dec', 'New', null, 1700]);
  });

  testWidgets('a farmer books, sees the answer and gets the report', (tester) async {
    await open(tester, 'F41', role: Role.farmer);
    expect(find.text('Test Officer'), findsOneWidget);
    expect(find.text('Renujaan Ravichandran'), findsNothing, reason: 'no sample officers next to real ones');
    await tap(tester, 'Book');
    expect(current(tester), 'F42');
    expect(app.fieldName, 'Field 1', reason: 'a new farmer has no sample field name');
    expect((app.visitDay, app.visitTime), (DateTime(2026, 12, 28), '11:00 AM'), reason: 'the first free time');
    await tap(tester, '9:00 AM');
    expect(app.visitTime, '11:00 AM');
    await tap(tester, '29');
    expect(app.visitDay.day, 28, reason: 'the 29th is full');
    await tester.pump(const Duration(seconds: 4)); // the message leaves the button
    await tester.pump(const Duration(seconds: 1));
    server.refuse = 'This time was just booked. Please choose another one.';
    await tap(tester, 'Confirm booking');
    expect(current(tester), 'F42');
    expect(find.text(server.refuse!), findsOneWidget);
    server.refuse = null;
    await tester.pump(const Duration(seconds: 4)); // the message leaves the button
    await tester.pump(const Duration(seconds: 1));
    await tap(tester, 'Confirm booking');
    expect(current(tester), 'F43');
    expect(find.text('Booking sent'), findsOneWidget);
    expect(find.text('LKR 1,800'), findsOneWidget);

    server.bookings.single['status'] = 'accepted';
    await app.refreshVisits();
    await tester.pump();
    expect(find.text('Booking confirmed'), findsOneWidget);

    server.bookings.single['status'] = 'done';
    server.reports.add({'id': 'r1', 'N': 31, 'P': 12, 'K': 90, 'pH': 5.9, 'EC': .4, 'testDate': '28 Dec 2026', 'lab': 'Soil officer', 'notes': 'Add lime', 'bookingId': 'b1', 'officerName': 'Test Officer', 'farmerName': 'Test Farmer', 'fieldName': 'Field 1', 'fieldAcres': 2.5, 'sentAt': '2026-12-28T06:00:00Z'});
    await app.refreshVisits();
    await tester.pump();
    await tap(tester, 'See the report');
    expect(current(tester), 'F45');
    expect(find.text('Add lime'), findsOneWidget);
    expect((app.report.n, app.report.ph), (31, 5.9));
    await finish(tester);
  });

  testWidgets('a farmer cancels a visit', (tester) async {
    server.bookings.add(server.visit());
    await open(tester, 'F40', role: Role.farmer);
    await app.refreshVisits();
    await tester.pump();
    await tap(tester, 'Test Officer');
    await tap(tester, 'Cancel booking');
    await tap(tester, 'Cancel visit');
    expect(find.text('Booking cancelled'), findsOneWidget);
    await finish(tester);
  });

  testWidgets('an officer accepts, visits and sends a report', (tester) async {
    server.officer = _Server.person();
    server.bookings.add(server.visit());
    await open(tester, 'O04', role: Role.officer);
    expect(find.text('Good morning, Test'), findsOneWidget);
    expect(find.text('LKR 0'), findsOneWidget);
    await tap(tester, 'Test Farmer');
    expect(find.text('Bring boots'), findsOneWidget);
    await tap(tester, 'Accept');
    expect(current(tester), 'O07');
    expect((app.requests.length, app.visits.length), (0, 1));
    await tap(tester, 'Test Farmer');
    expect(current(tester), 'O08');
    await tap(tester, 'Send to farmer');
    expect(current(tester), 'O08', reason: 'no values are filled in for a real officer');
    expect(find.text('18'), findsNothing);
    final boxes = find.byType(EditableText);
    for (final (i, v) in ['31', '12', '90', '5.9', '0.4'].indexed) {
      await tester.enterText(boxes.at(i), v);
    }
    await tap(tester, 'Send to farmer');
    expect(current(tester), 'O09');
    expect(server.reports.single['lab'], 'Soil officer');
    expect((app.visits.length, app.doneVisits.length, app.sentReports.length), (0, 1, 1));
    await tap(tester, 'Done');
    expect(find.text('SENT IN DECEMBER · 1'), findsOneWidget);
    await tap(tester, 'Earnings');
    expect(find.text('LKR 1,700'), findsWidgets);
    await finish(tester);
  });

  testWidgets('sign-in follows the application', (tester) async {
    await open(tester, 'O02');
    Future<void> signIn() async {
      await tester.enterText(find.byType(EditableText).first, 'officer@example.com');
      await tester.enterText(find.byType(EditableText).last, 'green2026');
      await tap(tester, 'Sign in');
    }

    await signIn();
    expect(find.text('This account is not an approved soil officer'), findsOneWidget);
    server.officer = _Server.person(status: 'pending');
    await signIn();
    expect(current(tester), 'O03');
    expect(find.text('Test Officer · Kandy'), findsOneWidget);
    expect(app.signedIn, isFalse);
    expect(app.homeScreen, 'O03', reason: 'the next start shows the application again');
    await tap(tester, 'Check again');
    expect(current(tester), 'O03');
    server.officer = _Server.person();
    await tap(tester, 'Check again');
    expect(current(tester), 'O04');
    await finish(tester);
  });

  testWidgets('a new soil officer makes an account first, then applies', (tester) async {
    await open(tester, 'O02');
    await tap(tester, 'New soil officer? Apply to join');
    expect(current(tester), 'O01A');
    await tester.enterText(find.byType(EditableText).hitTestable().first, 'officer@example.com');
    await tester.enterText(find.byType(EditableText).hitTestable().last, 'green2026');
    await tap(tester, 'Continue');
    expect(current(tester), 'O01');
    expect(app.applicant!.id, 'officer@example.com');
    await app.applied((await app.services.visits!.apply(const OfficerAccount(name: 'Test Officer', phone: '0712345678', district: 'Kandy', areas: 'Kandy', qualification: 'Diploma', fee: 1700, status: 'pending'), Uint8List(1))));
    expect((app.homeScreen, app.store.read('officer')), ('O03', 'officer@example.com'));
    await finish(tester);
  });

  test('a farmer with a new phone gets the saved profile back', () async {
    server.profile = {'name': 'Old Farmer', 'phone': '0779990000', 'district': 'Kandy', 'landAcres': 2.5, 'lastCrop': 'Carrot', 'deviceId': 'AGX-3000', 'fieldName': 'Hill field'};
    app = AppState(services: services(), store: MemoryStore(), clock: () => today)..enter(Role.farmer, '', id: 'x');
    expect(await app.loadProfile(), isTrue);
    expect([app.name, app.phone, app.district, app.landAcres, app.lastCrop, app.deviceId, app.fieldName, app.homeScreen], ['Old Farmer', '779990000', 'Kandy', 2.5, 'Carrot', 'AGX-3000', 'Hill field', 'F19']);
    server.profile = null;
    app.enter(Role.farmer, '', id: 'y');
    expect(await app.loadProfile(), isFalse);
    app.device.stop();
  });

  testWidgets('without internet a sign-in does not start an empty profile', (tester) async {
    await open(tester, 'F08');
    server.internet = false;
    await tester.enterText(find.byType(EditableText).first, 'old@example.com');
    await tester.enterText(find.byType(EditableText).last, 'green2026');
    await tap(tester, 'Sign in');
    expect((current(tester), app.signedIn), ('F08', false));
    await finish(tester);
  });

  testWidgets('a rejected application shows the reason', (tester) async {
    server.officer = _Server.person(status: 'rejected');
    await open(tester, 'O02');
    await app.enterOfficer(const Account('712345678', role: Role.officer));
    await open(tester, 'O02');
    app.me = await app.services.visits!.me();
    app.update(() {});
    await tester.pumpWidget(AgriNexApp(key: UniqueKey(), home: 'O03'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Not readable'), findsOneWidget);
    await tap(tester, 'Apply again');
    expect(current(tester), 'O01');
    await tap(tester, 'Submit');
    expect(find.text('Enter a mobile number like 71 234 5678'), findsOneWidget);
    expect(server.calls.where((c) => c.contains('apply')), isEmpty);
    await finish(tester);
  });

  testWidgets('an officer changes the fee', (tester) async {
    server.officer = _Server.person();
    await open(tester, 'O13', role: Role.officer);
    await app.refreshOfficer();
    await tester.pump();
    expect(find.text('Recent reviews'), findsNothing);
    await tap(tester, 'Edit details');
    expect(find.text('Full name'), findsNothing);
    await tester.enterText(find.byType(EditableText).last, '2,000');
    await tap(tester, 'Save');
    expect(app.me!.fee, 2000);
    await finish(tester);
  });

  testWidgets('a paused account is signed out with the reason', (tester) async {
    await open(tester, 'F58', role: Role.farmer);
    server
      ..refuse = 'Your account is paused. Please contact AgriNex.'
      ..refuseStatus = 403;
    await app.refreshAccount();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(app.signedIn, isFalse);
    expect(current(tester), 'F08');
    expect(find.text(server.refuse!), findsOneWidget);
    await tester.pump(const Duration(seconds: 9));
    await finish(tester);
  });

  test('notifications open the right visit', () async {
    server.officer = _Server.person();
    server.bookings.add(server.visit());
    final a = AppState(services: services(), store: MemoryStore(), clock: () => today)..enter(Role.officer, '71 234 5678');
    await a.refreshOfficer();
    Notice n(String id) => Notice(id, NoticeType.booking, 't', 'd', today, 'F43');
    expect(a.openNotice(n('booking-b1')), 'O06');
    expect(a.openRequest!.id, 'b1');
    expect(a.openNotice(n('booking-old')), 'O07');
    a.dispose();
  });

  testWidgets('a soil officer who starts the app without internet can try again', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(440, 956);
    addTearDown(tester.view.reset);
    server
      ..officer = _Server.person()
      ..internet = false;
    app = AppState(services: services(), store: MemoryStore()..values['session'] = '["71 234 5678","officer"]', clock: () => today);
    await app.start();
    expect(app.homeScreen, 'F67');
    await tester.pumpWidget(AgriNexApp(key: UniqueKey(), home: app.homeScreen));
    await tap(tester, 'Try again');
    expect(current(tester), 'F67');
    server.internet = true;
    await tap(tester, 'Try again');
    expect(current(tester), 'O04');
    expect(find.textContaining('Good morning, Test'), findsOneWidget);
    await finish(tester);
  });

  test('field names of real farmers', () {
    app = AppState(services: services(), store: MemoryStore(), clock: () => today);
    expect((app.fieldTitle, app.fieldShort), ('Field 1 · Potato plot', 'Field 1'));
    app.fieldName = 'The big field behind the school';
    expect(app.fieldShort, 'The big field b…');
    app.fieldName = ' ';
    expect(app.fieldTitle, 'Field 1');
  });
}
