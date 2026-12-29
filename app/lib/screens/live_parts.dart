import 'dart:async';
import 'package:flutter/material.dart';
import '../kit/kit.dart';
import '../services/app_state.dart';
import '../services/services.dart' show Account;
import 'setup_screens.dart' show codeSentToast, errorText;

/// A button that waits for the server. It shows the reason when the server says no.
class ActionButton extends StatefulWidget {
  const ActionButton(this.label, {super.key, this.kind = Btn.primary, this.icon, required this.run});
  final String label;
  final Btn kind;
  final Ic? icon;
  final Future<void> Function() run;
  @override
  State<ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<ActionButton> {
  bool _busy = false;
  Future<void> _tap() async {
    setState(() => _busy = true);
    try {
      await widget.run();
    } catch (e) {
      if (mounted) toast(context, errorText(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Button(widget.label, kind: widget.kind, icon: widget.icon, busy: _busy, onTap: _tap);
}

/// Looks for news from the server when a screen opens and while it stays open.
class LiveRefresh extends StatefulWidget {
  const LiveRefresh({super.key, required this.child});
  final Widget child;
  @override
  State<LiveRefresh> createState() => _LiveRefreshState();
}

class _LiveRefreshState extends State<LiveRefresh> {
  Timer? _t;
  @override
  void initState() {
    super.initState();
    if (!app.liveVisits) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => app.refreshAccount());
    _t = Timer.periodic(const Duration(seconds: 15), (_) => app.refreshAccount());
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Sends a code to [phone] and asks for it. Null when the number is not proven.
Future<Account?> provePhone(BuildContext context, String phone) async {
  final auth = app.services.auth;
  await auth.sendCode(phone);
  if (auth.verifiedByPhone) return auth.verify(phone, '');
  if (!context.mounted) return null;
  codeSentToast(context);
  return await showDialog<Account>(context: context, useRootNavigator: false, builder: (_) => _CodeDialog(phone));
}

class _CodeDialog extends StatefulWidget {
  const _CodeDialog(this.phone);
  final String phone;
  @override
  State<_CodeDialog> createState() => _CodeDialogState();
}

class _CodeDialogState extends State<_CodeDialog> {
  String _code = '', _error = '';
  Future<void> _check() async {
    if (_code.length < 6) return setState(() => _error = 'Enter the 6-digit code we sent you');
    try {
      final a = await app.services.auth.verify(widget.phone, _code);
      if (!mounted) return;
      a != null ? Navigator.pop(context, a) : setState(() => _error = 'Wrong code, try again');
    } catch (e) {
      if (mounted) setState(() => _error = errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        backgroundColor: C.white,
        insetPadding: const EdgeInsets.all(20),
        title: Text('Enter the 6-digit code', style: T.title3),
        content: SizedBox(
          width: 360,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Sent to +94 ${widget.phone}', style: T.sub.ink2),
            gap(16),
            Otp(error: _error.isNotEmpty, onChanged: (v) => setState(() {
                  _code = v;
                  _error = '';
                })),
            if (_error.isNotEmpty) ...[gap(8), ErrorLine(_error)],
          ]),
        ),
        actions: [TextAction('Cancel', onTap: () => Navigator.pop(context)), TextAction('Verify', style: T.headline, onTap: _check)],
      );
}
