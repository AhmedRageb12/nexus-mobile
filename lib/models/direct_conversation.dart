import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:nexus/models/nexus_user.dart';

class DirectConversation {
  const DirectConversation({
    required this.id,
    required this.otherUser,
    required this.lastMessage,
    required this.updatedAt,
  });

  final String id;
  final NexusUser otherUser;
  final String lastMessage;
  final DateTime? updatedAt;

  factory DirectConversation.fromDocuments(
    DocumentSnapshot<Map<String, dynamic>> conversation,
    DocumentSnapshot<Map<String, dynamic>> otherProfile,
  ) {
    final data = conversation.data() ?? const <String, dynamic>{};
    return DirectConversation(
      id: conversation.id,
      otherUser: NexusUser.fromDocument(otherProfile),
      lastMessage: data['lastMessage'] as String? ?? '',
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate(),
    );
  }
}
