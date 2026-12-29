/// AgriNex iOS-style kit: one place for bars, buttons, lists and cards.
library;

import 'package:agrinex_ui/agrinex_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'nav.dart';

export 'package:agrinex_ui/agrinex_ui.dart';
export 'nav.dart';

/* ---------- Screen frame ---------- */
enum ScreenTone { light, white, dark }

class AppScreen extends StatelessWidget {
  const AppScreen({
    super.key,
    this.nav,
    this.steps,
    required this.children,
    this.pinned = const [],
    this.tabBar,
    this.center = false,
    this.tone = ScreenTone.light,
    this.backdrop,
    this.flush = false,
    this.crossCenter = false,
  });
  final Widget? nav, steps, tabBar, backdrop;
  final List<Widget> children, pinned;
  final bool center, flush, crossCenter;
  final ScreenTone tone;

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final bg = switch (tone) { ScreenTone.light => C.bg, ScreenTone.white => C.white, ScreenTone.dark => C.dark };
    final bottomSpace = pinned.length >= 3 ? 256.0 : pinned.length == 2 ? 200.0 : pinned.length == 1 ? 136.0 : (tabBar != null ? 32.0 : 72.0);
    final side = flush ? 0.0 : 20.0;
    final column = Column(
      crossAxisAlignment: crossCenter ? CrossAxisAlignment.center : CrossAxisAlignment.stretch,
      mainAxisAlignment: center ? MainAxisAlignment.center : MainAxisAlignment.start,
      children: children,
    );
    final scroll = center
        ? LayoutBuilder(
            builder: (_, box) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight, minWidth: box.maxWidth),
                child: Padding(padding: EdgeInsets.fromLTRB(side, 8, side, tabBar != null ? 32 : 100), child: column),
              ),
            ),
          )
        : SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(side, 8, side, bottomSpace),
            child: column,
          );
    final dark = tone == ScreenTone.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: bg,
        body: Stack(children: [
          if (backdrop != null) Positioned.fill(child: backdrop!),
          Column(children: [
            SizedBox(height: pad.top),
            ?nav,
            ?steps,
            Expanded(
              child: Stack(children: [
                Positioned.fill(child: scroll),
                if (pinned.isNotEmpty && !keyboard)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: EdgeInsets.fromLTRB(20, 24, 20, tabBar != null ? 16 : pad.bottom + 16),
                      decoration: dark
                          ? null
                          : BoxDecoration(
                              gradient: LinearGradient(
                                  begin: Alignment.bottomCenter,
                                  end: Alignment.topCenter,
                                  colors: [bg, bg, bg.withValues(alpha: 0)],
                                  stops: const [0, .8, 1])),
                      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: spaced(pinned, 12)),
                    ),
                  ),
              ]),
            ),
            // The main button stays above the keyboard, unless the screen is very low.
            if (pinned.isNotEmpty && keyboard && MediaQuery.sizeOf(context).height - MediaQuery.viewInsetsOf(context).bottom > 330)
              Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 8), child: SizedBox(width: double.infinity, child: pinned.first)),
            ?tabBar,
          ]),
        ]),
      ),
    );
  }
}

List<Widget> spaced(List<Widget> items, double space) => [
      for (var i = 0; i < items.length; i++) ...[if (i > 0) SizedBox(height: space, width: space), items[i]],
    ];

/// Tap area with a fade, at least 44 px high, read as a button.
class Tap extends StatefulWidget {
  const Tap({super.key, required this.child, this.onTap, this.label, this.minHeight = 0});
  final Widget child;
  final VoidCallback? onTap;
  final String? label;
  final double minHeight;
  @override
  State<Tap> createState() => _TapState();
}

class _TapState extends State<Tap> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    if (widget.onTap == null) return widget.child;
    return Semantics(
      button: true,
      label: widget.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _down = true),
          onTapUp: (_) => setState(() => _down = false),
          onTapCancel: () => setState(() => _down = false),
          onTap: widget.onTap,
          child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: widget.minHeight),
              child: Opacity(opacity: _down ? .7 : 1, child: widget.child)),
        ),
      ),
    );
  }
}

/* ---------- Bars ---------- */
class IconAction extends StatelessWidget {
  const IconAction(this.icon, this.label, {super.key, this.onTap, this.badge, this.color = C.forest});
  final Ic icon;
  final String label;
  final VoidCallback? onTap;
  final String? badge;
  final Color color;
  @override
  Widget build(BuildContext context) => Tap(
        label: label,
        onTap: onTap ?? () {},
        child: SizedBox(
          width: 44,
          height: 44,
          child: Stack(alignment: Alignment.center, children: [
            AppIcon(icon, color: color, stroke: 2),
            if (badge != null)
              Positioned(
                right: 6,
                top: 4,
                child: Container(
                  constraints: const BoxConstraints(minWidth: 18),
                  height: 18,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(color: C.danger, borderRadius: BorderRadius.circular(9)),
                  child: Text(badge!, style: T.caption.c(C.white)),
                ),
              ),
          ]),
        ),
      );
}

