import 'package:agrinex_ui/agrinex_ui.dart';
import 'package:app/screens/crop_screens.dart' show SoilForm;
import 'package:app/screens/setup_screens.dart' show validPhone;
import 'package:app/services/app_state.dart';
import 'package:app/services/dummy_data.dart';
import 'package:app/services/dummy_services.dart';
import 'package:app/services/services.dart';
import 'package:app/services/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Business rules', () {
    test('plan prices, and yearly = 10 months', () {
      expect({for (final p in plans) p.name: p.price}, {'Free': 0, 'Soil Report': 150, 'Smart Farm': 1500, 'Farmer Group': 1000});
      expect(planNamed('Smart Farm').amount(yearly: true), 15000);
      expect(planNamed('Smart Farm').amount(yearly: false), 1500);
    });
    test('money text', () {
      expect(money(1600), 'LKR 1,600');
      expect(money(0), 'LKR 0');
      expect(money(1234567), 'LKR 1,234,567');
    });
    test('Leaf Doctor picks the screen from the confidence', () {
      const s = 'demo';
      expect(const LeafResult('Potato Late Blight', 60, source: s).screen, 'F50');
      expect(const LeafResult('Potato Late Blight', 59, source: s).screen, 'F52');
      expect(const LeafResult('Healthy leaf', 96, source: s).screen, 'F51');
      expect(const LeafResult('Healthy leaf', 40, source: s).screen, 'F52');
    });
  });

  group('Input checks', () {
    test('Sri Lanka mobile numbers', () {
      expect(validPhone('77 123 4567'), isTrue);
      expect(validPhone('0771234567'), isTrue);
      for (final bad in ['', '77 123', '11 234 5678', '77 123 45678']) {
        expect(validPhone(bad), isFalse, reason: bad);
      }
    });
    test('soil values must be numbers in range', () {
      final f = SoilForm(const SoilReport());
      expect(f.check(), isTrue);
      expect(f.report.k, 110);
      f.values['ph'] = '14';
      f.values['n'] = 'abc';
      f.values['lab'] = ' ';
      expect(f.check(), isFalse);
      expect(f.errors.keys, unorderedEquals(['ph', 'n', 'lab']));
    });
  });

  group('Dummy services', () {
    testWidgets('sign-in code, roles and payment results', (tester) async {
      await tester.runAsync(() async {
        final auth = DummyAuth();
        expect(await auth.verify('77 123 4567', '000000'), isNull);
        expect((await auth.verify('77 123 4567', DummyAuth.code))!.role, Role.farmer);
        expect((await auth.verify('071 234 5678', DummyAuth.code))!.role, Role.officer);
        // Email and SMS open the same sample account.
        expect((await auth.signIn(' Mogith@agrinex.lk', '12345678')).id, (await auth.verify('77 123 4567', DummyAuth.code))!.id);
        expect((await auth.google(officer: true))!.role, Role.officer);
        await expectLater(auth.signIn(DummyAuth.farmerEmail, '1234567'), throwsA(isA<WrongPassword>()));
        final pay = DummyPayments();
        const who = (name: 'Test', phone: '0770000000', city: 'Kandy');
        expect((await pay.pay(item: 'Smart Farm', amount: 1500, method: 'Card', payer: who)).ok, isTrue);
        expect((await pay.pay(item: 'Smart Farm', amount: 1500, method: 'Mobile wallet', payer: who)).ok, isFalse);
      });
    });
    testWidgets('every stand-in result says it is not a trained model', (tester) async {
      await tester.runAsync(() async {
        final a = await DummyCrops().recommend(season: 'Maha', lastCrop: 'Potato', reading: DummyDevice().reading);
        expect(a.source, isNot('trained'));
        for (final (img, screen) in [(Img.late, 'F50'), (Img.healthy, 'F51'), (Img.early, 'F52')]) {
          final r = await DummyLeafDoctor().classify(img);
          expect(r.source, 'demo');
          expect(r.screen, screen);
        }
      });
    });
    testWidgets('the dummy device follows commands', (tester) async {
      final d = DummyDevice();
      d.waterNow();
      expect(d.reading.pump, isTrue);
      await tester.pump(const Duration(seconds: 5));
      expect(d.litresThisRun, greaterThan(0));
      expect(d.reading.moisture, greaterThan(42));
      d.stop();
      expect(d.reading.pump, isFalse);
      d.setAuto(true);
      d.setTarget(50, 70);
      expect(d.reading.pump, isTrue, reason: '42 % is below the new minimum');
      d.dispose();
    });
    test('saving a scan puts it first', () {
      final s = AppState();
      final before = s.scans.length;
      s.leaf = const LeafResult('Healthy leaf', 96, source: 'demo');
      s.saveScan();
      expect(s.scans.length, before + 1);
      expect(s.scans.first.name, 'Healthy leaf');
      s.device.dispose();
    });
  });
}
