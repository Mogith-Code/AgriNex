import 'package:app/kit/kit.dart';
import 'package:app/main.dart';
import 'package:app/routes.dart';
import 'package:app/services/app_state.dart';
import 'package:app/services/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemChannels;
import 'package:flutter_test/flutter_test.dart';

Future<void> show(WidgetTester tester, String id, {Size size = const Size(440, 956), double text = 1, Services? services}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = text;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  app = AppState(services: services);
  await tester.pumpWidget(AgriNexApp(key: UniqueKey(), home: id));
  await tester.pump(const Duration(milliseconds: 500));
}

/// Finish timers from splash, analysing and countdown screens.
Future<void> finish(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 3));
  await tester.pump(const Duration(seconds: 1));
  await tester.pumpWidget(const SizedBox());
  app.device.stop();
  await tester.pump(const Duration(seconds: 4)); // the browser closes its picture decoders after 3 seconds
}

Future<void> tap(WidgetTester tester, String text) async {
  final f = find.text(text).hitTestable();
  if (f.evaluate().isEmpty) await tester.ensureVisible(find.text(text).first);
  await tester.pump();
  await tester.tap(find.text(text).hitTestable().first);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 900));
  await tester.pump(const Duration(milliseconds: 600));
}

String current(WidgetTester tester) => (tester.widgetList<KeyedSubtree>(find.byType(KeyedSubtree)).map((k) => k.key).whereType<ValueKey<String>>().last).value;

