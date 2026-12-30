import 'dart:convert';
import 'package:app/kit/kit.dart';
import 'package:app/screens/setup_screens.dart' show deviceIdFrom;
import 'package:app/services/app_state.dart';
import 'package:app/services/dummy_services.dart';
import 'package:app/services/http_expert.dart';
import 'package:app/services/leaf_diseases.dart';
import 'package:app/services/leaf_model.dart';
import 'package:app/services/leaf_photo.dart';
import 'package:app/services/models.dart' hide show;
import 'package:app/services/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image/image.dart' as img;
import 'screens_test.dart' show current, finish, show, tap;

Future<Uint8List> asset(String a) async => (await rootBundle.load('packages/agrinex_ui/$a')).buffer.asUint8List();
Uint8List jpg(img.Image i) => img.encodeJpg(i);

/// Plays the expert part of the backend.
class FakeExperts {
  final cases = <Map<String, Object?>>[];
  bool internet = true;
  late final client = MockClient((r) async {
    if (!internet) throw http.ClientException('down');
    http.Response json(Object? o, [int code = 200]) => http.Response.bytes(utf8.encode(jsonEncode(o)), code);
    final p = r.url.path;
    if (p.endsWith('/photo')) return http.Response.bytes(base64Decode(cases.first['photo']! as String), 200);
    if (p.endsWith('/follow-up')) {
      cases.first
        ..['question'] = (jsonDecode(r.body) as Map)['question']
        ..['expertAnswer'] = null;
      return json(cases.first);
    }
    if (r.method == 'POST') {
      final b = jsonDecode(r.body) as Map<String, dynamic>;
      cases.add({'second': '', 'secondConfidence': 0, ...b, 'id': 'case${cases.length + 1}', 'createdAt': DateTime.now().toUtc().toIso8601String(), 'expertAnswer': null});
      return json(cases.last, 201);
    }
    return json(cases);
  });
  void answer(String disease) => cases.first['expertAnswer'] = {'disease': disease, 'advice': 'Remove the leaves.', 'answeredAt': DateTime.now().toUtc().toIso8601String()};
  Services get services => Services(expert: HttpExpert(url: 'http://x', client: client), leaf: _Unsure());
}

class _Plants implements LeafDoctorClassifier {
  String? asked;
  @override
  Map<String, String> get plants => leafPlants;
  @override
  Future<LeafResult> classify(String image, {Uint8List? bytes, String plant = 'potato'}) async {
    asked = plant;
    return const LeafResult('Tomato Leaf Mold', 88, fungal: true, source: 'trained', plant: 'Tomato');
  }
}

class _Unsure implements LeafDoctorClassifier {
  @override
  Map<String, String> get plants => const {};
  @override
  Future<LeafResult> classify(String image, {Uint8List? bytes, String plant = 'potato'}) async => const LeafResult('Leaf Spot', 48, second: 'Potato Early Blight', secondConfidence: 30, fungal: true, source: 'trained');
}

