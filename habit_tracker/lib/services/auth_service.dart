import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:habit_tracker/exceptions/auth_exception.dart';
import 'package:habit_tracker/firebase_config.dart';
import 'package:habit_tracker/models/user.dart';

const String _googleWebClientId = String.fromEnvironment(
  'GOOGLE_WEB_CLIENT_ID',
);

String authErrorMessage(FirebaseAuthException error) {
  switch (error.code) {
    case 'invalid-email':
      return 'Please enter a valid email address.';
    case 'user-disabled':
      return 'This account has been disabled.';
    case 'user-not-found':
    case 'wrong-password':
    case 'invalid-credential':
      return 'Incorrect email or password.';
    case 'email-already-in-use':
      return 'An account already exists for that email.';
    case 'weak-password':
      return 'Password must be at least 6 characters.';
    case 'operation-not-allowed':
      return 'This sign-in method is not enabled in Firebase.';
    case 'network-request-failed':
      return 'Network error. Check your connection and try again.';
    case 'popup-closed-by-user':
    case 'cancelled-popup-request':
      return 'Sign-in was cancelled.';
    case 'account-exists-with-different-credential':
      return 'An account already exists with a different sign-in method.';
    default:
      return 'Authentication failed. Please try again.';
  }
}

class AuthService extends ChangeNotifier {
  AuthService({
    FirebaseAuth? auth,
    FirebaseFirestore? db,
    GoogleSignIn? googleSignIn,
  }) : _auth = auth ?? FirebaseAuth.instance,
       _db = db ?? FirebaseFirestore.instance,
       _googleSignIn = googleSignIn ?? _createGoogleSignIn();

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;
  final GoogleSignIn _googleSignIn;

  static GoogleSignIn _createGoogleSignIn() {
    final webClientId = _googleWebClientId.trim();
    if (kIsWeb && webClientId.isNotEmpty) {
      return GoogleSignIn(clientId: webClientId);
    }
    return GoogleSignIn();
  }

  /// Web builds need GOOGLE_WEB_CLIENT_ID for Google sign-in; native builds
  /// use the platform configuration files instead.
  bool get isGoogleSignInConfigured =>
      googleSignInConfigError(isWeb: kIsWeb, webClientId: _googleWebClientId) ==
      null;

  User? get currentUser => _auth.currentUser;

  // Check if user is logged in
  Future<bool> isUserLoggedIn() async {
    return _auth.currentUser != null;
  }

  // Sign up with email and password
  Future<UserModel> signUp(
    String email,
    String password,
    String displayName,
  ) async {
    final normalizedEmail = email.trim();
    final normalizedName = displayName.trim();
    User? createdUser;
    try {
      final result = await _auth.createUserWithEmailAndPassword(
        email: normalizedEmail,
        password: password,
      );
      final user = result.user;
      if (user == null) {
        throw const AuthException('Could not create your account. Try again.');
      }
      createdUser = user;

      await user.updateDisplayName(normalizedName);

      final newUser = UserModel(
        id: user.uid,
        email: normalizedEmail,
        displayName: normalizedName,
      );
      await _db.collection('users').doc(user.uid).set(newUser.toMap());

      notifyListeners();
      return newUser;
    } on FirebaseAuthException catch (e) {
      await _rollbackCreatedUser(createdUser);
      if (kDebugMode) {
        debugPrint('Error signing up: ${e.code}');
      }
      throw AuthException(authErrorMessage(e));
    } on AuthException {
      await _rollbackCreatedUser(createdUser);
      rethrow;
    } catch (e) {
      await _rollbackCreatedUser(createdUser);
      if (kDebugMode) {
        debugPrint('Error signing up: $e');
      }
      throw const AuthException('Could not create your account. Try again.');
    }
  }