class TextAction extends StatelessWidget {
  const TextAction(this.text, {super.key, this.onTap, this.style, this.icon});
  final String text;
  final VoidCallback? onTap;
  final TextStyle? style;
  final Ic? icon;
  @override
  Widget build(BuildContext context) => Tap(
        onTap: onTap ?? () {},
        child: Container(
          height: 44,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(text, style: style ?? T.headline),
            if (icon != null) ...[hgap(4), AppIcon(icon!, size: 16, stroke: 2.2)],
          ]),
        ),
      );
}

class NavBar extends StatelessWidget {
  const NavBar({super.key, this.title, this.back = true, this.right, this.light = false, this.side = 60});
  final String? title;
  final bool back, light;
  final Widget? right;
  final double side;
  @override
  Widget build(BuildContext context) {
    final color = light ? C.white : C.forest;
    return SizedBox(
      height: 44,
      child: Stack(children: [
        if (back)
          Positioned(
            left: 8,
            child: Tap(
              label: 'Back',
              onTap: () => goBack(context),
              child: SizedBox(width: 44, height: 44, child: Center(child: AppIcon(Ic.chevronLeft, size: 26, stroke: 2.5, color: color))),
            ),
          ),
        if (title != null)
          Positioned(
            left: side,
            right: side,
            top: 0,
            bottom: 0,
            child: Center(child: Text(title!, style: T.headline.c(color), maxLines: 1, overflow: TextOverflow.ellipsis)),
          ),
        if (right != null) Positioned(right: 8, top: 0, height: 44, child: Center(child: right!)),
      ]),
    );
  }
}

class LargeTitle extends StatelessWidget {
  const LargeTitle(this.title, {super.key, this.right, this.child, this.wrap = false});
  final String title;
  final Widget? right, child;
  final bool wrap;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Row(crossAxisAlignment: wrap ? CrossAxisAlignment.start : CrossAxisAlignment.center, children: [
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(top: wrap ? 4 : 0),
                  child: wrap ? Text(title, style: T.large, maxLines: 2, overflow: TextOverflow.ellipsis) : FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(title, style: T.large)), // smaller on narrow phones, never cut
                ),
              ),
              ?right,
            ]),
          ),
          ?child,
        ]),
      );
}

class AppTabBar extends StatelessWidget {
  const AppTabBar(this.active, {super.key, this.officer = false});
  final int active;
  final bool officer;
  static const _farmer = [(Ic.home, 'Home', 'F19'), (Ic.seedling, 'Crops', 'F29'), (Ic.droplet, 'Water', 'F23'), (Ic.leaf, 'Leaf Doctor', 'F46'), (Ic.user, 'Profile', 'F58')];
  static const _officer = [(Ic.home, 'Home', 'O04'), (Ic.calendar, 'Visits', 'O07'), (Ic.report, 'Reports', 'O10'), (Ic.money, 'Earnings', 'O12'), (Ic.user, 'Profile', 'O13')];
  @override
  Widget build(BuildContext context) {
    final tabs = officer ? _officer : _farmer;
    // Android's Back button on a tab goes to Home first, then out of the app.
    return PopScope(
      canPop: active == 0 || Navigator.of(context).canPop(),
      onPopInvokedWithResult: (popped, _) => popped ? null : reset(context, tabs.first.$3),
      child: _bar(context, tabs),
    );
  }

