/// Building blocks for the admin panel.
library;

import 'package:agrinex_ui/agrinex_ui.dart';
import 'package:flutter/material.dart';
import 'admin_service.dart';
import 'state.dart';

export 'package:agrinex_ui/agrinex_ui.dart';
export 'admin_service.dart' show AdminException, LiveReading, dateText, lkr, thousands;
export 'state.dart';

void go(BuildContext context, String id) => Navigator.of(context).pushReplacementNamed('/$id');

void toast(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text, style: T.small.c(C.white)), backgroundColor: C.forest, behavior: SnackBarBehavior.floating, width: 440, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))));

Future<bool> ask(BuildContext context, String title, String text, String ok) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: C.white,
        title: Text(title, style: T.h2),
        content: Text(text, style: T.small.ink2),
        actions: [AButton('Cancel', outline: true, onTap: () => Navigator.pop(c, false)), AButton(ok, danger: true, onTap: () => Navigator.pop(c, true))],
      ),
    ) ??
    false;

/// Runs [work] and shows the reason when the server says no. True when it worked.
Future<bool> attempt(BuildContext context, Future<void> Function() work) async {
  try {
    await work();
    return true;
  } catch (e) {
    if (context.mounted) toast(context, e is AdminException ? e.message : 'Something went wrong. Please try again.');
    return false;
  }
}

/// A name, marked when it is a sample account on the server.
Widget personCell(String name, bool sample) => Row(children: [Flexible(child: Text(name, style: T.small.w(FontWeight.w700), overflow: TextOverflow.ellipsis)), if (sample) ...[hgap(6), const Tag('Sample', bg: C.warnBg, fg: C.warnFg, small: true)]]);

/// Clickable area with a hover shade and keyboard focus.
class Hit extends StatelessWidget {
  const Hit({super.key, required this.child, required this.onTap, this.radius = 12, this.label, this.hover = const Color(0x0A16402A)});
  final Widget child;
  final VoidCallback onTap;
  final double radius;
  final String? label;
  final Color hover;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: Material(type: MaterialType.transparency, child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(radius), hoverColor: hover, child: child)),
      );
}

const _menu = [
  (Ic.grid, 'Dashboard', 'A03'),
  (Ic.user, 'Farmers', 'A04'),
  (Ic.wifi, 'Devices', 'A06'),
  (Ic.star, 'Soil Officers', 'A08'),
  (Ic.leaf, 'Leaf Doctor Review', 'A09'),
  (Ic.money, 'Plans & Payments', 'A10'),
  (Ic.seedling, 'Crop Rules', 'A11'),
  (Ic.bell, 'Broadcast Alerts', 'A12'),
  (Ic.settings, 'Settings', 'A13'),
];

class Shell extends StatelessWidget {
  const Shell({super.key, required this.active, required this.title, required this.subtitle, required this.children, this.actions, this.drawer, this.drawerWidth = 520, this.onCloseDrawer, this.dim = true, this.sample});
  final String active, title, subtitle;
  final List<Widget> children;
  final Widget? actions, drawer;
  final double drawerWidth;
  final VoidCallback? onCloseDrawer;
  final bool dim;

