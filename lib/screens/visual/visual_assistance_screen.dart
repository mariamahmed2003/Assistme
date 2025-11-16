import 'package:flutter/material.dart';
import '../../widgets/feature_card.dart';
import '../settings/settings_screen.dart';
import 'object_detection_screen.dart';
import 'navigation_screen.dart';
import 'text_to_speech_screen.dart';

class VisualAssistanceScreen extends StatelessWidget {
  const VisualAssistanceScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Visual Assistance'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Choose a feature',
              style: TextStyle(fontSize: 16, color: Colors.grey),
            ),
            const SizedBox(height: 16),

            FeatureCard(
              icon: Icons.remove_red_eye,
              title: 'Object Detection',
              description: 'Identify objects around you using your camera',
              color: const Color(0xFF4461F2),
              onTap:
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ObjectDetectionScreen(),
                    ),
                  ),
            ),
            const SizedBox(height: 12),

            FeatureCard(
              icon: Icons.navigation,
              title: 'Navigation Help',
              description: 'Get audio directions and location assistance',
              color: const Color(0xFF10B981),
              onTap:
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const NavigationScreen()),
                  ),
            ),
            const SizedBox(height: 12),

            FeatureCard(
              icon: Icons.menu_book,
              title: 'Read Text Aloud',
              description: 'Convert any text to speech instantly',
              color: const Color(0xFF9333EA),
              onTap:
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const TextToSpeechScreen(),
                    ),
                  ),
            ),
            const SizedBox(height: 24),

            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue[50],
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Quick Tips',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 8),
                  _buildTip(
                    'Use voice commands by saying "Hey AssistMe" followed by your request',
                  ),
                  _buildTip('All features work offline after initial setup'),
                  _buildTip('Adjust speech speed and volume in settings'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTip(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.circle, size: 8, color: Color(0xFF4461F2)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 14, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}
