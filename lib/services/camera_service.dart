import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

// class CameraService {
//   static List<CameraDescription>? _cameras;

//   static Future<void> initializeCameras() async {
//     try {
//       _cameras = await availableCameras();
//     } catch (e) {
//       debugPrint('Error initializing cameras: $e');
//     }
//   }

//   static List<CameraDescription>? get cameras => _cameras;

//   static CameraDescription? get firstCamera {
//     if (_cameras != null && _cameras!.isNotEmpty) {
//       return _cameras!.first;
//     }
//     return null;
//   }
// }

class CameraService {
  static List<CameraDescription>? cameras;

  static Future<void> initializeCameras() async {
    try {
      cameras = await availableCameras();
      print('Cameras initialized: ${cameras?.length}');
    } catch (e) {
      print('Error initializing cameras: $e');
    }
  }

  static CameraDescription? get firstCamera =>
      cameras != null && cameras!.isNotEmpty ? cameras!.first : null;
}
