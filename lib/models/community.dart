import 'package:cloud_firestore/cloud_firestore.dart';

class Community {
  const Community({
    required this.id,
    required this.name,
    required this.description,
    required this.ownerId,
    required this.visibility,
    this.role,
  });

  final String id;
  final String name;
  final String description;
  final String ownerId;
  final String visibility;
  final String? role;

  bool get isPrivate => visibility == 'invite';

  factory Community.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> document, {
    String? role,
  }) {
    final data = document.data() ?? const <String, dynamic>{};
    return Community(
      id: document.id,
      name: data['name'] as String? ?? '',
      description: data['description'] as String? ?? '',
      ownerId: data['ownerId'] as String? ?? '',
      visibility: data['visibility'] as String? ?? 'public',
      role: role,
    );
  }
}

class CommunityChannel {
  const CommunityChannel({
    required this.id,
    required this.name,
    required this.description,
  });

  final String id;
  final String name;
  final String description;

  factory CommunityChannel.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data() ?? const <String, dynamic>{};
    return CommunityChannel(
      id: document.id,
      name: data['name'] as String? ?? '',
      description: data['description'] as String? ?? '',
    );
  }
}
