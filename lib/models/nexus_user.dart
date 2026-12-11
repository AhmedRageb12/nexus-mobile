import 'package:cloud_firestore/cloud_firestore.dart';

class NexusUser {
  const NexusUser({
    required this.id,
    required this.username,
    required this.displayName,
    required this.photoUrl,
  });

  final String id;
  final String username;
  final String displayName;
  final String photoUrl;

  factory NexusUser.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data() ?? const <String, dynamic>{};
    return NexusUser(
      id: document.id,
      username: data['username'] as String? ?? '',
      displayName: data['displayName'] as String? ?? '',
      photoUrl: data['photoUrl'] as String? ?? '',
    );
  }
}
