import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';

class VoiceSettingsScreen extends StatefulWidget {
  const VoiceSettingsScreen({Key? key}) : super(key: key);

  @override
  State<VoiceSettingsScreen> createState() => _VoiceSettingsScreenState();
}

class _VoiceSettingsScreenState extends State<VoiceSettingsScreen> {
  late FlutterTts _flutterTts;
  double _speechSpeed = 1.0;
  double _speechVolume = 0.8;
  double _speechPitch = 1.0;
  bool _isSpeaking = false;
  List<dynamic> _availableVoices = [];
  Map<String, dynamic>? _selectedSystemVoice;

  @override
  void initState() {
    super.initState();
    _initTts();
  }

  void _initTts() async {
    _flutterTts = FlutterTts();

    _flutterTts.setStartHandler(() {
      setState(() {
        _isSpeaking = true;
      });
    });

    _flutterTts.setCompletionHandler(() {
      setState(() {
        _isSpeaking = false;
      });
    });

    _flutterTts.setErrorHandler((msg) {
      setState(() {
        _isSpeaking = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $msg'), backgroundColor: Colors.red),
      );
    });

    // Get available voices from the device
    try {
      _availableVoices = await _flutterTts.getVoices;

      // Try to find a high-quality female voice (like Siri)
      // Priority: Samantha (iOS), then other premium female voices
      var preferredVoice = _availableVoices.firstWhere(
        (voice) {
          final voiceName = voice['name'].toString().toLowerCase();
          return voiceName.contains('samantha') || voiceName.contains('siri');
        },
        orElse: () {
          // If Samantha/Siri not found, look for any premium female voice
          return _availableVoices.firstWhere((voice) {
            final voiceName = voice['name'].toString().toLowerCase();
            final locale = voice['locale'].toString().toLowerCase();
            return locale.contains('en-us') &&
                (voiceName.contains('female') ||
                    voiceName.contains('karen') ||
                    voiceName.contains('victoria') ||
                    voiceName.contains('allison'));
          }, orElse: () => _availableVoices.first);
        },
      );

      _selectedSystemVoice = preferredVoice;
      await _setDefaultVoice();
      setState(() {});
    } catch (e) {
      print('Error getting voices: $e');
    }
  }

  Future<void> _setDefaultVoice() async {
    try {
      if (_selectedSystemVoice != null) {
        await _flutterTts.setLanguage('en-US');
        await _flutterTts.setVoice({
          "name": _selectedSystemVoice!['name'],
          "locale": _selectedSystemVoice!['locale'],
        });
        print('Using voice: ${_selectedSystemVoice!['name']}');
      }
    } catch (e) {
      print('Error setting voice: $e');
    }
  }

  Future<void> _testVoice() async {
    try {
      await _setDefaultVoice();
      await _flutterTts.setVolume(_speechVolume);
      await _flutterTts.setSpeechRate(_speechSpeed);
      await _flutterTts.setPitch(_speechPitch);

      await _flutterTts.speak(
        'Hello! I am your virtual assistant. How can I help you today?',
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to test voice: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  void dispose() {
    _flutterTts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      appBar: AppBar(
        title: const Text('Voice Settings'),
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: Colors.black,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Voice Info Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF4461F2), Color(0xFF9333EA)],
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF4461F2).withOpacity(0.3),
                    blurRadius: 15,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.record_voice_over,
                      color: Colors.white,
                      size: 30,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Assistant Voice',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _selectedSystemVoice != null
                              ? _selectedSystemVoice!['name']
                              : 'System Default',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.white.withOpacity(0.9),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Speech Speed
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: const [
                      Icon(Icons.speed, color: Color(0xFF4461F2), size: 24),
                      SizedBox(width: 12),
                      Text(
                        'Speech Speed',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: const [
                      Text('0.5x', style: TextStyle(color: Colors.grey)),
                      Text('2.0x', style: TextStyle(color: Colors.grey)),
                    ],
                  ),
                  Slider(
                    value: _speechSpeed,
                    min: 0.5,
                    max: 2.0,
                    divisions: 15,
                    onChanged: (value) {
                      setState(() => _speechSpeed = value);
                    },
                    activeColor: const Color(0xFF4461F2),
                  ),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF4461F2).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${_speechSpeed.toStringAsFixed(1)}x',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF4461F2),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Speech Volume
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: const [
                      Icon(Icons.volume_up, color: Color(0xFF4461F2), size: 24),
                      SizedBox(width: 12),
                      Text(
                        'Speech Volume',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Icon(
                        Icons.volume_mute,
                        color: Colors.grey,
                        size: 20,
                      ),
                      Expanded(
                        child: Slider(
                          value: _speechVolume,
                          onChanged: (value) {
                            setState(() => _speechVolume = value);
                          },
                          activeColor: const Color(0xFF4461F2),
                        ),
                      ),
                      const Icon(Icons.volume_up, color: Colors.grey, size: 20),
                    ],
                  ),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF4461F2).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${(_speechVolume * 100).toInt()}%',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF4461F2),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Speech Pitch
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 10,
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: const [
                      Icon(Icons.tune, color: Color(0xFF4461F2), size: 24),
                      SizedBox(width: 12),
                      Text(
                        'Voice Pitch',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: const [
                      Text('Lower', style: TextStyle(color: Colors.grey)),
                      Text('Higher', style: TextStyle(color: Colors.grey)),
                    ],
                  ),
                  Slider(
                    value: _speechPitch,
                    min: 0.5,
                    max: 2.0,
                    divisions: 15,
                    onChanged: (value) {
                      setState(() => _speechPitch = value);
                    },
                    activeColor: const Color(0xFF4461F2),
                  ),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF4461F2).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        _speechPitch.toStringAsFixed(1),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF4461F2),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Test Voice Button
            Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF4461F2), Color(0xFF9333EA)],
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF4461F2).withOpacity(0.3),
                    blurRadius: 15,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: ElevatedButton.icon(
                onPressed: _isSpeaking ? null : _testVoice,
                icon: Icon(
                  _isSpeaking ? Icons.stop_circle : Icons.play_circle_filled,
                  size: 28,
                ),
                label: Text(
                  _isSpeaking ? 'Speaking...' : 'Test Voice',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  disabledBackgroundColor: Colors.transparent,
                  minimumSize: const Size(double.infinity, 60),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
