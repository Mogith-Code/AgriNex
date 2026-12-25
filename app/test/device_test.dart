import 'dart:convert';
import 'package:app/services/app_state.dart';
import 'package:app/services/models.dart' hide show;
import 'package:app/services/realtime_device.dart';
import 'package:app/services/services.dart';
import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'screens_test.dart' show current, show, tap;

/// Plays the database and the device behind the web API.
class FakeCloud {
  FakeCloud(this.now);
  final DateTime Function() now;
  final live = <String, Object?>{'moisture': 42.4, 'ph': 6.4, 'soilTemp': 21, 'airTemp': 24, 'humidity': 78, 'pump': false, 'mode': 'auto', 'target': [40, 60], 'litresToday': 35.2, 'pumpRuns': 1, 'fault': false, 'resting': false, 'rssi': -58, 'firmware': '2.0.0', 'cmd': 0};
  Map<String, Object?> history = {};
  final commands = <Map<String, Object?>>[];
  final urls = <Uri>[];
  bool deviceOn = true, internet = true;
  int _ts = 0;

  Services services() => Services(device: RealtimeDevice(url: 'http://cloud/', id: 'AGX-2041', client: client, clock: now), setup: HttpDeviceSetup('http://device', client: client, tries: 2, pause: Duration.zero));

  void _answer(Map<String, Object?> c) {
    live['cmd'] = c['ts'];
    if (c['target'] != null) live['target'] = c['target'];
    if (c['mode'] case final String m) {
      final on = m == 'manual_on' && live['fault'] == false && live['resting'] == false;
      live
        ..['pump'] = on
        ..['mode'] = m == 'manual_on' && !on ? 'auto' : m
        ..['leftSec'] = on ? (c['waterMinutes']! as int) * 60 : 0
        ..['runFrom'] = 42.4
        ..['runLitres'] = 0;
    }
  }

  late final client = MockClient((r) async {
    urls.add(r.url);
    if (!internet) throw http.ClientException('no internet');
    http.Response json(Object? o, [int code = 200]) => http.Response.bytes(utf8.encode(jsonEncode(o)), code);
    final p = r.url.path;
    if (p.endsWith('/live.json')) {
      if (deviceOn) _ts = now().millisecondsSinceEpoch;
      return json({...live, 'ts': _ts});
    }
    if (p.endsWith('/history.json')) return json(history);
    if (p.endsWith('/commands.json')) {
      final c = {...jsonDecode(r.body) as Map<String, Object?>, 'ts': now().millisecondsSinceEpoch};
      commands.add(c);
      if (deviceOn) _answer(c);
      return json(c);
    }
    if (p == '/networks') return json([{'ssid': 'Dialog 4G', 'rssi': -80}, {'ssid': 'Farm', 'rssi': -50}, {'ssid': 'Farm', 'rssi': -70}, {'ssid': '', 'rssi': -40}]);
    if (p == '/wifi') return json({}, 202);
    if (p == '/status') return json({'connected': true});
    return json(null, 404);
  });
}

