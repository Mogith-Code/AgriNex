import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Draws a chart or map given as SVG text.
class SvgBox extends StatelessWidget {
  const SvgBox(this.svg, {super.key, this.width, this.height, this.label});
  final String svg;
  final double? width, height;
  final String? label;
  @override
  Widget build(BuildContext context) => SvgPicture.string(svg, width: width, height: height, semanticsLabel: label, excludeFromSemantics: label == null);
}
