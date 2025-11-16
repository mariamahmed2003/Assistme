import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:camera/camera.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

class TextToSpeechScreen extends StatefulWidget {
  const TextToSpeechScreen({Key? key}) : super(key: key);

  @override
  State<TextToSpeechScreen> createState() => _TextToSpeechScreenState();
}

class _TextToSpeechScreenState extends State<TextToSpeechScreen> {
  final FlutterTts _flutterTts = FlutterTts();
  String _capturedText = '';
  double _speechSpeed = 1.0;
  bool _isSpeaking = false;
  bool _isProcessing = false;

  CameraController? _cameraController;
  late List<CameraDescription> _cameras;
  final TextRecognizer _textRecognizer = TextRecognizer();

  @override
  void initState() {
    super.initState();
    _initializeTts();
    _initializeCamera();
  }

  Future<void> _initializeTts() async {
    await _flutterTts.setLanguage("en-US");
    await _flutterTts.setSpeechRate(_speechSpeed);

    _flutterTts.setStartHandler(() {
      setState(() => _isSpeaking = true);
    });

    _flutterTts.setCompletionHandler(() {
      setState(() => _isSpeaking = false);
    });
  }

  Future<void> _initializeCamera() async {
    try {
      _cameras = await availableCameras();
      _cameraController = CameraController(
        _cameras.first,
        ResolutionPreset.medium,
      );
      await _cameraController!.initialize();
      setState(() {});
    } catch (e) {
      debugPrint("Camera initialization error: $e");
    }
  }

  Future<void> _captureText() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized)
      return;

    setState(() => _isProcessing = true);

    try {
      final XFile picture = await _cameraController!.takePicture();
      final inputImage = InputImage.fromFilePath(picture.path);
      final recognizedText = await _textRecognizer.processImage(inputImage);

      String extractedText = recognizedText.text.trim();

      setState(() {
        _capturedText =
            extractedText.isNotEmpty
                ? extractedText
                : 'No readable text found. Try again.';
      });

      if (extractedText.isNotEmpty) {
        await _flutterTts.setSpeechRate(_speechSpeed);
        await _flutterTts.speak(extractedText);
      }
    } catch (e) {
      debugPrint("Error capturing text: $e");
      setState(() => _capturedText = "Error capturing text. Try again.");
    }

    setState(() => _isProcessing = false);
  }

  Future<void> _speakText() async {
    if (_capturedText.isNotEmpty) {
      await _flutterTts.setSpeechRate(_speechSpeed);
      await _flutterTts.speak(_capturedText);
    }
  }

  Future<void> _stopSpeaking() async {
    await _flutterTts.stop();
  }

  @override
  void dispose() {
    _flutterTts.stop();
    _cameraController?.dispose();
    _textRecognizer.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Text('Read Text Aloud'),
            Text(
              'Text to speech',
              style: TextStyle(fontSize: 14, color: Colors.white70),
            ),
          ],
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            if (_cameraController != null &&
                _cameraController!.value.isInitialized)
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: AspectRatio(
                  aspectRatio: _cameraController!.value.aspectRatio,
                  child: CameraPreview(_cameraController!),
                ),
              )
            else
              Container(
                width: double.infinity,
                height: 200,
                decoration: BoxDecoration(
                  color: Colors.grey[200],
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.camera_alt, size: 64, color: Colors.grey[400]),
                    const SizedBox(height: 12),
                    Text(
                      'Capture text using your camera to begin',
                      style: TextStyle(color: Colors.grey[600]),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 24),

            ElevatedButton.icon(
              onPressed: _isProcessing ? null : _captureText,
              icon: const Icon(Icons.camera_alt),
              label: Text(
                _isProcessing ? 'Processing...' : 'Capture Text',
                style: const TextStyle(fontSize: 18),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF9333EA),
                minimumSize: const Size(double.infinity, 56),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            ),
            const SizedBox(height: 24),

            if (_capturedText.isNotEmpty) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey[300]!),
                ),
                child: Text(
                  _capturedText,
                  style: const TextStyle(fontSize: 16, height: 1.5),
                ),
              ),
              const SizedBox(height: 24),

              const Text(
                'Speech Speed',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              Row(
                children: [
                  const Text('Slow'),
                  Expanded(
                    child: Slider(
                      value: _speechSpeed,
                      min: 0.5,
                      max: 2.0,
                      divisions: 6,
                      label: '${_speechSpeed.toStringAsFixed(1)}x',
                      onChanged: (value) {
                        setState(() => _speechSpeed = value);
                        _flutterTts.setSpeechRate(value);
                      },
                    ),
                  ),
                  const Text('Fast'),
                ],
              ),
              Text(
                'Speed: ${_speechSpeed.toStringAsFixed(1)}x',
                style: const TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 24),

              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _isSpeaking ? _stopSpeaking : _speakText,
                      icon: Icon(_isSpeaking ? Icons.stop : Icons.play_arrow),
                      label: Text(_isSpeaking ? 'Stop' : 'Play'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor:
                            _isSpeaking ? Colors.red : Colors.green,
                        minimumSize: const Size(0, 56),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
