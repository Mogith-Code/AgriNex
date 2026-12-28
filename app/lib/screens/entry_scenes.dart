import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../kit/kit.dart';

/// The drawn scenes of F01–F04. Every layer is its own picture, exported from the Figma file.
/// Sizes and places are those of the design: a scene of 440 × 560.
const sceneSize = Size(440, 560);

const _layers = ['sky', 'hills_far', 'hills_near', 'soil', 'seed', 'sprout', 'bush', 'flowers', 'drooping', 'upright', 'wet_soil', 'drop', 'water_button', 'leaf', 'spots', 'rings', 'scan_frame', 'scan_line'];

String _file(String name) => 'assets/scenes/$name.webp';

/// Reads the pictures while the splash is open, so the first scene is complete at once.
void loadScenes(BuildContext context) {
  for (final l in _layers) {
    precacheImage(AssetImage(_file(l)), context, onError: (_, _) {});
  }
}

class _Pic extends StatelessWidget {
  const _Pic(this.name, {this.opacity = 1});
  final String name;
  final double opacity;
  @override
  Widget build(BuildContext context) => Image.asset(_file(name), fit: BoxFit.fill, excludeFromSemantics: true, gaplessPlayback: true, opacity: opacity == 1 ? null : AlwaysStoppedAnimation(opacity));
}

/// How far a part of an animation is, from 0 to 1. [t] and the limits are in milliseconds.
double _part(double t, double from, double to) => Curves.easeOut.transform(((t - from) / (to - from)).clamp(0, 1));

/// Sky, hills and soil behind the three pages. Near layers move faster than far ones.
class SceneBackground extends StatelessWidget {
  const SceneBackground({super.key, required this.page, required this.size});
  final PageController page;
  final Size size;

  @override
  Widget build(BuildContext context) {
    final s = size.height / sceneSize.height, wide = size.width / s;
    // A short, wide screen shows more than 440 of the scene, so the layers become wider.
    final fx = math.max(1.0, wide / sceneSize.width), left = math.min(0.0, (wide - sceneSize.width) / 2);
    return ExcludeSemantics(
      child: ClipRect(
        child: SizedBox.fromSize(
          size: size,
          child: AnimatedBuilder(
            animation: page,
            builder: (_, _) {
              final p = page.hasClients && page.position.haveDimensions ? page.page! : page.initialPage.toDouble();
              Widget at(double x, double y, double w, double h, double speed, Widget child) => Positioned(left: (left + (x - speed * p) * fx) * s, top: y * s, width: w * fx * s, height: h * s, child: child);
              const mist = Color(0x73FFFFFF), clear = Color(0x00FFFFFF);
              return Stack(children: [
                at(0, 0, 520, 560, 40, const _Pic('sky')),
                at(-1.5, 218, 563, 194, 60, const _Pic('hills_far')),
                at(-40, 240, 600, 114, 0, const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [clear, mist, mist, clear], stops: [0, .35, .65, 1])))),
                at(0, 265, 640, 251, 100, const _Pic('hills_near')),
                at(0, 404, 720, 156, 140, const _Pic('soil')),
                Positioned(left: 0, right: 0, bottom: -1, height: 70 * s + 1, child: DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [C.bg.withValues(alpha: 0), C.bg])))),
              ]);
            },
          ),
        ),
      ),
    );
  }
}

/// A white pill with an icon that explains the picture.
class _Label extends StatelessWidget {
  const _Label(this.icon, this.bg, this.fg, this.text, {this.filled = false});
  final Ic icon;
  final Color bg, fg;
  final String text;
  final bool filled;
  @override
  Widget build(BuildContext context) => Container(
        height: 44,
        padding: const EdgeInsets.fromLTRB(12, 0, 16, 0),
        decoration: BoxDecoration(color: C.white, borderRadius: BorderRadius.circular(22), boxShadow: const [BoxShadow(color: Color(0x29174029), blurRadius: 18, offset: Offset(0, 6))]),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 24, height: 24, alignment: Alignment.center, decoration: BoxDecoration(color: bg, shape: BoxShape.circle), child: AppIcon(icon, size: 14, stroke: 2.6, color: fg, filled: filled)),
          hgap(8),
          Text(text, style: T.sub.semi, textScaler: TextScaler.noScaling),
        ]),
      );
}

/// The moving part in front of the background. Tap it to see what AgriNex does.
/// 0 = the plant that grows, 1 = watering, 2 = the leaf scan.
class Scene extends StatefulWidget {
  const Scene(this.step, {super.key, required this.scale});
  final int step;
  final double scale;
  @override
  State<Scene> createState() => _SceneState();
}

class _SceneState extends State<Scene> with SingleTickerProviderStateMixin {
  static const _lengths = [1700, 1350, 1900];
  late final _length = _lengths[widget.step];
  late final _play = AnimationController(vsync: this, duration: Duration(milliseconds: _length));
  bool _label = false;