  /// False when this page shows real records. Null: it follows the DUMMY_ADMIN switch.
  final bool? sample;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: C.bg,
        body: Stack(children: [
          Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _sidebar(context),
            Expanded(
              child: Column(children: [
                _topBar(context),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(28),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Row(children: [Text(title, style: T.h1), if (AppConfig.dummyData && (sample ?? !admin.live)) ...[hgap(12), const Tag('Sample data', bg: C.warnBg, fg: C.warnFg)]]),
                            gap(4),
                            Text(subtitle, style: T.small.ink2),
                          ]),
                        ),
                        ?actions,
                      ]),
                      gap(24),
                      if (admin.failed) ...[Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: C.warnBg, borderRadius: BorderRadius.circular(12)), child: Text('Could not reach the server. ${admin.loaded ? 'This is the last data we have.' : ''} Trying again…', style: T.small.c(C.warnFg))), gap(16)],
                      if (admin.live && !admin.loaded && !admin.failed && (sample ?? true)) Panel(child: Text('Loading…', style: T.small.ink2)) else ...children,
                    ]),
                  ),
                ),
              ]),
            ),
          ]),
          if (drawer != null) ...[
            if (dim) Positioned.fill(left: 244, child: GestureDetector(onTap: onCloseDrawer, child: Container(color: const Color(0x330D2B1B)))),
            Positioned(
              top: 0,
              right: 0,
              bottom: 0,
              width: drawerWidth,
              child: Container(
                decoration: const BoxDecoration(color: C.white, boxShadow: [BoxShadow(color: Color(0x2916402A), blurRadius: 40, offset: Offset(0, 12))]),
                child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: drawer),
              ),
            ),
          ],
        ]),
      );

  Widget _sidebar(BuildContext context) => Container(
        width: 244,
        color: C.forest,
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            height: 64,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(color: C.white, borderRadius: BorderRadius.circular(12)),
            child: Row(children: [const LogoMark(size: 44), hgap(12), Text('AgriNex', style: T.h2)]),
          ),
          gap(28),
          Padding(padding: const EdgeInsets.only(left: 12, bottom: 8), child: Text('ADMIN PORTAL', style: T.caption.c(const Color(0x99FFFFFF)).copyWith(letterSpacing: .6))),
          Expanded(
            child: ListView(padding: EdgeInsets.zero, children: [
              for (final (icon, name, id) in _menu)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: name == active ? C.lime : null, borderRadius: BorderRadius.circular(12)),
                    child: Hit(
                      onTap: () => go(context, id),
                      hover: const Color(0x1AFFFFFF),
                      child: Container(
                        height: 48,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(children: [
                          AppIcon(icon, size: 20, color: name == active ? C.forest : const Color(0xB3FFFFFF)),
                          hgap(12),
                          Expanded(child: Text(name, style: T.small.c(name == active ? C.forest : const Color(0xB3FFFFFF)))),
                          if (id == 'A09' && admin.scansWaiting > 0) Tag('${admin.scansWaiting}', bg: name == active ? C.forest : C.danger, fg: C.white, small: true),
                        ]),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
          Container(height: 1, color: const Color(0x1AFFFFFF)),
          gap(12),
          Hit(
            onTap: () => toast(context, 'The help centre comes in a later phase'),
            hover: const Color(0x1AFFFFFF),
            child: Container(height: 48, padding: const EdgeInsets.symmetric(horizontal: 12), child: Row(children: [const AppIcon(Ic.help, size: 20, color: Color(0x99FFFFFF)), hgap(12), Text('Help centre', style: T.small.c(const Color(0x99FFFFFF)))])),
          ),
          Padding(padding: const EdgeInsets.only(left: 12), child: Text('Admin v1.8.4', style: T.caption.c(const Color(0x80FFFFFF)))),
        ]),
      );

  Widget _topBar(BuildContext context) => Container(
        height: 76,
        padding: const EdgeInsets.symmetric(horizontal: 28),
        decoration: const BoxDecoration(color: C.white, border: Border(bottom: BorderSide(color: C.line))),
        child: Row(children: [
          SearchField('Search farmers, devices or payments', size: 14, width: 360, color: C.bg, border: false, trailing: '⌘ K', onSubmitted: (q) => go(context, q.toUpperCase().startsWith('AGX') ? 'A06' : 'A04')),
          const Spacer(),
          Hit(
            label: 'Admin notifications',
            radius: 22,
            onTap: () => go(context, 'A09'),
            child: Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(color: C.bg, shape: BoxShape.circle),
              child: Stack(alignment: Alignment.center, children: [
                const AppIcon(Ic.bell, size: 20),
                if (!admin.live || admin.scansWaiting > 0) Positioned(right: 0, top: 0, child: Container(width: 12, height: 12, decoration: BoxDecoration(color: C.danger, shape: BoxShape.circle, border: Border.all(color: C.white, width: 2)))),
              ]),
            ),
          ),
          hgap(20),
          Container(width: 1, height: 32, color: C.line),
          hgap(20),
          PopupMenuButton<String>(
            tooltip: 'Account',
            color: C.white,
            position: PopupMenuPosition.under,
            onSelected: (_) {
              admin.signedIn = false;
              go(context, 'A01');
            },
            itemBuilder: (_) => [PopupMenuItem(value: 'out', child: Text('Sign out', style: T.small))],
            child: Row(children: [
              const Initials('Mathujan Vimalaraja', size: 40),
              hgap(12),
              Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Mathujan Vimalaraja', style: T.small), Text('Super admin', style: T.caption.ink2)]),
              hgap(12),
              const AppIcon(Ic.chevron, size: 16),
            ]),
          ),
        ]),
      );
}

