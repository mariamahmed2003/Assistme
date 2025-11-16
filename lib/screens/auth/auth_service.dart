import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // ✅ Sign in user with email & password
  Future<String> signIn(String email, String password) async {
    try {
      await _auth.signInWithEmailAndPassword(email: email, password: password);
      return "Login successful!";
    } on FirebaseAuthException catch (e) {
      // Handle Firebase-specific errors
      switch (e.code) {
        case 'user-not-found':
          return "No user found with this email.";
        case 'wrong-password':
          return "Incorrect password.";
        case 'invalid-email':
          return "Invalid email format.";
        default:
          return "Error: ${e.message}";
      }
    } catch (e) {
      return "Unexpected error: $e";
    }
  }

  // ✅ Sign up new user (optional for signup screen)
  Future<String> signUp(String email, String password, String name) async {
    try {
      await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      return "Account created successfully!";
    } on FirebaseAuthException catch (e) {
      return "Error: ${e.message}";
    } catch (e) {
      return "Error: $e";
    }
  }

  // ✅ Optional: Sign out
  Future<void> signOut() async {
    await _auth.signOut();
  }
}
