/// Runs the trained model on a phone with the photos in a folder, and prints the answers.
///   flutter build apk --debug --no-pub --target-platform android-x64 -t test/leaf_on_device.dart
///   adb push photos /data/local/tmp/leaf      one folder for each label, for example tomato__healthy/1.jpg
library;

import 'dart:io';
import 'package:app/services/leaf_diseases.dart';
import 'package:app/services/leaf_model.dart';
import 'package:app/services/leaf_photo.dart';
import 'package:flutter/material.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const SizedBox());
  final doctor = LiteRtLeafDoctor();
  var right = 0, sure = 0, sureRight = 0, all = 0, ms = 0;
  try {
    for (final f in Directory('/data/local/tmp/leaf').listSync(recursive: true).whereType<File>()) {
      final label = f.parent.path.split('/').last;
      final photo = processPhoto(await f.readAsBytes())!;
      final t = Stopwatch()..start();
      final r = await doctor.classify('', bytes: photo.bytes, plant: label.split('__').first);
      ms += t.elapsedMilliseconds;
      final real = label.endsWith('__healthy') ? healthyLeaf : leafDiseases[label]!.name;
      final ok = r.name == real;
      all++;
      if (ok) right++;
      if (r.sure) sure++;
      if (r.sure && ok) sureRight++;
      if (!ok) debugPrint('LEAF wrong: $label ${f.uri.pathSegments.last} -> ${r.name} ${r.confidence}%');
    }
    debugPrint('LEAF done: $right of $all right, $sure sure, $sureRight of those right, ${ms ~/ all} ms each');
  } catch (e) {
    debugPrint('LEAF failed: $e');
  }
}
