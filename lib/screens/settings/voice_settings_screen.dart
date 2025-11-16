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
  String _selectedVoice = 'emma';
  bool _isSpeaking = false;

  final List<Map<String, String>> _voices = [
    {'id': 'emma', 'name': 'Emma (Female)', 'language': 'English US'},
    {'id': 'james', 'name': 'James (Male)', 'language': 'English US'},
    {'id': 'sophia', 'name': 'Sophia (Female)', 'language': 'English UK'},
    {'id': 'oliver', 'name': 'Oliver (Male)', 'language': 'English UK'},
  ];

  @override
  void initState() {
    super.initState();
    _initTts();
  }

  void _initTts() {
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
  }

  Future<void> _testVoice() async {
    try {
      await _flutterTts.setVolume(_speechVolume);
      await _flutterTts.setSpeechRate(_speechSpeed);
      await _flutterTts.setPitch(1.0);

      // Set language based on selected voice
      if (_selectedVoice == 'emma' || _selectedVoice == 'james') {
        await _flutterTts.setLanguage('en-US');
      } else {
        await _flutterTts.setLanguage('en-GB');
      }

      String voiceName =
          _voices.firstWhere((v) => v['id'] == _selectedVoice)['name']!;
      await _flutterTts.speak(
        'Hello! This is $voiceName speaking at ${_speechSpeed.toStringAsFixed(1)} times speed. How do I sound?',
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
                  const Text(
                    'Speech Speed',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: const [
                      Text('Slow', style: TextStyle(color: Colors.grey)),
                      Text('Fast', style: TextStyle(color: Colors.grey)),
                    ],
                  ),
                  Slider(
                    value: _speechSpeed,
                    min: 0.5,
                    max: 2.0,
                    divisions: 6,
                    onChanged: (value) {
                      setState(() => _speechSpeed = value);
                    },
                    activeColor: const Color(0xFF4461F2),
                  ),
                  Center(
                    child: Text(
                      'Speed: ${_speechSpeed.toStringAsFixed(1)}x',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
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
                  const Text(
                    'Speech Volume',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Icon(Icons.volume_up, color: Colors.grey),
                      Expanded(
                        child: Slider(
                          value: _speechVolume,
                          onChanged: (value) {
                            setState(() => _speechVolume = value);
                          },
                          activeColor: const Color(0xFF4461F2),
                        ),
                      ),
                      Text(
                        '${(_speechVolume * 100).toInt()}%',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Voice Type
            Container(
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
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Text(
                      'Voice Type',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  ..._voices.asMap().entries.map((entry) {
                    final index = entry.key;
                    final voice = entry.value;
                    final isSelected = _selectedVoice == voice['id'];
                    final isLast = index == _voices.length - 1;

                    return InkWell(
                      onTap:
                          () => setState(() => _selectedVoice = voice['id']!),
                      child: Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color:
                              isSelected
                                  ? const Color(0xFF4461F2).withOpacity(0.05)
                                  : Colors.white,
                          border:
                              isLast
                                  ? null
                                  : Border(
                                    bottom: BorderSide(
                                      color: Colors.grey[200]!,
                                    ),
                                  ),
                          borderRadius:
                              isLast
                                  ? const BorderRadius.vertical(
                                    bottom: Radius.circular(16),
                                  )
                                  : null,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color:
                                    isSelected
                                        ? const Color(0xFF4461F2)
                                        : Colors.grey[300],
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.mic,
                                color:
                                    isSelected
                                        ? Colors.white
                                        : Colors.grey[600],
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    voice['name']!,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight:
                                          isSelected
                                              ? FontWeight.bold
                                              : FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    voice['language']!,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: Colors.grey,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (isSelected)
                              const Icon(
                                Icons.check_circle,
                                color: Color(0xFF4461F2),
                              ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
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
              ),
              child: ElevatedButton.icon(
                onPressed: _isSpeaking ? null : _testVoice,
                icon: Icon(_isSpeaking ? Icons.stop : Icons.volume_up),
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
                  minimumSize: const Size(double.infinity, 56),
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