void main() {
  group('Leaf photo', () {
    testWidgets('good leaf photos pass, spoiled ones do not', (tester) async {
      await tester.runAsync(() async {
        for (final a in [Img.late, Img.early, Img.healthy, Img.spot, Img.mildew, Img.wilt]) {
          expect(processPhoto(await asset(a))!.problem, isNull, reason: a);
        }
        final leaf = img.decodeImage(await asset(Img.late))!;
        expect(processPhoto(jpg(img.gaussianBlur(img.copyResize(leaf, width: 600), radius: 12)))!.problem, PhotoProblem.blurry);
        expect(processPhoto(jpg(img.adjustColor(leaf.clone(), brightness: .12)))!.problem, PhotoProblem.dark);
        final wall = img.fill(img.Image(width: 400, height: 400), color: img.ColorRgb8(150, 150, 160));
        expect(processPhoto(jpg(wall))!.problem, PhotoProblem.noLeaf);
        expect(processPhoto(jpg(img.fill(wall.clone(), color: img.ColorRgb8(250, 250, 250))))!.problem, PhotoProblem.bright);
      });
    });

    test('a file that is not a picture is refused', () {
      expect(processPhoto(Uint8List.fromList(utf8.encode('hello'))), isNull);
      expect(processPhoto(Uint8List(0)), isNull);
      expect(processPhoto(Uint8List.fromList([0xff, 0xd8, 0xff, 0xe0, 1, 2, 3])), isNull);
    });

    test('photos are made smaller, turned upright and lose the farm location', () {
      final big = img.fill(img.Image(width: 2000, height: 1000), color: img.ColorRgb8(60, 140, 50));
      big.exif.imageIfd.orientation = 6;
      big.exif.gpsIfd['GPSLatitudeRef'] = img.IfdValueAscii('N');
      final raw = jpg(big);
      expect(img.decodeJpg(raw)!.exif.gpsIfd.isEmpty, isFalse, reason: 'the test photo has a location');
      final p = img.decodeJpg(processPhoto(raw)!.bytes)!;
      expect((p.width, p.height), (640, 1280));
      expect(p.exif.gpsIfd.isEmpty, isTrue);
    });
  });

  group('Leaf model', () {
    const labels = ['potato__early_blight', 'potato__healthy', 'potato__late_blight', 'tomato__healthy', 'tomato__late_blight'];
    test('scores become a result', () {
      final r = readScores([.04, .05, .91, 0, 0], labels);
      expect((r.name, r.confidence, r.fungal, r.source, r.screen, r.plant), ('Potato Late Blight', 91, true, 'trained', 'F50', 'Potato'));
      expect(readScores([.02, .97, .01, 0, 0], labels).screen, 'F51');
      final u = readScores([.599, .0, .401, 0, 0], labels);
      expect((u.confidence, u.second, u.secondConfidence, u.screen), (59, 'Potato Late Blight', 40, 'F52'));
      expect(readScores([.6, .4, 0, 0, 0], labels).screen, 'F50');
    });
    test('only the chosen plant is compared', () {
      const scores = [.0, .0, .30, .05, .65];
      final t = readScores(scores, labels, plant: 'tomato');
      expect((t.name, t.confidence, t.fits, t.screen), ('Tomato Late Blight', 92, true, 'F50'));
      final p = readScores(scores, labels);
      expect((p.name, p.confidence, p.fits, p.screen), ('Potato Late Blight', 30, false, 'F52'), reason: 'looks like tomato: never sure');
    });
    test('a model that does not fit its labels is refused', () {
      expect(() => readScores([.5, .5], labels), throwsStateError);
      expect(() => readScores([double.nan, 0, 0, 0, 0], labels), throwsStateError);
      expect(() => readScores([.5, .5, 0, 0, 0], labels, plant: 'carrot'), throwsStateError);
      expect(() => readScores([.5, .5], ['potato__healthy', 'potato__new'], plant: 'potato'), throwsStateError);
    });
    testWidgets('the app has a name and steps for everything the model can say', (tester) async {
      await tester.runAsync(() async {
        final labels = (await rootBundle.loadString('assets/models/labels.txt')).split('\n').where((l) => l.isNotEmpty).toList();
        for (final plant in leafPlants.keys) {
          final mine = labels.where((l) => l.startsWith('${plant}__')).toList();
          expect(mine, contains('${plant}__healthy'));
          for (final l in mine.where((l) => !l.endsWith('__healthy'))) {
            final d = leafDiseases[l];
            expect(d?.steps.length, 3, reason: l);
            expect(d!.sign, isNotEmpty);
            expect(diseaseNamed(d.name), same(d), reason: 'two diseases with the name ${d.name}');
          }
        }
        expect(leafDiseases.keys.where((l) => !labels.contains(l)), isEmpty);
      });
    });
    testWidgets('the farmer chooses the plant first', (tester) async {
      final leaf = _Plants();
      await show(tester, 'F46', services: Services(leaf: leaf));
      await tap(tester, 'Scan a leaf');
      expect(find.text('Which plant is it?'), findsOneWidget);
      await tap(tester, 'Another plant');
      expect(current(tester), 'F46');
      expect(find.textContaining('does not know this plant yet'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await tap(tester, 'Scan a leaf');
      await tap(tester, 'Tomato');
      expect(current(tester), 'F47');
      expect(find.text('Tomato leaf'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Take photo'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      await tap(tester, 'Use photo');
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 1));
      expect((leaf.asked, current(tester)), ('tomato', 'F50'));
      expect(find.text('Tomato Leaf Mold'), findsOneWidget);
      expect(find.textContaining('Give plants more air'), findsOneWidget);
      expect(find.textContaining('Demo'), findsNothing);
      await finish(tester);
    });
    test('the plant of an expert case comes from its disease names', () {
      expect(plantOf(['Healthy leaf', 'Bell Pepper Bacterial Spot']), 'Bell pepper');
      expect(plantOf(['Tomato Late Blight', '']), 'Tomato');
      expect(plantOf(['', '']), 'Potato');
    });
    testWidgets('a photo of another plant gets no disease name', (tester) async {
      await show(tester, 'F52');
      app.update(() => app.leaf = const LeafResult('Tomato Late Blight', 30, second: 'Healthy leaf', source: 'trained', plant: 'Tomato', fits: false));
      await tester.pump();
      expect(find.textContaining('not look like a clear tomato leaf'), findsOneWidget);
      expect(find.text('Tomato Late Blight'), findsNothing);
      await finish(tester);
    });
    test('the model gets the middle square as RGB', () {
      final p = img.fill(img.Image(width: 300, height: 100), color: img.ColorRgb8(0, 0, 255));
      img.fillRect(p, x1: 100, y1: 0, x2: 199, y2: 99, color: img.ColorRgb8(255, 0, 0));
      final b = modelInput(img.encodePng(p), 8);
      expect(b.length, 8 * 8 * 3);
      expect(b.sublist(4 * 24 + 12, 4 * 24 + 15), [255, 0, 0]);
    });
    testWidgets('without a trained model a real photo gets no disease name', (tester) async {
      await tester.runAsync(() async {
        final r = await DummyLeafDoctor().classify(Img.late, bytes: Uint8List(3));
        expect((r.checked, r.screen, r.source), (false, 'F52', 'demo'));
      });
      await show(tester, 'F52');
      app.update(() => app.leaf = LeafResult.notChecked);
      await tester.pump();
      expect(find.textContaining('not trained yet'), findsOneWidget);
      expect(find.text('Potato Early Blight'), findsNothing);
      await finish(tester);
    });
  });

  test('only AgriNex codes are devices', () {
    expect(deviceIdFrom('AGX-2041'), 'AGX-2041');
    expect(deviceIdFrom('https://agrinex.example/d/AGX-2041'), 'AGX-2041');
    for (final c in [null, '', 'AGX-', 'https://example.com', 'XAGX-20411234567']) {
      expect(deviceIdFrom(c), isNull);
    }
  });

  group('Ask an expert', () {
    Future<void> settle(WidgetTester tester) async {
      // Loading the photo takes real time; the rest runs on the test clock.
      for (var i = 0; i < 8; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('from question to answer and a follow-up', (tester) async {
      final x = FakeExperts();
      await show(tester, 'F52', services: x.services);
      app.update(() => app.leaf = const LeafResult('Leaf Spot', 48, second: 'Potato Early Blight', secondConfidence: 30, source: 'trained'));
      await tap(tester, 'Ask an expert');
      await settle(tester);
      expect(current(tester), 'F53');
      expect(x.cases.single['disease'], 'Leaf Spot');
      expect(base64Decode(x.cases.single['photo']! as String).take(2), [0xff, 0xd8]);
      expect((app.scans.first.status, app.scans.first.screen), ('Expert reviewing', 'F53'));

      x.answer('Potato Early Blight');
      await tester.pump(const Duration(seconds: 10));
      await tester.pump();
      expect((app.scans.first.status, app.scans.first.name), ('Answered', 'Potato Early Blight'));
      expect(find.text('Confirmed: Potato Early Blight'), findsOneWidget);
      expect(find.text('Remove the leaves.'), findsOneWidget);

      await tap(tester, 'Ask a follow-up');
      await tester.enterText(find.byType(TextField), 'Can I still harvest?');
      await tap(tester, 'Send');
      await settle(tester);
      expect(x.cases.single['question'], 'Can I still harvest?');
      expect(app.scans.first.status, 'Expert reviewing');
      await finish(tester);
      app.dispose();
    });

    testWidgets('no internet: nothing is marked as sent', (tester) async {
      final x = FakeExperts()..internet = false;
      await show(tester, 'F52', services: x.services);
      final before = app.scans.length;
      await tap(tester, 'Ask an expert');
      await settle(tester);
      expect(find.textContaining('Check your internet'), findsOneWidget);
      expect((current(tester), app.scans.length), ('F52', before));
      await finish(tester);
    });

    testWidgets('sent photos come back after the app was closed', (tester) async {
      final x = FakeExperts();
      final photo = await tester.runAsync(() => asset(Img.spot));
      final s = AppState(services: x.services);
      await HttpExpert(url: 'http://x', client: x.client).ask(LeafResult.notChecked, photo!, field: 'Field 1', farmer: 'Test', district: 'Kandy');
      x.answer('Leaf Spot');
      final before = s.scans.length;
      await s.refreshCases();
      await s.refreshCases();
      expect(s.scans.length, before + 1);
      expect((s.scans.first.name, s.scans.first.status, s.scans.first.bytes!.length), ('Leaf Spot', 'Answered', photo.length));
      s.dispose();
      s.device.dispose();
    });
  });

  testWidgets('the fungal risk switch lowers the watering target', (tester) async {
    await show(tester, 'F50');
    await tester.ensureVisible(find.byType(Toggle));
    await tester.tap(find.byType(Toggle));
    await tester.pump();
    expect((app.reduceWatering, app.device.lessWater), (false, false));
    expect(find.textContaining('Turn on to reduce watering'), findsOneWidget);
    await tester.tap(find.byType(Toggle));
    await tester.pump();
    expect((app.device.lessWater, app.device.reading.target), (true, (40, 60)));
    await finish(tester);
  });
}
