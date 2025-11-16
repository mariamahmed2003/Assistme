import 'package:flutter/material.dart';
import 'visual/visual_assistance_screen.dart';
import '../widgets/mode_card.dart';

class ChooseModeScreen extends StatelessWidget {
  const ChooseModeScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'Visual Assistance Mode',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF223263),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'This application is designed to assist visually impaired users.\n'
                'Tap below to start your assistive experience.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16, color: Colors.grey),
              ),
              const SizedBox(height: 48),

              ModeCard(
                icon: Icons.visibility_outlined,
                title: 'Start Visual Assistance',
                description:
                    'Includes object detection, navigation,\nand text-to-speech features.',
                color: const Color(0xFF4461F2),
                onTap: () {
                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const VisualAssistanceScreen(),
                    ),
                  );
                },
              ),

              const SizedBox(height: 40),
              const Text(
                'Optimized for visual impairment accessibility',
                style: TextStyle(color: Colors.grey, fontSize: 14),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
