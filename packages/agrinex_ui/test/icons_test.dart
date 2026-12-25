import 'package:agrinex_ui/agrinex_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('every icon parses and draws', (tester) async {
    await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr, child: Wrap(children: [for (final i in Ic.values) AppIcon(i)])));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(AppIcon), findsNWidgets(Ic.values.length));
  });

  test('dummy mode is the default for every service', () {
    expect(AppConfig.useDummy, isTrue);
    expect([AppConfig.dummyAuth, AppConfig.dummyPayments, AppConfig.dummyData, AppConfig.dummyDevice, AppConfig.dummyModels], everyElement(isTrue));
  });
}