  Widget _bar(BuildContext context, List<(Ic, String, String)> tabs) {
    return Container(
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      decoration: const BoxDecoration(color: C.white, border: Border(top: BorderSide(color: Color(0x1A000000)))),
      child: SizedBox(
        height: 49,
        child: Row(children: [
          for (var i = 0; i < tabs.length; i++)
            Expanded(
              child: Tap(
                label: '${tabs[i].$2} tab',
                onTap: () {
                  if (i != active) reset(context, tabs[i].$3);
                },
                child: ExcludeSemantics(
                  child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                    AppIcon(tabs[i].$1, size: 26, stroke: i == active ? 2.1 : 1.7, color: i == active ? C.forest : const Color(0xFF6B776F)),
                    gap(2),
                    Text(tabs[i].$2, maxLines: 1, textScaler: TextScaler.noScaling, style: T.caption.w(FontWeight.w500).c(i == active ? C.forest : const Color(0xFF6B776F))),
                  ]),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

class StepBar extends StatelessWidget {
  const StepBar(this.step, {super.key, this.total = 3, this.light = false, this.note});
  final int step, total;
  final bool light;
  final String? note;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Bar(step / total, height: 4, color: light ? C.lime : C.forest, track: light ? const Color(0x40FFFFFF) : C.line),
          gap(8),
          Text('Step $step of $total${note == null ? '' : ' · $note'}', style: T.foot.c(light ? const Color(0xD9FFFFFF) : C.ink2)),
        ]),
      );
}

class Bar extends StatelessWidget {
  const Bar(this.value, {super.key, this.height = 8, this.color = C.forest, this.track = C.line});
  final double value, height;
  final Color color, track;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: Container(
          height: height,
          color: track,
          alignment: Alignment.centerLeft,
          child: FractionallySizedBox(widthFactor: value.clamp(0, 1).toDouble(), heightFactor: 1, child: DecoratedBox(decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(height)))),
        ),
      );
}

/* ---------- Controls ---------- */
enum Btn { primary, secondary, destructive, text, light }

class Button extends StatelessWidget {
  const Button(this.label, {super.key, this.kind = Btn.primary, this.icon, this.onTap, this.busy = false});
  final String label;
  final Btn kind;
  final Ic? icon;
  final VoidCallback? onTap;
  final bool busy;
  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = switch (kind) {
      Btn.primary => (C.forest, C.white),
      Btn.secondary => (C.tint, C.forest),
      Btn.destructive => (C.dangerBg, C.dangerFg),
      Btn.text => (const Color(0x00000000), C.forest),
      Btn.light => (C.white, C.forest),
    };
    return Tap(
      onTap: busy ? null : (onTap ?? () {}),
      child: Container(
        height: kind == Btn.text ? 44 : 52,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        alignment: Alignment.center,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
        child: busy
            ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: fg))
            : Row(mainAxisSize: MainAxisSize.min, children: [
                if (icon != null) ...[AppIcon(icon!, size: 20, stroke: 2, color: fg), hgap(8)],
                Flexible(child: Text(label, style: T.headline.c(fg), maxLines: 1, overflow: TextOverflow.ellipsis)),
              ]),
      ),
    );
  }
}

/// Text under a button with a bold action, e.g. "Already have an account? Sign in".
class LinkLine extends StatelessWidget {
  const LinkLine(this.text, this.action, {super.key, this.onTap});
  final String text, action;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Tap(
        onTap: onTap ?? () {},
        child: SizedBox(
          height: 44,
          child: Center(child: Text.rich(TextSpan(text: '$text ', style: T.sub.ink2, children: [TextSpan(text: action, style: T.sub.semi)]))),
        ),
      );
}

class Toggle extends StatelessWidget {
  const Toggle(this.on, {super.key, required this.label, this.onChanged});
  final bool on;
  final String label;
  final ValueChanged<bool>? onChanged;
  @override
  Widget build(BuildContext context) => Semantics(
        toggled: on,
        label: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onChanged?.call(!on),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 51,
            height: 31,
            padding: const EdgeInsets.all(2),
            alignment: on ? Alignment.centerRight : Alignment.centerLeft,
            decoration: BoxDecoration(color: on ? C.mid : const Color(0xFFE3E6E1), borderRadius: BorderRadius.circular(16)),
            child: Container(
              width: 27,
              height: 27,
              decoration: const BoxDecoration(color: C.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x26000000), blurRadius: 8, offset: Offset(0, 3))]),
            ),
          ),
        ),
      );
}

class Segmented extends StatelessWidget {
  const Segmented(this.items, this.active, {super.key, this.onChanged});
  final List<String> items;
  final int active;
  final ValueChanged<int>? onChanged;
  @override
  Widget build(BuildContext context) => Container(
        height: 44,
        color: const Color(0x00000000),
        alignment: Alignment.center,
        child: Container(
          height: 36,
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(color: const Color(0xFFE4ECE1), borderRadius: BorderRadius.circular(9)),
          child: Row(children: [
            for (var i = 0; i < items.length; i++)
              Expanded(
                child: Tap(
                  onTap: () => onChanged?.call(i),
                  child: Container(
                    alignment: Alignment.center,
                    decoration: i == active
                        ? BoxDecoration(color: C.white, borderRadius: BorderRadius.circular(7), boxShadow: const [BoxShadow(color: Color(0x1F000000), blurRadius: 8, offset: Offset(0, 3))])
                        : null,
                    child: Text(items[i], style: T.foot.c(i == active ? C.ink : C.neutralFg)),
                  ),
                ),
              ),
          ]),
        ),
      );
}

