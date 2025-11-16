import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:camera/camera.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart';
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
import '../../services/camera_service.dart';
import '../../utils/my_Text_stylr.dart';

class ObjectDetectionScreen extends StatefulWidget {
  final List<CameraDescription>? cameras;
  const ObjectDetectionScreen({Key? key, this.cameras}) : super(key: key);

  @override
  State<ObjectDetectionScreen> createState() => _ObjectDetectionScreenState();
}

class _ObjectDetectionScreenState extends State<ObjectDetectionScreen> {
  CameraController? _cameraController;
  bool _isCameraInitialized = false;
  bool _isDetecting = false;
  bool _isProcessing = false;
  bool _isSpeaking = false;
  String _detectedObjects = 'Initializing...';
  late FlutterTts _flutterTts;

  ImageLabeler? _imageLabeler;
  FaceDetector? _faceDetector;
  List<Detection> _detections = [];

  int _frameCount = 0;
  static const int _skipFrames = 2; // Reduced for faster detection

  // Detection tracking
  Map<String, int> _detectionCount = {};
  Map<String, DateTime> _lastDetectionTime = {};
  String _lastSpokenText = '';
  DateTime _lastSpeechTime = DateTime.now();

  @override
  void initState() {
    super.initState();
    _initializeAll();
  }

  Future<void> _initializeAll() async {
    print('🚀 Starting initialization...');

    // Initialize TTS
    _flutterTts = FlutterTts();
    try {
      await _flutterTts.setLanguage("en-US");
      await _flutterTts.setSpeechRate(0.5);
      await _flutterTts.setVolume(1.0);
      await _flutterTts.setPitch(1.0);

      _flutterTts.setCompletionHandler(() {
        if (mounted) {
          setState(() => _isSpeaking = false);
        }
      });

      print('✅ TTS initialized');
    } catch (e) {
      print('❌ TTS error: $e');
    }

    // Initialize ML Kit
    await _initializeMLKit();

    // Initialize camera
    await _initializeCamera();
  }

  Future<void> _initializeMLKit() async {
    try {
      print('🔧 Initializing ML Kit...');

      // Initialize Face Detector for people detection
      _faceDetector = FaceDetector(
        options: FaceDetectorOptions(
          enableClassification: true,
          enableTracking: true,
          enableLandmarks: true,
          minFaceSize: 0.1, // Lower threshold to detect faces at distance
          performanceMode: FaceDetectorMode.accurate,
        ),
      );

      // CRITICAL: Higher confidence threshold for accurate detection
      final options = ImageLabelerOptions(
        confidenceThreshold: 0.50, // Higher for more accuracy
      );
      _imageLabeler = ImageLabeler(options: options);
      print('✅ Image labeler initialized with threshold 0.50');

      if (mounted) {
        setState(() => _detectedObjects = 'ML Kit Ready ✓');
      }
    } catch (e) {
      print('❌ ML Kit init error: $e');
      if (mounted) {
        setState(() => _detectedObjects = 'Error: $e');
      }
    }
  }

