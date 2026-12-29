import 'package:app/services/watering_rules.dart';
import 'package:flutter_test/flutter_test.dart';
import 'firmware_trace.dart';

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
      final r = WateringRules()..setMode(PumpMode.manualOn, m(0));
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
      r.setMode(PumpMode.manualOn, m(21));
      r.decide(20, m(21));
      expect(r.pumpOn, isFalse);
    });

    test('Water now never passes 20 minutes', () {
      final r = WateringRules()
        ..setMode(PumpMode.manualOn, m(0), minutes: 20)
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

    test('Water now during an automatic run gets its full time', () {
      final r = WateringRules()..decide(20, m(0));
      r.setMode(PumpMode.manualOn, m(8), minutes: 5);
      r.decide(50, m(12.9));
      expect(r.pumpOn, isTrue);
      expect(r.left(m(12)), m(1));
      r.decide(50, m(13));
      expect(r.pumpOn, isFalse);
    });

    test('gives the same answers as the ESP32 code in 800 steps', () {
      final r = WateringRules();
      for (final (ms, moisture, op, pump, mode, left) in firmwareTrace) {
        final t = Duration(milliseconds: ms), w = op.split(' ');
        switch (w.first) {
          case 'on':
            r.setMode(PumpMode.manualOn, t, minutes: int.parse(w[1]));
          case 'off':
            r.setMode(PumpMode.manualOff, t);
          case 'auto':
            r.setMode(PumpMode.auto, t);
          case 'target':
            r
              ..min = int.parse(w[1])
              ..max = int.parse(w[2]);
        }
        r.decide(moisture, t);
        expect((r.pumpOn, r.mode.wire, r.left(t).inMilliseconds), (pump, mode, left), reason: 'at $ms ms after "$op"');
      }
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