/* ---------- Status ---------- */
enum Tone { good, warn, danger, info, neutral, on }

(Color, Color, Ic) toneOf(Tone t) => switch (t) {
      Tone.good => (C.goodBg, C.goodFg, Ic.checkCircle),
      Tone.warn => (C.warnBg, C.warnFg, Ic.alert),
      Tone.danger => (C.dangerBg, C.dangerFg, Ic.xCircle),
      Tone.info => (C.infoBg, C.infoFg, Ic.clock),
      Tone.neutral => (C.neutralBg, C.neutralFg, Ic.pause),
      Tone.on => (C.lime, C.forest, Ic.checkCircle),
    };

/// Status chip: always an icon and a word, never colour alone.
class Status extends StatelessWidget {
  const Status(this.tone, this.text, {super.key, this.icon});
  final Tone tone;
  final String text;
  final Ic? icon;
  @override
  Widget build(BuildContext context) {
    final (bg, fg, ic) = toneOf(tone);
    return Container(
      height: 28,
      padding: const EdgeInsets.only(left: 8, right: 10),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        AppIcon(icon ?? ic, size: 14, stroke: 2.2, color: fg),
        hgap(4),
        Text(text, style: T.caption.c(fg)),
      ]),
    );
  }
}

/// Shown on every result that does not come from a trained model.
class DemoTag extends StatelessWidget {
  const DemoTag({super.key, this.show = true});
  final bool show;
  @override
  Widget build(BuildContext context) => show
      ? Align(alignment: Alignment.centerLeft, child: Padding(padding: const EdgeInsets.only(bottom: 12), child: Status(Tone.neutral, 'Demo result', icon: Ic.info)))
      : const SizedBox.shrink();
}

/* ---------- Surfaces ---------- */
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.pad = const EdgeInsets.all(16), this.selected = false, this.onTap, this.border});
  final Widget child;
  final EdgeInsets pad;
  final bool selected;
  final VoidCallback? onTap;
  final Color? border;
  @override
  Widget build(BuildContext context) => Tap(
        onTap: onTap,
        child: Container(
          padding: pad,
          decoration: BoxDecoration(
            color: C.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: border ?? (selected ? C.forest : C.line), width: selected || border != null ? 2 : 1),
          ),
          child: child,
        ),
      );
}

/// Dark green summary card.
class ForestCard extends StatelessWidget {
  const ForestCard({super.key, required this.child, this.pad = 16, this.radius = 16});
  final Widget child;
  final double pad, radius;
  @override
  Widget build(BuildContext context) => Container(
      padding: EdgeInsets.all(pad),
      decoration: BoxDecoration(color: C.forest, borderRadius: BorderRadius.circular(radius)),
      child: DefaultTextStyle(style: T.body.c(C.white), child: child));
}

const white80 = Color(0xCCFFFFFF);

enum Tile { green, teal, warn, danger, forest, lime }

class IconTile extends StatelessWidget {
  const IconTile(this.icon, {super.key, this.tone = Tile.green, this.size = 40});
  final Ic icon;
  final Tile tone;
  final double size;
  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = switch (tone) {
      Tile.green => (C.tint, C.forest),
      Tile.teal => (C.infoBg, C.infoFg),
      Tile.warn => (C.warnBg, C.warnFg),
      Tile.danger => (C.dangerBg, C.dangerFg),
      Tile.forest => (C.forest, C.lime),
      Tile.lime => (C.lime, C.forest),
    };
    return Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
        child: AppIcon(icon, size: (size * .55).roundToDouble(), color: fg));
  }
}

/// Inset grouped list.
class Group extends StatelessWidget {
  const Group({super.key, this.header, required this.children});
  final String? header;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (header != null) GroupLabel(header!),
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: C.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: C.line)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0)
                Container(
                  height: 1,
                  margin: EdgeInsets.only(left: children[i] is AppRow ? (children[i] as AppRow).inset : 16),
                  color: C.line,
                ),
              children[i],
            ],
          ]),
        ),
      ]);
}

class GroupLabel extends StatelessWidget {
  const GroupLabel(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8), child: Text(text.toUpperCase(), style: T.foot.ink2.copyWith(letterSpacing: .26)));
}

