import 'package:cloud_firestore/cloud_firestore.dart';

class CommunityMessage {
  const CommunityMessage({
    required this.id,
    required this.senderId,
    required this.senderUsername,
    required this.text,
    required this.sentAt,
    this.imageUrl,
    this.readBy = const [],
    this.deliveredTo = const [],
    this.editedAt,
  });

  final String id;
  final String senderId;
  final String senderUsername;
  final String text;
  final DateTime sentAt;
  final String? imageUrl;
  final List<String> readBy;
  final List<String> deliveredTo;
  final DateTime? editedAt;

  factory CommunityMessage.fromDocument(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data() ?? const <String, dynamic>{};
    return CommunityMessage(
      id: document.id,
      senderId: data['senderId'] as String? ?? '',
      senderUsername: data['senderUsername'] as String? ?? '',
      text: data['text'] as String? ?? '',
      sentAt: (data['sentAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      imageUrl: data['imageUrl'] as String?,
      readBy: List<String>.from(data['readBy'] as List? ?? const []),
      deliveredTo: List<String>.from(data['deliveredTo'] as List? ?? const []),
      editedAt: (data['editedAt'] as Timestamp?)?.toDate(),
    );
  }
}
