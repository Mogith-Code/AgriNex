import 'dart:convert';
import 'package:app/services/http_crops.dart';
import 'package:app/services/models.dart' hide show;
import 'package:app/services/services.dart';
import 'package:app/services/app_state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'screens_test.dart' show show, tap, current, finish;

Map<String, Object?> crop(String name, int score) => {
      'crop': name, 'score': score, 'source': 'rules', 'reasons': ['Adds nitrogen after potato', 'Suits your soil pH 6.4', 'Suits your soil moisture 42%'],
      'watch': ['Your air temperature is 16°C. This crop likes 18–27°C.'], 'days': null, 'waterNeed': 'Medium', 'target': [45, 65], 'tips': 'Sow direct.',
      'schedule': [{'when': 'Before planting', 'product': 'Compost', 'kgPerAcre': 4047}],
    };
final answer = {
  'source': 'rules', 'basedOn': 'sensors', 'results': [crop('Carrot', 93), crop('Beans', 89), crop('Maize', 86)],
  'avoid': ['Tomato', 'Chilli', 'Brinjal'], 'avoidReason': 'Same family as potato; they share soil diseases.',
  'plan': [for (final (s, c) in [('Maha 2026/27', 'Beans'), ('Yala 2027', 'Carrot'), ('Maha 2027/28', 'Potato')]) {'season': s, 'crop': c, 'reason': 'Because', 'target': [45, 65]}],
};
http.Response reply(Object body, [int code = 200]) => http.Response.bytes(utf8.encode(jsonEncode(body)), code);

void main() {
  const reading = Reading(moisture: 42, ph: double.nan, soilTemp: 21, airTemp: 16, humidity: 78);
  group('Crop advice from the backend', () {
    test('sends only real readings and reads the answer', () async {
      late Map<String, dynamic> sent;
      final s = HttpCrops(url: 'http://x', token: () async => 'abc', client: MockClient((r) async {
        expect(r.headers['Authorization'], 'Bearer abc');
        sent = jsonDecode(r.body) as Map<String, dynamic>;
        return reply(answer);
      }));
      expect(s.detail('Carrot'), isNull);
      final a = await s.recommend(season: 'Maha', lastCrop: 'Potato', reading: reading, report: const SoilReport());
      expect((sent['readings'] as Map).containsKey('ph'), isFalse);
      expect(sent['soilReport'], {'N': 18, 'P': 24, 'K': 110, 'pH': 6.4, 'EC': 0.8});
      expect(a.crops.first.image, isNull);
      expect(a.plan.first.target, (45, 65));
      expect(s.detail('Carrot')!.fertilizer.single, ('Before planting', 'Compost', '4,047 kg'));
    });

    Future<String> failure(MockClientHandler h) async {
      try {
        await HttpCrops(url: 'http://x', client: MockClient(h)).recommend(season: 'Maha', lastCrop: 'Potato', reading: reading);
      } on ApiException catch (e) {
        return e.message;
      }
      return 'no error';
    }

    test('gives clear messages', () async {
      expect(await failure((_) async => throw http.ClientException('down')), contains('Check your internet'));
      expect(await failure((_) async => reply({'detail': 'There are no soil readings yet.'}, 422)), 'There are no soil readings yet.');
      expect(await failure((_) async => reply({'detail': [{'msg': 'technical'}]}, 422)), contains('Something went wrong'));
      expect(await failure((_) async => http.Response('<html>', 502)), contains('Something went wrong'));
      expect(await failure((_) async => reply({'results': 3})), contains('Something went wrong'));
    });

    Services services(MockClientHandler h) => Services(crops: HttpCrops(url: 'http://x', client: MockClient(h)));

    testWidgets('from advice to a saved plan', (tester) async {
      await show(tester, 'F29', services: services((_) async => reply(answer)));
      await tap(tester, 'Get advice');
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      expect(current(tester), 'F35');
      expect(find.text('93%'), findsOneWidget);
      await tap(tester, 'Carrot');
      expect(current(tester), 'F37');
      expect(find.textContaining('This crop likes 18–27°C'), findsOneWidget);
      await tap(tester, 'Make a rotation plan');
      expect(current(tester), 'F38');
      expect(find.text('Season 2 · Yala 2027'), findsOneWidget);
      expect(find.text('Use Beans settings on your device'), findsOneWidget);
      await tap(tester, 'Save plan');
      expect(current(tester), 'F39');
      expect(app.device.reading.target, (45, 65));
      await finish(tester);
    });

    testWidgets('a problem brings the farmer back with a message', (tester) async {
      await show(tester, 'F29', services: services((_) async => throw http.ClientException('down')));
      await tap(tester, 'Get advice');
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.textContaining('Check your internet'), findsOneWidget);
      expect(current(tester), 'F29');
      await finish(tester);
    });

    testWidgets('a crop without advice asks for it', (tester) async {
      await show(tester, 'F37', services: services((_) async => reply(answer)));
      expect(find.byWidgetPredicate((w) => w is Text && w.data == 'Get crop advice'), findsOneWidget);
      await finish(tester);
    });
  });
}