class AppRow extends StatelessWidget {
  const AppRow({super.key, this.icon, this.tile = Tile.green, this.leading, required this.title, this.titleStyle, this.subtitle, this.subtitleWidget, this.value, this.trailing, this.chevron = true, this.danger = false, this.onTap, this.top = false});
  final Ic? icon;
  final Tile tile;
  final Widget? leading, subtitleWidget, value, trailing;
  final String title;
  final TextStyle? titleStyle;
  final String? subtitle;
  final bool chevron, danger, top;
  final VoidCallback? onTap;
  double get inset => leading != null ? 76 : icon != null ? 62 : 16;
  @override
  Widget build(BuildContext context) => Tap(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: top ? 12 : 10),
          child: Row(crossAxisAlignment: top ? CrossAxisAlignment.start : CrossAxisAlignment.center, children: [
            if (leading != null) ...[leading!, hgap(12)] else if (icon != null) ...[IconTile(icon!, tone: danger ? Tile.danger : tile, size: 32), hgap(12)],
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(title, style: titleStyle ?? (danger ? T.body.c(C.dangerFg) : T.body)),
                if (subtitle != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(subtitle!, style: T.foot.ink2)),
                ?subtitleWidget,
              ]),
            ),
            if (value != null) ...[hgap(12), value!],
            if (trailing != null) ...[hgap(12), trailing!] else if (chevron) ...[hgap(8), const AppIcon(Ic.right, size: 18, stroke: 2.2, color: C.chevron)],
          ]),
        ),
      );
}

class RowValue extends StatelessWidget {
  const RowValue(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Text(text, style: T.sub.ink2);
}

/// Key / value row for summaries and receipts.
class KV extends StatelessWidget {
  const KV(this.k, this.v, {super.key, this.strong = false, this.keyStyle, this.keyWidget, this.valueStyle});
  final String k, v;
  final bool strong;
  final TextStyle? keyStyle, valueStyle;
  final Widget? keyWidget;
  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(children: [
          keyWidget ?? Text(k, style: keyStyle ?? T.body.ink2),
          hgap(16),
          Expanded(child: Text(v, textAlign: TextAlign.right, style: valueStyle ?? (strong ? T.headline : T.body))),
        ]),
      );
}

/// The bold "Total" line at the end of a list of fees.
class TotalKV extends KV {
  TotalKV(super.k, super.v, {super.key}) : super(strong: true, keyStyle: T.headline);
}

enum NoteTone { info, warn, good }

class Note extends StatelessWidget {
  const Note(this.text, {super.key, this.icon = Ic.info, this.tone = NoteTone.info, this.title});
  final String text;
  final String? title;
  final Ic icon;
  final NoteTone tone;
  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = switch (tone) {
      NoteTone.info => (C.infoNote, C.infoFg),
      NoteTone.warn => (C.warnBg, C.warnFg),
      NoteTone.good => (C.tint, C.forest),
    };
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AppIcon(icon, size: 20, color: fg),
        hgap(12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [if (title != null) Text(title!, style: T.headline), Text(text, style: T.sub)])),
      ]),
    );
  }
}

/* ---------- Input ---------- */
class Field extends StatefulWidget {
  const Field(this.label, {super.key, this.value = '', this.placeholder, this.unit, this.help, this.prefix, this.icon, this.error, this.trailing, this.onChanged, this.onTap, this.number = false, this.obscure = false, this.strong = false, this.next = false, this.onSubmit, this.type, this.hints, this.lines = 1, this.maxLength});
  final String label, value;
  final String? placeholder, unit, help, prefix, error;
  final Ic? icon;
  final Widget? trailing;
  final ValueChanged<String>? onChanged;

  /// When set, the field opens a picker instead of the keyboard.
  final VoidCallback? onTap;
  final bool number, obscure;

  /// The bold label of the sign-in screens.
  final bool strong;
  final TextInputType? type;

  /// The keyboard's ✓ goes to the next field, or runs [onSubmit].
  final bool next;
  final VoidCallback? onSubmit;

  /// Lets the phone offer a saved email and password.
  final List<String>? hints;
  final int lines;
  final int? maxLength;
  @override
  State<Field> createState() => _FieldState();
}