class Initials extends StatelessWidget {
  const Initials(this.name, {super.key, this.size = 36, this.soft = false});
  final String name;
  final double size;
  final bool soft;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: soft ? C.softTile : C.forest, shape: BoxShape.circle),
        child: Text(name.split(' ').where((x) => x.isNotEmpty).map((x) => x[0]).take(2).join(), style: (size > 48 ? T.h2 : soft ? T.caption : size == 40 ? T.small : T.caption.semi).c(soft ? C.forest : C.lime)),
      );
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.pad = 20, this.strong = false});
  final Widget child;
  final double pad;
  final bool strong;
  @override
  Widget build(BuildContext context) => Container(
        clipBehavior: Clip.antiAlias,
        padding: EdgeInsets.all(pad),
        decoration: BoxDecoration(
          color: C.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: strong ? C.forest : C.line, width: strong ? 2 : 1),
          boxShadow: const [BoxShadow(color: Color(0x0F16402A), blurRadius: 12, offset: Offset(0, 2))],
        ),
        child: child,
      );
}

/// Panels in one row, all as tall as the tallest.
class Cols extends StatelessWidget {
  const Cols(this.children, {super.key, this.flex, this.space = 20, this.stretch = true});
  final List<Widget> children;
  final List<int>? flex;
  final double space;
  final bool stretch;
  @override
  Widget build(BuildContext context) {
    final row = Row(crossAxisAlignment: stretch ? CrossAxisAlignment.stretch : CrossAxisAlignment.start, children: [
      for (var i = 0; i < children.length; i++) ...[if (i > 0) hgap(space), Expanded(flex: flex?[i] ?? 1, child: children[i])],
    ]);
    return stretch ? IntrinsicHeight(child: row) : row;
  }
}

class PanelTitle extends StatelessWidget {
  const PanelTitle(this.title, this.sub, {super.key, this.right});
  final String title, sub;
  final Widget? right;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: T.h3), gap(4), Text(sub, style: T.caption.ink2)])),
          ?right,
        ]),
      );
}

class Kpi extends StatelessWidget {
  const Kpi(this.icon, this.label, this.value, this.detail, this.bg, this.fg, {super.key, this.trend = true});
  final Ic icon;

  /// Shows the up arrow. False when [detail] is only a count.
  final bool trend;
  final String label, value, detail;
  final Color bg, fg;
  @override
  Widget build(BuildContext context) => Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(width: 44, height: 44, alignment: Alignment.center, decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)), child: AppIcon(icon, size: 22, color: fg)),
            const Spacer(),
            if (trend) ...[const AppIcon(Ic.up, size: 14, color: C.mid), hgap(4)],
            Text(detail, style: T.caption.c(trend ? C.mid : C.ink2)),
          ]),
          gap(16),
          Text(value, style: T.display, maxLines: 1),
          gap(4),
          Text(label, style: T.small.ink2),
        ]),
      );
}

class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.bg = C.infoBg, this.fg = C.infoFg, this.small = false});
  final String text;
  final Color bg, fg;
  final bool small;
  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.symmetric(horizontal: small ? 8 : 10, vertical: small ? 2 : 4),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: T.caption.c(fg), maxLines: 1, overflow: TextOverflow.ellipsis),
      );
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.value, {super.key});
  final String value;
  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, Ic icon) = switch (value) {
      'Online' || 'Active' || 'Paid' || 'Done' || 'Sent' => (C.goodBg, C.goodFg, Ic.checkCircle),
      'Offline' => (C.dangerBg, C.dangerFg, Ic.wifiOff),
      'Suspended' || 'Failed' || 'Rejected' => (C.dangerBg, C.dangerFg, Ic.xCircle),
      'No device' => (C.neutralBg, C.neutralFg, Ic.minus),
      _ => (C.warnBg, C.warnFg, Ic.clock),
    };
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Container(
      height: 28,
      padding: const EdgeInsets.only(left: 8, right: 10),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [AppIcon(icon, size: 14, stroke: 2.2, color: fg), hgap(4), Text(value, style: T.caption.c(fg))]),
    ));
  }
}

