import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'package:tflite_flutter/tflite_flutter.dart';

class Detection {
  final String label;
  final double score;
  final Rect rect;
  Detection({required this.label, required this.score, required this.rect});
}

class YoloService {
  late Interpreter _interpreter;
  final int inputSize;
  final double scoreThreshold;
  final double iouThreshold;
  final List<String> labels;
  final bool isUint8Input;

  YoloService._(
    this._interpreter,
    this.inputSize,
    this.scoreThreshold,
    this.iouThreshold,
    this.labels,
    this.isUint8Input,
  );

  static Future<YoloService> create({
    required String modelPath,
    required String labelsPath,
    int inputSize = 640,
    double scoreThreshold = 0.40,
    double iouThreshold = 0.45,
    bool isUint8Input = false,
  }) async {
    final interpreter = await Interpreter.fromAsset(
      modelPath,
      options: InterpreterOptions()..threads = 4,
    );

    final rawLabels = await rootBundle.loadString(labelsPath);
    final labels =
        rawLabels
            .split('\n')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toList();

    return YoloService._(
      interpreter,
      inputSize,
      scoreThreshold,
      iouThreshold,
      labels,
      isUint8Input,
    );
  }

  /// Converts RGB bytes → resized model input tensor
  Future<Uint8List> preprocess(
    Uint8List rgbBytes,
    int width,
    int height,
  ) async {
    // Convert byte array → ui.Image
    final ui.Codec codec = await ui.instantiateImageCodec(
      rgbBytes,
      targetWidth: inputSize,
      targetHeight: inputSize,
    );

    final ui.FrameInfo frame = await codec.getNextFrame();
    final ui.Image img = frame.image;

    final byteData = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    final rgba = byteData!.buffer.asUint8List();

    final pixelCount = inputSize * inputSize;
    final Uint8List output = Uint8List(pixelCount * 3);

    int p = 0;
    for (int i = 0; i < rgba.length; i += 4) {
      final r = rgba[i];
      final g = rgba[i + 1];
      final b = rgba[i + 2];

      if (isUint8Input) {
        output[p++] = r;
        output[p++] = g;
        output[p++] = b;
      } else {
        output[p++] = (r / 255).clamp(0, 1) * 255 ~/ 1;
        output[p++] = (g / 255).clamp(0, 1) * 255 ~/ 1;
        output[p++] = (b / 255).clamp(0, 1) * 255 ~/ 1;
      }
    }
    return output;
  }

  List<Detection> predict(
    Uint8List inputTensor,
    int originalWidth,
    int originalHeight,
  ) {
    final List<List<List<double>>> output = List.generate(
      1,
      (_) => List.generate(
        _interpreter.getOutputTensors()[0].shape[1],
        (_) => List.filled(_interpreter.getOutputTensors()[0].shape[2], 0.0),
      ),
    );

    final reshaped = inputTensor.reshape([1, inputSize, inputSize, 3]);
    _interpreter.run(reshaped, output);

    return _decodeOutput(output, originalWidth, originalHeight);
  }

  List<Detection> _decodeOutput(
    List output,
    int originalWidth,
    int originalHeight,
  ) {
    final List<Detection> dets = [];

    final rows = output[0];

    for (var row in rows) {
      final cx = row[0];
      final cy = row[1];
      final w = row[2];
      final h = row[3];

      final objectness = _sigmoid(row[4]);

      double best = 0;
      int cls = -1;

      for (int i = 5; i < row.length; i++) {
        final s = _sigmoid(row[i]);
        if (s > best) {
          best = s;
          cls = i - 5;
        }
      }

      final conf = objectness * best;
      if (conf < scoreThreshold) continue;

      final x1 = (cx - w / 2) * originalWidth;
      final y1 = (cy - h / 2) * originalHeight;
      final x2 = (cx + w / 2) * originalWidth;
      final y2 = (cy + h / 2) * originalHeight;

      dets.add(
        Detection(
          label: labels[cls],
          score: conf,
          rect: Rect.fromLTRB(x1, y1, x2, y2),
        ),
      );
    }

    return _nms(dets);
  }

  List<Detection> _nms(List<Detection> dets) {
    dets.sort((a, b) => b.score.compareTo(a.score));
    final List<Detection> res = [];

    for (var d in dets) {
      bool keep = true;
      for (var r in res) {
        if (_iou(d.rect, r.rect) > iouThreshold) keep = false;
      }
      if (keep) res.add(d);
    }
    return res;
  }

  double _sigmoid(double x) => 1 / (1 + exp(-x));

  double _iou(Rect a, Rect b) {
    final xx1 = max(a.left, b.left);
    final yy1 = max(a.top, b.top);
    final xx2 = min(a.right, b.right);
    final yy2 = min(a.bottom, b.bottom);

    final inter = max(0, xx2 - xx1) * max(0, yy2 - yy1);
    final union = a.width * a.height + b.width * b.height - inter + 1e-6;

    return inter / union;
  }

  void close() => _interpreter.close();
}
