import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:nexus/models/community.dart';
import 'package:nexus/models/direct_conversation.dart';
import 'package:nexus/models/nexus_user.dart';
import 'package:nexus/utils/inline_image.dart';
import 'package:nexus/utils/username.dart';

class CommunityService {
  CommunityService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _communities =>
      _firestore.collection('communities');

  Stream<List<Community>> watchMyCommunities(String userId) => _firestore
      .collection('users')
      .doc(userId)
      .collection('communities')
      .snapshots()
      .asyncMap((memberships) async {
        final documents = await Future.wait(
          memberships.docs.map(
            (membership) async => (
              await _communities
                  .doc(membership.id)
                  .get()
                  .timeout(const Duration(seconds: 12)),
              membership.data()['role'] as String? ?? 'member',
            ),
          ),
        );
        final items = documents
            .where((entry) => entry.$1.exists)
            .map((entry) => Community.fromDocument(entry.$1, role: entry.$2))
            .toList();
        items.sort((first, second) => first.name.compareTo(second.name));
        return items;
      });

  Stream<List<Community>> watchPublicCommunities() => _communities
      .where('visibility', isEqualTo: 'public')
      .snapshots()
      .map((snapshot) {
        final items = snapshot.docs.map(Community.fromDocument).toList();
        items.sort((first, second) => first.name.compareTo(second.name));
        return items;
      });

