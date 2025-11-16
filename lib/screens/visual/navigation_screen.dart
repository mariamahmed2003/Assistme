import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'dart:async';
import 'dart:convert';

void main() {
  runApp(const AccessibleNavigationApp());
}

class AccessibleNavigationApp extends StatelessWidget {
  const AccessibleNavigationApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Accessible Navigation',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        visualDensity: VisualDensity.adaptivePlatformDensity,
        textTheme: const TextTheme(
          bodyLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w500),
          bodyMedium: TextStyle(fontSize: 18),
        ),
      ),
      home: const NavigationScreen(),
    );
  }
}

class NavigationScreen extends StatefulWidget {
  const NavigationScreen({Key? key}) : super(key: key);

  @override
  State<NavigationScreen> createState() => _NavigationScreenState();
}

class _NavigationScreenState extends State<NavigationScreen>
    with WidgetsBindingObserver {
  final TextEditingController _destinationController = TextEditingController();
  final FlutterTts _flutterTts = FlutterTts();

  Position? _currentPosition;
  Position? _destinationPosition;
  StreamSubscription<Position>? _positionStream;

  bool _isNavigating = false;
  bool _isLoadingLocation = true;
  bool _isSearching = false;
  String _currentAddress = 'Getting your location...';

  double _distanceToDestination = 0;
  double _bearingToDestination = 0;
  String _currentDirection = '';
  Timer? _instructionTimer;
  Timer? _proximityCheckTimer;

  double _lastAnnouncedDistance = 0;
  String _destinationName = '';
  double _lastUserHeading = 0;

  bool _hapticFeedbackEnabled = true;
  bool _detailedInstructions = true;
  int _instructionInterval = 10;

  static const String nominatimBaseUrl = 'https://nominatim.openstreetmap.org';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initializeTts();
    _getCurrentLocation();
    _announceAppStart();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && _isNavigating) {
      _speak('Navigation continues in background');
    } else if (state == AppLifecycleState.resumed && _isNavigating) {
      _announceStatus();
    }
  }

  Future<void> _announceAppStart() async {
    await Future.delayed(const Duration(milliseconds: 500));
    _speak(
      'Welcome to Accessible Navigation. This app will guide you with voice instructions. '
      'Double tap anywhere on the screen to hear these instructions again. '
      'Waiting for GPS signal...',
    );
  }

  Future<void> _initializeTts() async {
    await _flutterTts.setLanguage("en-US");
    await _flutterTts.setSpeechRate(0.5);
    await _flutterTts.setVolume(1.0);
    await _flutterTts.setPitch(1.0);

    _flutterTts.setCompletionHandler(() {});
  }

  Future<void> _speak(String text, {bool interrupt = true}) async {
    if (interrupt) {
      await _flutterTts.stop();
    }
    await _flutterTts.speak(text);

    if (_hapticFeedbackEnabled) {
      HapticFeedback.lightImpact();
    }
  }

  Future<void> _getCurrentLocation() async {
    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          setState(() {
            _isLoadingLocation = false;
          });
          _speak(
            'Location permission denied. Please enable location access in your device settings to use this app.',
          );
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        setState(() {
          _isLoadingLocation = false;
        });
        _speak(
          'Location permission permanently denied. Please go to device settings, find this app, and enable location access.',
        );
        return;
      }

      _speak('Acquiring GPS signal. Please wait.');

      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.best,
      );

      setState(() {
        _currentPosition = position;
        _isLoadingLocation = false;
        _currentAddress =
            'Latitude ${position.latitude.toStringAsFixed(4)}, '
            'Longitude ${position.longitude.toStringAsFixed(4)}';
      });

      _speak(
        'GPS signal acquired. You are now ready to navigate. '
        'Say or type your destination. For example: coffee shop, pharmacy, hospital, or restaurant near me.',
      );

      _getReverseGeocode(position.latitude, position.longitude);
    } catch (e) {
      setState(() {
        _isLoadingLocation = false;
      });
      _speak(
        'Error getting location. Please ensure GPS is enabled and you have a clear view of the sky. '
        'Go to device settings and enable high accuracy location mode.',
      );
    }
  }

  Future<void> _getReverseGeocode(double lat, double lon) async {
    try {
      final url = Uri.parse(
        '$nominatimBaseUrl/reverse?format=json&lat=$lat&lon=$lon&zoom=18',
      );

      final response = await http.get(
        url,
        headers: {'User-Agent': 'AccessibleNavigationApp/1.0'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['display_name'] != null) {
          setState(() {
            _currentAddress = data['display_name'];
          });
        }
      }
    } catch (e) {
      // Keep GPS coordinates if reverse geocoding fails
    }
  }

  Future<void> _searchPlace(String query) async {
    if (query.isEmpty) {
      _speak('Please enter a destination. Say or type where you want to go.');
      return;
    }

    if (_currentPosition == null) {
      _speak('Still acquiring GPS signal. Please wait a moment.');
      await _getCurrentLocation();
      return;
    }

    setState(() {
      _isSearching = true;
    });

    _speak('Searching for $query near your location. Please wait.');

    try {
      final url = Uri.parse(
        '$nominatimBaseUrl/search?q=$query&format=json&limit=5'
        '&viewbox=${_currentPosition!.longitude - 0.1},${_currentPosition!.latitude - 0.1},'
        '${_currentPosition!.longitude + 0.1},${_currentPosition!.latitude + 0.1}'
        '&bounded=1',
      );

      final response = await http.get(
        url,
        headers: {'User-Agent': 'AccessibleNavigationApp/1.0'},
      );

      if (response.statusCode == 200) {
        final List<dynamic> results = json.decode(response.body);

        if (results.isEmpty) {
          final broadUrl = Uri.parse(
            '$nominatimBaseUrl/search?q=$query&format=json&limit=5'
            '&lat=${_currentPosition!.latitude}&lon=${_currentPosition!.longitude}',
          );

          final broadResponse = await http.get(
            broadUrl,
            headers: {'User-Agent': 'AccessibleNavigationApp/1.0'},
          );

          if (broadResponse.statusCode == 200) {
            final broadResults = json.decode(broadResponse.body);
            if (broadResults.isEmpty) {
              setState(() {
                _isSearching = false;
              });
              _speak(
                'No results found for $query near you. '
                'Try being more specific, like "Starbucks coffee", "CVS pharmacy", or "nearest hospital".',
              );
              return;
            }
            await _processSearchResults(broadResults, query);
          }
        } else {
          await _processSearchResults(results, query);
        }
      } else {
        setState(() {
          _isSearching = false;
        });
        _speak(
          'Error searching for location. Please check your internet connection and try again.',
        );
      }
    } catch (e) {
      setState(() {
        _isSearching = false;
      });
      _speak(
        'Error searching. Please ensure you have an active internet connection.',
      );
    }
  }

  Future<void> _processSearchResults(
    List<dynamic> results,
    String query,
  ) async {
    final place = results[0];
    final double lat = double.parse(place['lat']);
    final double lon = double.parse(place['lon']);
    final String displayName = place['display_name'];

    final distance = Geolocator.distanceBetween(
      _currentPosition!.latitude,
      _currentPosition!.longitude,
      lat,
      lon,
    );

    setState(() {
      _destinationPosition = Position(
        latitude: lat,
        longitude: lon,
        timestamp: DateTime.now(),
        accuracy: 0,
        altitude: 0,
        heading: 0,
        speed: 0,
        speedAccuracy: 0,
        altitudeAccuracy: 0,
        headingAccuracy: 0,
      );
      _destinationName = displayName.split(',').first;
      _isSearching = false;
      _distanceToDestination = distance;
    });

    _bearingToDestination = Geolocator.bearingBetween(
      _currentPosition!.latitude,
      _currentPosition!.longitude,
      lat,
      lon,
    );
    _currentDirection = _getDirectionFromBearing(_bearingToDestination);

    String distanceText = _formatDistance(distance);
    String directionDescription = _getDetailedDirection(_bearingToDestination);

    _speak(
      'Found: $_destinationName. '
      'Distance: $distanceText. '
      'Direction: $directionDescription. '
      'Would you like to start navigation? '
      'Tap the large green "Start Navigation" button, or say yes.',
    );

    _showNavigationConfirmation();
  }

  String _formatDistance(double meters) {
    if (meters < 100) {
      return '${meters.toStringAsFixed(0)} meters';
    } else if (meters < 1000) {
      return '${(meters / 100).round() * 100} meters';
    } else {
      return '${(meters / 1000).toStringAsFixed(1)} kilometers';
    }
  }

  String _getDetailedDirection(double bearing) {
    double normalizedBearing = bearing < 0 ? bearing + 360 : bearing;

    if (normalizedBearing >= 337.5 || normalizedBearing < 22.5) {
      return 'directly north';
    } else if (normalizedBearing >= 22.5 && normalizedBearing < 67.5) {
      return 'northeast, slightly more east';
    } else if (normalizedBearing >= 67.5 && normalizedBearing < 112.5) {
      return 'directly east';
    } else if (normalizedBearing >= 112.5 && normalizedBearing < 157.5) {
      return 'southeast, slightly more south';
    } else if (normalizedBearing >= 157.5 && normalizedBearing < 202.5) {
      return 'directly south';
    } else if (normalizedBearing >= 202.5 && normalizedBearing < 247.5) {
      return 'southwest, slightly more west';
    } else if (normalizedBearing >= 247.5 && normalizedBearing < 292.5) {
      return 'directly west';
    } else {
      return 'northwest, slightly more north';
    }
  }

  void _showNavigationConfirmation() {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(
              'Navigate to $_destinationName?',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Distance: ${_formatDistance(_distanceToDestination)}',
                  style: const TextStyle(fontSize: 18),
                ),
                const SizedBox(height: 8),
                Text(
                  'Direction: $_currentDirection',
                  style: const TextStyle(fontSize: 18),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Tap "Start" to begin navigation, or "Cancel" to search again.',
                  style: TextStyle(fontSize: 16),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  _speak(
                    'Navigation cancelled. You can search for another destination.',
                  );
                },
                child: const Text('CANCEL', style: TextStyle(fontSize: 20)),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  _startNavigation();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 32,
                    vertical: 16,
                  ),
                ),
                child: const Text('START', style: TextStyle(fontSize: 20)),
              ),
            ],
          ),
    );
  }

  Future<void> _startNavigation() async {
    if (_destinationPosition == null) {
      _speak('Please search for a destination first');
      return;
    }

    setState(() {
      _isNavigating = true;
    });

    _updateNavigationInfo();
    _startLocationTracking();

    String totalDistance = _formatDistance(_distanceToDestination);

    _speak(
      'Navigation started to $_destinationName. '
      'Total distance: $totalDistance. '
      '$_currentDirection. '
      'I will give you updates every $_instructionInterval seconds. '
      'You can tap "Repeat" to hear the last instruction again.',
    );

    _startPeriodicInstructions();
    _startProximityAlerts();

    if (_hapticFeedbackEnabled) {
      HapticFeedback.mediumImpact();
    }
  }

  void _startLocationTracking() {
    const LocationSettings locationSettings = LocationSettings(
      accuracy: LocationAccuracy.bestForNavigation,
      distanceFilter: 3,
    );

    _positionStream = Geolocator.getPositionStream(
      locationSettings: locationSettings,
    ).listen((Position position) {
      setState(() {
        _currentPosition = position;
        _lastUserHeading = position.heading;
      });

      _updateNavigationInfo();
      _checkArrival();
      _checkIfOffCourse();
    });
  }

  void _updateNavigationInfo() {
    if (_currentPosition == null || _destinationPosition == null) return;

    double previousDistance = _distanceToDestination;

    _distanceToDestination = Geolocator.distanceBetween(
      _currentPosition!.latitude,
      _currentPosition!.longitude,
      _destinationPosition!.latitude,
      _destinationPosition!.longitude,
    );

    _bearingToDestination = Geolocator.bearingBetween(
      _currentPosition!.latitude,
      _currentPosition!.longitude,
      _destinationPosition!.latitude,
      _destinationPosition!.longitude,
    );

    String previousDirection = _currentDirection;
    _currentDirection = _getDirectionFromBearing(_bearingToDestination);

    if (_isNavigating &&
        previousDistance > 0 &&
        previousDirection != _currentDirection &&
        (previousDistance - _distanceToDestination).abs() > 10) {
      _speak('Direction update: $_currentDirection');
    }

    setState(() {});
  }

  String _getDirectionFromBearing(double bearing) {
    double normalizedBearing = bearing < 0 ? bearing + 360 : bearing;

    if (normalizedBearing >= 337.5 || normalizedBearing < 22.5) {
      return 'Head north';
    } else if (normalizedBearing >= 22.5 && normalizedBearing < 67.5) {
      return 'Head northeast';
    } else if (normalizedBearing >= 67.5 && normalizedBearing < 112.5) {
      return 'Head east';
    } else if (normalizedBearing >= 112.5 && normalizedBearing < 157.5) {
      return 'Head southeast';
    } else if (normalizedBearing >= 157.5 && normalizedBearing < 202.5) {
      return 'Head south';
    } else if (normalizedBearing >= 202.5 && normalizedBearing < 247.5) {
      return 'Head southwest';
    } else if (normalizedBearing >= 247.5 && normalizedBearing < 292.5) {
      return 'Head west';
    } else {
      return 'Head northwest';
    }
  }

  void _startPeriodicInstructions() {
    _instructionTimer?.cancel();
    _lastAnnouncedDistance = _distanceToDestination;

    _instructionTimer = Timer.periodic(
      Duration(seconds: _instructionInterval),
      (timer) {
        if (!_isNavigating) {
          timer.cancel();
          return;
        }

        _provideNavigationUpdate();
      },
    );
  }

  void _provideNavigationUpdate() {
    String announcement;

    if (_distanceToDestination < 30) {
      announcement =
          'You are very close. '
          '${_distanceToDestination.toStringAsFixed(0)} meters away from $_destinationName. '
          'Look for the entrance.';

      if (_hapticFeedbackEnabled) {
        HapticFeedback.heavyImpact();
      }
    } else if (_distanceToDestination < 100) {
      announcement =
          'Approaching destination. '
          '${_distanceToDestination.toStringAsFixed(0)} meters remaining. '
          '$_currentDirection.';
    } else {
      String distance = _formatDistance(_distanceToDestination);

      if (_detailedInstructions) {
        String speedAdvice = '';
        if (_currentPosition != null && _currentPosition!.speed > 0) {
          double speedKmh = _currentPosition!.speed * 3.6;
          if (speedKmh > 5) {
            int estimatedMinutes =
                (_distanceToDestination / (_currentPosition!.speed * 60))
                    .round();
            speedAdvice = ' Estimated time: $estimatedMinutes minutes.';
          }
        }

        announcement =
            '$_currentDirection to $_destinationName. '
            'Distance remaining: $distance.$speedAdvice';
      } else {
        announcement = '$_currentDirection. $distance.';
      }
    }

    _speak(announcement);
    _lastAnnouncedDistance = _distanceToDestination;
  }

  void _startProximityAlerts() {
    _proximityCheckTimer?.cancel();

    _proximityCheckTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (!_isNavigating) {
        timer.cancel();
        return;
      }

      if (_distanceToDestination < 500 &&
          _distanceToDestination > 450 &&
          _lastAnnouncedDistance > 500) {
        _speak('500 meters to destination');
        _lastAnnouncedDistance = _distanceToDestination;
      } else if (_distanceToDestination < 250 &&
          _distanceToDestination > 200 &&
          _lastAnnouncedDistance > 250) {
        _speak('250 meters to destination. Prepare to arrive.');
        _lastAnnouncedDistance = _distanceToDestination;
      } else if (_distanceToDestination < 100 &&
          _distanceToDestination > 80 &&
          _lastAnnouncedDistance > 100) {
        _speak('100 meters. You are very close to $_destinationName.');
        _lastAnnouncedDistance = _distanceToDestination;

        if (_hapticFeedbackEnabled) {
          HapticFeedback.mediumImpact();
        }
      }
    });
  }

  void _checkIfOffCourse() {
    if (_isNavigating && _lastAnnouncedDistance > 0) {
      if (_distanceToDestination > _lastAnnouncedDistance + 50) {
        _speak(
          'Warning: You may be moving away from your destination. $_currentDirection',
        );
        _lastAnnouncedDistance = _distanceToDestination;

        if (_hapticFeedbackEnabled) {
          HapticFeedback.heavyImpact();
          Future.delayed(const Duration(milliseconds: 200), () {
            HapticFeedback.heavyImpact();
          });
        }
      }
    }
  }

  void _checkArrival() {
    if (_distanceToDestination < 15) {
      _arriveAtDestination();
    }
  }

  void _arriveAtDestination() {
    if (!_isNavigating) return;

    setState(() {
      _isNavigating = false;
    });

    _positionStream?.cancel();
    _instructionTimer?.cancel();
    _proximityCheckTimer?.cancel();

    _speak(
      'You have arrived at $_destinationName. '
      'Navigation complete. Thank you for using Accessible Navigation. '
      'You can search for a new destination or close the app.',
    );

    if (_hapticFeedbackEnabled) {
      HapticFeedback.heavyImpact();
      Future.delayed(const Duration(milliseconds: 200), () {
        HapticFeedback.heavyImpact();
      });
      Future.delayed(const Duration(milliseconds: 400), () {
        HapticFeedback.heavyImpact();
      });
    }
  }

  void _stopNavigation() {
    setState(() {
      _isNavigating = false;
    });

    _positionStream?.cancel();
    _instructionTimer?.cancel();
    _proximityCheckTimer?.cancel();

    _speak('Navigation stopped. You can search for a new destination.');
  }

  void _repeatInstruction() {
    if (_isNavigating && _currentDirection.isNotEmpty) {
      String distance = _formatDistance(_distanceToDestination);
      _speak(
        '$_currentDirection to $_destinationName. Distance remaining: $distance',
      );
    } else {
      _speak('No active navigation. Please search for a destination to begin.');
    }
  }

  void _announceStatus() {
    if (_isNavigating) {
      String distance = _formatDistance(_distanceToDestination);
      _speak(
        'Status update. Navigating to $_destinationName. '
        'Current direction: $_currentDirection. '
        'Distance remaining: $distance. '
        'Tap "Repeat" to hear this again.',
      );
    } else if (_currentPosition != null) {
      _speak(
        'GPS signal active. Current location: $_currentAddress. '
        'No active navigation. Enter a destination to search and begin navigation.',
      );
    } else {
      _speak('Acquiring GPS signal. Please wait.');
    }
  }

  Widget _buildAccessibleContainer(Widget child) {
    return GestureDetector(
      onDoubleTap: () {
        _speak(
          'Accessible Navigation App. '
          'Current screen: ${_isNavigating ? "Navigation active" : "Search for destination"}. '
          'Swipe or scroll to explore buttons. '
          'Double tap buttons to activate them.',
        );
      },
      onLongPress: _announceStatus,
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Accessible Navigation',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
        ),
        backgroundColor: _isNavigating ? Colors.green : Colors.blue,
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline, size: 28),
            tooltip: 'Help and instructions',
            onPressed: () {
              _speak(
                'Help: This app provides voice-guided navigation for visually impaired users. '
                'Enter a destination like "coffee shop" or "pharmacy" to search. '
                'Once navigation starts, you will receive regular voice updates. '
                'Tap "Repeat" to hear the current direction, '
                '"Status" for full details. '
                'You can also use haptic feedback to confirm actions.',
              );
            },
          ),
        ],
      ),
      body: _buildAccessibleContainer(
        _isLoadingLocation
            ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: const [
                  CircularProgressIndicator(strokeWidth: 5),
                  SizedBox(height: 24),
                  Text(
                    'Acquiring GPS signal...',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 12),
                  Text(
                    'Please wait while we find your location',
                    style: TextStyle(fontSize: 18),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            )
            : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // GPS Status Card
                  Semantics(
                    label:
                        _isNavigating
                            ? 'Navigation active to $_destinationName. Distance: ${_formatDistance(_distanceToDestination)}. Direction: $_currentDirection'
                            : 'GPS ready. Current location: $_currentAddress',
                    child: Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color:
                            _isNavigating ? Colors.green[50] : Colors.blue[50],
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: _isNavigating ? Colors.green : Colors.blue,
                          width: 3,
                        ),
                      ),
                      child: Column(
                        children: [
                          Icon(
                            _isNavigating ? Icons.navigation : Icons.gps_fixed,
                            size: 64,
                            color: _isNavigating ? Colors.green : Colors.blue,
                          ),
                          const SizedBox(height: 16),
                          Text(
                            _isNavigating ? 'NAVIGATING' : 'GPS READY',
                            style: TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: _isNavigating ? Colors.green : Colors.blue,
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (_isNavigating) ...[
                            Text(
                              'To: $_destinationName',
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w600,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _currentDirection,
                              style: const TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                                color: Colors.green,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              _formatDistance(_distanceToDestination),
                              style: const TextStyle(
                                fontSize: 36,
                                fontWeight: FontWeight.bold,
                                color: Colors.green,
                              ),
                            ),
                          ] else ...[
                            Text(
                              _currentAddress,
                              style: const TextStyle(fontSize: 16),
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  if (!_isNavigating) ...[
                    Semantics(
                      header: true,
                      child: const Text(
                        'Where do you want to go?',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 20),

                    Semantics(
                      label: 'Destination search field',
                      hint: 'Enter or say your destination',
                      child: TextField(
                        controller: _destinationController,
                        style: const TextStyle(fontSize: 20),
                        decoration: InputDecoration(
                          hintText: 'Coffee shop, pharmacy, restaurant...',
                          hintStyle: TextStyle(color: Colors.grey[600]),
                          prefixIcon: const Icon(Icons.search, size: 32),
                          filled: true,
                          fillColor: Colors.grey[100],
                          contentPadding: const EdgeInsets.all(24),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(20),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(20),
                            borderSide: BorderSide(
                              color: Colors.grey[400]!,
                              width: 2,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(20),
                            borderSide: const BorderSide(
                              color: Colors.blue,
                              width: 3,
                            ),
                          ),
                        ),
                        onSubmitted: _searchPlace,
                        textInputAction: TextInputAction.search,
                      ),
                    ),
                    const SizedBox(height: 20),

                    Semantics(
                      button: true,
                      label:
                          _isSearching
                              ? 'Searching for place'
                              : 'Search for place',
                      child: ElevatedButton.icon(
                        onPressed:
                            _isSearching
                                ? null
                                : () {
                                  HapticFeedback.mediumImpact();
                                  _searchPlace(
                                    _destinationController.text.trim(),
                                  );
                                },
                        icon:
                            _isSearching
                                ? const SizedBox(
                                  width: 28,
                                  height: 28,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 4,
                                  ),
                                )
                                : const Icon(Icons.search, size: 32),
                        label: Text(
                          _isSearching ? 'SEARCHING...' : 'SEARCH PLACE',
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                          elevation: 4,
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),

                    Semantics(
                      header: true,
                      child: const Text(
                        'Quick search suggestions:',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      alignment: WrapAlignment.center,
                      children: [
                        _buildQuickSearchChip('Coffee Shop'),
                        _buildQuickSearchChip('Pharmacy'),
                        _buildQuickSearchChip('Hospital'),
                        _buildQuickSearchChip('Restaurant'),
                        _buildQuickSearchChip('Bank'),
                        _buildQuickSearchChip('Grocery Store'),
                        _buildQuickSearchChip('Gas Station'),
                        _buildQuickSearchChip('ATM'),
                      ],
                    ),
                  ],

                  if (_isNavigating) ...[
                    Semantics(
                      header: true,
                      child: const Text(
                        'Navigation Controls',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    Row(
                      children: [
                        Expanded(
                          child: Semantics(
                            button: true,
                            label: 'Repeat last instruction',
                            child: ElevatedButton.icon(
                              onPressed: () {
                                HapticFeedback.mediumImpact();
                                _repeatInstruction();
                              },
                              icon: const Icon(Icons.replay, size: 32),
                              label: const Text(
                                'REPEAT',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.blue,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 24,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Semantics(
                            button: true,
                            label: 'Announce current status',
                            child: ElevatedButton.icon(
                              onPressed: () {
                                HapticFeedback.mediumImpact();
                                _announceStatus();
                              },
                              icon: const Icon(Icons.info, size: 32),
                              label: const Text(
                                'STATUS',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.orange,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 24,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    Semantics(
                      button: true,
                      label: 'Stop navigation',
                      child: ElevatedButton.icon(
                        onPressed: () {
                          HapticFeedback.heavyImpact();
                          _stopNavigation();
                        },
                        icon: const Icon(Icons.stop_circle, size: 36),
                        label: const Text(
                          'STOP NAVIGATION',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 28),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                          elevation: 6,
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 32),

                  Semantics(
                    header: true,
                    child: const Text(
                      'Accessibility Settings',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  Semantics(
                    label:
                        'Haptic feedback ${_hapticFeedbackEnabled ? "enabled" : "disabled"}',
                    child: SwitchListTile(
                      title: const Text(
                        'Haptic Feedback',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: const Text(
                        'Vibrate for confirmations and alerts',
                        style: TextStyle(fontSize: 16),
                      ),
                      value: _hapticFeedbackEnabled,
                      onChanged: (value) {
                        setState(() {
                          _hapticFeedbackEnabled = value;
                        });
                        if (value) {
                          HapticFeedback.mediumImpact();
                        }
                        _speak(
                          'Haptic feedback ${value ? "enabled" : "disabled"}',
                        );
                      },
                      activeColor: Colors.blue,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                    ),
                  ),

                  Semantics(
                    label:
                        'Detailed instructions ${_detailedInstructions ? "enabled" : "disabled"}',
                    child: SwitchListTile(
                      title: const Text(
                        'Detailed Instructions',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: const Text(
                        'Include estimated time and extra details',
                        style: TextStyle(fontSize: 16),
                      ),
                      value: _detailedInstructions,
                      onChanged: (value) {
                        setState(() {
                          _detailedInstructions = value;
                        });
                        _speak(
                          'Detailed instructions ${value ? "enabled" : "disabled"}',
                        );
                      },
                      activeColor: Colors.blue,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  Semantics(
                    label:
                        'Instruction interval: $_instructionInterval seconds',
                    child: Card(
                      elevation: 2,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Instruction Interval',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Updates every $_instructionInterval seconds',
                              style: const TextStyle(fontSize: 16),
                            ),
                            Slider(
                              value: _instructionInterval.toDouble(),
                              min: 5,
                              max: 30,
                              divisions: 5,
                              label: '$_instructionInterval sec',
                              onChanged: (value) {
                                setState(() {
                                  _instructionInterval = value.toInt();
                                });
                              },
                              onChangeEnd: (value) {
                                _speak(
                                  'Instruction interval set to ${value.toInt()} seconds',
                                );
                                if (_isNavigating) {
                                  _startPeriodicInstructions();
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
      ),
    );
  }

  Widget _buildQuickSearchChip(String label) {
    return Semantics(
      button: true,
      label: 'Quick search for $label',
      child: ActionChip(
        label: Text(
          label,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
        onPressed: () {
          HapticFeedback.lightImpact();
          _destinationController.text = label;
          _searchPlace(label);
        },
        backgroundColor: Colors.blue[100],
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        elevation: 2,
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _destinationController.dispose();
    _positionStream?.cancel();
    _instructionTimer?.cancel();
    _proximityCheckTimer?.cancel();
    _flutterTts.stop();
    super.dispose();
  }
}