  /// Best-effort cleanup so a failed profile write does not leave an orphaned
  /// Firebase Auth account that blocks the user from retrying sign-up.
  Future<void> _rollbackCreatedUser(User? user) async {
    if (user == null) {
      return;
    }
    try {
      await user.delete();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error rolling back account creation: $e');
      }
    }
  }

  // Sign in with email and password
  Future<UserModel> signIn(String email, String password) async {
    try {
      final result = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = result.user;
      if (user == null) {
        throw const AuthException('Incorrect email or password.');
      }
      final userData = await _loadOrCreateUser(user, notify: true);
      return userData;
    } on FirebaseAuthException catch (e) {
      if (kDebugMode) {
        debugPrint('Error signing in: ${e.code}');
      }
      throw AuthException(authErrorMessage(e));
    } on AuthException {
      rethrow;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error signing in: $e');
      }
      throw const AuthException('Sign in failed. Please try again.');
    }
  }

  // Sign in with Google. Returns null when the user cancels the flow.
  Future<UserModel?> signInWithGoogle() async {
    final configError = googleSignInConfigError(
      isWeb: kIsWeb,
      webClientId: _googleWebClientId,
    );
    if (configError != null) {
      throw AuthException(configError);
    }
    try {
      final googleUser = await _googleSignIn.signIn();
      if (googleUser == null) {
        return null;
      }

      final googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final result = await _auth.signInWithCredential(credential);
      final user = result.user;
      if (user == null) {
        throw const AuthException('Google sign-in failed. Please try again.');
      }
      final userData = await _loadOrCreateUser(user, notify: true);
      return userData;
    } on FirebaseAuthException catch (e) {
      if (kDebugMode) {
        debugPrint('Error signing in with Google: ${e.code}');
      }
      throw AuthException(authErrorMessage(e));
    } on AuthException {
      rethrow;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error signing in with Google: $e');
      }
      throw const AuthException('Google sign-in failed. Please try again.');
    }
  }

  Future<UserModel> _loadOrCreateUser(User user, {required bool notify}) async {
    final docRef = _db.collection('users').doc(user.uid);
    final doc = await docRef.get();
    final data = doc.data();
    if (data != null) {
      final userData = UserModel.fromMap(
        Map<String, dynamic>.from(data)..['id'] = user.uid,
      );
      if (notify) {
        notifyListeners();
      }
      return userData;
    }

    final email = user.email ?? '';
    final fallbackName = email.contains('@') ? email.split('@').first : 'User';
    final rawName = (user.displayName ?? '').trim();
    final displayName = rawName.isNotEmpty ? rawName : fallbackName;

    final newUser = UserModel(
      id: user.uid,
      email: email,
      displayName: displayName,
    );
    await docRef.set(newUser.toMap());
    if (notify) {
      notifyListeners();
    }
    return newUser;
  }

  // Sign out
  Future<void> signOut() async {
    try {
      await _googleSignIn.signOut();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error signing out of Google: $e');
      }
    }
    await _auth.signOut();
    notifyListeners();
  }

  // Get current user data. Returns null only when signed out; Firestore errors
  // are rethrown so callers can offer a retry instead of silently failing.
  Future<UserModel?> getCurrentUserData() async {
    final user = _auth.currentUser;
    if (user == null) {
      return null;
    }
    try {
      return await _loadOrCreateUser(user, notify: false);
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error getting user data: $e');
      }
      rethrow;
    }
  }

  // Update user data
  Future<void> updateUserData(UserModel userData) async {
    try {
      await _db
          .collection('users')
          .doc(userData.id)
          .set(userData.toMap(), SetOptions(merge: true));
      notifyListeners();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error updating user data: $e');
      }
      rethrow;
    }
  }

  // Update user points by a delta
  Future<void> updatePoints(int points) async {
    final user = _auth.currentUser;
    if (user == null) {
      return;
    }
    try {
      await _db.collection('users').doc(user.uid).update({
        'points': FieldValue.increment(points),
      });
      notifyListeners();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error updating points: $e');
      }
      rethrow;
    }
  }

  // Update premium status. This is a demo toggle, not a payment integration.
  Future<void> updatePremiumStatus(bool isPremium) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AuthException('You need to be signed in to upgrade.');
    }
    try {
      await _db.collection('users').doc(user.uid).update({
        'isPremium': isPremium,
        'maxHabits': isPremium ? 10 : 3,
      });
      notifyListeners();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error updating premium status: $e');
      }
      rethrow;
    }
  }
}
