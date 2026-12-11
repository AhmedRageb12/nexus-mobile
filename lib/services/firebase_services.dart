import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:nexus/utils/username.dart';

class UsernameAlreadyTaken implements Exception {
  const UsernameAlreadyTaken();
}

class AuthService {
  AuthService(this.enabled);
  final bool enabled;
  static bool _googleInitialized = false;

  Stream<User?> get authChanges =>
      enabled ? FirebaseAuth.instance.authStateChanges() : Stream.value(null);

  Future<UserCredential> signIn(String email, String password) async {
    final credential = await FirebaseAuth.instance.signInWithEmailAndPassword(
      email: email,
      password: password,
    );
    await _saveProfile(credential.user);
    return credential;
  }

  Future<UserCredential> createAccount(
    String email,
    String password,
    String username,
  ) async {
    final normalizedUsername = normalizeUsername(username);
    if (!isValidUsername(normalizedUsername)) {
      throw const FormatException(
        'Use 3–20 characters: lowercase letters, numbers, and underscores; start with a letter.',
      );
    }
    final credential = await FirebaseAuth.instance
        .createUserWithEmailAndPassword(email: email, password: password);
    try {
      await _saveProfile(
        credential.user,
        requestedUsername: normalizedUsername,
      );
    } catch (error) {
      try {
        await credential.user?.delete();
      } catch (cleanupError) {
        debugPrint('Could not remove the incomplete account: $cleanupError');
      }
      rethrow;
    }
    return credential;
  }

  Future<UserCredential?> signInWithGoogle() async {
    if (!enabled) {
      throw StateError('Connect Firebase to enable Google sign-in.');
    }
    if (!_googleInitialized) {
      await GoogleSignIn.instance.initialize();
      _googleInitialized = true;
    }
    final googleUser = await GoogleSignIn.instance.authenticate();
    final authentication = googleUser.authentication;
    final credential = GoogleAuthProvider.credential(
      idToken: authentication.idToken,
    );
    final result = await FirebaseAuth.instance.signInWithCredential(credential);
    await _saveProfile(result.user);
    return result;
  }

  Future<void> _saveProfile(User? user, {String? requestedUsername}) async {
    if (user == null) throw StateError('Authentication returned no user.');
    final firestore = FirebaseFirestore.instance;
    final profile = firestore.collection('users').doc(user.uid);
    await firestore.runTransaction((transaction) async {
      final existing = await transaction.get(profile);
      final existingData = existing.data() ?? const <String, dynamic>{};
      final savedUsername = existingData['usernameLower'] as String?;
      final username =
          requestedUsername ??
          (savedUsername != null && isValidUsername(savedUsername)
              ? savedUsername
              : _suggestUsername(user));
      final claim = firestore.collection('usernames').doc(username);
      final existingClaim = await transaction.get(claim);
      final claimedBy = existingClaim.data()?['uid'] as String?;
      if (existingClaim.exists && claimedBy != user.uid) {
        throw const UsernameAlreadyTaken();
      }

      final displayName =
          requestedUsername ??
          (existingData['displayName'] as String?) ??
          user.displayName ??
          username;
      final values = <String, Object?>{
        'username': username,
        'usernameLower': username,
        'displayName': displayName,
        'photoUrl': user.photoURL ?? existingData['photoUrl'] as String? ?? '',
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (!existing.exists) {
        values['createdAt'] = FieldValue.serverTimestamp();
      }
      transaction.set(claim, {
        'uid': user.uid,
        if (!existingClaim.exists) 'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      transaction.set(profile, values, SetOptions(merge: true));
    });
  }

  String _suggestUsername(User user) {
    final source = user.displayName ?? user.email?.split('@').first ?? 'member';
    var stem = source.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
    stem = stem.replaceAll(RegExp(r'^_+|_+$'), '');
    if (stem.isEmpty || !RegExp(r'^[a-z]').hasMatch(stem)) {
      stem = 'user_$stem';
    }
    if (stem.length > 12) stem = stem.substring(0, 12);
    final suffix = user.uid.substring(
      0,
      user.uid.length < 6 ? user.uid.length : 6,
    );
    final candidate = '${stem}_$suffix';
    return isValidUsername(candidate) ? candidate : 'member_$suffix';
  }

  Future<void> signOut() async {
    if (enabled) await FirebaseAuth.instance.signOut();
  }
}

class CallService {
  String conversationId(String firstUserId, String secondUserId) =>
      ([firstUserId, secondUserId]..sort()).join('_');

  Future<String> createCall({
    required String callerId,
    required String callerName,
    required String callerPhotoUrl,
    required String recipientId,
    required String conversationId,
    required bool video,
  }) async {
    final call = FirebaseFirestore.instance.collection('calls').doc();
    await call.set({
      'callerId': callerId,
      'callerName': callerName,
      'callerPhotoUrl': callerPhotoUrl,
      'recipientId': recipientId,
      'members': [callerId, recipientId],
      'conversationId': conversationId,
      'channelId': call.id,
      'callType': video ? 'video' : 'audio',
      'status': 'ringing',
      'mutedBy': {callerId: false, recipientId: false},
      'createdAt': FieldValue.serverTimestamp(),
    });
    return call.id;
  }

  Future<DocumentSnapshot<Map<String, dynamic>>> getCall(String callId) =>
      FirebaseFirestore.instance.collection('calls').doc(callId).get();

  Future<void> updateStatus(String callId, String status) async {
    await FirebaseFirestore.instance.collection('calls').doc(callId).update({
      'status': status,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> setMuted({
    required String callId,
    required String userId,
    required bool muted,
  }) async {
    await FirebaseFirestore.instance.collection('calls').doc(callId).update({
      'mutedBy.$userId': muted,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