  bool get _still => MediaQuery.disableAnimationsOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The plant grows by itself. The other two wait for a tap.
    if (widget.step == 0 && _play.isDismissed) _start();
  }

  void _start() => _still ? _play.value = 1 : _play.forward(from: 0);

  @override
  void dispose() {
    _play.dispose();
    super.dispose();
  }

  void _tap() {
    if (widget.step == 0) {
      setState(() => _label = !_label);
    } else if (!_play.isAnimating) {
      widget.step == 2 && _play.isCompleted ? _play.value = 0 : _start();
    }
  }

  /// Puts a picture at its place in the design. [grow] makes it smaller around ([ax], [ay]).
  static Widget _at(String name, double x, double y, double w, double h, {double opacity = 1, double grow = 1, double ax = 0, double ay = 0}) => Positioned(
        left: x,
        top: y,
        width: w,
        height: h,
        child: opacity <= 0
            ? const SizedBox()
            : grow == 1
                ? _Pic(name, opacity: opacity)
                : Transform.scale(scale: grow, origin: Offset(ax - x - w / 2, ay - y - h / 2), child: _Pic(name, opacity: opacity)),
      );

  /// The label keeps its size on small phones.
  Widget _labelAt(double y, bool on, _Label label) => Positioned(
        left: 0,
        right: 0,
        top: y,
        child: IgnorePointer(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 400),
            transitionBuilder: (child, a) => FadeTransition(opacity: a, child: AnimatedBuilder(animation: a, builder: (_, c) => Transform.translate(offset: Offset(0, 12 * (1 - a.value)), child: c), child: child)),
            child: on ? Center(key: const ValueKey(1), child: Transform.scale(scale: 1 / widget.scale, child: label)) : const SizedBox(height: 44, key: ValueKey(0)),
          ),
        ),
      );

  List<Widget> _plant(double t) {
    // Seed until 300 ms, sprout at 900, the full plant from 1000 to 1700.
    final sprout = _part(t, 300, 900), full = _part(t, 1000, 1700);
    const x = 90.0, y = 131.0;
    return [
      _at('seed', x + 94, y + 257 + 6 * sprout, 74, 38, opacity: 1 - sprout),
      _at('sprout', x + 108, y + 219, 46, 71, opacity: sprout * (1 - full), grow: .12 + .88 * sprout, ax: x + 130, ay: y + 288),
      _at('bush', x, y + 111, 260, 187, opacity: full, grow: .3 + .7 * full, ax: x + 130, ay: y + 292),
      _at('flowers', x + 102, y + 128, 58, 52, opacity: full, grow: .2 + .8 * full, ax: x + 130, ay: y + 150),
      _labelAt(y + 40, _label, const _Label(Ic.check, C.lime, C.forest, 'Potato · good soil match')),
    ];
  }

  // Where each drop starts, falls to and lands.
  static const _drops = [(180.0, 150.0, 330.0, 438.0), (205.0, 160.0, 370.0, 432.0), (230.0, 148.0, 388.0, 438.0), (255.0, 158.0, 338.0, 432.0), (195.0, 175.0, 385.0, 438.0), (240.0, 172.0, 412.0, 432.0), (218.0, 185.0, 365.0, 438.0)];

  List<Widget> _water(double t) {
    const y = -22.0;
    final a = _part(t, 0, 600), b = _part(t, 650, 1350), stand = (a + b) / 2;
    return [
      _at('wet_soil', 96, y + 425, 248, 61, opacity: .45 * a + .4 * b),
      _at('drooping', 133, y + 374, 174, 89, opacity: 1 - stand),
      _at('upright', 123, y + 303, 194, 143, opacity: stand),
      for (final (dx, from, mid, to) in _drops) _at('drop', dx + 3, y + from + (mid - from) * a + (to - mid) * b + 1, 12, 16, opacity: a * (1 - b)),
      _at('water_button', 185, y + 93, 70, 70),
      _labelAt(y + 214, t >= 1200, const _Label(Ic.droplet, Color(0xFFDDF0F3), C.infoFg, 'Soil moisture 52%', filled: true)),
    ];
  }

  List<Widget> _scan(double t) {
    const y = 40.0;
    final down = Curves.easeInOut.transform((t / 700).clamp(0, 1)), found = _part(t, 1500, 1900);
    return [
      _at('leaf', 125, y + 32, 190, 454),
      _at('spots', 154, y + 89, 133, 324),
      _at('rings', 146, y + 82, 149, 339, opacity: found),
      _at('scan_frame', 67.5, y + 93.5, 305, 377),
      _at('scan_line', 70, y + 57 + 364 * down, 300, 44, opacity: 1 - found),
      _labelAt(y + 484, t >= 1500, const _Label(Ic.alert, Color(0xFFFBE3E2), Color(0xFFB23B37), 'Early blight found')),
    ];
  }

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: const ['Show the plant', 'Water the plant', 'Scan the leaf'][widget.step],
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _tap,
          child: SizedBox(
            width: 440 * widget.scale,
            height: 590 * widget.scale,
            child: FittedBox(
              fit: BoxFit.fill,
              child: SizedBox(
                width: 440,
                height: 590,
                child: AnimatedBuilder(
                  animation: _play,
                  builder: (_, _) {
                    final t = _play.value * _length;
                    return Stack(clipBehavior: Clip.none, children: [_plant, _water, _scan][widget.step](t));
                  },
                ),
              ),
            ),
          ),
        ),
      );
}

/// The small seedling under the logo on the splash screen.
class SplashSeedling extends StatelessWidget {
  const SplashSeedling({super.key});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: MediaQuery.disableAnimationsOf(context) ? 1300 : 0, end: 1300),
        duration: const Duration(milliseconds: 1300),
        builder: (_, t, _) {
          final g = _part(t, 200, 1300);
          return SizedBox.square(
            dimension: 120,
            child: Stack(children: [_SceneState._at('splash_seedling', 36, 48, 51, 52, opacity: g, grow: .1 + .9 * g, ax: 60, ay: 98), _SceneState._at('splash_soil', 8, 92, 104, 14)]),
          );
        },
      );
}