class AButton extends StatelessWidget {
  const AButton(this.text, {super.key, this.icon, this.outline = false, this.danger = false, this.soft = false, this.strong = false, this.height = 44, this.onTap});
  final String text;
  final Ic? icon;
  final bool outline, danger, soft, strong;
  final double height;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final fg = outline || soft ? C.forest : C.white;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: soft ? C.softTile : outline ? C.white : danger ? C.danger : C.forest,
        borderRadius: BorderRadius.circular(12),
        border: outline ? Border.all(color: C.forest, width: 2) : null,
      ),
      child: Hit(
        onTap: onTap ?? () {},
        hover: const Color(0x1AFFFFFF),
        child: Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
            if (icon != null) ...[AppIcon(icon!, size: 17, color: fg), hgap(8)],
            Flexible(child: Text(text, style: (height > 50 ? T.button : strong ? T.small.semi : T.small).c(fg), maxLines: 1, overflow: TextOverflow.ellipsis)),
          ]),
        ),
      ),
    );
  }
}

/// Drop-down filter.
class Drop extends StatelessWidget {
  const Drop(this.value, this.items, {super.key, this.onChanged, this.height = 44, this.fill = false});
  final String value;
  final List<String> items;
  final ValueChanged<String>? onChanged;
  final double height;
  final bool fill;
  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
        tooltip: '',
        color: C.white,
        position: PopupMenuPosition.under,
        onSelected: onChanged,
        itemBuilder: (_) => [for (final i in items) PopupMenuItem(value: i, child: Text(i, style: i == value ? T.small.semi : T.small))],
        child: Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(color: C.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: C.line)),
          child: Row(mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min, children: [
            if (fill) Expanded(child: Text(value, style: T.small)) else Text(value, style: height < 40 ? T.caption : T.small),
            hgap(8),
            const AppIcon(Ic.chevron, size: 15),
          ]),
        ),
      );
}

class SearchField extends StatelessWidget {
  const SearchField(this.hint, {super.key, this.width = 320, this.size = 16, this.onChanged, this.onSubmitted, this.color = C.white, this.border = true, this.trailing});
  final String hint;
  final double width, size;
  final ValueChanged<String>? onChanged, onSubmitted;
  final Color color;
  final bool border;
  final String? trailing;
  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12), border: border ? Border.all(color: C.line) : null),
        child: Row(children: [
          const AppIcon(Ic.search, size: 18, color: C.ink2),
          hgap(8),
          Expanded(child: TextField(onChanged: onChanged, onSubmitted: onSubmitted, style: T.small.copyWith(fontSize: size), cursorColor: C.forest, decoration: InputDecoration.collapsed(hintText: hint, hintStyle: T.small.ink2.copyWith(fontSize: size)))),
          if (trailing != null) Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: C.white, borderRadius: BorderRadius.circular(4), border: Border.all(color: C.line)), child: Text(trailing!, style: T.caption.ink2)),
        ]),
      );
}

/// Labelled text box.
class Input extends StatelessWidget {
  const Input(this.label, {super.key, this.controller, this.hint, this.lines = 1, this.height = 48, this.caption = false, this.onChanged, this.number = false, this.toolbar = false, this.boldLabel = false});
  final String label;
  final TextEditingController? controller;
  final String? hint;
  final int lines;
  final double height;
  final bool caption, number, toolbar, boldLabel;
  final ValueChanged<String>? onChanged;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: caption ? T.caption.ink2 : boldLabel ? T.small.semi : T.small),
        gap(caption ? 4 : 8),
        Container(
          decoration: BoxDecoration(color: C.white, borderRadius: BorderRadius.circular(12), border: Border.all(color: C.line)),
          child: Column(children: [
            if (toolbar)
              Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
                child: Row(children: [
                  Hit(
                    label: 'Add a list line',
                    onTap: () {
                      final c = controller;
                      if (c != null) c.text = '${c.text}${c.text.isEmpty ? '' : '\n'}• ';
                    },
                    child: Padding(padding: const EdgeInsets.all(4), child: Text('• List', style: T.small.ink2)),
                  ),
                ]),
              ),
            Container(
              height: lines > 1 ? null : height,
              alignment: lines > 1 ? null : Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: TextField(
                controller: controller,
                onChanged: onChanged,
                minLines: lines,
                maxLines: lines > 1 ? null : 1,
                keyboardType: number ? TextInputType.number : null,
                cursorColor: C.forest,
                style: T.small,
                decoration: InputDecoration.collapsed(hintText: hint, hintStyle: T.small.ink2),
              ),
            ),
          ]),
        ),
      ]);
}

