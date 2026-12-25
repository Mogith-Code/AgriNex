import 'dart:math' as math;
import 'package:agrinex_ui/agrinex_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_litert/flutter_litert.dart';
import 'package:image/image.dart' as img;
import 'models.dart';
import 'services.dart';

/// Class names in `labels.txt` -> the name in the app, and whether it is fungal.
/// Late blight is a water mould, but it spreads and is managed the same way in humid air.
const leafLabels = {
  'healthy': ('Healthy leaf', false),
  'potato_early_blight': ('Potato Early Blight', true),
  'potato_late_blight': ('Potato Late Blight', true),
  'leaf_spot': ('Leaf Spot', true),
  'powdery_mildew': ('Powdery Mildew', true),
  'bacterial_wilt': ('Bacterial Wilt', false),
  'fungi': ('Fungal disease', true),
  'pest': ('Pest damage', false),
  'virus': ('Virus disease', false),
};

(String, bool) _label(String l) => leafLabels[l] ?? (l.replaceAll('_', ' ').replaceFirstMapped(RegExp('^.'), (m) => m[0]!.toUpperCase()), false);

/// Turns the model's numbers into a result. Percentages are rounded down, so 59.9 % stays "not sure".
LeafResult readScores(List<double> scores, List<String> labels) {
  if (scores.length != labels.length || labels.length < 2) throw StateError('labels.txt does not fit the model');
  if (scores.any((s) => s.isNaN)) throw StateError('The model gave no answer');
  final order = List.generate(scores.length, (i) => i)..sort((a, b) => scores[b].compareTo(scores[a]));
  int percent(int i) => (scores[i] * 100 + 1e-6).floor().clamp(0, 100);
  final (name, fungal) = _label(labels[order[0]]);
  return LeafResult(name, percent(order[0]), second: _label(labels[order[1]]).$1, secondConfidence: percent(order[1]), fungal: fungal, source: 'trained');
}

/// The middle square of the photo as [size] x [size] RGB bytes, the same as in training.
Uint8List modelInput(Uint8List photo, int size) {
  final p = img.decodeImage(photo);
  if (p == null) throw StateError('Not a picture');
  return img.copyResizeCropSquare(p, size: size, interpolation: img.Interpolation.average).convert(numChannels: 3).getBytes(order: img.ChannelOrder.rgb);
}

/// The trained Leaf Doctor. Runs on the phone, without internet.
class LiteRtLeafDoctor implements LeafDoctorClassifier {
  static const model = 'assets/models/leaf_doctor.tflite', labels = 'assets/models/labels.txt';
  Interpreter? _net;
  late List<String> _labels;

  Future<Interpreter> _load() async {
    if (_net case final n?) return n;
    if (kIsWeb) throw const NotConnectedException('The Leaf Doctor model on the web');
    final Uint8List file;
    try {
      file = (await rootBundle.load(model)).buffer.asUint8List();
      _labels = (await rootBundle.loadString(labels)).split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
    } catch (_) {
      throw const NotConnectedException('The Leaf Doctor model');
    }
    return _net = Interpreter.fromBuffer(file);
  }

  @override
  Future<LeafResult> classify(String image, {Uint8List? bytes}) async {
    final net = await _load();
    final photo = bytes ?? (await rootBundle.load('packages/agrinex_ui/$image')).buffer.asUint8List();
    final input = net.getInputTensor(0), output = net.getOutputTensor(0);
    final size = input.shape[1];
    final rgb = await compute((Uint8List b) => modelInput(b, size), photo);
    // Training exports a model that takes plain 0-255 values, as bytes or as floats.
    input.data = switch (input.type) {
      TensorType.uint8 => rgb,
      TensorType.float32 => Float32List.fromList([for (final v in rgb) v.toDouble()]).buffer.asUint8List(),
      final t => throw StateError('The model needs $t input. Export it again with ml/leaf.'),
    };
    net.invoke();
    final out = output.data;
    return readScores(
      switch (output.type) {
        TensorType.uint8 => [for (final v in out) (v - output.params.zeroPoint) * output.params.scale],
        TensorType.float32 => [...Uint8List.fromList(out).buffer.asFloat32List()].map((v) => math.min(1.0, v)).toList(),
        final t => throw StateError('The model gives $t output. Export it again with ml/leaf.'),
      },
      _labels,
    );
  }
}