void main() {
  test('all 89 phone screens exist', () => expect(screens.length, 89));

  for (final (name, size, text) in [('design size', const Size(440, 956), 1.0), ('small phone', const Size(360, 640), 1.0), ('large text', const Size(390, 844), 1.3)]) {
    group('No layout errors at $name', () {
      for (final id in screens.keys) {
        testWidgets(id, (tester) async {
          await show(tester, id, size: size, text: text);
          expect(tester.takeException(), isNull);
          await finish(tester);
        });
      }
    });
  }

  group('Flows', () {
    testWidgets('a new account with email, then the profile with a mobile number', (tester) async {
      await show(tester, 'F05');
      await tap(tester, 'Create account');
      expect(find.text('Enter an email like you@example.com'), findsOneWidget);
      expect(find.text('Use at least 8 characters'), findsOneWidget);
      await tester.enterText(find.byType(EditableText).first, 'New.Farmer@example.com');
      await tester.enterText(find.byType(EditableText).last, 'green2026');
      expect(tester.widget<EditableText>(find.byType(EditableText).last).obscureText, isTrue);
      await tap(tester, 'Show');
      expect(tester.widget<EditableText>(find.byType(EditableText).last).obscureText, isFalse);
      await tap(tester, 'Create account');
      expect(current(tester), 'F09');
      expect((app.name, app.phone, app.plan), ('', '', 'Free'), reason: 'a new farmer gets no sample data');
      await tester.enterText(find.byType(EditableText).first, 'Test Farmer');
      await tap(tester, 'Continue');
      expect(current(tester), 'F09');
      await tester.enterText(find.byType(EditableText).at(1), '77 999 0000');
      await tester.pump(const Duration(seconds: 4)); // the message leaves the button
      await tester.pump(const Duration(seconds: 1));
      await tap(tester, 'Continue');
      expect(current(tester), 'F10');
      await finish(tester);
    });

    testWidgets('Google opens the sample farmer', (tester) async {
      await show(tester, 'F08');
      await tap(tester, 'Continue with Google');
      expect(current(tester), 'F19');
      expect(app.name, 'Mogith Chandrakumar');
      await finish(tester);
    });

    testWidgets('the keyboard goes from the email to the password, then signs in', (tester) async {
      await show(tester, 'F08');
      await tester.enterText(find.byType(EditableText).first, 'mogith@agrinex.lk');
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pump();
      expect(tester.widget<EditableText>(find.byType(EditableText).last).focusNode.hasFocus, isTrue);
      await tester.enterText(find.byType(EditableText).last, 'green2026');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pump(const Duration(milliseconds: 600));
      expect(current(tester), 'F19');
      await finish(tester);
    });

    testWidgets('a wrong password, then a reset link', (tester) async {
      await show(tester, 'F08');
      await tester.enterText(find.byType(EditableText).first, 'mogith@agrinex.lk');
      await tester.enterText(find.byType(EditableText).last, 'short');
      await tap(tester, 'Sign in');
      expect(find.text('Wrong email or password'), findsOneWidget);
      expect(app.signedIn, isFalse);
      await tester.pump(const Duration(seconds: 4)); // the message leaves the button
      await tester.pump(const Duration(seconds: 1));
      await tap(tester, 'Forgot password?');
      expect(current(tester), 'F08B');
      await tap(tester, 'Send reset link');
      expect(find.text('Enter an email like you@example.com'), findsOneWidget);
      await tester.enterText(find.byType(EditableText).hitTestable(), 'mogith@agrinex.lk');
      await tap(tester, 'Send reset link');
      expect(current(tester), 'F08C');
      await tester.pump(const Duration(seconds: 4));
      await tester.pump(const Duration(seconds: 1));
      await tap(tester, 'Back to sign in');
      expect(current(tester), 'F08');
      await finish(tester);
    });

    testWidgets('the entry pages move with Next, a swipe and Back', (tester) async {
      Future<void> settle() async {
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 400));
        }
      }

      await show(tester, 'F02');
      expect(find.text('Know what to plant next').hitTestable(), findsOneWidget);
      await settle();
      await tester.tap(find.bySemanticsLabel('Show the plant'));
      await settle();
      expect(find.text('Potato · good soil match'), findsOneWidget);
      await tap(tester, 'Next');
      expect(find.text('Water automatically').hitTestable(), findsOneWidget);
      expect(find.text('Soil moisture 52%'), findsNothing);
      await tester.tap(find.bySemanticsLabel('Water the plant'));
      await settle();
      expect(find.text('Soil moisture 52%'), findsOneWidget);
      await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
      await settle();
      expect(find.text('Spot leaf disease early').hitTestable(), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Scan the leaf'));
      await settle();
      expect(find.text('Early blight found'), findsOneWidget);
      expect(await tester.binding.handlePopRoute(), isTrue);
      await settle();
      expect(find.text('Water automatically').hitTestable(), findsOneWidget);
      await tap(tester, 'Skip');
      expect(current(tester), 'F05');
      await finish(tester);
    });

    testWidgets('the SMS code: a wrong one, then the right one', (tester) async {
      await show(tester, 'F06');
      await tester.enterText(find.byKey(const Key('otp')), '111111');
      await tap(tester, 'Verify');
      expect(find.text('Wrong code, try again'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('otp')), '123456');
      await tap(tester, 'Verify');
      expect(current(tester), 'F09');
      await finish(tester);
    });

    testWidgets('pay by wallet fails, card works', (tester) async {
      await show(tester, 'F11');
      await tap(tester, 'Mobile wallet');
      await tap(tester, 'Pay LKR 1,500');
      expect(current(tester), 'F13');
      await tap(tester, 'Retry payment');
      await tap(tester, 'Pay LKR 1,500');
      expect(current(tester), 'F12');
      await finish(tester);
    });

    testWidgets('water now, then stop', (tester) async {
      await show(tester, 'F23');
      await tap(tester, 'Water now');
      expect(find.text('Turn the pump on for 10 minutes?'), findsOneWidget);
      await tap(tester, 'Start');
      expect(current(tester), 'F25');
      expect(find.text('Pump ON'), findsOneWidget);
      await tap(tester, 'Stop pump');
      expect(app.device.reading.pump, isFalse);
      expect(current(tester), 'F23');
      await finish(tester);
    });

    testWidgets('live screens refresh by themselves', (tester) async {
      await show(tester, 'F21');
      app.device.waterNow();
      await tester.pump(const Duration(seconds: 60));
      await tester.pump();
      expect(find.text('${app.device.reading.moisture.round()}%'), findsWidgets);
      expect(app.device.reading.moisture.round(), greaterThan(42));
      await finish(tester);
    });

    testWidgets('results opened from a link load by themselves', (tester) async {
      await show(tester, 'F35');
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(find.text('Green gram'), findsOneWidget);
      await finish(tester);
    });

    testWidgets('crop advice from the device', (tester) async {
      await show(tester, 'F29');
      await tap(tester, 'Get advice');
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 1));
      expect(current(tester), 'F35');
      expect(find.text('Demo result'), findsOneWidget);
      await tap(tester, 'Maize');
      expect(current(tester), 'F37');
      expect(find.text('Maize'), findsWidgets);
      await finish(tester);
    });

    testWidgets('an unclear leaf goes to "not sure"', (tester) async {
      await show(tester, 'F46');
      app.leafImage = Img.early;
      await show(tester, 'F48');
      app.leafImage = Img.early;
      await tap(tester, 'Use photo');
      await tester.pump(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 1));
      expect(current(tester), 'F52');
      await finish(tester);
    });

    testWidgets('free plan stops after 5 scans', (tester) async {
      await show(tester, 'F46');
      app.update(() => app.plan = 'Free');
      await tester.pump();
      await tap(tester, 'Scan a leaf');
      expect(current(tester), 'F56');
      await finish(tester);
    });

    testWidgets('watering is locked without a device', (tester) async {
      await show(tester, 'F20');
      app.update(() => app.hasDevice = false);
      await tester.pump();
      await tap(tester, 'Smart Watering');
      expect(current(tester), 'F20');
      expect(find.text('Smart Watering: Needs a device'), findsOneWidget);
      await finish(tester);
    });

    testWidgets('officer signs in and sends a report', (tester) async {
      await show(tester, 'O02');
      await tester.enterText(find.byType(EditableText).first, 'mogith@agrinex.lk');
      await tester.enterText(find.byType(EditableText).last, 'green2026');
      await tap(tester, 'Sign in');
      expect(find.text('This account is not an approved soil officer'), findsOneWidget);
      await tap(tester, 'Continue with Google');
      expect(current(tester), 'O04');
      await tap(tester, 'Asvinitha Thevaraja');
      expect(current(tester), 'O06');
      await tap(tester, 'Accept');
      expect(current(tester), 'O07');
      expect(app.requests.length, 3);
      await show(tester, 'O08');
      await tap(tester, 'Send to farmer');
      expect(current(tester), 'O09');
      expect(app.sentReports.length, 5);
      await finish(tester);
    });
  });

  group('Shared parts', () {
    testWidgets('Back on a tab goes to Home, and Back on Home leaves the app', (tester) async {
      await show(tester, 'F23');
      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(current(tester), 'F19');
      final calls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
        calls.add(c.method);
        return null;
      });
      await tester.binding.handlePopRoute();
      expect(calls, contains('SystemNavigator.pop'));
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null);
      await finish(tester);
    });
    testWidgets('the main button stays above the keyboard', (tester) async {
      await show(tester, 'F08');
      tester.view.viewInsets = const FakeViewPadding(bottom: 336);
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Create account', findRichText: true).hitTestable(), findsNothing);
      expect(tester.getRect(find.text('Sign in').hitTestable()).bottom, lessThan(956 - 336));
      await finish(tester);
    });
    testWidgets('a status is always an icon and a word', (tester) async {
      await tester.pumpWidget(const MaterialApp(home: Material(child: Column(children: [Status(Tone.good, 'Online'), Status(Tone.danger, 'Offline')]))));
      expect(find.byType(AppIcon), findsNWidgets(2));
      expect(find.text('Offline'), findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
    });
    testWidgets('a busy button cannot be tapped twice', (tester) async {
      var taps = 0;
      Widget b(bool busy) => MaterialApp(home: Material(child: Button('Pay', busy: busy, onTap: () => taps++)));
      await tester.pumpWidget(b(false));
      await tester.tap(find.byType(Button));
      await tester.pumpWidget(b(true));
      await tester.tap(find.byType(Button));
      expect(taps, 1);
      await tester.pump(const Duration(seconds: 1));
    });
  });
}
