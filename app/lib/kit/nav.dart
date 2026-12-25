import 'package:agrinex_ui/agrinex_ui.dart';
import 'package:flutter/cupertino.dart' show CupertinoActionSheet, CupertinoActionSheetAction, showCupertinoModalPopup;
import 'package:flutter/material.dart';

/// Screens are opened by their Figma frame ID, e.g. `open(context, 'F19')`.
void open(BuildContext context, String id) => Navigator.of(context).pushNamed('/$id');

/// Replace this screen (used by "analysing" screens and results).
void swap(BuildContext context, String id) => Navigator.of(context).pushReplacementNamed('/$id');

/// Start a fresh stack (tabs, sign-in, sign-out).
void reset(BuildContext context, String id) => Navigator.of(context).pushNamedAndRemoveUntil('/$id', (_) => false);

void goBack(BuildContext context) {
  final nav = Navigator.of(context);
  if (nav.canPop()) {
    nav.pop();
  } else {
    final name = ModalRoute.of(context)?.settings.name ?? '';
    final id = name.replaceFirst('/', '');
    final early = id.startsWith('F') && (int.tryParse(id.substring(1, 3)) ?? 99) < 19;
    reset(context, id.startsWith('O') ? (id == 'O01' || id == 'O02' || id == 'O03' ? 'O02' : 'O04') : (early ? 'F02' : 'F19'));
  }
}

void toast(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(text, style: T.sub.c(C.white)),
      backgroundColor: C.forest,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      duration: const Duration(seconds: 3),
    ));
}

/// iOS-style list picker. Returns the chosen item, or null.
Future<String?> pick(BuildContext context, String title, List<String> items) => showCupertinoModalPopup<String>(
      context: context,
      useRootNavigator: false,
      builder: (c) => CupertinoActionSheet(
        title: Text(title, style: T.foot.ink2),
        actions: [
          for (final i in items)
            CupertinoActionSheetAction(onPressed: () => Navigator.pop(c, i), child: Text(i, style: T.body)),
        ],
        cancelButton: CupertinoActionSheetAction(onPressed: () => Navigator.pop(c), child: Text('Cancel', style: T.headline)),
      ),
    );
