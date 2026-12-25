/// Runs every admin test in one page. Open it in a browser on computers
/// where Windows blocks the normal `flutter test` program.
library;

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screens_test.dart' as screens;

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  binding.platformDispatcher.semanticsEnabledTestValue = true;
  SemanticsBinding.instance.ensureSemantics();
  screens.main();
}
