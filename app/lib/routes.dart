import 'package:flutter/material.dart';
import 'screens/account_screens.dart';
import 'screens/crop_screens.dart';
import 'screens/entry_screens.dart';
import 'screens/home_screens.dart';
import 'screens/leaf_screens.dart';
import 'screens/officer_screens.dart';
import 'screens/setup_screens.dart';
import 'services/app_state.dart';
import 'kit/kit.dart';

/// All 89 phone screens by Figma frame ID.
/// The entries must not use `const`: Flutter skips an identical const widget,
/// so the screen would not refresh when live readings change.
final Map<String, WidgetBuilder> screens = {...entryScreens, ...setupScreens, ...homeScreens, ...cropScreens, ...leafScreens, ...accountScreens, ...officerScreens};

/// Screens that can open before sign-in.
const publicScreens = {'F01', 'F02', 'F03', 'F04', 'F05', 'F06', 'F07', 'F08', 'F08A', 'F08B', 'F08C', 'O01', 'O01A', 'O02', 'O03', 'F67', 'F70'};

/// With dummy sign-in every screen opens directly (useful for demos and checks).
/// With real sign-in a private screen sends the person to sign in first.
String guard(String id) {
  if (!screens.containsKey(id)) return 'F01';
  if (AppConfig.dummyAuth || app.signedIn || publicScreens.contains(id)) return id;
  return id.startsWith('O') ? 'O02' : 'F08';
}

Route<void> makeRoute(RouteSettings settings) {
  final asked = (settings.name ?? '').replaceFirst('/', '');
  final id = guard(asked.isEmpty ? 'F01' : asked);
  final fade = asked.isEmpty || id == 'F01';
  Widget page(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([app, app.device]),
        builder: (context, _) => KeyedSubtree(key: ValueKey(id), child: Builder(builder: screens[id]!)),
      );
  final s = RouteSettings(name: '/$id');
  return fade ? PageRouteBuilder(settings: s, pageBuilder: (c, _, _) => page(c)) : MaterialPageRoute(settings: s, builder: page);
}
