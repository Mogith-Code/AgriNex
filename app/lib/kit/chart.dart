import 'dart:math' as math;
import 'package:agrinex_ui/agrinex_ui.dart';
import 'package:flutter/widgets.dart';

/// Simple line chart with an optional target band.
class MiniChart extends StatelessWidget {
  const MiniChart(this.values, {super.key, required this.min, required this.max, this.band, this.height = 130});
  final List<double> values;
  final double min, max, height;
  final (double, double)? band;
  @override
  Widget build(BuildContext context) => SizedBox(height: height, width: double.infinity, child: CustomPaint(painter: _LinePainter(values, min, max, band)));
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.v, this.min, this.max, this.band);
  final List<double> v;
  final double min, max;
  final (double, double)? band;
  @override
  void paint(Canvas canvas, Size s) {
    if (v.isEmpty) return;
    const side = 12.0;
    double x(int i) => v.length == 1 ? s.width / 2 : side + i * (s.width - side * 2) / (v.length - 1);
    double y(double n) => s.height - 8 - ((n - min) / math.max(max - min, .001)).clamp(0, 1) * (s.height - 16);
    if (band != null) {
      canvas.drawRect(Rect.fromLTRB(side, y(band!.$2), s.width - side, y(band!.$1)), Paint()..color = C.lime.withValues(alpha: .25));
    }
    final grid = Paint()..color = C.line;
    for (final n in [0.0, .5, 1.0]) {
      final gy = 8 + n * (s.height - 16);
      canvas.drawLine(Offset(side, gy), Offset(s.width - side, gy), grid);
    }
    final path = Path()..moveTo(x(0), y(v[0]));
    for (var i = 1; i < v.length; i++) {
      path.lineTo(x(i), y(v[i]));
    }
    canvas.drawPath(path, Paint()..color = C.teal..style = PaintingStyle.stroke..strokeWidth = s.height < 60 ? 2 : 3..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round);
    final end = Offset(x(v.length - 1), y(v.last));
    canvas.drawCircle(end, 5, Paint()..color = C.lime);
    canvas.drawCircle(end, 3.5, Paint()..color = C.forest);
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.v != v || old.band != band;
}
