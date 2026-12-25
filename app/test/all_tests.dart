/// Runs every test in one page. Open it in a browser on computers
/// where Windows blocks the normal `flutter test` program.
library;

import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../packages/agrinex_ui/test/icons_test.dart' as icons;
import 'account_test.dart' as account;
import 'crops_test.dart' as crops;
import 'device_test.dart' as device;
import 'leaf_test.dart' as leaf;
import 'screens_test.dart' as screens;
import 'services_test.dart' as services;
import 'visits_test.dart' as visits;
import 'watering_rules_test.dart' as watering;

void main() {
  // On for the whole run, so screen-reader labels are built for every screen too.
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  binding.platformDispatcher.semanticsEnabledTestValue = true;
  SemanticsBinding.instance.ensureSemantics();
  icons.main();
  watering.main();
  services.main();
  crops.main();
  device.main();
  leaf.main();
  account.main();
  visits.main();
  screens.main();
}
