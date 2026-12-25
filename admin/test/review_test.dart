import 'dart:convert';
import 'package:admin/kit.dart';
import 'package:admin/main.dart';
import 'package:admin/review_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'screens_test.dart' show tap;

void main() {
  testWidgets('A09 shows real scans and sends the answer', (tester) async {
    final photo = await tester.runAsync(() async => (await rootBundle.load('packages/agrinex_ui/${Img.late}')).buffer.asUint8List());
    var waiting = [
      {'id': 'a', 'disease': 'Leaf Spot', 'confidence': 48, 'district': 'Kandy', 'farmerName': 'Test Farmer', 'createdAt': '2026-12-01T06:00:00Z', 'question': 'Can I harvest?'},
    ];
    var works = false;
    final sent = <Map<String, dynamic>>[];
    final client = MockClient((r) async {
      if (r.method == 'POST') {
        if (!works) return http.Response('{}', 500);
        sent.add({'path': r.url.path, ...jsonDecode(r.body) as Map<String, dynamic>});
        waiting = [];
        return http.Response('{}', 200);
      }
      return r.url.path.endsWith('/photo') ? http.Response.bytes(photo!, 200) : http.Response(jsonEncode(waiting), 200);
    });
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 1024);
    addTearDown(tester.view.reset);
    admin = AdminState(reviews: ReviewService(url: 'http://x', client: client));
    await tester.pumpWidget(AdminApp(key: UniqueKey(), home: 'A09'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Can I harvest?'), findsOneWidget);
    expect(admin.scansWaiting, 1);

    await tap(tester, find.text('Send answer to farmer'));
    expect((sent.length, admin.scans.length), (0, 1), reason: 'the server refused, so the scan must stay');
    works = true;
    await tap(tester, find.text('Send answer to farmer'));
    expect(sent.single['path'], '/v1/admin/scans/a/answer');
    expect(sent.single['disease'], 'Leaf Spot');
    expect(admin.scans, isEmpty);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  });
}
