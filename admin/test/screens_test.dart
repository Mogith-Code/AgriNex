import 'package:admin/kit.dart';
import 'package:admin/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> show(WidgetTester tester, String id, {Size size = const Size(1440, 1024)}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  admin = AdminState();
  // Browser focus events can arrive in the middle of a test frame; keep the focus style fixed.
  FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTouch;
  await tester.pumpWidget(AdminApp(key: UniqueKey(), home: id));
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> tap(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f.first);
  await tester.pump();
  await tester.tap(f.first);
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  test('all 13 admin screens exist', () => expect(screens.length, 13));

  for (final (name, size) in [('1440 px', const Size(1440, 1024)), ('1280 px', const Size(1280, 720)), ('1920 px', const Size(1920, 1080))]) {
    group('No layout errors at $name', () {
      for (final id in screens.keys) {
        testWidgets(id, (tester) async {
          await show(tester, id, size: size);
          expect(tester.takeException(), isNull);
        });
      }
    });
  }

  testWidgets('approve an officer', (tester) async {
    await show(tester, 'A08');
    await tap(tester, find.text('Approve'));
    expect(admin.applications.first.status, 'Active');
    expect(admin.audit.first.action, 'Approved officer');
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('a rejection needs a reason', (tester) async {
    await show(tester, 'A08');
    await tap(tester, find.text('Reject'));
    expect(admin.applications.first.status, 'Pending approval');
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('answer a scan', (tester) async {
    await show(tester, 'A09');
    await tap(tester, find.text('Send answer to farmer'));
    expect(admin.scansWaiting, 6);
    expect(admin.scans.length, 5);
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('crop rules reject a wrong range and save a good one', (tester) async {
    await show(tester, 'A11');
    final min = find.descendant(of: find.widgetWithText(Input, 'Moisture min'), matching: find.byType(EditableText));
    await tester.enterText(min, '80');
    await tap(tester, find.text('Save changes'));
    expect(admin.rules.first.mMin, 40);
    await tester.enterText(min, '45');
    await tap(tester, find.text('Save changes'));
    expect(admin.rules.first.mMin, 45);
    await tester.pump(const Duration(seconds: 6));
  });

  testWidgets('a page refreshes when the data changes', (tester) async {
    await show(tester, 'A09');
    expect(find.text('7 low-confidence scans need expert review'), findsOneWidget);
    admin.answer(admin.scans.first, 'Leaf Spot');
    await tester.pump();
    expect(find.text('6 low-confidence scans need expert review'), findsOneWidget);
  });

  testWidgets('search farmers', (tester) async {
    await show(tester, 'A04');
    await tester.enterText(find.descendant(of: find.widgetWithText(SearchField, 'Search farmers'), matching: find.byType(EditableText)), 'dilani');
    await tester.pump();
    expect(find.text('Dilani Silva'), findsOneWidget);
    expect(find.text('Mogith Chandrakumar'), findsNothing);
  });
}
