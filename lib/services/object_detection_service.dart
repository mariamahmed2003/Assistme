import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_object_detection/google_mlkit_object_detection.dart';
import 'package:camera/camera.dart';
import 'package:google_mlkit_commons/google_mlkit_commons.dart';
import 'dart:typed_data';

class ObjectDetectionService {
  ObjectDetector? _objectDetector;
  bool _isProcessing = false;

  Future<void> initialize() async {
    final options = ObjectDetectorOptions(
      mode: DetectionMode.stream,
      classifyObjects: true,
      multipleObjects: true,
    );
    _objectDetector = ObjectDetector(options: options);
  }

  Future<List<DetectedObject>> detectObjects(CameraImage image) async {
    if (_isProcessing || _objectDetector == null) return [];

    _isProcessing = true;

    try {
      // Combine all camera image planes into one byte array
      final WriteBuffer allBytes = WriteBuffer();
      for (final Plane plane in image.planes) {
        allBytes.putUint8List(plane.bytes);
      }
      final bytes = allBytes.done().buffer.asUint8List();

      // Image metadata
      final Size imageSize = Size(
        image.width.toDouble(),
        image.height.toDouble(),
      );

      // You can change rotation if needed
      final InputImageRotation imageRotation = InputImageRotation.rotation0deg;

      final InputImageFormat inputImageFormat = InputImageFormat.yuv_420_888;

      // New metadata format (no InputImagePlaneMetadata anymore)
      final inputImageData = InputImageMetadata(
        size: imageSize,
        rotation: imageRotation,
        format: inputImageFormat,
        bytesPerRow: image.planes.first.bytesPerRow,
      );

      final inputImage = InputImage.fromBytes(
        bytes: bytes,
        metadata: inputImageData,
      );

      final objects = await _objectDetector!.processImage(inputImage);
      return objects;
    } catch (e) {
      print('Error detecting objects: $e');
      return [];
    } finally {
      _isProcessing = false;
    }
  }

  void dispose() {
    _objectDetector?.close();
  }
}
