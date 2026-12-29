import 'dart:convert';
import 'package:app/main.dart';
import 'package:app/services/account.dart';
import 'package:app/services/app_state.dart';
import 'package:app/services/dummy_services.dart';
import 'package:app/services/http_account.dart';
import 'package:app/services/local_store.dart';
import 'package:app/services/models.dart';
import 'package:app/services/services.dart';
import 'package:app/services/share.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'screens_test.dart' show current, finish, tap;

/// A server that has a list of notifications.
class _News extends DummyNotices {
  List<Notice> list = [];
  List<String> read = [];
  @override
  Future<List<Notice>> fetch() async => list;
  @override
  Future<void> markRead(List<String> ids) async => read = ids;
}

void main() {
  var time = DateTime(2027, 1, 31, 9);
  late MemoryStore store;
  AppState start([Services? services]) => AppState(services: services, store: store, clock: () => time);
  setUp(() {
    time = DateTime(2027, 1, 31, 9);
    store = MemoryStore();
  });
  tearDown(() => AppState.onNotice = null);

  group('Dates', () {
    test('months of different length', () {
      expect(addMonths(DateTime(2027, 1, 31), 1), DateTime(2027, 2, 28));
      expect(addMonths(DateTime(2027, 12, 31), 2), DateTime(2028, 2, 29));
      expect(addMonths(DateTime(2026, 10, 19), 12), DateTime(2027, 10, 19));
      expect(nextMonth(DateTime(2026, 12, 5)), DateTime(2027, 1));
    });
    test('Maha belongs to the year it started', () {
      expect(seasonKey('Maha', DateTime(2026, 11, 1)), seasonKey('Maha', DateTime(2027, 2, 1)));
      expect(seasonKey('Maha', DateTime(2027, 11, 1)), isNot(seasonKey('Maha', DateTime(2027, 2, 1))));
    });
    test('clock', () => expect([clockTime(DateTime(2026, 1, 1, 0, 5)), clockTime(DateTime(2026, 1, 1, 12)), clockTime(DateTime(2026, 1, 1, 18, 10))], ['12:05 AM', '12:00 PM', '6:10 PM']));
  });

  group('Accounts', () {
    test('a new number starts empty on the Free plan', () {
      final a = start();
      expect(a.enter(Role.farmer, '77 999 0000'), isFalse);
      expect([a.name, a.plan, a.payments, a.notices, a.scans, a.hasDevice, a.freeScansLeft()], ['', 'Free', isEmpty, isEmpty, isEmpty, false, 5]);
      a.dispose();
    });

    test('the session and profile stay after closing the app', () async {
      final a = start()..enter(Role.farmer, '77 999 0000');
      a.update(() {
        a.name = 'Test Farmer';
        a.landAcres = 2.5;
        a.settingUp = false;
        a.alerts['Soil warnings'] = false;
      });
      await a.pay();
      a.dispose();
      final b = start();
      await b.start();
      expect([b.signedIn, b.homeScreen, b.name, b.landAcres, b.plan, b.payments.length, b.alerts['Soil warnings'], b.phone], [true, 'F20', 'Test Farmer', 2.5, 'Smart Farm', 1, false, '77 999 0000']);
      await b.signOut();
      b.dispose();
      final c = start();
      await c.start();
      expect([c.signedIn, c.homeScreen], [false, 'F02']);
      // The other account of this phone does not see it, the same one does.
      c.enter(Role.farmer, '71 000 1111');
      expect(c.name, '');
      await c.signOut();
      expect(c.enter(Role.farmer, '0779990000'), isTrue);
      expect(c.name, 'Test Farmer');
      c.dispose();
    });

    test('an email account keeps its own data, whatever number is typed', () async {
      final a = start()..enter(Role.farmer, '', id: 'a@example.com', name: 'From Google');
      expect(a.name, 'From Google');
      a.update(() {
        a.phone = '77 999 0000';
        a.name = 'Farmer A';
        a.settingUp = false;
      });
      a.dispose();
      final b = start();
      await b.start();
      expect([b.signedIn, b.accountId, b.phone, b.name], [true, 'a@example.com', '77 999 0000', 'Farmer A']);
      await b.signOut();
      // Another person who types the same number does not get in.
      expect(b.enter(Role.farmer, '77 999 0000', id: 'b@example.com'), isFalse);
      expect(b.name, '');
      b.dispose();
    });

    test('an unfinished profile continues, an officer goes to the officer app', () async {
      final a = start()..enter(Role.farmer, '77 999 0000');
      a.update(() => a.settingUp = true);
      a.dispose();
      final b = start();
      await b.start();
      expect(b.homeScreen, 'F09');
      b.name = 'Test Farmer';
      await b.pay();
      expect(b.homeScreen, 'F14'); // paid: not to the plans again
      await b.signOut();
      b.enter(Role.officer, '71 234 5678');
      b.dispose();
      final c = start();
      await c.start();
      expect([c.role, c.homeScreen], [Role.officer, 'O04']);
      c.dispose();
    });

    test('broken saved data does not stop the app', () async {
      store.values['session'] = '["77 999 0000","farmer"]';
      store.values['account.779990000'] = '{"demo":1}';
      final a = start();
      await a.start();
      expect([a.signedIn, a.plan], [true, 'Free']);
      a.dispose();
    });

    test('the development user never contains the phone number', () async {
      final auth = DummyAuth()..as('77 999 0000');
      expect((await auth.headers())['X-Dev-User'], isNot(contains('999')));
      auth.as('a@example.com');
      expect((await auth.headers())['X-Dev-User'], matches(r'^farmer-\d+$'));
      auth.as('77 123 4567');
      expect((await auth.headers())['X-Dev-User'], 'farmer-1');
    });
  });

  group('Plans', () {
    AppState farmer() => start()..enter(Role.farmer, '77 999 0000');

    test('paying gives a plan, a receipt and a notification', () async {
      final a = farmer()..chosenPlan = 'Soil Report';
      expect(await a.pay(), isTrue);
      expect([a.plan, a.renewsAt, a.receipt!.amount, a.receipt!.period], ['Soil Report', DateTime(2027, 2, 28, 9), 150, '31 Jan – 27 Feb 2027']);
      expect(a.receipt!.receipt, startsWith('AGR-'));
      expect(a.notices.single.title, 'Payment received: LKR 150');
      a.dispose();
    });

    test('a declined payment changes nothing but the history', () async {
      final a = farmer()..payMethod = 'Mobile wallet';
      expect(await a.pay(), isFalse);
      expect([a.plan, a.payments.single.ok, a.receipt, a.payError], ['Free', false, null, 'Mobile wallet was declined']);
      a.dispose();
    });

    test('yearly: 12 months for the price of 10', () async {
      final a = farmer()..yearly = true;
      await a.pay();
      expect([a.receipt!.amount, a.renewsAt, a.planYearly], [15000, DateTime(2028, 1, 31, 9), true]);
      a.dispose();
    });

    test('paying early loses no days, and an old plan ends', () async {
      final a = farmer();
      await a.pay();
      time = DateTime(2027, 2, 10, 9);
      await a.pay();
      expect(a.renewsAt, DateTime(2027, 3, 28, 9));
      time = DateTime(2027, 3, 28, 10);
      a.hasDevice = true;
      a.checkPlan();
      expect([a.plan, a.hasDevice, a.renewsAt, a.notices.first.title], ['Free', false, null, 'Your Smart Farm plan has ended']);
      a.dispose();
    });

    test('free scans start again on the 1st', () {
      final a = farmer()..freeScansUsed = 5;
      expect(a.scansLeft, isFalse);
      time = DateTime(2027, 2, 1);
      expect(a.freeScansLeft(), 5);
      a.dispose();
    });

    test('one free crop advice in a season', () async {
      final a = farmer()..season = 'Maha';
      await a.analyseCrops();
      expect(a.canGetAdvice, isFalse);
      await expectLater(a.analyseCrops(), throwsA(isA<Exception>()));
      a.season = 'Yala';
      expect(a.canGetAdvice, isTrue);
      a.season = 'Maha';
      a.plan = 'Soil Report';
      expect(a.canGetAdvice, isTrue);
      a.dispose();
    });
  });

  group('Notifications', () {
    test('three new ones today in the sample account; the settings only stop the message', () {
      final shown = <String>[];
      AppState.onNotice = (n) => shown.add(n.id);
      final a = start();
      expect(a.newNotices, 3);
      a.alerts['Watering alerts'] = false;
      Notice n(String id, {bool critical = false}) => Notice(id, NoticeType.watering, 't', 'd', a.now(), 'F22', critical: critical);
      a
        ..addNotice(n('a'))
        ..addNotice(n('b', critical: true))
        ..addNotice(n('b', critical: true));
      expect(shown, ['b']);
      expect(a.notices.where((x) => x.id == 'a' || x.id == 'b').length, 2);
      a.readNotices();
      expect(a.newNotices, 0);
      a.dispose();
    });

    test('from the server: new ones are shown once, read ones stay quiet', () async {
      final shown = <String>[], news = _News();
      AppState.onNotice = (n) => shown.add(n.id);
      final a = start(Services(notices: news))..enter(Role.farmer, '77 999 0000');
      news.list = [Notice('x', NoticeType.payment, 'X', '', time, 'F64'), Notice('y', NoticeType.payment, 'Y', '', time, 'F64', read: true)];
      a.alerts['Payment updates'] = true;
      await a.refreshAccount();
      await a.refreshAccount();
      expect(shown, ['x']);
      expect(a.notices.length, 2);
      a.openNotice(a.notices.firstWhere((n) => n.id == 'x'));
      expect(news.read, ['x']);
      a.dispose();
    });
  });

  group('PayHere through the backend', () {
    HttpPayments make(List<String> states, List<http.Request> log, {bool opens = true, int amount = 1500, List<Uri>? opened}) {
      var i = 0;
      Map<String, Object?> pay(String s) => {
            'id': 'P1', 'plan': 'Smart Farm', 'yearly': false, 'amount': amount, 'status': s, 'createdAt': '2027-01-31T09:00:00Z', 'paidAt': s == 'paid' ? '2027-01-31T09:01:00Z' : null,
            'receiptNo': s == 'paid' ? 'AGR-1' : null, 'payhereRef': '32', 'method': 'Card ending 4564', 'periodStart': '2027-01-31T09:01:00Z', 'periodEnd': '2027-02-28T09:01:00Z',
          };
      return HttpPayments(
        url: 'http://x',
        headers: () async => {'Authorization': 'Bearer t'},
        pause: const Duration(milliseconds: 1),
        open: (u) async {
          opened?.add(u);
          return opens;
        },
        client: MockClient((r) async {
          log.add(r);
          if (r.method == 'POST') return http.Response(jsonEncode({'payment': pay('pending'), 'checkoutUrl': 'http://x/pay/abc'}), 201);
          final s = states[i < states.length - 1 ? i++ : i];
          return s == 'offline' ? throw http.ClientException('x') : http.Response(jsonEncode(pay(s)), 200);
        }),
      );
    }

    const who = (name: 'A', phone: '0770000000', city: 'Kandy');
    Future<PaymentResult> go(HttpPayments p) => p.pay(item: 'Smart Farm', amount: 1500, method: 'Card', payer: who);

    test('opens the page and waits for the bank, also without internet for a moment', () async {
      final log = <http.Request>[], opened = <Uri>[];
      final r = await go(make(['pending', 'offline', 'paid'], log, opened: opened));
      expect([r.ok, r.payment!.receipt, opened.single.toString()], [true, 'AGR-1', 'http://x/pay/abc']);
      expect(log.first.headers['Authorization'], 'Bearer t');
      expect(jsonDecode(log.first.body), isNot(contains('amount'))); // the server decides the price
    });
    test('declined, cancelled and stopped', () async {
      expect((await go(make(['failed'], []))).reason, 'Payment was declined');
      expect((await go(make(['cancelled'], []))).reason, 'Payment was cancelled');
      final p = make(['pending'], []), wait = go(p);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      p.stopWaiting();
      expect((await wait).unsure, isTrue);
    });
    test('stops when the page does not open or the price is different', () async {
      await expectLater(go(make(['paid'], [], opens: false)), throwsA(isA<Exception>()));
      await expectLater(go(make(['paid'], [], amount: 1600)), throwsA(isA<Exception>()));
    });
  });

  test('the receipt file is a PDF and says when it is a demo', () async {
    final p = Payment(id: '1', plan: 'Smart Farm', amount: 1500, at: DateTime(2026, 10, 19), receipt: 'AGR-1', ref: 'DEMO', method: 'Card (demo)', from: DateTime(2026, 10, 19), to: DateTime(2026, 11, 19));
    expect(latin1.decode((await receiptPdf(p)).sublist(0, 5)), '%PDF-');
    expect(receiptText(p), allOf(contains('19 Oct – 18 Nov 2026'), contains('LKR 1,500'), contains('no money was taken')));
  });

  group('Screens', () {
    Future<void> show(WidgetTester t, String id, {String phone = '77 999 0000', void Function(AppState a)? also}) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(440, 956);
      addTearDown(t.view.reset);
      app = start()..enter(Role.farmer, phone);
      also?.call(app);
      await t.pumpWidget(AgriNexApp(key: UniqueKey(), home: id));
      await t.pump(const Duration(milliseconds: 500));
    }

    for (final id in ['F19', 'F20', 'F55', 'F56', 'F57', 'F58', 'F59', 'F60', 'F63', 'F64', 'F09']) {
      testWidgets('$id with a new account', (t) async {
        await show(t, id);
        expect(t.takeException(), isNull);
        expect(find.textContaining('Mogith'), findsNothing);
        await finish(t);
      });
    }

    testWidgets('a signed-in farmer skips the welcome screens', (t) async {
      await show(t, 'F01', phone: '77 123 4567');
      await t.pump(const Duration(seconds: 2));
      await t.pump(const Duration(seconds: 1));
      expect(current(t), 'F19');
      await finish(t);
    });

    testWidgets('a device needs Smart Farm', (t) async {
      await show(t, 'F59');
      await tap(t, 'Add field');
      await tap(t, 'Save field');
      expect([current(t), app.hasDevice], ['F59', false]);
      await tap(t, 'Add device');
      expect(find.text('Smart Farm plan needed'), findsOneWidget);
      await tap(t, 'See plan');
      expect(current(t), 'F61');
      await finish(t);
    });

    testWidgets('leaving Smart Farm warns about the device', (t) async {
      await show(t, 'F61', phone: '77 123 4567', also: (a) => a.chosenPlan = 'Soil Report');
      await tap(t, 'Switch to Soil Report');
      expect(find.textContaining('Your device must be returned'), findsOneWidget);
      await tap(t, 'Keep plan');
      expect(current(t), 'F61');
      await finish(t);
    });

    testWidgets('a message on the screen opens its page', (t) async {
      await show(t, 'F19', phone: '77 123 4567');
      app.addNotice(Notice('n1', NoticeType.watering, 'Watering finished: 12 L used', 'Field 1', app.now(), 'F22'));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(find.text('Watering finished: 12 L used'), findsOneWidget);
      await tap(t, 'View');
      expect(current(t), 'F22');
      expect(app.notices.first.read, isTrue);
      await finish(t);
    });
  });
}
