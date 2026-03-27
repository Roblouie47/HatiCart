import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../core/services/firebase_bootstrap_service.dart';
import '../domain/auth_models.dart';

class AuthRepository {
  AuthRepository(this._bootstrapService);

  final FirebaseBootstrapService _bootstrapService;

  FirebaseAuth get _auth => FirebaseAuth.instance;
  FirebaseFirestore get _firestore => FirebaseFirestore.instance;

  Stream<AuthSession> watchSession() async* {
    final bootstrap = await _bootstrapService.initialize();
    if (!bootstrap.isConfigured) {
      yield AuthSession(
        availability: AuthAvailability.setupRequired,
        isAuthenticated: false,
        message: bootstrap.message,
      );
      return;
    }
    if (!bootstrap.isReady) {
      yield AuthSession(
        availability: AuthAvailability.unsupported,
        isAuthenticated: false,
        message: bootstrap.message,
      );
      return;
    }

    yield* _auth.authStateChanges().asyncExpand((user) {
      if (user == null) {
        return Stream.value(const AuthSession.readySignedOut());
      }

      return Stream.fromFuture(_upsertUserProfile(user)).asyncExpand((_) {
        return _firestore.collection('users').doc(user.uid).snapshots().map((
          snapshot,
        ) {
          final data = snapshot.data() ?? <String, dynamic>{};
          final createdAt = _asDateTime(data['createdAt']) ?? DateTime.now();
          final updatedAt =
              _asDateTime(data['updatedAt']) ??
              _asDateTime(data['createdAt']) ??
              DateTime.now();

          return AuthSession(
            availability: AuthAvailability.ready,
            isAuthenticated: true,
            message: 'Signed in',
            profile: OnlineUserProfile(
              uid: user.uid,
              email: data['email'] as String? ?? user.email ?? '',
              displayName:
                  data['displayName'] as String? ??
                  user.displayName ??
                  user.email?.split('@').first ??
                  'HatiCart user',
              createdAt: createdAt,
              updatedAt: updatedAt,
              photoUrl: data['photoUrl'] as String?,
            ),
          );
        });
      });
    });
  }

  Future<void> signUp({
    required String email,
    required String password,
    required String displayName,
  }) async {
    await _ensureReady();
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      await credential.user?.updateDisplayName(displayName.trim());
      await _upsertUserProfile(
        credential.user,
        displayNameOverride: displayName.trim(),
      );
    } on FirebaseAuthException catch (error) {
      throw StateError(_messageForAuthError(error));
    }
  }

  Future<void> signIn({
    required String email,
    required String password,
  }) async {
    await _ensureReady();
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      await _upsertUserProfile(credential.user);
    } on FirebaseAuthException catch (error) {
      throw StateError(_messageForAuthError(error));
    }
  }

  Future<void> sendPasswordReset(String email) async {
    await _ensureReady();
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (error) {
      throw StateError(_messageForAuthError(error));
    }
  }

  Future<void> signOut() async {
    await _ensureReady();
    await _auth.signOut();
  }

  Future<OnlineUserProfile?> currentProfile() async {
    await _ensureReady();
    final user = _auth.currentUser;
    if (user == null) {
      return null;
    }
    final snapshot = await _firestore.collection('users').doc(user.uid).get();
    final data = snapshot.data() ?? <String, dynamic>{};
    return OnlineUserProfile(
      uid: user.uid,
      email: data['email'] as String? ?? user.email ?? '',
      displayName:
          data['displayName'] as String? ??
          user.displayName ??
          user.email?.split('@').first ??
          'HatiCart user',
      createdAt: _asDateTime(data['createdAt']) ?? DateTime.now(),
      updatedAt: _asDateTime(data['updatedAt']) ?? DateTime.now(),
      photoUrl: data['photoUrl'] as String?,
    );
  }

  Future<void> _ensureReady() async {
    final state = await _bootstrapService.initialize();
    if (!state.isReady) {
      throw StateError(state.message);
    }
  }

  Future<void> _upsertUserProfile(
    User? user, {
    String? displayNameOverride,
  }) async {
    if (user == null) {
      return;
    }

    final profileRef = _firestore.collection('users').doc(user.uid);
    final existing = await profileRef.get();
    final now = Timestamp.now();
    final resolvedName =
        displayNameOverride?.trim().isNotEmpty == true
            ? displayNameOverride!.trim()
            : user.displayName?.trim().isNotEmpty == true
            ? user.displayName!.trim()
            : user.email?.split('@').first ??
              'HatiCart user';

    await profileRef.set({
      'uid': user.uid,
      'email': user.email ?? '',
      'displayName': resolvedName,
      'photoUrl': user.photoURL,
      'createdAt': existing.data()?['createdAt'] ?? now,
      'updatedAt': now,
    }, SetOptions(merge: true));
  }

  DateTime? _asDateTime(Object? value) {
    if (value is Timestamp) {
      return value.toDate();
    }
    if (value is DateTime) {
      return value;
    }
    return null;
  }

  String _messageForAuthError(FirebaseAuthException error) {
    switch (error.code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return 'Your email or password is incorrect.';
      case 'email-already-in-use':
        return 'That email is already connected to another account.';
      case 'weak-password':
        return 'Use a stronger password with at least 6 characters.';
      case 'invalid-email':
        return 'Enter a valid email address.';
      case 'network-request-failed':
        return 'No internet connection. Try again when you are online.';
      default:
        return error.message ?? 'Authentication failed. Please try again.';
    }
  }
}
