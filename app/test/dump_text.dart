/// Prints every text on every screen (content, size, weight, position) so
/// tool/design_check/compare.py can compare it with the Figma frames.
library;

import 'dart:convert';

import 'package:app/main.dart';
import 'package:app/routes.dart';
import 'package:app/services/app_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final id in screens.keys) {
    testWidgets(id, (tester) async {
      Widget app_(String id) { app = AppState(); return AgriNexApp(key: UniqueKey(), home: id); }
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(440, 1500);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(app_(id));
      await tester.pump(const Duration(milliseconds: 500));
      if (id == 'F35' || id == 'F36') {
        await tester.pump(const Duration(seconds: 3));
        await tester.pump(const Duration(milliseconds: 100));
      }
      final out = <List<Object>>[];
      for (final p in tester.allRenderObjects.whereType<RenderParagraph>().toSet()) {
        final text = p.text.toPlainText(includePlaceholders: false);
        if (text.trim().isEmpty || !p.attached || !p.hasSize) continue;
        InlineSpan s = p.text;
        while (s is TextSpan && s.text == null && (s.children?.isNotEmpty ?? false)) {
          s = s.children!.first;
        }
        final style = s.style ?? p.text.style;
        final o = p.localToGlobal(Offset.zero);
        out.add([text, style?.fontSize ?? 0, (style?.fontWeight?.value ?? 400) ~/ 100, o.dx.round(), o.dy.round()]);
      }
      for (final e in tester.allElements.where((e) => e.widget is EditableText)) {
        final w = e.widget as EditableText;
        final o = (e.renderObject! as RenderBox).localToGlobal(Offset.zero);
        if (w.controller.text.isNotEmpty) out.add([w.controller.text, w.style.fontSize ?? 0, (w.style.fontWeight?.value ?? 400) ~/ 100, o.dx.round(), o.dy.round()]);
      }
      debugPrintSynchronously('DUMP|$id|${base64Encode(utf8.encode(jsonEncode(out)))}');
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpWidget(const SizedBox());
      app.device.stop();
    });
  }
}
