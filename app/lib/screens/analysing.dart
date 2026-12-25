import 'package:flutter/material.dart';
import '../kit/kit.dart';
import 'setup_screens.dart' show errorText;

/// Runs [run] once, then replaces this screen with [next]. Used by F34 and F49.
class Analysing extends StatefulWidget {
  const Analysing({super.key, required this.run, required this.next, required this.child});
  final Future<void> Function() run;
  final String Function() next;
  final Widget child;
  @override
  State<Analysing> createState() => _AnalysingState();
}

class _AnalysingState extends State<Analysing> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _go());
  }

  Future<void> _go() async {
    try {
      await widget.run();
      if (mounted) swap(context, widget.next());
    } catch (e) {
      if (!mounted) return;
      toast(context, errorText(e));
      goBack(context);
    }
  }

  @override
  Widget build(BuildContext context) => AppScreen(center: true, crossCenter: true, children: [widget.child]);
}