/// Simple table: a header row and rows of widgets.
class Grid extends StatelessWidget {
  const Grid(this.heads, this.rows, {super.key, this.flex, this.onRow, this.highlight, this.pad = 16, this.rowPad = 10, this.empty = 'Nothing matches your search.'});
  final List<String> heads;
  final List<List<Widget>> rows;
  final List<int>? flex;
  final void Function(int)? onRow;
  final int? highlight;
  final double pad, rowPad;
  final String empty;
  Widget _line(List<Widget> cells) => Row(children: [
        for (var i = 0; i < cells.length; i++) Expanded(flex: flex?[i] ?? 10, child: Padding(padding: EdgeInsets.symmetric(horizontal: pad), child: Align(alignment: Alignment.centerLeft, child: cells[i]))),
      ]);
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(color: C.bg, padding: const EdgeInsets.symmetric(vertical: 12), child: _line([for (final h in heads) Text(h, style: T.caption.w(FontWeight.w500).ink2)])),
        if (rows.isEmpty) Padding(padding: const EdgeInsets.all(32), child: Text(empty, style: T.small.ink2, textAlign: TextAlign.center)),
        for (var i = 0; i < rows.length; i++)
          DecoratedBox(
            decoration: BoxDecoration(color: i == highlight ? C.bg : null, border: const Border(top: BorderSide(color: C.line))),
            child: Builder(builder: (_) {
              final row = Padding(padding: EdgeInsets.symmetric(vertical: rowPad), child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 32), child: _line(rows[i])));
              return onRow == null ? row : Hit(onTap: () => onRow!(i), radius: 0, child: row);
            }),
          ),
      ]);
}

Text cell(String t, {bool bold = false, bool heavy = false, bool grey = false, Color? color}) {
  var s = heavy ? T.small.w(FontWeight.w700) : bold ? T.small.semi : T.small;
  if (grey) s = s.ink2;
  if (color != null) s = s.c(color);
  return Text(t, style: s);
}

class Tabs extends StatelessWidget {
  const Tabs(this.items, this.active, this.onChanged, {super.key, this.counts, this.space = 24});
  final List<String> items;
  final List<String>? counts;
  final int active;
  final double space;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
        child: Row(children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) hgap(space),
            Hit(
              radius: 4,
              onTap: () => onChanged(i),
              child: Container(
                height: 46,
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: i == active ? C.forest : const Color(0x00000000), width: 3))),
                child: Row(children: [
                  Text(items[i], style: T.small.c(i == active ? C.forest : C.ink2)),
                  if (counts != null) ...[hgap(8), Tag(counts![i], small: true, bg: i == active ? C.lime : C.neutralBg, fg: i == active ? C.forest : C.neutralFg)],
                ]),
              ),
            ),
          ],
        ]),
      );
}

class RowMenu extends StatelessWidget {
  const RowMenu(this.items, this.onSelected, {super.key});
  final List<String> items;
  final ValueChanged<String> onSelected;
  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
        tooltip: 'More actions',
        color: C.white,
        onSelected: onSelected,
        itemBuilder: (_) => [for (final i in items) PopupMenuItem(value: i, child: Text(i, style: T.small))],
        child: const SizedBox(width: 40, height: 36, child: Center(child: AppIcon(Ic.more, size: 20))),
      );
}

class DrawerHead extends StatelessWidget {
  const DrawerHead(this.title, this.onClose, {super.key});
  final String title;
  final VoidCallback onClose;
  @override
  Widget build(BuildContext context) => Row(children: [
        Expanded(child: Text(title, style: T.h2)),
        Hit(label: 'Close', radius: 22, onTap: onClose, child: Container(width: 44, height: 44, alignment: Alignment.center, decoration: const BoxDecoration(color: C.bg, shape: BoxShape.circle), child: const AppIcon(Ic.close))),
      ]);
}

