import 'dart:typed_data';
import 'package:flutter/widgets.dart';
import 'tokens.dart';

/// Photos exported from the Figma frames.
class Img {
  Img._();
  static const logo = 'assets/brand/logo.jpg';
  static const icon = 'assets/brand/icon.jpg';
  static const greenGram = 'assets/crops/green-gram.jpg';
  static const maize = 'assets/crops/maize.jpg';
  static const beans = 'assets/crops/beans.jpg';
  static const healthy = 'assets/leaves/healthy.jpg';
  static const early = 'assets/leaves/early-blight.jpg';
  static const late = 'assets/leaves/late-blight.jpg';
  static const spot = 'assets/leaves/leaf-spot.jpg';
  static const mildew = 'assets/leaves/powdery-mildew.jpg';
  static const wilt = 'assets/leaves/bacterial-wilt.jpg';
  static const mogith = 'assets/people/mogith.jpg';
  static const renujaan = 'assets/people/renujaan.jpg';
  static const kasun = 'assets/people/kasun.jpg';
  static const malini = 'assets/people/malini.jpg';
}

class Photo extends StatelessWidget {
  const Photo(this.asset, {super.key, this.width, this.height, this.fit = BoxFit.cover, this.radius = 0, this.alignment = Alignment.center, this.label, this.bytes});
  final String asset;

  /// A photo taken by the farmer. Shown in place of [asset].
  final Uint8List? bytes;
  final double? width, height;
  final BoxFit fit;
  final double radius;
  final Alignment alignment;
  final String? label;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: bytes != null
            ? Image.memory(bytes!, width: width, height: height, fit: fit, alignment: alignment, gaplessPlayback: true, semanticLabel: label, excludeFromSemantics: label == null)
            : Image.asset(asset, package: 'agrinex_ui', width: width, height: height, fit: fit, alignment: alignment, semanticLabel: label, excludeFromSemantics: label == null),
      );
}

/// Icon mark in a white circle.
class LogoMark extends StatelessWidget {
  const LogoMark({super.key, this.size = 36});
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: C.white, shape: BoxShape.circle, border: Border.all(color: C.line)),
        child: Photo(Img.icon, width: size * .74, height: size * .74, fit: BoxFit.contain, label: 'AgriNex'),
      );
}

/// Full logo. Always on a white surface.
class FullLogo extends StatelessWidget {
  const FullLogo({super.key, this.size = 140});
  final double size;
  @override
  Widget build(BuildContext context) => Photo(Img.logo, width: size, height: size, fit: BoxFit.contain, label: 'AgriNex');
}
