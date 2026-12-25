import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// What F48 says about a photo.
enum PhotoProblem {
  dark('Too dark', 'Go to a brighter place or turn on the flash.'),
  bright('Too bright', 'Keep the leaf out of strong sunlight.'),
  blurry('Not sharp', 'Hold the phone still and tap Retake.'),
  noLeaf('No leaf found', 'Fill the frame with one leaf.');

  const PhotoProblem(this.label, this.tip);
  final String label, tip;
}

class LeafPhoto {
  const LeafPhoto(this.bytes, this.problem);

  /// Upright JPEG, at most 1280 px, without the place and phone details.
  final Uint8List bytes;

  /// Null when the photo is good.
  final PhotoProblem? problem;
}

/// Reads a photo from the camera or gallery. Null when it is not a picture.
Future<LeafPhoto?> readPhoto(Uint8List raw) => compute(processPhoto, raw);

LeafPhoto? processPhoto(Uint8List raw) {
  img.Image? p;
  try {
    p = img.decodeImage(raw);
  } catch (_) {
    return null; // a broken file
  }
  if (p == null || p.width < 32 || p.height < 32) return null;
  p = img.bakeOrientation(p);
  if (p.width > 1280 || p.height > 1280) p = p.width >= p.height ? img.copyResize(p, width: 1280, interpolation: img.Interpolation.average) : img.copyResize(p, height: 1280, interpolation: img.Interpolation.average);
  // A new image without the camera data: farm location must not travel with the photo.
  final clean = img.Image(width: p.width, height: p.height);
  img.compositeImage(clean, p, blend: img.BlendMode.direct);
  return LeafPhoto(img.encodeJpg(clean, quality: 85), checkPhoto(clean));
}

/// Simple checks. The limits are first estimates; tune them with real field photos.
PhotoProblem? checkPhoto(img.Image photo) {
  // The middle part, where the leaf frame is.
  final p = img.copyResizeCropSquare(photo, size: 256, interpolation: img.Interpolation.average);
  final grey = Float64List(256 * 256);
  var sum = 0.0, plant = 0;
  for (final px in p) {
    final r = px.r.toDouble(), g = px.g.toDouble(), b = px.b.toDouble();
    final v = .299 * r + .587 * g + .114 * b;
    grey[px.y * 256 + px.x] = v;
    sum += v;
    // Green, yellow or brown: blue is clearly the lowest.
    if (g > b * 1.15 && g > r * .6 && g - b > 12) plant++;
  }
  final mean = sum / grey.length;
  if (mean < 45) return PhotoProblem.dark;
  if (mean > 225) return PhotoProblem.bright;
  if (plant < grey.length * .15) return PhotoProblem.noLeaf;
  // Sharp photos have strong small edges (variance of the Laplacian).
  var a = 0.0, a2 = 0.0;
  const n = 254 * 254;
  for (var y = 1; y < 255; y++) {
    for (var x = 1; x < 255; x++) {
      final i = y * 256 + x, l = 4 * grey[i] - grey[i - 1] - grey[i + 1] - grey[i - 256] - grey[i + 256];
      a += l;
      a2 += l * l;
    }
  }
  return a2 / n - (a / n) * (a / n) < 40 ? PhotoProblem.blurry : null;
}
