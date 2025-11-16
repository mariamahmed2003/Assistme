import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ProfileInformationScreen extends StatefulWidget {
  final Map<String, dynamic>? signupData; // Data passed from signup

  const ProfileInformationScreen({Key? key, this.signupData}) : super(key: key);

  @override
  State<ProfileInformationScreen> createState() =>
      _ProfileInformationScreenState();
}

class _ProfileInformationScreenState extends State<ProfileInformationScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _emailController = TextEditingController();

  String _selectedGender = '';
  DateTime? _dateOfBirth;
  bool _isEditing = false;
  bool _isLoading = true;
  String? _photoURL;
  User? _currentUser;

  @override
  void initState() {
    super.initState();
    _initializeProfile();
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  /// Load data from signup first, then Firestore (if available)
  Future<void> _initializeProfile() async {
    setState(() => _isLoading = true);
    _currentUser = _auth.currentUser;

    if (_currentUser == null) {
      setState(() => _isLoading = false);
      return;
    }

    // Get the photo URL from Firebase Auth (important for Google Sign-In)
    _photoURL = _currentUser!.photoURL;

    // Step 1: Check if we have signup data to save
    if (widget.signupData != null && widget.signupData!.isNotEmpty) {
      print('📝 Processing signup data...');

      // Fill controllers with signup data
      _firstNameController.text = widget.signupData!['firstName'] ?? '';
      _lastNameController.text = widget.signupData!['lastName'] ?? '';
      _emailController.text =
          widget.signupData!['email'] ?? _currentUser!.email ?? '';
      _selectedGender = widget.signupData!['gender'] ?? '';

      if (widget.signupData!['dob'] != null) {
        if (widget.signupData!['dob'] is String) {
          _dateOfBirth = DateTime.tryParse(widget.signupData!['dob']);
        } else if (widget.signupData!['dob'] is DateTime) {
          _dateOfBirth = widget.signupData!['dob'];
        }
      }

      print('👤 First Name: ${_firstNameController.text}');
      print('👤 Last Name: ${_lastNameController.text}');
      print('⚧ Gender: $_selectedGender');
      print('📅 DOB: $_dateOfBirth');

      // Save signup data to Firestore
      try {
        await _firestore.collection('users').doc(_currentUser!.uid).set({
          'firstName': _firstNameController.text.trim(),
          'lastName': _lastNameController.text.trim(),
          'email': _emailController.text.trim(),
          'gender': _selectedGender,
          'dob': _dateOfBirth?.toIso8601String(),
          'photoURL': _photoURL,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));

        print('✅ Signup data saved to Firestore successfully');
      } catch (e) {
        print('❌ Error saving signup data: $e');
      }
    } else {
      // Step 2: No signup data, load from Firestore
      print('📂 No signup data provided, loading from Firestore...');
      await _loadUserData();
    }

    setState(() => _isLoading = false);
  }

  Future<void> _loadUserData() async {
    if (_currentUser == null) return;

    try {
      final userDoc =
          await _firestore.collection('users').doc(_currentUser!.uid).get();

      if (userDoc.exists) {
        final data = userDoc.data()!;
        print('✅ User document found in Firestore');

        setState(() {
          _firstNameController.text = data['firstName'] ?? '';
          _lastNameController.text = data['lastName'] ?? '';
          _emailController.text = data['email'] ?? _currentUser!.email ?? '';
          _selectedGender = data['gender'] ?? '';
          _photoURL = data['photoURL'] ?? _currentUser!.photoURL;

          if (data['dob'] != null && data['dob'] is String) {
            _dateOfBirth = DateTime.tryParse(data['dob']);
          }
        });

        print('📋 Loaded - First Name: ${_firstNameController.text}');
        print('📋 Loaded - Last Name: ${_lastNameController.text}');
        print('📋 Loaded - Gender: $_selectedGender');
        print('📋 Loaded - DOB: $_dateOfBirth');
        print('✅ User data loaded from Firestore successfully');
      } else {
        // No Firestore data exists yet, use FirebaseAuth data and save it
        print(
          '⚠️ No Firestore document found, creating from Firebase Auth data',
        );

        setState(() {
          _emailController.text = _currentUser!.email ?? '';
          _photoURL = _currentUser!.photoURL;

          // Try to extract name from display name (for Google Sign-In)
          if (_currentUser!.displayName != null) {
            final nameParts = _currentUser!.displayName!.split(' ');
            if (nameParts.isNotEmpty) {
              _firstNameController.text = nameParts.first;
              if (nameParts.length > 1) {
                _lastNameController.text = nameParts.sublist(1).join(' ');
              }
            }
          }
        });

        // Save the extracted data to Firestore
        try {
          await _firestore.collection('users').doc(_currentUser!.uid).set({
            'firstName': _firstNameController.text.trim(),
            'lastName': _lastNameController.text.trim(),
            'email': _emailController.text.trim(),
            'gender': _selectedGender,
            'dob': _dateOfBirth?.toIso8601String(),
            'photoURL': _photoURL,
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));

          print('✅ Created new Firestore document from Auth data');
        } catch (e) {
          print('❌ Error creating Firestore document: $e');
        }
      }
    } catch (e) {
      print('❌ Error loading user data: $e');
      // Fallback to Firebase Auth data
      setState(() {
        _emailController.text = _currentUser!.email ?? '';
        _photoURL = _currentUser!.photoURL;

        // Extract name from display name
        if (_currentUser!.displayName != null) {
          final nameParts = _currentUser!.displayName!.split(' ');
          if (nameParts.isNotEmpty) {
            _firstNameController.text = nameParts.first;
            if (nameParts.length > 1) {
              _lastNameController.text = nameParts.sublist(1).join(' ');
            }
          }
        }
      });
    }
  }

  Future<void> _saveUserData() async {
    if (_currentUser == null) return;

    // Validation
    if (_firstNameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('First name is required')));
      return;
    }

    if (_lastNameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Last name is required')));
      return;
    }

    try {
      await _firestore.collection('users').doc(_currentUser!.uid).set({
        'firstName': _firstNameController.text.trim(),
        'lastName': _lastNameController.text.trim(),
        'gender': _selectedGender,
        'dob': _dateOfBirth?.toIso8601String(),
        'email': _emailController.text.trim(),
        'photoURL': _photoURL,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile updated successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }
      print('✅ Profile updated successfully');
    } catch (e) {
      print('❌ Error saving profile: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error updating profile: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _logout() async {
    try {
      await _auth.signOut();
      if (mounted) {
        Navigator.of(
          context,
        ).pushNamedAndRemoveUntil('/signin', (route) => false);
      }
    } catch (e) {
      print('❌ Error during logout: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      appBar: AppBar(
        title: const Text('Profile Information'),
        backgroundColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.red),
            onPressed: _logout,
            tooltip: 'Logout',
          ),
          TextButton(
            onPressed: () async {
              if (_isEditing) {
                await _saveUserData();
              }
              setState(() => _isEditing = !_isEditing);
            },
            child: Text(
              _isEditing ? 'Save' : 'Edit',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      body:
          _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _currentUser == null
              ? const Center(child: Text('No user logged in'))
              : SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _buildProfilePhoto(),
                    const SizedBox(height: 24),
                    _buildInfoCard(
                      'Personal Information',
                      Column(
                        children: [
                          _buildTextField(
                            'First Name *',
                            _firstNameController,
                            Icons.person_outline,
                            enabled: _isEditing,
                          ),
                          const SizedBox(height: 16),
                          _buildTextField(
                            'Last Name *',
                            _lastNameController,
                            Icons.person_outline,
                            enabled: _isEditing,
                          ),
                          const SizedBox(height: 16),
                          _buildGenderDropdown(),
                          const SizedBox(height: 16),
                          _buildDateField(),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    _buildInfoCard(
                      'Contact Information',
                      Column(
                        children: [
                          _buildTextField(
                            'Email Address *',
                            _emailController,
                            Icons.email_outlined,
                            enabled: false,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
    );
  }

  Widget _buildProfilePhoto() {
    String firstLetter =
        _firstNameController.text.isNotEmpty
            ? _firstNameController.text[0].toUpperCase()
            : (_currentUser?.email?.isNotEmpty == true
                ? _currentUser!.email![0].toUpperCase()
                : '?');

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10),
        ],
      ),
      child: Column(
        children: [
          Stack(
            children: [
              Container(
                width: 100,
                height: 100,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.blueAccent.shade100,
                  image:
                      _photoURL != null && _photoURL!.isNotEmpty
                          ? DecorationImage(
                            image: NetworkImage(_photoURL!),
                            fit: BoxFit.cover,
                            onError: (exception, stackTrace) {
                              print(
                                '❌ Error loading profile photo: $exception',
                              );
                            },
                          )
                          : null,
                ),
                child:
                    _photoURL == null || _photoURL!.isEmpty
                        ? Center(
                          child: Text(
                            firstLetter,
                            style: const TextStyle(
                              fontSize: 40,
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        )
                        : null,
              ),
              if (_isEditing)
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: Colors.blue,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.camera_alt,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '${_firstNameController.text} ${_lastNameController.text}',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            _emailController.text,
            style: const TextStyle(fontSize: 14, color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard(String title, Widget child) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 20),
          child,
        ],
      ),
    );
  }

  Widget _buildTextField(
    String label,
    TextEditingController controller,
    IconData icon, {
    bool enabled = true,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          enabled: enabled,
          decoration: InputDecoration(
            prefixIcon: Icon(icon, color: Colors.grey),
            filled: true,
            fillColor: enabled ? Colors.grey[50] : Colors.grey[100],
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGenderDropdown() {
    final genderOptions = ['Male', 'Female', 'Other'];
    final currentGender =
        genderOptions.contains(_selectedGender) ? _selectedGender : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Gender',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: _isEditing ? Colors.grey[50] : Colors.grey[100],
            borderRadius: BorderRadius.circular(12),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: currentGender,
              hint: const Text('Select Gender'),
              isExpanded: true,
              items:
                  genderOptions
                      .map(
                        (value) => DropdownMenuItem<String>(
                          value: value,
                          child: Text(value),
                        ),
                      )
                      .toList(),
              onChanged:
                  _isEditing
                      ? (newValue) =>
                          setState(() => _selectedGender = newValue!)
                      : null,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDateField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Date of Birth',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        InkWell(
          onTap:
              _isEditing
                  ? () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _dateOfBirth ?? DateTime(2000, 1, 1),
                      firstDate: DateTime(1900),
                      lastDate: DateTime.now(),
                    );
                    if (picked != null) {
                      setState(() => _dateOfBirth = picked);
                    }
                  }
                  : null,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _isEditing ? Colors.grey[50] : Colors.grey[100],
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                const Icon(Icons.calendar_today_outlined, color: Colors.grey),
                const SizedBox(width: 12),
                Text(
                  _dateOfBirth != null
                      ? '${_dateOfBirth!.month}/${_dateOfBirth!.day}/${_dateOfBirth!.year}'
                      : 'Select Date',
                  style: const TextStyle(fontSize: 16),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
