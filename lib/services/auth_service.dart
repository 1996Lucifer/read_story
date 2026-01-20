import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

/// Service to handle Firebase Authentication with Google Sign-In
class AuthService {
  // Singleton pattern
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;
  AuthService._internal();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();

  /// Get current user
  User? get currentUser => _auth.currentUser;

  /// Check if user is logged in
  bool get isLoggedIn => _auth.currentUser != null;

  /// Stream of auth state changes
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  /// Sign in with Google
  Future<UserCredential?> signInWithGoogle() async {
    try {
      // Trigger the authentication flow
      final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();

      if (googleUser == null) {
        // User cancelled the sign-in
        return null;
      }

      // Obtain the auth details from the request
      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;

      // Create a new credential
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      // Sign in to Firebase with the credential
      final userCredential = await _auth.signInWithCredential(credential);

      print('✅ Signed in as: ${userCredential.user?.displayName}');
      return userCredential;
    } catch (e) {
      print('❌ Google Sign-In error: $e');
      rethrow;
    }
  }

  /// Sign out
  Future<void> signOut() async {
    try {
      await Future.wait([
        _auth.signOut(),
        _googleSignIn.signOut(),
      ]);
      print('✅ Signed out successfully');
    } catch (e) {
      print('❌ Sign out error: $e');
      rethrow;
    }
  }

  /// Get user display name
  String? get displayName => _auth.currentUser?.displayName;

  /// Get user email
  String? get email => _auth.currentUser?.email;

  /// Get user photo URL
  String? get photoUrl => _auth.currentUser?.photoURL;

  /// Get user ID
  String? get uid => _auth.currentUser?.uid;

  /// Delete user account permanently
  /// This deletes the Firebase Auth account
  /// Note: User may need to re-authenticate if the sign-in is old
  Future<void> deleteAccount() async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        throw Exception('No user logged in');
      }

      // Sign out from Google first
      await _googleSignIn.signOut();

      // Delete the Firebase Auth account
      await user.delete();

      print('✅ Account deleted successfully');
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        // User needs to re-authenticate
        print('⚠️ Requires recent login - re-authenticating...');
        // Try to re-authenticate with Google
        final googleUser = await _googleSignIn.signIn();
        if (googleUser != null) {
          final googleAuth = await googleUser.authentication;
          final credential = GoogleAuthProvider.credential(
            accessToken: googleAuth.accessToken,
            idToken: googleAuth.idToken,
          );
          await _auth.currentUser?.reauthenticateWithCredential(credential);
          await _auth.currentUser?.delete();
          await _googleSignIn.signOut();
          print('✅ Account deleted after re-authentication');
        } else {
          rethrow;
        }
      } else {
        rethrow;
      }
    } catch (e) {
      print('❌ Delete account error: $e');
      rethrow;
    }
  }
}