  Future<String?> createCommunity({
    required String ownerId,
    required String name,
    required String description,
    required bool inviteOnly,
  }) async {
    final trimmedName = name.trim();
    final trimmedDescription = description.trim();
    if (trimmedName.isEmpty || trimmedName.length > 60) {
      throw ArgumentError('Community names must be 1–60 characters.');
    }
    if (trimmedDescription.length > 240) {
      throw ArgumentError('Descriptions must be 240 characters or fewer.');
    }

    final community = _communities.doc();
    final member = community.collection('members').doc(ownerId);
    final membership = _firestore
        .collection('users')
        .doc(ownerId)
        .collection('communities')
        .doc(community.id);
    final general = community.collection('channels').doc('general');
    final batch = _firestore.batch();
    String? inviteCode;

    batch.set(community, {
      'name': trimmedName,
      'description': trimmedDescription,
      'ownerId': ownerId,
      'visibility': inviteOnly ? 'invite' : 'public',
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.set(member, {
      'uid': ownerId,
      'role': 'owner',
      'joinedAt': FieldValue.serverTimestamp(),
    });
    batch.set(membership, {
      'uid': ownerId,
      'communityId': community.id,
      'role': 'owner',
      'joinedAt': FieldValue.serverTimestamp(),
    });
    batch.set(general, {
      'name': 'general',
      'description': 'General discussion',
      'createdAt': FieldValue.serverTimestamp(),
    });

    if (inviteOnly) {
      inviteCode = _generateInviteCode();
      batch.set(_firestore.collection('communityInvites').doc(inviteCode), {
        'communityId': community.id,
        'ownerId': ownerId,
        'name': trimmedName,
        'description': trimmedDescription,
        'visibility': 'invite',
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
    return inviteCode;
  }

  Future<void> joinPublicCommunity({
    required String communityId,
    required String userId,
  }) async {
    final community = await _communities.doc(communityId).get();
    if (!community.exists || community.data()?['visibility'] != 'public') {
      throw StateError('This community is not available to join publicly.');
    }
    await _addMembership(communityId: communityId, userId: userId);
  }

  Future<Community> joinByInvite({
    required String code,
    required String userId,
  }) async {
    final normalizedCode = code.trim().toUpperCase();
    final invite = await _firestore
        .collection('communityInvites')
        .doc(normalizedCode)
        .get();
    if (!invite.exists) throw StateError('That invite code is not valid.');

    final inviteData = invite.data()!;
    if (inviteData['visibility'] != 'invite') {
      throw StateError('That invite is no longer available.');
    }
    final communityId = inviteData['communityId'] as String?;
    if (communityId == null) throw StateError('That invite is incomplete.');
    await _addMembership(
      communityId: communityId,
      userId: userId,
      inviteCode: normalizedCode,
    );
    return Community(
      id: communityId,
      name: inviteData['name'] as String? ?? '',
      description: inviteData['description'] as String? ?? '',
      ownerId: inviteData['ownerId'] as String? ?? '',
      visibility: 'invite',
    );
  }

  Future<void> _addMembership({
    required String communityId,
    required String userId,
    String? inviteCode,
  }) async {
    final communityRef = _communities.doc(communityId);
    final memberRef = communityRef.collection('members').doc(userId);
    final membershipRef = _firestore
        .collection('users')
        .doc(userId)
        .collection('communities')
        .doc(communityId);
    await _firestore.runTransaction((transaction) async {
      final existingMembership = await transaction.get(memberRef);
      if (existingMembership.exists) return;
      if (inviteCode == null) {
        final community = await transaction.get(communityRef);
        if (!community.exists || community.data()?['visibility'] != 'public') {
          throw StateError('This community is not available to join publicly.');
        }
      }
      final values = <String, Object?>{
        'uid': userId,
        'role': 'member',
        'joinedAt': FieldValue.serverTimestamp(),
      };
      final indexValues = <String, Object?>{
        ...values,
        'communityId': communityId,
      };
      if (inviteCode != null) {
        values['inviteCode'] = inviteCode;
        indexValues['inviteCode'] = inviteCode;
      }
      transaction.set(memberRef, values);
      transaction.set(membershipRef, indexValues);
    });
  }

  Stream<List<CommunityChannel>> watchChannels(String communityId) =>
      _communities.doc(communityId).collection('channels').snapshots().map((
        snapshot,
      ) {
        final channels = snapshot.docs
            .map(CommunityChannel.fromDocument)
            .toList();
        channels.sort((first, second) => first.name.compareTo(second.name));
        return channels;
      });

  Stream<QuerySnapshot<Map<String, dynamic>>> watchChannelActivity(
    String communityId,
  ) => _communities.doc(communityId).collection('channels').snapshots();

  Stream<QuerySnapshot<Map<String, dynamic>>> watchCommunityMembers(
    String communityId,
  ) => _communities.doc(communityId).collection('members').snapshots();

  Future<String?> getUsername(String userId) async {
    final profile = await _firestore.collection('users').doc(userId).get();
    return profile.data()?['username'] as String?;
  }

  Future<void> setMemberRole({
    required String communityId,
    required String userId,
    required String role,
  }) async {
    if (role != 'member' && role != 'admin') {
      throw ArgumentError.value(role, 'role', 'Must be member or admin.');
    }
    final member = _communities
        .doc(communityId)
        .collection('members')
        .doc(userId);
    final membership = _firestore
        .collection('users')
        .doc(userId)
        .collection('communities')
        .doc(communityId);
    final batch = _firestore.batch();
    batch.update(member, {'role': role});
    batch.update(membership, {'role': role});
    await batch.commit();
  }

  Future<void> createChannel({
    required String communityId,
    required String userId,
    required String name,
    required String description,
  }) async {
    final channelName = name.trim().toLowerCase();
    if (!RegExp(r'^[a-z0-9][a-z0-9-]{0,31}$').hasMatch(channelName)) {
      throw ArgumentError(
        'Use 1–32 lowercase letters, numbers, or hyphens for a channel name.',
      );
    }
    final channelId = channelName;
    await _communities
        .doc(communityId)
        .collection('channels')
        .doc(channelId)
        .set({
          'name': channelName,
          'description': description.trim(),
          'createdBy': userId,
          'createdAt': FieldValue.serverTimestamp(),
        });
  }

  Future<void> deleteChannel({
    required String communityId,
    required String channelId,
  }) async {
    final channel = _communities
        .doc(communityId)
        .collection('channels')
        .doc(channelId);
    while (true) {
      final messages = await channel.collection('messages').limit(400).get();
      if (messages.docs.isEmpty) break;
      final batch = _firestore.batch();
      for (final message in messages.docs) {
        batch.delete(message.reference);
      }
      await batch.commit();
    }
    await channel.delete();
  }

  Future<void> removeMember({
    required String communityId,
    required String userId,
  }) async {
    final community = _communities.doc(communityId);
    final batch = _firestore.batch();
    batch.delete(community.collection('members').doc(userId));
    batch.delete(
      _firestore
          .collection('users')
          .doc(userId)
          .collection('communities')
          .doc(communityId),
    );
    await batch.commit();
  }

  Future<void> deleteCommunity({
    required String communityId,
    required String actingUserId,
  }) async {
    final community = _communities.doc(communityId);
    final communitySnapshot = await community.get();
    if (!communitySnapshot.exists) {
      final cleanup = _firestore.batch();
      cleanup.delete(
        _firestore
            .collection('users')
            .doc(actingUserId)
            .collection('communities')
            .doc(communityId),
      );
      cleanup.delete(community.collection('members').doc(actingUserId));
      await cleanup.commit();
      return;
    }
    if (communitySnapshot.data()?['deleting'] != true) {
      await community.update({'deleting': true});
    }
    final channels = await community.collection('channels').get();
    for (final channel in channels.docs) {
      await deleteChannel(communityId: communityId, channelId: channel.id);
    }

    final invites = await _firestore
        .collection('communityInvites')
        .where('communityId', isEqualTo: communityId)
        .get();
    await _deleteReferences(invites.docs.map((invite) => invite.reference));

    final members = await community.collection('members').get();
    final otherMemberIds = members.docs
        .map((member) => member.id)
        .where((memberId) => memberId != actingUserId)
        .toList();
    final membershipReferences = otherMemberIds.map(
      (memberId) => _firestore
          .collection('users')
          .doc(memberId)
          .collection('communities')
          .doc(communityId),
    );
    await _deleteReferences(membershipReferences);
    await _deleteReferences(
      members.docs
          .where((member) => member.id != actingUserId)
          .map((member) => member.reference),
    );

    await community.delete();
    await _firestore
        .collection('users')
        .doc(actingUserId)
        .collection('communities')
        .doc(communityId)
        .delete();
    await community.collection('members').doc(actingUserId).delete();
  }

  Future<void> _deleteReferences(
    Iterable<DocumentReference<Map<String, dynamic>>> references,
  ) async {
    final pending = references.toList();
    for (var start = 0; start < pending.length; start += 400) {
      final batch = _firestore.batch();
      for (final reference in pending.skip(start).take(400)) {
        batch.delete(reference);
      }
      await batch.commit();
    }
  }

  Future<String> getOrCreateInviteCode({
    required String communityId,
    required String ownerId,
  }) async {
    final invites = await _firestore
        .collection('communityInvites')
        .where('communityId', isEqualTo: communityId)
        .where('ownerId', isEqualTo: ownerId)
        .limit(1)
        .get();
    if (invites.docs.isNotEmpty) return invites.docs.first.id;

    final community = await _communities.doc(communityId).get();
    if (!community.exists ||
        community.data()?['ownerId'] != ownerId ||
        community.data()?['visibility'] != 'invite') {
      throw StateError('Only the community owner can create an invite.');
    }
    final data = community.data()!;
    final code = _generateInviteCode();
    await _firestore.collection('communityInvites').doc(code).set({
      'communityId': communityId,
      'ownerId': ownerId,
      'name': data['name'] as String? ?? '',
      'description': data['description'] as String? ?? '',
      'visibility': 'invite',
      'createdAt': FieldValue.serverTimestamp(),
    });
    return code;
  }

  Future<void> leaveCommunity({
    required Community community,
    required String userId,
  }) async {
    if (community.ownerId == userId) {
      throw StateError('The community owner cannot leave their own community.');
    }
    final batch = _firestore.batch();
    batch.delete(community.ref(_firestore).collection('members').doc(userId));
    batch.delete(
      _firestore
          .collection('users')
          .doc(userId)
          .collection('communities')
          .doc(community.id),
    );
    await batch.commit();
  }

  Future<NexusUser?> findUserByUsername(String username) async {
    final normalized = normalizeUsername(username);
    if (!isValidUsername(normalized)) return null;
    final claim = await _firestore
        .collection('usernames')
        .doc(normalized)
        .get();
    final userId = claim.data()?['uid'] as String?;
    if (!claim.exists || userId == null) return null;
    final user = await _firestore.collection('users').doc(userId).get();
    return user.exists ? NexusUser.fromDocument(user) : null;
  }

  Stream<List<DirectConversation>> watchDirectConversations(
    String userId,
  ) => _firestore
      .collection('directMessages')
      .where('members', arrayContains: userId)
      .snapshots()
      .asyncMap((snapshot) async {
        final conversations = await Future.wait(
          snapshot.docs.map((document) async {
            final members = List<String>.from(
              document.data()['members'] as List? ?? const [],
            );
            final otherId = members.firstWhere(
              (memberId) => memberId != userId,
              orElse: () => '',
            );
            if (otherId.isEmpty) return null;
            final profile = await _firestore
                .collection('users')
                .doc(otherId)
                .get();
            if (!profile.exists) return null;
            return DirectConversation.fromDocuments(document, profile);
          }),
        );
        final result = conversations.whereType<DirectConversation>().toList();
        result.sort(
          (first, second) =>
              (second.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0))
                  .compareTo(
                    first.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0),
                  ),
        );
        return result;
      });

  String conversationId(String firstUserId, String secondUserId) =>
      ([firstUserId, secondUserId]..sort()).join('_');

  Future<void> ensureDirectConversation({
    required String firstUserId,
    required String secondUserId,
  }) async {
    if (firstUserId == secondUserId) {
      throw ArgumentError('You cannot start a conversation with yourself.');
    }
    final members = [firstUserId, secondUserId]..sort();
    final conversation = _firestore
        .collection('directMessages')
        .doc(conversationId(firstUserId, secondUserId));
    await _firestore.runTransaction((transaction) async {
      final existing = await transaction.get(conversation);
      if (existing.exists) {
        final existingMembers = List<String>.from(
          existing.data()?['members'] as List? ?? const [],
        );
        if (existingMembers.length != 2 ||
            !existingMembers.contains(firstUserId) ||
            !existingMembers.contains(secondUserId)) {
          throw StateError('This conversation has invalid membership.');
        }
        return;
      }
      transaction.set(conversation, {
        'members': members,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'lastMessage': '',
      });
    });
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchDirectMessages(
    String conversationId,
  ) => _firestore
      .collection('directMessages')
      .doc(conversationId)
      .collection('messages')
      .orderBy('sentAt', descending: true)
      .limit(80)
      .snapshots();

  Future<void> sendDirectMessage({
    required String conversationId,
    required String senderId,
    required String recipientId,
    required String senderUsername,
    required String text,
    String? imageUrl,
  }) async {
    await ensureDirectConversation(
      firstUserId: senderId,
      secondUserId: recipientId,
    );
    final conversation = _firestore
        .collection('directMessages')
        .doc(conversationId);
    final batch = _firestore.batch();
    final message = conversation.collection('messages').doc();
    batch.set(message, {
      'senderId': senderId,
      'senderUsername': senderUsername,
      'text': text,
      'imageUrl': imageUrl,
      'sentAt': FieldValue.serverTimestamp(),
      'readBy': [senderId],
      'deliveredTo': <String>[],
    });
    batch.update(conversation, {
      'lastMessage': text.isNotEmpty ? text : 'Shared an image',
      'lastMessageSenderId': senderId,
      'lastMessageSenderUsername': senderUsername,
      'lastMessageId': message.id,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  Future<void> markDirectMessageSeen({
    required String conversationId,
    required String messageId,
    required String userId,
  }) async {
    await _firestore
        .collection('directMessages')
        .doc(conversationId)
        .collection('messages')
        .doc(messageId)
        .update({
          'readBy': FieldValue.arrayUnion([userId]),
        });
  }

  Future<void> editDirectMessage({
    required String conversationId,
    required String messageId,
    required String text,
  }) async {
    final normalized = text.trim();
    if (normalized.length > 4000) {
      throw ArgumentError('Messages must be 4,000 characters or fewer.');
    }
    await _firestore
        .collection('directMessages')
        .doc(conversationId)
        .collection('messages')
        .doc(messageId)
        .update({'text': normalized, 'editedAt': FieldValue.serverTimestamp()});
  }

  Future<void> deleteDirectMessage({
    required String conversationId,
    required String messageId,
  }) => _firestore
      .collection('directMessages')
      .doc(conversationId)
      .collection('messages')
      .doc(messageId)
      .delete();

  Future<void> setDirectTyping({
    required String conversationId,
    required String userId,
    required bool typing,
  }) async {
    await _firestore.collection('directMessages').doc(conversationId).update({
      'typing.$userId': typing,
    });
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> watchChannelMessages({
    required String communityId,
    required String channelId,
  }) => _communities
      .doc(communityId)
      .collection('channels')
      .doc(channelId)
      .collection('messages')
      .orderBy('sentAt', descending: true)
      .limit(100)
      .snapshots();

  Future<void> editChannelMessage({
    required String communityId,
    required String channelId,
    required String messageId,
    required String text,
  }) async {
    final normalized = text.trim();
    if (normalized.length > 4000) {
      throw ArgumentError('Messages must be 4,000 characters or fewer.');
    }
    await _communities
        .doc(communityId)
        .collection('channels')
        .doc(channelId)
        .collection('messages')
        .doc(messageId)
        .update({'text': normalized, 'editedAt': FieldValue.serverTimestamp()});
  }

  Future<void> deleteChannelMessage({
    required String communityId,
    required String channelId,
    required String messageId,
  }) => _communities
      .doc(communityId)
      .collection('channels')
      .doc(channelId)
      .collection('messages')
      .doc(messageId)
      .delete();

  Future<void> sendChannelMessage({
    required String communityId,
    required String channelId,
    required String senderId,
    required String senderUsername,
    required String text,
    String? imageUrl,
  }) async {
    final channel = _communities
        .doc(communityId)
        .collection('channels')
        .doc(channelId);
    final batch = _firestore.batch();
    final message = channel.collection('messages').doc();
    batch.set(message, {
      'senderId': senderId,
      'senderUsername': senderUsername,
      'text': text,
      'imageUrl': imageUrl,
      'sentAt': FieldValue.serverTimestamp(),
    });
    batch.update(channel, {
      'lastMessage': text.isNotEmpty ? text : 'Shared an image',
      'lastMessageSenderId': senderId,
      'lastMessageId': message.id,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  Future<String> prepareDirectImage({required XFile image}) async =>
      InlineImageData.encode(
        await image.readAsBytes(),
        mimeType: image.mimeType,
      );

  Future<String> prepareChannelImage({required XFile image}) async =>
      InlineImageData.encode(
        await image.readAsBytes(),
        mimeType: image.mimeType,
      );

  String _generateInviteCode() {
    const characters = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final random = Random.secure();
    return List.generate(
      8,
      (_) => characters[random.nextInt(characters.length)],
    ).join();
  }
}

extension on Community {
  DocumentReference<Map<String, dynamic>> ref(FirebaseFirestore firestore) =>
      firestore.collection('communities').doc(id);
}
