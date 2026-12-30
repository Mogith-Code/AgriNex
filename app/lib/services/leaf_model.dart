import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:agrinex_ui/agrinex_ui.dart';
import 'package:flutter_litert/flutter_litert.dart';
import 'package:image/image.dart' as img;
import 'leaf_diseases.dart';
import 'models.dart';
import 'services.dart';

/// Turns the model's numbers into a result for the plant that the farmer chose.
/// The same rule as `measure` in ml/leaf/train_leaf.py: only that plant's classes are compared.
/// Percentages are rounded down, so 59.9 % stays "not sure".
LeafResult readScores(List<double> scores, List<String> labels, {String plant = 'potato'}) {
  if (scores.length != labels.length) throw StateError('labels.txt does not fit the model');
  if (scores.any((s) => s.isNaN)) throw StateError('The model gave no answer');
  final mine = [for (var i = 0; i < labels.length; i++) if (labels[i].startsWith('${plant}__')) i]..sort((a, b) => scores[b].compareTo(scores[a]));
  if (mine.length < 2) throw StateError('The model does not know $plant');
  final share = mine.fold(0.0, (sum, i) => sum + scores[i]);
  // Less than half for this plant: it is probably another plant, so never a sure answer.
  final fits = share >= .5;
  int percent(int i) => (scores[i] / (fits ? share : 1) * 100 + 1e-6).floor().clamp(0, 100);
  LeafDisease of(int i) => labels[i] == '${plant}__healthy' ? const LeafDisease(healthyLeaf, 'No signs of disease', []) : leafDiseases[labels[i]] ?? (throw StateError('No name for ${labels[i]}'));
  final first = of(mine[0]);
  return LeafResult(first.name, percent(mine[0]), second: of(mine[1]).name, secondConfidence: percent(mine[1]), fungal: first.fungal, source: 'trained', plant: leafPlants[plant] ?? plant, fits: fits);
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
  Map<String, String> get plants => leafPlants;

  @override
  Future<LeafResult> classify(String image, {Uint8List? bytes, String plant = 'potato'}) async {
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
      plant: plant,
    );
  }
}
