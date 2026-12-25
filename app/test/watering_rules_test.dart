import 'package:app/services/watering_rules.dart';
import 'package:flutter_test/flutter_test.dart';

Duration m(num minutes) => Duration(seconds: (minutes * 60).round());

void main() {
  group('Watering rules (same as the firmware)', () {
    test('pump starts below the minimum and stops at the maximum', () {
      final r = WateringRules();
      r.decide(40, m(0));
      expect(r.pumpOn, isFalse, reason: '40 % is not below the minimum');
      r.decide(39.9, m(1));
      expect(r.pumpOn, isTrue);
      r.decide(50, m(2));
      expect(r.pumpOn, isTrue, reason: 'keeps going between the two limits');
      r.decide(60, m(3));
      expect(r.pumpOn, isFalse);
      r.decide(50, m(4));
      expect(r.pumpOn, isFalse, reason: 'stays off between the two limits');
      expect(r.runs, 1);
    });

    test('stops after 20 minutes, then rests for 10 minutes', () {
      final r = WateringRules()..decide(20, m(0));
      r.decide(20, m(19.9));
      expect(r.pumpOn, isTrue);
      r.decide(20, m(20));
      expect(r.pumpOn, isFalse);
      r.decide(20, m(29.9));
      expect(r.pumpOn, isFalse, reason: 'still resting');
      r.decide(20, m(30));
      expect(r.pumpOn, isTrue);
    });

    test('Water now runs for 10 minutes and goes back to auto', () {
      final r = WateringRules()..mode = PumpMode.manualOn;
      r.decide(50, m(0));
      expect(r.pumpOn, isTrue);
      r.decide(50, m(9.9));
      expect(r.pumpOn, isTrue);
      r.decide(50, m(10));
      expect(r.pumpOn, isFalse);
      expect(r.mode, PumpMode.auto);
    });

    test('Water now cannot skip the rest time', () {
      final r = WateringRules()..decide(20, m(0));
      r.decide(20, m(20));
      r.mode = PumpMode.manualOn;
      r.decide(20, m(21));
      expect(r.pumpOn, isFalse);
    });

    test('Water now never passes 20 minutes', () {
      final r = WateringRules()
        ..manualFor = m(60)
        ..mode = PumpMode.manualOn
        ..decide(50, m(0));
      r.decide(50, m(20));
      expect(r.pumpOn, isFalse);
    });

    test('Stop pump keeps it off, even when dry', () {
      final r = WateringRules()..decide(20, m(0));
      r.mode = PumpMode.manualOff;
      r.decide(10, m(1));
      expect(r.pumpOn, isFalse);
    });

    test('no moisture reading pauses watering', () {
      final r = WateringRules()..decide(20, m(0));
      r.decide(null, m(1));
      expect(r.pumpOn, isFalse);
      r.mode = PumpMode.manualOn;
      r.decide(null, m(2));
      expect(r.pumpOn, isFalse);
    });
  });
}