  Future<void> _initializeCamera() async {
    try {
      print('📷 Initializing camera...');

      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        setState(() => _detectedObjects = 'No camera found');
        await _speak('No camera found');
        return;
      }

      final camera = cameras.first;

      _cameraController = CameraController(
        camera,
        ResolutionPreset.high, // Higher resolution for better accuracy
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.nv21,
      );

      await _cameraController!.initialize();

      if (!mounted) return;

      setState(() {
        _isCameraInitialized = true;
        _detectedObjects = 'Ready - Press Start';
      });

      print('✅ Camera ready');
      await _speak('Camera ready');
    } catch (e) {
      print('❌ Camera error: $e');
      setState(() => _detectedObjects = 'Camera error: $e');
      await _speak('Camera error');
    }
  }

  void _startDetection() async {
    if (_imageLabeler == null || _cameraController == null) {
      await _speak('System not ready');
      return;
    }

    if (!_cameraController!.value.isInitialized || _isDetecting) return;

    setState(() {
      _isDetecting = true;
      _detectedObjects = 'Starting...';
      _detectionCount.clear();
      _lastDetectionTime.clear();
    });

    print('🎯 Detection started');
    await _speak('Starting detection');

    try {
      await _cameraController!.startImageStream((CameraImage image) async {
        _frameCount++;
        if (_frameCount % _skipFrames != 0) return;
        if (_isProcessing || !_isDetecting) return;

        _isProcessing = true;
        try {
          await _processImage(image);
        } catch (e) {
          print('❌ Processing error: $e');
        } finally {
          _isProcessing = false;
        }
      });
    } catch (e) {
      print('❌ Stream error: $e');
      setState(() {
        _isDetecting = false;
        _detectedObjects = 'Error: $e';
      });
      await _speak('Detection failed');
    }
  }

  void _stopDetection() async {
    if (!_isDetecting) return;

    print('⏹️ Stopping detection...');

    setState(() {
      _isDetecting = false;
      _detectedObjects = 'Stopped';
    });

    try {
      await _cameraController?.stopImageStream();
      setState(() => _detections.clear());
      print('✅ Detection stopped');
      await _speak('Detection stopped');
    } catch (e) {
      print('❌ Stop error: $e');
    }
  }

  Future<void> _processImage(CameraImage image) async {
    if (_imageLabeler == null) return;

    try {
      final inputImage = _convertToInputImage(image);
      if (inputImage == null) return;

      // Detect people using face detection
      List<String> peopleDetections = [];
      if (_faceDetector != null) {
        final faces = await _faceDetector!.processImage(inputImage);
        for (var face in faces) {
          final personDesc = _analyzePersonFromFace(face);
          peopleDetections.add(personDesc);
        }
      }

      // Detect objects
      final labels = await _imageLabeler!.processImage(inputImage);

      if (!mounted || !_isDetecting) return;

      Map<String, double> currentDetections = {};
      List<Detection> detectionResults = [];

      // Add people detections
      for (var person in peopleDetections) {
        currentDetections[person] = 0.95;
        detectionResults.add(Detection(label: person, confidence: 0.95));
      }

      // Process ALL labels with lower threshold
      for (var label in labels) {
        if (label.confidence >= 0.3) {
          // Even lower threshold
          final formattedLabel = _formatLabel(label.label);

          // Skip ONLY truly useless labels
          if (_shouldSkipLabel(formattedLabel)) {
            continue;
          }

          print(
            '🏷️ Detected: $formattedLabel (${(label.confidence * 100).toInt()}%)',
          );

          if (formattedLabel.isNotEmpty &&
              !currentDetections.containsKey(formattedLabel)) {
            currentDetections[formattedLabel] = label.confidence;
            detectionResults.add(
              Detection(label: formattedLabel, confidence: label.confidence),
            );
          }
        }
      }

      // Update detection history
      _updateDetectionHistory(currentDetections);

      // Get stable detections
      final stableDetections = _getStableDetections();

      if (mounted) {
        setState(() {
          _detections = detectionResults;

          if (stableDetections.isEmpty) {
            _detectedObjects = 'Scanning...';
          } else {
            _detectedObjects = stableDetections.entries
                .take(5) // Show TOP 5 most confident
                .map((entry) {
                  final count = _detectionCount[entry.key] ?? 0;
                  final marker =
                      count >= 7
                          ? '✓✓✓'
                          : count >= 5
                          ? '✓✓'
                          : '✓';
                  return '${entry.key} $marker';
                })
                .join('\n');

            print('🎯 Stable: ${stableDetections.keys.take(5).join(", ")}');
          }
        });
      }

      // Speak stable detections
      if (stableDetections.isNotEmpty && !_isSpeaking) {
        final now = DateTime.now();
        final textToSpeak = stableDetections.keys
            .take(3)
            .join(', '); // Top 3 only

        if (textToSpeak != _lastSpokenText &&
            now.difference(_lastSpeechTime).inSeconds > 5) {
          // Speak less frequently
          _lastSpokenText = textToSpeak;
          _lastSpeechTime = now;
          _isSpeaking = true;

          try {
            await _flutterTts.speak(textToSpeak);
            await Future.delayed(
              Duration(milliseconds: textToSpeak.length * 80),
            );
          } catch (e) {
            print('TTS error: $e');
          } finally {
            _isSpeaking = false;
          }
        }
      }
    } catch (e) {
      print('❌ Detection error: $e');
    }
  }

  String _analyzePersonFromFace(Face face) {
    final faceSize = face.boundingBox.width * face.boundingBox.height;
    final smileProb = face.smilingProbability ?? 0.0;

    final relativeSize =
        faceSize /
        (_cameraController!.value.previewSize!.width *
            _cameraController!.value.previewSize!.height);

    String ageGroup;
    String gender;

    // Estimate age from face size
    if (relativeSize < 0.05) {
      ageGroup = 'child';
    } else if (relativeSize > 0.25) {
      ageGroup = 'adult';
    } else {
      ageGroup = 'young';
    }

    // Estimate gender from face landmarks
    gender = _estimateGender(face);

    // Combine age and gender
    String description;
    if (ageGroup == 'child') {
      description =
          gender == 'male'
              ? 'Boy'
              : gender == 'female'
              ? 'Girl'
              : 'Child';
    } else if (ageGroup == 'young') {
      description =
          gender == 'male'
              ? 'Young man'
              : gender == 'female'
              ? 'Young woman'
              : 'Person';
    } else {
      description =
          gender == 'male'
              ? 'Man'
              : gender == 'female'
              ? 'Woman'
              : 'Person';
    }

    if (smileProb > 0.7) {
      description += ' smiling';
    }

    return description;
  }

  String _estimateGender(Face face) {
    final leftEye = face.landmarks[FaceLandmarkType.leftEye];
    final rightEye = face.landmarks[FaceLandmarkType.rightEye];
    final nose = face.landmarks[FaceLandmarkType.noseBase];

    if (leftEye == null || rightEye == null || nose == null) {
      return 'person';
    }

    final eyeDistance = (leftEye.position.x - rightEye.position.x).abs();
    final faceWidth = face.boundingBox.width;
    final widthRatio = eyeDistance / faceWidth;

    if (widthRatio > 0.38) {
      return 'male';
    } else if (widthRatio < 0.35) {
      return 'female';
    }

    return 'person';
  }

  bool _shouldSkipLabel(String label) {
    final lowerLabel = label.toLowerCase();

    // Skip these unwanted categories
    final skipWords = [
      'unknown',
      'snapshot',
      'photograph',
      'photo',
      'image',
      'screenshot',
      'font',
      'text',
      'rectangle',
      'circle',
      'line',
      'square',
      'triangle',
      'shape',
      'design',
      'pattern',
      'graphic',
      // Vague/Generic terms
      'thing',
      'object',
      'item',
      'stuff',
      'product',
      'goods',
      // Materials - NOT WANTED
      'metal',
      'steel',
      'aluminum',
      'wood',
      'wooden',
      'plastic',
      'fabric',
      'cloth',
      'leather',
      'stone',
      'brick',
      'concrete',
      'flesh',
      'skin',
      'paper',
      // Animals - NOT IN YOUR ENVIRONMENT
      'cat',
      'dog',
      'puppy',
      'kitten',
      'bird',
      'fish',
      'horse',
      'cow',
      'sheep',
      'rabbit',
      'mouse',
      'hamster',
      'snake',
      'lizard',
      'turtle',
      'insect',
      'butterfly',
      'animal',
      'pet',
      'mammal',
      'carnivore',
      'canine',
      'feline',
      // Musical Instruments - NOT IN YOUR ENVIRONMENT
      'guitar',
      'piano',
      'keyboard instrument',
      'drum',
      'violin',
      'flute',
      'saxophone',
      'trumpet',
      'cello',
      'bass',
      'microphone',
      'speaker',
      'musical instrument',
      'string instrument',
      'wind instrument',
      // Generic building terms - NOT WANTED
      'building',
      'house',
      'home',
      'architecture',
      'skyscraper',
      'tower',
      'bridge',
      'roof',
      // Keep these: door, window, wall, floor, ceiling, stairs, room, office
    ];

    for (var skip in skipWords) {
      if (lowerLabel.contains(skip)) {
        return true;
      }
    }

    return false;
  }

  String _formatLabel(String label) {
    String cleaned = label.toLowerCase().trim();

    // COMPREHENSIVE object mappings
    final mappings = {
      // Electronics
      'television': 'Television',
      'tv': 'Television',
      'television set': 'Television',
      'cell phone': 'Phone',
      'mobile phone': 'Phone',
      'smartphone': 'Phone',
      'cellular telephone': 'Phone',
      'laptop': 'Laptop',
      'computer': 'Computer',
      'keyboard': 'Keyboard',
      'mouse': 'Mouse',
      'remote': 'Remote',
      'remote control': 'Remote',
      'monitor': 'Monitor',
      'screen': 'Screen',
      // Room Elements - SPECIFIC ONLY
      'door': 'Door',
      'window': 'Window',
      'wall': 'Wall',
      'stairs': 'Stairs',
      'staircase': 'Stairs',
      'room': 'Room',
      'office': 'Office',
      'floor': 'Floor',
      'ceiling': 'Ceiling',

      // ONLY GLASS (not materials)
      'glass': 'Glass',
      'banana': 'Banana',
      'apple': 'Apple',
      'orange': 'Orange',
      'sandwich': 'Sandwich',
      'pizza': 'Pizza',
      'cake': 'Cake',
      'donut': 'Donut',
      'hot dog': 'Hot dog',
      'broccoli': 'Broccoli',
      'carrot': 'Carrot',
      'cup': 'Cup',
      'mug': 'Cup',
      'wine glass': 'Glass',
      'bottle': 'Bottle',
      'bowl': 'Bowl',
      'plate': 'Plate',
      'fork': 'Fork',
      'knife': 'Knife',
      'spoon': 'Spoon',
      'refrigerator': 'Refrigerator',
      'fridge': 'Refrigerator',
      'microwave': 'Microwave',
      'oven': 'Oven',
      'toaster': 'Toaster',
      'sink': 'Sink',
      'food': 'Food',
      'drink': 'Drink',
      'beverage': 'Drink',

      // Furniture
      'chair': 'Chair',
      'table': 'Table',
      'dining table': 'Table',
      'desk': 'Desk',
      'couch': 'Couch',
      'sofa': 'Couch',
      'bed': 'Bed',
      'cabinet': 'Cabinet',
      'shelf': 'Shelf',
      'drawer': 'Drawer',
      'furniture': 'Furniture',

      // Fashion & Accessories
      'backpack': 'Backpack',
      'handbag': 'Handbag',
      'bag': 'Bag',
      'umbrella': 'Umbrella',
      'tie': 'Tie',
      'suitcase': 'Suitcase',
      'shoe': 'Shoe',
      'boot': 'Boot',
      'hat': 'Hat',
      'cap': 'Cap',
      'glasses': 'Glasses',
      'sunglasses': 'Sunglasses',
      'watch': 'Watch',
      'jewelry': 'Jewelry',
      'ring': 'Ring',
      'necklace': 'Necklace',
      'shirt': 'Shirt',
      'pants': 'Pants',
      'dress': 'Dress',
      'jacket': 'Jacket',
      'coat': 'Coat',

      // Vehicles
      'car': 'Car',
      'vehicle': 'Car',
      'truck': 'Truck',
      'bus': 'Bus',
      'motorcycle': 'Motorcycle',
      'bicycle': 'Bicycle',
      'bike': 'Bicycle',
      'airplane': 'Airplane',
      'boat': 'Boat',
      'ship': 'Ship',
      'train': 'Train',

      // Nature
      'plant': 'Plant',
      'potted plant': 'Plant',
      'flower': 'Flower',
      'tree': 'Tree',
      'grass': 'Grass',
      'leaf': 'Leaf',
      'branch': 'Branch',
      'sky': 'Sky',
      'cloud': 'Cloud',
      'water': 'Water',
      'mountain': 'Mountain',
      'rock': 'Rock',

      // Other Common Objects
      'book': 'Book',
      'clock': 'Clock',
      'vase': 'Vase',
      'lamp': 'Lamp',
      'light': 'Light',
      'candle': 'Candle',
      'mirror': 'Mirror',
      'pillow': 'Pillow',
      'blanket': 'Blanket',
      'towel': 'Towel',
      'brush': 'Brush',
      'pen': 'Pen',
      'pencil': 'Pencil',
      'toy': 'Toy',
      'ball': 'Ball',
      'flag': 'Flag',
      'sign': 'Sign',
      'poster': 'Poster',
      'painting': 'Painting',
      'art': 'Art',
      'picture frame': 'Frame',
      'tool': 'Tool',
      'equipment': 'Equipment',
    };

    // Check exact match first
    if (mappings.containsKey(cleaned)) {
      return mappings[cleaned]!;
    }

    // Check partial matches
    for (var entry in mappings.entries) {
      if (cleaned.contains(entry.key)) {
        return entry.value;
      }
    }

    // Capitalize first letter for unknown labels
    if (cleaned.isNotEmpty && cleaned.length > 2) {
      return cleaned[0].toUpperCase() + cleaned.substring(1);
    }

    return cleaned.isNotEmpty
        ? cleaned[0].toUpperCase() + cleaned.substring(1)
        : '';
  }

  void _updateDetectionHistory(Map<String, double> currentDetections) {
    final now = DateTime.now();

    for (var label in currentDetections.keys) {
      _detectionCount[label] = (_detectionCount[label] ?? 0) + 1;
      _lastDetectionTime[label] = now;
    }

    final keysToRemove = <String>[];
    _lastDetectionTime.forEach((label, time) {
      if (now.difference(time).inSeconds > 3) {
        // Longer memory
        keysToRemove.add(label);
      }
    });

    for (var key in keysToRemove) {
      _detectionCount.remove(key);
      _lastDetectionTime.remove(key);
    }
  }

  Map<String, int> _getStableDetections() {
    final stable = Map<String, int>.from(
      _detectionCount,
    )..removeWhere((key, value) => value < 4); // Higher threshold for stability

    final sorted =
        stable.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    return Map.fromEntries(sorted);
  }

  InputImage? _convertToInputImage(CameraImage image) {
    try {
      final camera = _cameraController!.description;

      InputImageRotation rotation;
      if (Platform.isIOS) {
        rotation =
            InputImageRotationValue.fromRawValue(camera.sensorOrientation) ??
            InputImageRotation.rotation0deg;
      } else {
        rotation =
            InputImageRotationValue.fromRawValue(camera.sensorOrientation) ??
            InputImageRotation.rotation0deg;
      }

      final format = InputImageFormatValue.fromRawValue(image.format.raw);
      if (format == null) return null;

      if (image.planes.isEmpty) return null;

      final plane = image.planes.first;

      return InputImage.fromBytes(
        bytes: plane.bytes,
        metadata: InputImageMetadata(
          size: Size(image.width.toDouble(), image.height.toDouble()),
          rotation: rotation,
          format: format,
          bytesPerRow: plane.bytesPerRow,
        ),
      );
    } catch (e) {
      print('❌ Convert error: $e');
      return null;
    }
  }

  Future<void> _speak(String text) async {
    try {
      await _flutterTts.stop();
      await _flutterTts.speak(text);
    } catch (e) {
      print('TTS error: $e');
    }
  }

  @override
  void dispose() {
    _stopDetection();
    _cameraController?.dispose();
    _flutterTts.stop();
    _imageLabeler?.close();
    _faceDetector?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mqData = MediaQuery.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text("Object Detection"),
        backgroundColor: const Color(0xff213555),
        centerTitle: true,
        leading: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Image.asset(
            "assets/icons/object.png",
            color: Colors.blue,
            errorBuilder:
                (context, error, stackTrace) =>
                    const Icon(Icons.camera_alt, color: Colors.blue),
          ),
        ),
      ),
      backgroundColor: const Color(0xff3E5879),
      body: Column(
        children: [
          Expanded(
            child:
                _isCameraInitialized && _cameraController != null
                    ? Stack(
                      fit: StackFit.expand,
                      children: [
                        ClipRRect(
                          borderRadius: const BorderRadius.only(
                            bottomLeft: Radius.circular(20),
                            bottomRight: Radius.circular(20),
                          ),
                          child: CameraPreview(_cameraController!),
                        ),

                        // Status indicator
                        Positioned(
                          top: 16,
                          right: 16,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  _isDetecting
                                      ? Colors.green
                                      : Colors.grey.withOpacity(0.8),
                              borderRadius: BorderRadius.circular(20),
                              boxShadow: const [
                                BoxShadow(color: Colors.black26, blurRadius: 4),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  _isDetecting
                                      ? Icons.circle
                                      : Icons.circle_outlined,
                                  color: Colors.white,
                                  size: 12,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  _isDetecting ? 'DETECTING' : 'PAUSED',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        // Object count
                        if (_detections.isNotEmpty)
                          Positioned(
                            top: 16,
                            left: 16,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.blue.withOpacity(0.8),
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Colors.black26,
                                    blurRadius: 4,
                                  ),
                                ],
                              ),
                              child: Text(
                                '${_detections.length} detected',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                      ],
                    )
                    : const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CircularProgressIndicator(color: Colors.orange),
                          SizedBox(height: 16),
                          Text(
                            'Initializing...',
                            style: TextStyle(color: Colors.white, fontSize: 16),
                          ),
                        ],
                      ),
                    ),
          ),

          // Detection info panel
          Container(
            width: mqData.size.width,
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              color: Color(0x5af0bb78),
              borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: Column(
              children: [
                Text(
                  "Detected Objects",
                  style: myTextStyle18(
                    fontWeight: FontWeight.bold,
                    fontColors: Colors.orange,
                  ),
                ),
                const SizedBox(height: 10),

                // Processing indicator
                if (_isDetecting && (_isProcessing || _isSpeaking))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8.0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.orange,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _isSpeaking ? 'Speaking...' : 'Processing...',
                          style: const TextStyle(
                            color: Colors.orange,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),

                // Detections display
                Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(minHeight: 100),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: const [
                      BoxShadow(color: Colors.black12, blurRadius: 4),
                    ],
                  ),
                  child: Text(
                    _detectedObjects,
                    textAlign: TextAlign.center,
                    style: myTextStyle18(),
                  ),
                ),

                const SizedBox(height: 12),

                // Control button
                ElevatedButton.icon(
                  onPressed:
                      _isCameraInitialized
                          ? (_isDetecting ? _stopDetection : _startDetection)
                          : null,
                  icon: Icon(
                    _isDetecting ? Icons.stop : Icons.camera_alt_outlined,
                  ),
                  label: Text(
                    _isDetecting ? "Stop Detection" : "Start Detection",
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor:
                        _isDetecting ? Colors.red : Colors.blueAccent,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: Colors.grey,
                    minimumSize: const Size(double.infinity, 50),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// Detection class
class Detection {
  final String label;
  final double confidence;

  Detection({required this.label, required this.confidence});
}