void main() {
  Future<FakeCloud> open(WidgetTester tester, String id, [void Function(FakeCloud)? before]) async {
    final cloud = FakeCloud(tester.binding.clock.now);
    before?.call(cloud);
    await show(tester, id, services: cloud.services());
    await tester.pump(const Duration(milliseconds: 200));
    return cloud;
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 20)); // no timer may be left
    app.device.dispose();
  }

  group('Real device', () {
    testWidgets('home shows the live values and follows changes', (tester) async {
      final cloud = await open(tester, 'F19');
      for (final t in ['42%', '6.4', '21°C', '24°C', '78%', 'Pump OFF · Auto mode', '35 L used · 1 pump run']) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      cloud.live['moisture'] = 33;
      await tester.pump(const Duration(seconds: 4));
      await tester.pump();
      expect(find.text('33%'), findsOneWidget);
      expect(find.text('Low'), findsOneWidget);
      await close(tester);
    });

    testWidgets('nothing is asked when no screen is open', (tester) async {
      final cloud = await open(tester, 'F19');
      await close(tester);
      final n = cloud.urls.length;
      await tester.pump(const Duration(seconds: 30));
      expect(cloud.urls.length, n);
    });

    testWidgets('water now, countdown and stop', (tester) async {
      final cloud = await open(tester, 'F23');
      await tap(tester, 'Water now');
      await tap(tester, 'Start');
      await tester.pump(const Duration(seconds: 1));
      expect(current(tester), 'F25');
      expect(cloud.commands.single, containsPair('mode', 'manual_on'));
      expect(cloud.commands.single, containsPair('waterMinutes', 10));
      expect(find.text('Pump ON'), findsOneWidget);
      expect(find.textContaining(RegExp(r'^09:5\d$')), findsOneWidget);
      await tap(tester, 'Stop pump');
      await tester.pump(const Duration(seconds: 1));
      expect(cloud.commands.last, containsPair('mode', 'manual_off'));
      expect(cloud.live['pump'], false);
      expect(current(tester), 'F23');
      await close(tester);
    });

    testWidgets('the pump screen is not shown when the pump did not start', (tester) async {
      await open(tester, 'F23', (c) => c.live['resting'] = true);
      await tap(tester, 'Water now');
      await tap(tester, 'Start');
      expect(current(tester), 'F23');
      expect(find.textContaining('The pump is resting'), findsOneWidget);
      await close(tester);
    });

    testWidgets('a device that does not answer is told to the farmer', (tester) async {
      final cloud = await open(tester, 'F23');
      cloud.deviceOn = false;
      await tap(tester, 'Stop pump');
      expect(find.textContaining('Pump is off'), findsNothing);
      for (var i = 0; i < 20 && find.textContaining('did not answer').evaluate().isEmpty; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(find.textContaining('The device did not answer'), findsOneWidget);
      await close(tester);
    });

    testWidgets('two quick commands do not lose each other', (tester) async {
      final cloud = await open(tester, 'F23');
      cloud.deviceOn = false;
      final a = app.device.setTarget(35, 55), b = app.device.stop();
      await tester.pump(const Duration(milliseconds: 100));
      expect(cloud.commands.last, allOf(containsPair('mode', 'manual_off'), containsPair('target', [35, 55])));
      expect(app.device.reading.target, (35, 55), reason: 'shown at once');
      cloud
        ..deviceOn = true
        .._answer(cloud.commands.last);
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect([await a, await b], [CommandResult.done, CommandResult.done]);
      await close(tester);
    });

    testWidgets('a new target does not switch the pump mode', (tester) async {
      final cloud = await open(tester, 'F23');
      app.device.setTarget(45, 65);
      await tester.pump(const Duration(seconds: 1));
      expect(cloud.commands.single.containsKey('mode'), isFalse);
      await close(tester);
    });

    testWidgets('sensor fault: no invented numbers, and F27 on the home card', (tester) async {
      await open(tester, 'F19', (c) => c.live..remove('moisture')..remove('humidity')..['fault'] = true);
      expect(find.text('–'), findsNWidgets(2));
      expect(find.text('No reading'), findsNWidgets(2));
      await tap(tester, 'Field 1 · Potato plot');
      expect(current(tester), 'F27');
      expect(find.text('Soil moisture: no reading'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await close(tester);
    });

    testWidgets('goes offline after 45 seconds without a new message, and comes back', (tester) async {
      final cloud = await open(tester, 'F19');
      cloud.deviceOn = false;
      for (var i = 0; i < 50; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      await tester.pump();
      expect(find.text('Offline'), findsOneWidget);
      await tap(tester, 'Field 1 · Potato plot');
      expect(current(tester), 'F28');
      cloud.deviceOn = true;
      await tester.pump(const Duration(seconds: 4));
      await tester.pump();
      expect(app.device.online, isTrue);
      await close(tester);
    });

    testWidgets('no internet at the start', (tester) async {
      for (final id in ['F18', 'F19', 'F21', 'F22', 'F25', 'F26', 'F27', 'F28', 'F29', 'F16']) {
        await open(tester, id, (c) => c.internet = false);
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull, reason: id);
        await close(tester);
      }
    });

    testWidgets('history: charts and pump runs', (tester) async {
      void fill(FakeCloud c) {
        final hour = DateTime.now().millisecondsSinceEpoch ~/ 3600000 * 3600000;
        for (var i = 1; i < 60; i++) {
          c.history['${hour - i * 3600000}'] = {'moisture': 50, 'litres': i == 30 ? 20 : 0, if (i == 30) 'runs': [{'start': hour - i * 3600000, 'seconds': 360, 'litres': 20.4, 'manual': true}]};
        }
        c.history['bad'] = 'x';
      }

      final cloud = await open(tester, 'F21', fill);
      await tester.pump();
      expect(find.text('55 L'), findsOneWidget, reason: '20 L before today + 35 L today');
      expect(cloud.urls.firstWhere((u) => u.path.contains('history')).queryParameters['orderBy'], r'"$key"');
      await close(tester);
      await open(tester, 'F22', fill);
      await tester.pump();
      expect(find.text('1 pump run'), findsOneWidget);
      expect(find.text('6 min'), findsOneWidget);
      expect(find.text('Manual'), findsOneWidget);
      await close(tester);
    });

    testWidgets('Wi-Fi setup', (tester) async {
      final cloud = await open(tester, 'F16');
      expect(find.text('Farm'), findsOneWidget, reason: 'one row for the same name');
      expect(find.text('Strong signal'), findsOneWidget);
      app.fieldName = 'Field 1';
      expect(await tester.runAsync(() => app.services.setup.connect('Farm', '12345678')), isTrue);
      expect(cloud.urls.last.path, '/status');
      await close(tester);
    });
    testWidgets('no internet since the start, then it comes back', (tester) async {
      final cloud = FakeCloud(DateTime.now)..internet = false;
      await show(tester, 'F19', services: cloud.services());
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('No internet'), findsOneWidget);
      expect(find.text('Soil moisture'), findsNothing, reason: 'no made-up readings');
      cloud.internet = true;
      await tap(tester, 'Try again');
      expect(find.text('42%'), findsOneWidget);
      cloud.internet = false;
      await tester.pump(const Duration(seconds: 6));
      expect(find.text('42%'), findsOneWidget, reason: 'the last values stay');
      await close(tester);
    });
    testWidgets('less water is sent to the device, and shown when the device confirms it', (tester) async {
      final cloud = await open(tester, 'F50');
      expect(app.device.lessWater, isFalse);
      final r = app.device.setLessWater(true);
      await tester.pump(const Duration(seconds: 2));
      expect(await r, CommandResult.done);
      expect(cloud.commands.last['lessHours'], 48);
      expect(cloud.commands.last.containsKey('mode'), isFalse);
      cloud.live['lessUntil'] = 1790000000000;
      await tester.pump(const Duration(seconds: 4));
      expect(app.device.lessWater, isTrue);
      await close(tester);
    });
  });
}
