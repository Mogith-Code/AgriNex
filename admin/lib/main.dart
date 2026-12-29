import 'dart:async';
import 'package:flutter/material.dart';
import 'kit.dart';
import 'screens/business.dart';
import 'screens/farmers_devices.dart';
import 'screens/officers_leaf.dart';
import 'screens/overview.dart';

void main() => runApp(const AdminApp());

/// The 13 admin screens by Figma frame ID. No `const` here, or a screen would not refresh.
final Map<String, WidgetBuilder> screens = {
  'A01': (_) => Login(),
  'A02': (_) => Forgot(),
  'A03': (_) => Dashboard(),
  'A04': (_) => Farmers(),
  'A05': (_) => Farmers(open: true),
  'A06': (_) => Devices(),
  'A07': (_) => DeviceDetail(),
  'A08': (_) => Officers(),
  'A09': (_) => LeafReview(),
  'A10': (_) => PlansPayments(),
  'A11': (_) => CropRules(),
  'A12': (_) => Broadcasts(),
  'A13': (_) => AdminSettings(),
};

/// With dummy sign-in every page opens directly. With real sign-in, only A01 and A02 do.
Route<void> makeRoute(RouteSettings settings) {
  var id = (settings.name ?? '').replaceFirst('/', '');
  if (!screens.containsKey(id)) id = 'A01';
  if (!AppConfig.dummyAuth && !admin.signedIn && id != 'A02') id = 'A01';
  return PageRouteBuilder(
    settings: RouteSettings(name: '/$id'),
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
    pageBuilder: (_, _, _) => ListenableBuilder(listenable: admin, builder: (c, _) => _Refresh(child: KeyedSubtree(key: ValueKey(id), child: Builder(builder: screens[id]!)))),
  );
}

/// Reads the newest data when a page opens and every 15 seconds.
class _Refresh extends StatefulWidget {
  const _Refresh({required this.child});
  final Widget child;
  @override
  State<_Refresh> createState() => _RefreshState();
}

class _RefreshState extends State<_Refresh> {
  Timer? _t;
  void _load() => AppConfig.dummyAuth || admin.signedIn ? admin.refresh() : null;
  @override
  void initState() {
    super.initState();
    if (!admin.live) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    _t = Timer.periodic(const Duration(seconds: 15), (_) => _load());
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class AdminApp extends StatelessWidget {
  const AdminApp({super.key, this.home});
  final String? home;
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'AgriNex Admin',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(fontFamily: T.body.fontFamily, scaffoldBackgroundColor: C.bg, colorScheme: ColorScheme.fromSeed(seedColor: C.forest, primary: C.forest, surface: C.white)),
        initialRoute: home == null ? null : '/$home',
        onGenerateRoute: makeRoute,
        onGenerateInitialRoutes: (name) => [makeRoute(RouteSettings(name: name))],
        builder: (context, child) => _MinWidth(child: child!),
      );
}

/// The panel is designed for 1440 px. Below 1280 px it scrolls sideways.
class _MinWidth extends StatelessWidget {
  const _MinWidth({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    if (mq.size.width >= 1280) return child;
    final size = Size(1280, mq.size.height);
    return SingleChildScrollView(scrollDirection: Axis.horizontal, child: SizedBox.fromSize(size: size, child: MediaQuery(data: mq.copyWith(size: size), child: child)));
  }
}