class _FieldState extends State<Field> {
  late final _text = TextEditingController(text: widget.value);
  final _focus = FocusNode();
  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void didUpdateWidget(Field old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value && widget.value != _text.text) _text.text = widget.value;
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final active = _focus.hasFocus;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(w.label, style: w.strong ? T.foot.semi : T.foot),
      gap(8),
      GestureDetector(
        onTap: w.onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          height: w.lines > 1 ? 96 : 52,
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: w.lines > 1 ? 12 : 0),
          decoration: BoxDecoration(
            color: C.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: w.error != null ? C.danger : active ? C.forest : C.fieldLine, width: w.error != null || active ? 2 : 1),
          ),
          child: Row(children: [
            if (w.icon != null) ...[AppIcon(w.icon!, size: 20, color: C.ink2), hgap(8)],
            if (w.prefix != null) ...[
              Container(padding: const EdgeInsets.only(right: 12), decoration: const BoxDecoration(border: Border(right: BorderSide(color: C.line))), child: Text(w.prefix!, style: T.headline)),
              hgap(8),
            ],
            Expanded(
              child: IgnorePointer(
                ignoring: w.onTap != null,
                child: TextField(
                  controller: _text,
                  focusNode: _focus,
                  readOnly: w.onTap != null,
                  obscureText: w.obscure,
                  maxLines: w.lines,
                  maxLength: w.maxLength,
                  keyboardType: w.number ? const TextInputType.numberWithOptions(decimal: true) : w.type,
                  textInputAction: w.next ? TextInputAction.next : null,
                  onSubmitted: w.onSubmit == null ? null : (_) => w.onSubmit!(),
                  autofillHints: w.hints,
                  autocorrect: w.hints == null,
                  enableSuggestions: w.hints == null,
                  style: T.body,
                  cursorColor: C.forest,
                  onChanged: w.onChanged,
                  decoration: InputDecoration.collapsed(hintText: w.placeholder, hintStyle: T.body.c(const Color(0xFF6F7B73))).copyWith(counterText: '', semanticCounterText: ''),
                ),
              ),
            ),
            if (w.unit != null)
              Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: C.tint, borderRadius: BorderRadius.circular(8)), child: Text(w.unit!, style: T.foot)),
            ?w.trailing,
          ]),
        ),
      ),
      if (w.error != null)
        Padding(padding: const EdgeInsets.only(top: 8), child: ErrorLine(w.error!))
      else if (w.help != null)
        Padding(padding: const EdgeInsets.only(top: 8), child: Text(w.help!, style: T.foot.ink2)),
    ]);
  }
}

class ErrorLine extends StatelessWidget {
  const ErrorLine(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const AppIcon(Ic.alert, size: 16, color: C.dangerFg),
        hgap(4),
        Expanded(child: Text(text, style: T.foot.c(C.dangerFg))),
      ]);
}

/// Two fields side by side.
class FieldPair extends StatelessWidget {
  const FieldPair(this.a, this.b, {super.key});
  final Widget a, b;
  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), hgap(12), Expanded(child: b)]);
}

/// Six code boxes over one hidden text field.
class Otp extends StatefulWidget {
  const Otp({super.key, this.value = '', this.error = false, required this.onChanged});
  final String value;
  final bool error;
  final ValueChanged<String> onChanged;
  @override
  State<Otp> createState() => _OtpState();
}

class _OtpState extends State<Otp> {
  late final _text = TextEditingController(text: widget.value);
  final _focus = FocusNode();
  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final code = _text.text;
    return SizedBox(
      height: 60,
      child: Stack(children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          for (var i = 0; i < 6; i++) ...[
            if (i > 0) hgap(6),
            Flexible(child: Container(
              constraints: const BoxConstraints(maxWidth: 58),
              height: 60,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: C.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: widget.error ? C.danger : i == code.length ? C.forest : C.fieldLine, width: widget.error || i == code.length ? 2 : 1),
              ),
              child: Text(i < code.length ? code[i] : '', style: T.title2.c(widget.error ? C.dangerFg : C.ink)),
            )),
          ],
        ]),
        Positioned.fill(
          child: Opacity(
            opacity: 0,
            child: TextField(
              key: const Key('otp'),
              controller: _text,
              focusNode: _focus,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
              onChanged: (v) {
                setState(() {});
                if (v.length == 6) _focus.unfocus();
                widget.onChanged(v);
              },
            ),
          ),
        ),
      ]),
    );
  }
}

class RadioCheck extends StatelessWidget {
  const RadioCheck(this.on, {super.key});
  final bool on;
  @override
  Widget build(BuildContext context) => Container(
        width: 24,
        height: 24,
        alignment: Alignment.center,
        decoration: BoxDecoration(shape: BoxShape.circle, color: on ? C.forest : null, border: on ? null : Border.all(color: const Color(0xFFC4CCC6), width: 1.5)),
        child: on ? const AppIcon(Ic.check, size: 14, stroke: 3, color: C.white) : null,
      );
}

/// Large option card with a radio mark (or a chevron when it opens a page).
class Choice extends StatelessWidget {
  const Choice(this.icon, this.title, this.text, {super.key, this.active = false, this.chevron = false, this.onTap});
  final Ic icon;
  final String title, text;
  final bool active, chevron;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => AppCard(
        selected: active,
        onTap: onTap,
        child: Row(children: [
          IconTile(icon, tone: active ? Tile.forest : Tile.teal, size: 52),
          hgap(16),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: T.headline), gap(4), Text(text, style: T.sub.ink2)])),
          hgap(16),
          chevron ? const AppIcon(Ic.right, size: 18, stroke: 2.2, color: C.chevron) : RadioCheck(active),
        ]),
      );
}