/// Page numbers. Only sample rows are loaded in dummy mode, so other pages say so.
class Pages extends StatelessWidget {
  const Pages(this.label, this.last, {super.key});
  final String label, last;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: C.line))),
        child: Row(children: [
          Expanded(child: Text(label, style: T.small.ink2)),
          for (final x in ['‹', '1', '2', '3', '…', last, '›'])
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: DecoratedBox(
                decoration: BoxDecoration(color: x == '1' ? C.forest : null, borderRadius: BorderRadius.circular(10)),
                child: Hit(
                  radius: 10,
                  onTap: () {
                    if (x != '1' && x != '…' && x != '‹') toast(context, 'Only the first page has sample data');
                  },
                  child: Container(constraints: const BoxConstraints(minWidth: 40), height: 40, alignment: Alignment.center, child: Text(x, style: T.small.c(x == '1' ? C.white : C.ink))),
                ),
              ),
            ),
        ]),
      );
}

class Legend extends StatelessWidget {
  const Legend(this.items, {super.key});
  final List<(String, Color)> items;
  @override
  Widget build(BuildContext context) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        for (final (t, c) in items) Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Row(children: [Container(width: 10, height: 10, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(2))), hgap(6), Text(t, style: T.caption)])),
      ]);
}

class Donut extends StatelessWidget {
  const Donut(this.parts, this.center, {super.key});
  final List<(double, Color)> parts;
  final Widget center;
  @override
  Widget build(BuildContext context) => SizedBox(width: 160, height: 160, child: CustomPaint(painter: _DonutPainter(parts), child: Center(child: center)));
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.parts);
  final List<(double, Color)> parts;
  @override
  void paint(Canvas canvas, Size s) {
    final total = parts.fold(0.0, (a, p) => a + p.$1);
    var from = -1.5708;
    for (final (v, c) in parts) {
      final sweep = v / total * 6.28319;
      canvas.drawArc((Offset.zero & s).deflate(16), from, sweep, false, Paint()..color = c..style = PaintingStyle.stroke..strokeWidth = 32);
      from += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Line chart used on the dashboard and the device page.
class LineChart extends StatelessWidget {
  const LineChart(this.values, {super.key, this.band, this.label});
  final List<double> values;
  final (double, double)? band;
  final String? label;
  @override
  Widget build(BuildContext context) {
    const w = 520.0, h = 170.0;
    double x(int i) => 18 + i * (w - 36) / (values.length - 1);
    double y(double v) => h - 18 - v * 1.35;
    final d = [for (var i = 0; i < values.length; i++) '${i == 0 ? 'M' : 'L'}${x(i)},${y(values[i])}'].join(' ');
    final b = band;
    final svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 $w $h">'
        '${b == null ? '' : '<rect x="18" y="${y(b.$2)}" width="${w - 36}" height="${y(b.$1) - y(b.$2)}" fill="#B4F03C" fill-opacity=".2"/>'}'
        '${[30, 70, 110, 150].map((g) => '<path d="M18 ${g}H${w - 18}" stroke="#DDE7DA"/>').join()}'
        '<path d="${d}L${x(values.length - 1)},${h - 18}L18,${h - 18}Z" fill="#12808F" fill-opacity=".08"/>'
        '<path d="$d" fill="none" stroke="#12808F" stroke-width="3"/>'
        '<circle cx="${x(values.length - 1)}" cy="${y(values.last)}" r="5" fill="#16402A" stroke="#B4F03C" stroke-width="3"/></svg>';
    // Fixed drawing size, scaled to fit (works inside equal-height rows).
    return AspectRatio(
      aspectRatio: w / h,
      child: FittedBox(
        child: SizedBox(
          width: w,
          height: h,
          child: Stack(children: [
            Positioned.fill(child: SvgBox(svg, label: label)),
            if (b != null) ...[
              Positioned(right: 24, top: y(b.$2) - 22, child: Text('Target ${b.$1.round()}–${b.$2.round()}%', style: T.small.w(FontWeight.w700))),
              Positioned(right: 28, top: y(values.last) - 28, child: Text('${values.last.round()}%', style: T.small.w(FontWeight.w700))),
            ],
          ]),
        ),
      ),
    );
  }
}
