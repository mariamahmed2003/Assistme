import 'package:flutter/material.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({Key? key}) : super(key: key);

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  // General notification settings
  bool _pushNotifications = true;
  bool _soundAlerts = true;
  bool _vibration = true;
  bool _emailNotifications = false;
  double _notificationVolume = 0.7;

  // Feature-specific notifications
  bool _objectDetectionAlerts = true;
  bool _navigationUpdates = true;
  bool _soundNotifications = true;
  bool _videoRelayCalls = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      appBar: AppBar(
        title: const Text(
          'Notifications',
          style: TextStyle(color: Colors.black87, fontWeight: FontWeight.w600),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.black87),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // General Section
            _buildSection(
              title: 'General',
              children: [
                _buildNotificationOption(
                  icon: Icons.notifications_outlined,
                  title: 'Push Notifications',
                  description: 'Receive app notifications',
                  value: _pushNotifications,
                  onChanged: (value) {
                    setState(() => _pushNotifications = value);
                    _showSnackBar(
                      'Push notifications ${value ? 'enabled' : 'disabled'}',
                    );
                  },
                  color: const Color(0xFF9333EA),
                ),
                _buildNotificationOption(
                  icon: Icons.volume_up_outlined,
                  title: 'Sound Alerts',
                  description: 'Play sound for notifications',
                  value: _soundAlerts,
                  onChanged: (value) {
                    setState(() => _soundAlerts = value);
                    _showSnackBar(
                      'Sound alerts ${value ? 'enabled' : 'disabled'}',
                    );
                  },
                  color: const Color(0xFF9333EA),
                ),
                _buildNotificationOption(
                  icon: Icons.vibration,
                  title: 'Vibration',
                  description: 'Vibrate on notifications',
                  value: _vibration,
                  onChanged: (value) {
                    setState(() => _vibration = value);
                    _showSnackBar(
                      'Vibration ${value ? 'enabled' : 'disabled'}',
                    );
                  },
                  color: const Color(0xFF9333EA),
                ),
                _buildNotificationOption(
                  icon: Icons.email_outlined,
                  title: 'Email Notifications',
                  description: 'Receive updates via email',
                  value: _emailNotifications,
                  onChanged: (value) {
                    setState(() => _emailNotifications = value);
                    _showSnackBar(
                      'Email notifications ${value ? 'enabled' : 'disabled'}',
                    );
                  },
                  color: const Color(0xFF9333EA),
                  isLast: true,
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Notification Volume
            _buildSection(
              title: 'Notification Volume',
              children: [
                Row(
                  children: [
                    Icon(
                      _notificationVolume == 0
                          ? Icons.volume_off
                          : Icons.volume_up,
                      color: Colors.grey,
                    ),
                    Expanded(
                      child: Slider(
                        value: _notificationVolume,
                        onChanged: (value) {
                          setState(() => _notificationVolume = value);
                        },
                        activeColor: const Color(0xFF4461F2),
                        inactiveColor: Colors.grey[300],
                      ),
                    ),
                    SizedBox(
                      width: 50,
                      child: Text(
                        '${(_notificationVolume * 100).toInt()}%',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                        textAlign: TextAlign.end,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Feature Notifications
            _buildSection(
              title: 'Feature Notifications',
              children: [
                _buildSimpleToggle(
                  'Object Detection Alerts',
                  _objectDetectionAlerts,
                  (value) {
                    setState(() => _objectDetectionAlerts = value);
                    _showSnackBar(
                      'Object detection alerts ${value ? 'enabled' : 'disabled'}',
                    );
                  },
                ),
                _buildSimpleToggle('Navigation Updates', _navigationUpdates, (
                  value,
                ) {
                  setState(() => _navigationUpdates = value);
                  _showSnackBar(
                    'Navigation updates ${value ? 'enabled' : 'disabled'}',
                  );
                }),
                _buildSimpleToggle('Sound Notifications', _soundNotifications, (
                  value,
                ) {
                  setState(() => _soundNotifications = value);
                  _showSnackBar(
                    'Sound notifications ${value ? 'enabled' : 'disabled'}',
                  );
                }),
                _buildSimpleToggle('Video Relay Calls', _videoRelayCalls, (
                  value,
                ) {
                  setState(() => _videoRelayCalls = value);
                  _showSnackBar(
                    'Video relay calls ${value ? 'enabled' : 'disabled'}',
                  );
                }, isLast: true),
              ],
            ),
            const SizedBox(height: 24),

            // Save button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _saveSettings,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF4461F2),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
                child: const Text(
                  'Save Settings',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSection({
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }

  Widget _buildNotificationOption({
    required IconData icon,
    required String title,
    required String description,
    required bool value,
    required ValueChanged<bool> onChanged,
    required Color color,
    bool isLast = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border:
            isLast
                ? null
                : Border(bottom: BorderSide(color: Colors.grey[200]!)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeColor: const Color(0xFF4461F2),
          ),
        ],
      ),
    );
  }

  Widget _buildSimpleToggle(
    String title,
    bool value,
    ValueChanged<bool> onChanged, {
    bool isLast = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border:
            isLast
                ? null
                : Border(bottom: BorderSide(color: Colors.grey[200]!)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeColor: const Color(0xFF4461F2),
          ),
        ],
      ),
    );
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }

  void _saveSettings() {
    // Here you would typically save settings to SharedPreferences or a database
    // For now, we'll just show a confirmation
    _showSnackBar('Settings saved successfully');

    // You can add your save logic here:
    // await SharedPreferences.getInstance().then((prefs) {
    //   prefs.setBool('pushNotifications', _pushNotifications);
    //   prefs.setBool('soundAlerts', _soundAlerts);
    //   // etc...
    // });
  }
}