/// Small rounded drop-down button.
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.icon, this.onTap, this.bg = C.tint, this.fg = C.forest, this.border = false, this.chevron = true, this.radius = 22, this.selected = false});
  final String text;
  final Ic? icon;
  final VoidCallback? onTap;
  final Color bg, fg;
  final bool border, chevron, selected;
  final double radius;
  @override
  Widget build(BuildContext context) => Tap(
        onTap: onTap ?? () {},
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(radius), border: border ? Border.all(color: C.line) : null),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[AppIcon(icon!, size: 16, color: fg, stroke: selected ? 2.6 : 1.8), hgap(4)],
            Text(text, style: T.sub.c(fg)),
            if (chevron) ...[hgap(4), AppIcon(Ic.chevron, size: 15, color: fg)],
          ]),
        ),
      );
}

class SearchBox extends StatelessWidget {
  const SearchBox(this.hint, {super.key, this.onChanged, this.color = C.search});
  final String hint;
  final ValueChanged<String>? onChanged;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          const AppIcon(Ic.search, size: 20, color: C.ink2),
          hgap(8),
          Expanded(child: TextField(onChanged: onChanged, style: T.body, cursorColor: C.forest, decoration: InputDecoration.collapsed(hintText: hint, hintStyle: T.body.ink2))),
        ]),
      );
}

/* ---------- Content blocks ---------- */
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.action, this.onAction});
  final String text;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(top: action == null ? 24 : 16, bottom: action == null ? 12 : 4),
        child: Row(children: [
          Expanded(child: Text(text, style: T.title2)),
          if (action != null) Transform.translate(offset: const Offset(8, 0), child: TextAction(action!, style: T.headline, onTap: onAction)),
        ]),
      );
}

class Hero2 extends StatelessWidget {
  const Hero2(this.icon, this.title, {super.key, this.text, this.tone = Tone.good, this.badge, this.eyebrow});
  final Ic icon;
  final String title;
  final String? text, eyebrow;
  final Tone tone;
  final Ic? badge;
  @override
  Widget build(BuildContext context) {
    final (bg, fg, _) = toneOf(tone);
    return Column(children: [
      SizedBox(
        width: 100,
        height: 96,
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
          Container(width: 96, height: 96, alignment: Alignment.center, decoration: BoxDecoration(color: bg, shape: BoxShape.circle), child: AppIcon(icon, size: 48, stroke: 2, color: fg)),
          if (badge != null)
            Positioned(
                right: -2,
                bottom: -4,
                child: Container(width: 36, height: 36, alignment: Alignment.center, decoration: BoxDecoration(color: C.lime, shape: BoxShape.circle, border: Border.all(color: C.bg, width: 4)), child: AppIcon(badge!, size: 16, stroke: 3))),
        ]),
      ),
      gap(24),
      if (eyebrow != null) ...[Text(eyebrow!.toUpperCase(), style: T.foot.c(C.goodFg).copyWith(letterSpacing: .52)), gap(8)],
      Text(title, style: T.title1, textAlign: TextAlign.center),
      if (text != null) ...[gap(8), Text(text!, style: T.body.ink2, textAlign: TextAlign.center)],
    ]);
  }
}

class Avatar extends StatelessWidget {
  const Avatar({super.key, this.name = '', this.src, this.size = 44});
  final String name;
  final String? src;
  final double size;
  @override
  Widget build(BuildContext context) => src != null
      ? Photo(src!, width: size, height: size, radius: size / 2)
      : Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [C.teal, C.forest])),
          child: Text(initials(name), style: T.foot.semi.c(C.white).copyWith(fontSize: size <= 48 ? 13 : 17)),
        );
}

String initials(String name) => name.split(' ').where((x) => x.isNotEmpty).map((x) => x[0]).take(2).join();

/// Drawn map placeholder, as in the design.
class MapTile extends StatelessWidget {
  const MapTile({super.key, this.height = 176, this.label, this.action, this.actionIcon, this.onAction});
  final double height;
  final String? label, action;
  final Ic? actionIcon;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Container(
        height: height,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: const Color(0xFFDCEBD5), borderRadius: BorderRadius.circular(16), border: Border.all(color: C.line)),
        child: Stack(children: [
          Positioned.fill(child: CustomPaint(painter: _RoadPainter())),
          Center(
            child: Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: Color(0x80B4F03C), shape: BoxShape.circle),
              child: Container(width: 40, height: 40, alignment: Alignment.center, decoration: const BoxDecoration(color: C.forest, shape: BoxShape.circle), child: const AppIcon(Ic.pin, size: 22, color: C.white)),
            ),
          ),
          if (label != null)
            Positioned(left: 12, bottom: 12, child: Container(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: C.white, borderRadius: BorderRadius.circular(8)), child: Text(label!, style: T.foot))),
          if (action != null)
            Positioned(
              right: 12,
              bottom: 12,
              child: Tap(
                onTap: onAction ?? () {},
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(color: C.white, borderRadius: BorderRadius.circular(12)),
                  child: Row(children: [if (actionIcon != null) ...[AppIcon(actionIcon!, size: 18), hgap(8)], Text(action!, style: T.foot)]),
                ),
              ),
            ),
        ]),
      );
}

