import 'package:flutter/foundation.dart';
import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'kit/kit.dart';
import 'routes.dart';
import 'services/account.dart';
import 'services/app_state.dart';
import 'services/local_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  app = AppState(store: await PhoneStore.open());
  await app.start();
  // A screen that cannot be drawn shows words instead of an empty grey box.
  if (kReleaseMode) ErrorWidget.builder = (_) => const _Broken();
  runApp(const AgriNexApp());
}

/// The words of F70. It must not need anything that can break as well.
class _Broken extends StatelessWidget {
  const _Broken();
  @override
  Widget build(BuildContext context) => ColoredBox(
        color: C.bg,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Text('Something went wrong\nWe could not load this page. Your saved farm data is safe. Please go back and try again.', textAlign: TextAlign.center, textDirection: TextDirection.ltr, style: T.body),
          ),
        ),
      );
}

class AgriNexApp extends StatefulWidget {
  const AgriNexApp({super.key, this.home});

  /// First screen, e.g. `F19`. Tests use it; the app starts at F01 or the web address.
  final String? home;
  @override
  State<AgriNexApp> createState() => _AgriNexAppState();
}

class _AgriNexAppState extends State<AgriNexApp> with WidgetsBindingObserver {
  final _nav = GlobalKey<NavigatorState>(), _messages = GlobalKey<ScaffoldMessengerState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AppState.onNotice = _show;
    AppState.onOpenPush = _open;
    AppState.onSignedOut = _signedOut;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (AppState.onNotice == _show) AppState.onNotice = null;
    if (AppState.onOpenPush == _open) AppState.onOpenPush = null;
    if (AppState.onSignedOut == _signedOut) AppState.onSignedOut = null;
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) app.refreshAccount();
  }

  void _open(String screen) => _nav.currentState?.pushNamed('/$screen');

  void _signedOut(String reason) {
    _nav.currentState?.pushNamedAndRemoveUntil('/F08', (_) => false);
    _messages.currentState?.showSnackBar(SnackBar(content: Text(reason, style: T.sub.c(C.white)), backgroundColor: C.forest, behavior: SnackBarBehavior.floating, duration: const Duration(seconds: 8), persist: false));
  }

  void _show(Notice n) {
    _messages.currentState
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(n.title, style: T.sub.c(C.white)),
        backgroundColor: C.forest,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 3),
        persist: false,
        action: SnackBarAction(label: 'View', textColor: C.lime, onPressed: () => _open(app.openNotice(n))),
      ));
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        navigatorKey: _nav,
        scaffoldMessengerKey: _messages,
        title: 'AgriNex',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          fontFamily: T.body.fontFamily,
          scaffoldBackgroundColor: C.bg,
          colorScheme: ColorScheme.fromSeed(seedColor: C.forest, primary: C.forest, surface: C.bg),
          splashFactory: NoSplash.splashFactory,
          // The iPhone slide-in on both Android and iPhone.
          pageTransitionsTheme: const PageTransitionsTheme(builders: {
            TargetPlatform.android: CupertinoPageTransitionsBuilder(),
            TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
            TargetPlatform.windows: CupertinoPageTransitionsBuilder(),
          }),
        ),
        initialRoute: widget.home == null ? null : '/${widget.home}',
        onGenerateRoute: makeRoute,
        // Open one screen for a link like `/F19`, not a stack of parents.
        onGenerateInitialRoutes: (name) => [makeRoute(RouteSettings(name: name))],
        builder: (context, child) => kIsWeb ? _PhoneFrame(child: child!) : child!,
      );
}

/// In a browser, show the app at the design size (440 × 956) with the
/// status bar and home bar space of a phone.
class _PhoneFrame extends StatelessWidget {
  const _PhoneFrame({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final size = Size(mq.size.width.clamp(0, 440), mq.size.height.clamp(0, 956));
    return ColoredBox(
      color: const Color(0xFFDDE7DA),
      child: Center(
        child: SizedBox.fromSize(
          size: size,
          child: ClipRect(child: MediaQuery(data: mq.copyWith(size: size, padding: const EdgeInsets.only(top: 54, bottom: 34)), child: child)),
        ),
      ),
    );
  }
}
