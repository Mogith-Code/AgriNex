import 'package:flutter/foundation.dart';
import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';
import 'kit/kit.dart';
import 'routes.dart';

void main() => runApp(const AgriNexApp());

class AgriNexApp extends StatelessWidget {
  const AgriNexApp({super.key, this.home});

  /// First screen, e.g. `F19`. Tests use it; the app starts at F01 or the web address.
  final String? home;

  @override
  Widget build(BuildContext context) => MaterialApp(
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
        initialRoute: home == null ? null : '/$home',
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