class _RoadPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final a = Paint()..color = const Color(0xB3FFFFFF)..strokeWidth = 3.5;
    final b = Paint()..color = const Color(0xB3BBD8C9)..strokeWidth = 3.5;
    for (double x = -s.height; x < s.width + s.height; x += 96) {
      canvas.drawLine(Offset(x, 0), Offset(x + s.height * 1.6, s.height), a);
      canvas.drawLine(Offset(x + s.height * .58, 0), Offset(x, s.height), b);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Numbered steps in a card.
class NumberTip extends StatelessWidget {
  const NumberTip(this.n, this.title, {super.key, this.text});
  final int n;
  final String title;
  final String? text;
  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(width: 32, height: 32, alignment: Alignment.center, decoration: const BoxDecoration(color: C.forest, shape: BoxShape.circle), child: Text('$n', style: T.headline.c(C.lime))),
        hgap(12),
        Expanded(
          child: text == null
              ? Padding(padding: const EdgeInsets.only(top: 4), child: Text(title, style: T.body))
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: T.headline), Text(text!, style: T.foot.ink2)]),
        ),
      ]);
}

class CheckList extends StatelessWidget {
  const CheckList(this.items, {super.key});
  final List<String> items;
  @override
  Widget build(BuildContext context) => Column(
      children: spaced([
        for (final x in items)
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [const AppIcon(Ic.checkCircle, size: 22, color: C.mid), hgap(8), Expanded(child: Text(x, style: T.body))]),
      ], 8));
}

/// Icon + small grey text on one line.
class IconText extends StatelessWidget {
  const IconText(this.icon, this.text, {super.key, this.style, this.color = C.ink2, this.size = 16, this.center = false});
  final Ic icon;
  final String text;
  final TextStyle? style;
  final Color color;
  final double size;
  final bool center;
  @override
  Widget build(BuildContext context) => Row(mainAxisAlignment: center ? MainAxisAlignment.center : MainAxisAlignment.start, children: [
        AppIcon(icon, size: size, color: color),
        hgap(size > 16 ? 8 : 4),
        Flexible(child: Text(text, style: style ?? T.foot.ink2)),
      ]);
}

class AuthHeader extends StatelessWidget {
  const AuthHeader(this.title, this.text, {super.key});
  final String title, text;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Center(child: FullLogo()),
        gap(24),
        Text(title, style: T.title1),
        gap(8),
        Text(text, style: T.body.ink2),
      ]);
}

/// iOS centred alert. Returns true when the second (confirm) action is tapped.
Future<bool> confirm(BuildContext context, {required String title, String? message, required String cancel, required String ok, bool destructive = false, bool boldCancel = false, Ic? icon}) async =>
    await showDialog<bool>(
      context: context,
      useRootNavigator: false,
      barrierColor: const Color(0x66000000),
      builder: (c) => Center(
        child: Container(
          width: 270,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: const Color(0xFFF7F8F6), borderRadius: BorderRadius.circular(14)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
              child: Column(children: [
                if (icon != null) ...[Container(width: 44, height: 44, alignment: Alignment.center, decoration: const BoxDecoration(color: C.infoBg, shape: BoxShape.circle), child: AppIcon(icon, color: C.infoFg)), gap(12)],
                Text(title, style: T.headline, textAlign: TextAlign.center),
                if (message != null) ...[gap(4), Text(message, style: T.foot, textAlign: TextAlign.center)],
              ]),
            ),
            Container(height: 1, color: const Color(0x26000000)),
            Row(children: [
              Expanded(child: Tap(onTap: () => Navigator.pop(c, false), child: SizedBox(height: 44, child: Center(child: Text(cancel, style: boldCancel ? T.headline : T.body))))),
              Container(width: 1, height: 44, color: const Color(0x26000000)),
              Expanded(child: Tap(onTap: () => Navigator.pop(c, true), child: SizedBox(height: 44, child: Center(child: Text(ok, style: (boldCancel ? T.body : T.headline).c(destructive ? const Color(0xFFC62D28) : C.forest)))))),
            ]),
          ]),
        ),
      ),
    ) ??
    false;
