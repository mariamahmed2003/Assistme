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
  static const int _skipFrames = 3; // Optimized for balance

  // Enhanced detection tracking with confidence scoring
  Map<String, DetectionHistory> _detectionHistory = {};
  String _lastSpokenText = '';
  DateTime _lastSpeechTime = DateTime.now();

  // Consensus tracking - require multiple frames to confirm
  static const int _minConfirmationFrames = 5;
  static const double _highConfidenceThreshold = 0.65;
  static const double _mediumConfidenceThreshold = 0.50;
  static const double _lowConfidenceThreshold = 0.35;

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

      // Initialize Face Detector for accurate people detection
      _faceDetector = FaceDetector(
        options: FaceDetectorOptions(
          enableClassification: true,
          enableTracking: true,
          enableLandmarks: true,
          minFaceSize: 0.15, // Balanced threshold
          performanceMode: FaceDetectorMode.accurate,
        ),
      );

      // Optimized confidence threshold
      final options = ImageLabelerOptions(
        confidenceThreshold: 0.40, // Balanced for accuracy
      );
      _imageLabeler = ImageLabeler(options: options);
      print('✅ Image labeler initialized with threshold 0.40');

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
        ResolutionPreset.high,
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
      _detectionHistory.clear();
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
      setState(() {
        _detections.clear();
        _detectionHistory.clear();
      });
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

      List<Detection> currentFrameDetections = [];
      Set<String> detectedLabels = {};

      // Detect people using face detection
      if (_faceDetector != null) {
        final faces = await _faceDetector!.processImage(inputImage);
        for (var face in faces) {
          // Only include faces with sufficient confidence
          if (_isFaceValid(face)) {
            final personDesc = _analyzePersonFromFace(face);
            if (!detectedLabels.contains(personDesc)) {
              currentFrameDetections.add(
                Detection(label: personDesc, confidence: 0.90),
              );
              detectedLabels.add(personDesc);
            }
          }
        }
      }

      // Detect objects
      final labels = await _imageLabeler!.processImage(inputImage);

      if (!mounted || !_isDetecting) return;

      // Process labels with intelligent filtering
      for (var label in labels) {
        final formattedLabel = _formatLabel(label.label);

        // Skip invalid or unwanted labels
        if (_shouldSkipLabel(formattedLabel)) {
          continue;
        }

        // Skip if already detected in this frame
        if (detectedLabels.contains(formattedLabel)) {
          continue;
        }

        // Apply confidence-based filtering
        if (_isValidDetection(formattedLabel, label.confidence)) {
          print(
            '🏷️ Detected: $formattedLabel (${(label.confidence * 100).toInt()}%)',
          );

          currentFrameDetections.add(
            Detection(label: formattedLabel, confidence: label.confidence),
          );
          detectedLabels.add(formattedLabel);
        }
      }

      // Update detection history with consensus tracking
      _updateDetectionHistory(currentFrameDetections);

      // Get validated stable detections
      final validatedDetections = _getValidatedDetections();

      if (mounted) {
        setState(() {
          _detections = currentFrameDetections;

          if (validatedDetections.isEmpty) {
            _detectedObjects = 'Scanning...';
          } else {
            _detectedObjects = validatedDetections.entries
                .take(6) // Show top 6 most reliable
                .map((entry) {
                  final history = _detectionHistory[entry.key]!;
                  final reliability = _getReliabilityIndicator(history);
                  return '${entry.key} $reliability';
                })
                .join('\n');

            print(
              '✅ Validated: ${validatedDetections.keys.take(6).join(", ")}',
            );
          }
        });
      }

      // Speak validated detections
      await _speakDetections(validatedDetections);
    } catch (e) {
      print('❌ Detection error: $e');
    }
  }

  bool _isFaceValid(Face face) {
    // Ensure face is of sufficient size and quality
    final faceArea = face.boundingBox.width * face.boundingBox.height;
    if (_cameraController == null) return false;

    final previewSize = _cameraController!.value.previewSize;
    if (previewSize == null) return false;

    final totalArea = previewSize.width * previewSize.height;
    final relativeSize = faceArea / totalArea;

    // Face should occupy at least 2% of frame
    return relativeSize > 0.02;
  }

  bool _isValidDetection(String label, double confidence) {
    // High-priority objects (always include if confidence is reasonable)
    final highPriorityObjects = {
      'Person',
      'Man',
      'Woman',
      'Child',
      'Boy',
      'Girl',
      'Phone',
      'Laptop',
      'Computer',
      'Television',
      'Monitor',
      'Chair',
      'Table',
      'Desk',
      'Couch',
      'Bed',
      'Car',
      'Bicycle',
      'Motorcycle',
      'Book',
      'Bottle',
      'Cup',
      'Glass',
    };

    if (highPriorityObjects.contains(label)) {
      return confidence >= _lowConfidenceThreshold;
    }

    // Medium-priority objects
    final mediumPriorityObjects = {
      'Door',
      'Window',
      'Stairs',
      'Plant',
      'Clock',
      'Bag',
      'Backpack',
      'Umbrella',
      'Hat',
      'Glasses',
      'Food',
      'Plate',
      'Bowl',
      'Fork',
      'Knife',
      'Spoon',
    };

    if (mediumPriorityObjects.contains(label)) {
      return confidence >= _mediumConfidenceThreshold;
    }

    // All other objects need high confidence
    return confidence >= _highConfidenceThreshold;
  }

  String _analyzePersonFromFace(Face face) {
    if (_cameraController == null) return 'Person';

    final previewSize = _cameraController!.value.previewSize;
    if (previewSize == null) return 'Person';

    final faceSize = face.boundingBox.width * face.boundingBox.height;
    final smileProb = face.smilingProbability ?? 0.0;

    final relativeSize = faceSize / (previewSize.width * previewSize.height);

    String ageGroup;
    String gender;

    // Improved age estimation
    if (relativeSize < 0.04) {
      ageGroup = 'child';
    } else if (relativeSize > 0.20) {
      ageGroup = 'adult';
    } else {
      ageGroup = 'young';
    }

    // Gender estimation
    gender = _estimateGender(face);

    // Build description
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

    if (smileProb > 0.75) {
      description += ' smiling';
    }

    return description;
  }

  String _estimateGender(Face face) {
    final leftEye = face.landmarks[FaceLandmarkType.leftEye];
    final rightEye = face.landmarks[FaceLandmarkType.rightEye];

    if (leftEye == null || rightEye == null) {
      return 'person';
    }

    final eyeDistance = (leftEye.position.x - rightEye.position.x).abs();
    final faceWidth = face.boundingBox.width;
    final widthRatio = eyeDistance / faceWidth;

    if (widthRatio > 0.40) {
      return 'male';
    } else if (widthRatio < 0.33) {
      return 'female';
    }

    return 'person';
  }

  bool _shouldSkipLabel(String label) {
    if (label.isEmpty || label.length < 2) return true;

    final lowerLabel = label.toLowerCase();

    // Comprehensive skip list for trash/irrelevant detections
    final skipPatterns = [
      // Meta/Generic
      'unknown', 'object', 'thing', 'item', 'stuff', 'product', 'goods',

      // Image-related
      'snapshot', 'photograph', 'photo', 'image', 'screenshot', 'picture',

      // Shapes and design
      'font', 'text', 'rectangle', 'circle', 'line', 'square', 'triangle',
      'shape', 'design', 'pattern', 'graphic', 'icon', 'logo', 'symbol',

      // Raw materials (not objects)
      'metal', 'steel', 'aluminum', 'aluminium', 'iron', 'copper', 'bronze',
      'wood', 'wooden', 'timber', 'plastic', 'rubber', 'vinyl',
      'fabric', 'cloth', 'textile', 'cotton', 'silk', 'wool',
      'leather', 'stone', 'marble', 'granite', 'brick', 'concrete',
      'flesh', 'skin', 'paper', 'cardboard', 'ceramic', 'glass',

      // Colors (not objects)
      'black', 'white', 'red', 'blue', 'green', 'yellow', 'orange', 'purple',
      'brown', 'gray', 'grey', 'pink', 'beige', 'navy', 'maroon',

      // Vague descriptors
      'outdoor', 'indoor', 'nature', 'landscape', 'scenery', 'view',
      'close-up', 'closeup', 'detail', 'texture', 'surface', 'background',

      // Animals (if not in your environment)
      'cat', 'dog', 'puppy', 'kitten', 'bird', 'fish', 'horse', 'cow',
      'sheep', 'pig', 'chicken', 'rabbit', 'mouse', 'rat', 'hamster',
      'snake', 'lizard', 'turtle', 'frog', 'insect', 'bug', 'butterfly',
      'spider', 'ant', 'bee', 'fly', 'animal', 'pet', 'mammal',
      'carnivore', 'canine', 'feline', 'reptile', 'amphibian',

      // Musical instruments (if not in your environment)
      'guitar', 'piano', 'keyboard instrument', 'drum', 'violin', 'flute',
      'saxophone', 'trumpet', 'cello', 'bass', 'musical instrument',
      'string instrument', 'wind instrument', 'percussion',

      // Generic building/architecture
      'building', 'house', 'home', 'architecture', 'skyscraper', 'tower',
      'bridge', 'roof', 'structure', 'construction', 'property',

      // Abstract concepts
      'lighting', 'shadow', 'reflection', 'darkness', 'brightness',
      'atmosphere', 'mood', 'style', 'fashion', 'art style',

      // Body parts alone (without person context)
      'hand', 'arm', 'leg', 'foot', 'finger', 'toe', 'elbow', 'knee',
      'shoulder', 'neck', 'head', 'face', 'eye', 'nose', 'mouth', 'ear',

      // Weather alone
      'weather', 'climate', 'temperature', 'wind', 'rain', 'snow',

      // Quality descriptors
      'new', 'old', 'modern', 'vintage', 'antique', 'contemporary',
      'traditional', 'classic', 'luxury', 'premium', 'basic',
    ];

    for (var pattern in skipPatterns) {
      if (lowerLabel == pattern ||
          lowerLabel.contains(' $pattern ') ||
          lowerLabel.startsWith('$pattern ') ||
          lowerLabel.endsWith(' $pattern')) {
        return true;
      }
    }

    return false;
  }

  String _formatLabel(String label) {
    String cleaned = label.toLowerCase().trim();

    if (cleaned.isEmpty || cleaned.length < 2) return '';

    // Comprehensive object mappings
    final mappings = {
      // People
      'human face': 'Person',
      'human': 'Person',
      'people': 'Person',

      // Electronics & Devices
      'television': 'Television',
      'tv': 'Television',
      'television set': 'Television',
      'cell phone': 'Phone',
      'mobile phone': 'Phone',
      'smartphone': 'Phone',
      'cellular telephone': 'Phone',
      'iphone': 'Phone',
      'android': 'Phone',
      'laptop': 'Laptop',
      'notebook': 'Laptop',
      'computer': 'Computer',
      'pc': 'Computer',
      'desktop': 'Computer',
      'keyboard': 'Keyboard',
      'mouse': 'Mouse',
      'computer mouse': 'Mouse',
      'remote': 'Remote',
      'remote control': 'Remote',
      'monitor': 'Monitor',
      'display': 'Monitor',
      'screen': 'Screen',
      'tablet': 'Tablet',
      'ipad': 'Tablet',
      'headphones': 'Headphones',
      'earphones': 'Headphones',
      'speaker': 'Speaker',
      'printer': 'Printer',

      // Furniture
      'chair': 'Chair',
      'seat': 'Chair',
      'armchair': 'Armchair',
      'table': 'Table',
      'dining table': 'Table',
      'coffee table': 'Table',
      'desk': 'Desk',
      'office desk': 'Desk',
      'couch': 'Couch',
      'sofa': 'Couch',
      'loveseat': 'Couch',
      'bed': 'Bed',
      'mattress': 'Bed',
      'cabinet': 'Cabinet',
      'cupboard': 'Cabinet',
      'shelf': 'Shelf',
      'bookshelf': 'Shelf',
      'drawer': 'Drawer',
      'dresser': 'Dresser',
      'wardrobe': 'Wardrobe',
      'closet': 'Closet',
      'furniture': 'Furniture',

      // Room Elements
      'door': 'Door',
      'doorway': 'Door',
      'entrance': 'Door',
      'window': 'Window',
      'wall': 'Wall',
      'stairs': 'Stairs',
      'staircase': 'Stairs',
      'steps': 'Stairs',
      'room': 'Room',
      'office': 'Office',
      'floor': 'Floor',
      'flooring': 'Floor',
      'ceiling': 'Ceiling',
      'rug': 'Rug',
      'carpet': 'Carpet',
      'curtain': 'Curtain',
      'drapes': 'Curtain',
      'blinds': 'Blinds',

      // Kitchen Items
      'refrigerator': 'Refrigerator',
      'fridge': 'Refrigerator',
      'microwave': 'Microwave',
      'microwave oven': 'Microwave',
      'oven': 'Oven',
      'stove': 'Stove',
      'toaster': 'Toaster',
      'blender': 'Blender',
      'coffee maker': 'Coffee maker',
      'kettle': 'Kettle',
      'sink': 'Sink',
      'dishwasher': 'Dishwasher',

      // Food & Drink
      'banana': 'Banana',
      'apple': 'Apple',
      'orange': 'Orange',
      'sandwich': 'Sandwich',
      'pizza': 'Pizza',
      'cake': 'Cake',
      'donut': 'Donut',
      'doughnut': 'Donut',
      'hot dog': 'Hot dog',
      'broccoli': 'Broccoli',
      'carrot': 'Carrot',
      'bread': 'Bread',
      'cheese': 'Cheese',
      'egg': 'Egg',
      'salad': 'Salad',
      'soup': 'Soup',
      'rice': 'Rice',
      'pasta': 'Pasta',
      'burger': 'Burger',
      'hamburger': 'Burger',
      'coffee': 'Coffee',
      'tea': 'Tea',
      'water': 'Water',
      'juice': 'Juice',
      'soda': 'Soda',
      'beer': 'Beer',
      'wine': 'Wine',
      'food': 'Food',
      'meal': 'Meal',
      'drink': 'Drink',
      'beverage': 'Drink',

      // Tableware
      'cup': 'Cup',
      'mug': 'Cup',
      'coffee cup': 'Cup',
      'wine glass': 'Wine glass',
      'glass': 'Glass',
      'drinking glass': 'Glass',
      'bottle': 'Bottle',
      'water bottle': 'Bottle',
      'bowl': 'Bowl',
      'plate': 'Plate',
      'dish': 'Plate',
      'fork': 'Fork',
      'knife': 'Knife',
      'spoon': 'Spoon',
      'chopsticks': 'Chopsticks',
      'cutting board': 'Cutting board',
      'tray': 'Tray',

      // Fashion & Accessories
      'backpack': 'Backpack',
      'rucksack': 'Backpack',
      'handbag': 'Handbag',
      'purse': 'Handbag',
      'bag': 'Bag',
      'shopping bag': 'Bag',
      'luggage': 'Luggage',
      'suitcase': 'Suitcase',
      'umbrella': 'Umbrella',
      'tie': 'Tie',
      'necktie': 'Tie',
      'shoe': 'Shoe',
      'shoes': 'Shoe',
      'sneaker': 'Sneaker',
      'boot': 'Boot',
      'sandal': 'Sandal',
      'hat': 'Hat',
      'cap': 'Cap',
      'baseball cap': 'Cap',
      'glasses': 'Glasses',
      'eyeglasses': 'Glasses',
      'sunglasses': 'Sunglasses',
      'watch': 'Watch',
      'wristwatch': 'Watch',
      'jewelry': 'Jewelry',
      'ring': 'Ring',
      'necklace': 'Necklace',
      'bracelet': 'Bracelet',
      'earring': 'Earring',
      'shirt': 'Shirt',
      't-shirt': 'T-shirt',
      'pants': 'Pants',
      'trousers': 'Pants',
      'jeans': 'Jeans',
      'dress': 'Dress',
      'skirt': 'Skirt',
      'jacket': 'Jacket',
      'coat': 'Coat',
      'sweater': 'Sweater',
      'hoodie': 'Hoodie',
      'shorts': 'Shorts',
      'scarf': 'Scarf',
      'belt': 'Belt',

      // Vehicles
      'car': 'Car',
      'automobile': 'Car',
      'vehicle': 'Car',
      'truck': 'Truck',
      'van': 'Van',
      'bus': 'Bus',
      'motorcycle': 'Motorcycle',
      'motorbike': 'Motorcycle',
      'bicycle': 'Bicycle',
      'bike': 'Bicycle',
      'cycle': 'Bicycle',
      'scooter': 'Scooter',
      'airplane': 'Airplane',
      'plane': 'Airplane',
      'helicopter': 'Helicopter',
      'boat': 'Boat',
      'ship': 'Ship',
      'yacht': 'Yacht',
      'train': 'Train',

      // Nature & Outdoors
      'plant': 'Plant',
      'potted plant': 'Plant',
      'houseplant': 'Plant',
      'flower': 'Flower',
      'rose': 'Rose',
      'tree': 'Tree',
      'palm tree': 'Tree',
      'grass': 'Grass',
      'lawn': 'Grass',
      'leaf': 'Leaf',
      'leaves': 'Leaf',
      'branch': 'Branch',
      'bush': 'Bush',
      'shrub': 'Bush',
      'sky': 'Sky',
      'cloud': 'Cloud',
      'sun': 'Sun',
      'moon': 'Moon',
      'star': 'Star',
      'mountain': 'Mountain',
      'hill': 'Hill',
      'rock': 'Rock',
      'sand': 'Sand',
      'beach': 'Beach',

      // Common Objects
      'book': 'Book',
      'notebook': 'Notebook',
      'magazine': 'Magazine',
      'newspaper': 'Newspaper',
      'clock': 'Clock',
      'wall clock': 'Clock',
      'alarm clock': 'Clock',
      'vase': 'Vase',
      'lamp': 'Lamp',
      'table lamp': 'Lamp',
      'floor lamp': 'Lamp',
      'light': 'Light',
      'light fixture': 'Light',
      'ceiling fan': 'Fan',
      'fan': 'Fan',
      'candle': 'Candle',
      'mirror': 'Mirror',
      'pillow': 'Pillow',
      'cushion': 'Cushion',
      'blanket': 'Blanket',
      'towel': 'Towel',
      'tissue': 'Tissue',
      'toilet paper': 'Toilet paper',
      'soap': 'Soap',
      'shampoo': 'Shampoo',
      'toothbrush': 'Toothbrush',
      'brush': 'Brush',
      'hairbrush': 'Hairbrush',
      'comb': 'Comb',
      'pen': 'Pen',
      'pencil': 'Pencil',
      'marker': 'Marker',
      'eraser': 'Eraser',
      'ruler': 'Ruler',
      'scissors': 'Scissors',
      'stapler': 'Stapler',
      'tape': 'Tape',
      'glue': 'Glue',
      'paper': 'Paper',
      'envelope': 'Envelope',
      'folder': 'Folder',
      'binder': 'Binder',

      // Sports & Recreation
      'ball': 'Ball',
      'football': 'Football',
      'soccer ball': 'Soccer ball',
      'basketball': 'Basketball',
      'baseball': 'Baseball',
      'tennis ball': 'Tennis ball',
      'racket': 'Racket',
      'bat': 'Bat',
      'helmet': 'Helmet',

      // Tools & Equipment
      'toy': 'Toy',
      'doll': 'Doll',
      'teddy bear': 'Teddy bear',
      'puzzle': 'Puzzle',
      'game': 'Game',
      'flag': 'Flag',
      'banner': 'Banner',
      'sign': 'Sign',
      'signboard': 'Sign',
      'poster': 'Poster',
      'painting': 'Painting',
      'art': 'Art',
      'artwork': 'Art',
      'sculpture': 'Sculpture',
      'picture frame': 'Frame',
      'frame': 'Frame',
      'photo frame': 'Frame',
      'tool': 'Tool',
      'hammer': 'Hammer',
      'screwdriver': 'Screwdriver',
      'wrench': 'Wrench',
      'drill': 'Drill',
      'saw': 'Saw',
      'equipment': 'Equipment',
      'fire extinguisher': 'Fire extinguisher',
      'trash can': 'Trash can',
      'garbage bin': 'Trash can',
      'recycling bin': 'Recycling bin',
      'basket': 'Basket',
      'box': 'Box',
      'container': 'Container',
      'jar': 'Jar',
      'can': 'Can',
      'package': 'Package',
    };

    // Check exact match first
    if (mappings.containsKey(cleaned)) {
      return mappings[cleaned]!;
    }

    // Check partial matches (must be significant)
    for (var entry in mappings.entries) {
      if (cleaned == entry.key ||
          cleaned.contains(' ${entry.key} ') ||
          cleaned.startsWith('${entry.key} ') ||
          cleaned.endsWith(' ${entry.key}')) {
        return entry.value;
      }
    }

    // Capitalize first letter for unmapped but valid labels
    if (cleaned.length >= 3) {
      return cleaned[0].toUpperCase() + cleaned.substring(1);
    }

    return '';
  }

  void _updateDetectionHistory(List<Detection> currentDetections) {
    final now = DateTime.now();

    // Update or create history for current detections
    for (var detection in currentDetections) {
      if (!_detectionHistory.containsKey(detection.label)) {
        _detectionHistory[detection.label] = DetectionHistory(
          label: detection.label,
          firstSeen: now,
        );
      }

      _detectionHistory[detection.label]!.update(detection.confidence, now);
    }

    // Age out old detections
    final keysToRemove = <String>[];
    _detectionHistory.forEach((label, history) {
      if (now.difference(history.lastSeen).inSeconds > 4) {
        keysToRemove.add(label);
      }
    });

    for (var key in keysToRemove) {
      _detectionHistory.remove(key);
    }
  }

  Map<String, DetectionHistory> _getValidatedDetections() {
    // Only return detections that have been confirmed across multiple frames
    final validated = <String, DetectionHistory>{};

    _detectionHistory.forEach((label, history) {
      if (history.frameCount >= _minConfirmationFrames &&
          history.averageConfidence >= _lowConfidenceThreshold) {
        validated[label] = history;
      }
    });

    // Sort by reliability score (combination of consistency and confidence)
    final sorted =
        validated.entries.toList()..sort((a, b) {
          final scoreA = a.value.getReliabilityScore();
          final scoreB = b.value.getReliabilityScore();
          return scoreB.compareTo(scoreA);
        });

    return Map.fromEntries(sorted);
  }

  String _getReliabilityIndicator(DetectionHistory history) {
    final score = history.getReliabilityScore();

    if (score > 0.85) {
      return '✓✓✓'; // Very confident
    } else if (score > 0.70) {
      return '✓✓'; // Confident
    } else if (score > 0.55) {
      return '✓'; // Moderately confident
    } else {
      return '·'; // Low confidence
    }
  }

  Future<void> _speakDetections(
    Map<String, DetectionHistory> detections,
  ) async {
    if (detections.isEmpty || _isSpeaking) return;

    final now = DateTime.now();

    // Get top 3 most reliable detections
    final topDetections =
        detections.entries
            .take(3)
            .where((e) => e.value.getReliabilityScore() > 0.60)
            .map((e) => e.key)
            .toList();

    if (topDetections.isEmpty) return;

    final textToSpeak = topDetections.join(', ');

    // Only speak if:
    // 1. Text is different from last spoken
    // 2. Enough time has passed (7 seconds)
    if (textToSpeak != _lastSpokenText &&
        now.difference(_lastSpeechTime).inSeconds > 7) {
      _lastSpokenText = textToSpeak;
      _lastSpeechTime = now;
      _isSpeaking = true;

      try {
        await _flutterTts.speak(textToSpeak);
        await Future.delayed(Duration(milliseconds: textToSpeak.length * 100));
      } catch (e) {
        print('TTS error: $e');
      } finally {
        if (mounted) {
          setState(() => _isSpeaking = false);
        }
      }
    }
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

                        // Object count with quality indicator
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
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '${_getValidatedDetections().length}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                  ),
                                  const Text(
                                    ' validated',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                        // Quality indicator
                        Positioned(
                          bottom: 16,
                          right: 16,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.6),
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.verified,
                                  color:
                                      _getValidatedDetections().isNotEmpty
                                          ? Colors.greenAccent
                                          : Colors.grey,
                                  size: 16,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'High Accuracy',
                                  style: TextStyle(
                                    color:
                                        _getValidatedDetections().isNotEmpty
                                            ? Colors.greenAccent
                                            : Colors.grey,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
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
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      "Detected Objects",
                      style: myTextStyle18(
                        fontWeight: FontWeight.bold,
                        fontColors: Colors.orange,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Tooltip(
                      message: 'Validated detections (5+ frames)',
                      child: Icon(
                        Icons.info_outline,
                        size: 18,
                        color: Colors.orange.withOpacity(0.7),
                      ),
                    ),
                  ],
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
                  constraints: const BoxConstraints(
                    minHeight: 100,
                    maxHeight: 200,
                  ),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: const [
                      BoxShadow(color: Colors.black12, blurRadius: 4),
                    ],
                  ),
                  child: SingleChildScrollView(
                    child: Text(
                      _detectedObjects,
                      textAlign: TextAlign.center,
                      style: myTextStyle18(),
                    ),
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

// Enhanced Detection class
class Detection {
  final String label;
  final double confidence;

  Detection({required this.label, required this.confidence});
}

// Detection history tracking class
class DetectionHistory {
  final String label;
  final DateTime firstSeen;
  DateTime lastSeen;
  int frameCount;
  double totalConfidence;
  double maxConfidence;
  double minConfidence;

  DetectionHistory({required this.label, required this.firstSeen})
    : lastSeen = firstSeen,
      frameCount = 1,
      totalConfidence = 0.0,
      maxConfidence = 0.0,
      minConfidence = 1.0;

  void update(double confidence, DateTime timestamp) {
    frameCount++;
    lastSeen = timestamp;
    totalConfidence += confidence;
    maxConfidence = confidence > maxConfidence ? confidence : maxConfidence;
    minConfidence = confidence < minConfidence ? confidence : minConfidence;
  }

  double get averageConfidence => totalConfidence / frameCount;

  double get consistencyScore {
    // How consistent the confidence values are (0-1)
    final range = maxConfidence - minConfidence;
    return 1.0 - (range / 2.0); // Lower range = higher consistency
  }

  double getReliabilityScore() {
    // Combine multiple factors for overall reliability
    final confidenceWeight = 0.50;
    final consistencyWeight = 0.30;
    final persistenceWeight = 0.20;

    final normalizedFrameCount = (frameCount / 20.0).clamp(0.0, 1.0);

    return (averageConfidence * confidenceWeight) +
        (consistencyScore * consistencyWeight) +
        (normalizedFrameCount * persistenceWeight);
  }
}
