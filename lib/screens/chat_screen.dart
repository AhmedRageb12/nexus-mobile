import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexus/models/community.dart';
import 'package:nexus/models/community_message.dart';
import 'package:nexus/models/nexus_user.dart';
import 'package:nexus/providers/app_providers.dart';
import 'package:nexus/screens/call_screen.dart';
import 'package:nexus/utils/app_theme.dart';
import 'package:nexus/widgets/message_bubble.dart';
import 'package:nexus/widgets/profile_avatar.dart';

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({
    required this.person,
    required this.conversationId,
    super.key,
  });

  final NexusUser person;
  final String conversationId;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _message = TextEditingController();
  final _picker = ImagePicker();
  Timer? _typingTimer;
  bool _sending = false;
  bool _typingActive = false;
  String? _username;
  String? _profileError;

  @override
  void initState() {
    super.initState();
    _loadUsername();
  }

  @override
  void dispose() {
    _stopTyping();
    _message.dispose();
    super.dispose();
  }

  void _stopTyping() {
    _typingTimer?.cancel();
    _typingTimer = null;
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || !_typingActive) return;
    _typingActive = false;
    unawaited(
      ref
          .read(communityServiceProvider)
          .setDirectTyping(
            conversationId: widget.conversationId,
            userId: uid,
            typing: false,
          )
          .catchError((Object error) {
            debugPrint('Could not clear the typing state: $error');
          }),
    );
  }

  Future<void> _loadUsername() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      final profile = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      final username = profile.data()?['username'] as String?;
      if (!profile.exists || username == null || username.isEmpty) {
        throw StateError('The account does not have a Nexus username.');
      }
      if (mounted) setState(() => _username = username);
    } catch (error) {
      debugPrint('Could not load the current username: $error');
      if (mounted) {
        setState(() => _profileError = 'Could not load your profile.');
      }
    }
  }

  void _updateTyping(String value) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final service = ref.read(communityServiceProvider);
    _typingTimer?.cancel();
    if (value.trim().isEmpty) {
      _stopTyping();
      return;
    }
    if (!_typingActive) {
      _typingActive = true;
      unawaited(
        service
            .setDirectTyping(
              conversationId: widget.conversationId,
              userId: user.uid,
              typing: true,
            )
            .catchError((Object error) {
              debugPrint('Could not update typing state: $error');
            }),
      );
    }
    _typingTimer = Timer(const Duration(seconds: 4), _stopTyping);
  }

  Future<void> _sendText() async {
    final text = _message.text.trim();
    if (text.isEmpty || _sending) return;
    _message.clear();
    _stopTyping();
    await _send(text: text);
  }

  Future<void> _pickAndSendImage() async {
    if (_sending || _username == null) return;
    try {
      final image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 65,
        maxWidth: 960,
        maxHeight: 960,
      );
      if (image == null) return;
      setState(() => _sending = true);
      final user = FirebaseAuth.instance.currentUser!;
      final service = ref.read(communityServiceProvider);
      final imageUrl = await service.prepareDirectImage(image: image);
      _stopTyping();
      await service.sendDirectMessage(
        conversationId: widget.conversationId,
        senderId: user.uid,
        recipientId: widget.person.id,
        senderUsername: _username!,
        text: '',
        imageUrl: imageUrl,
      );
    } catch (error) {
      debugPrint('Could not share an image: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is FormatException
                  ? error.message.toString()
                  : _chatFailure(
                      error,
                      'Could not share that image. Check your connection.',
                    ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _send({required String text}) async {
    final user = FirebaseAuth.instance.currentUser;
    final username = _username;
    if (user == null || username == null) return;
    setState(() => _sending = true);
    try {
      await ref
          .read(communityServiceProvider)
          .sendDirectMessage(
            conversationId: widget.conversationId,
            senderId: user.uid,
            recipientId: widget.person.id,
            senderUsername: username,
            text: text,
          );
    } catch (error) {
      debugPrint('Could not send direct message: $error');
      _message.text = text;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _chatFailure(
                error,
                'Message could not be sent. Check your connection and retry.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _markSeen(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> documents,
    String userId,
  ) async {
    final service = ref.read(communityServiceProvider);
    for (final document in documents) {
      final data = document.data();
      final readBy = List<String>.from(data['readBy'] as List? ?? const []);
      if (data['senderId'] != userId && !readBy.contains(userId)) {
        try {
          await service.markDirectMessageSeen(
            conversationId: widget.conversationId,
            messageId: document.id,
            userId: userId,
          );
        } catch (error) {
          debugPrint('Could not update message receipt: $error');
        }
      }
    }
  }

  Future<void> _editMessage(CommunityMessage message) async {
    final text = await _editMessageDialog(context, message);
    if (text == null) return;
    if (text.trim().isEmpty && message.imageUrl == null) {
      _showMessageError('A text-only message cannot be empty.');
      return;
    }
    try {
      await ref
          .read(communityServiceProvider)
          .editDirectMessage(
            conversationId: widget.conversationId,
            messageId: message.id,
            text: text,
          );
    } catch (error) {
      debugPrint('Could not edit direct message: $error');
      _showMessageError('Could not edit that message.');
    }
  }

  Future<void> _deleteMessage(CommunityMessage message) async {
    if (!await _confirmMessageDelete(context)) return;
    try {
      await ref
          .read(communityServiceProvider)
          .deleteDirectMessage(
            conversationId: widget.conversationId,
            messageId: message.id,
          );
    } catch (error) {
      debugPrint('Could not delete direct message: $error');
      _showMessageError('Could not delete that message.');
    }
  }

  void _showMessageError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return const Scaffold(
        body: Center(child: Text('Sign in to open this conversation.')),
      );
    }
    final service = ref.watch(communityServiceProvider);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            ProfileAvatar(imageUrl: widget.person.photoUrl, size: 37),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.person.displayName.isEmpty
                        ? '@${widget.person.username}'
                        : widget.person.displayName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: ink,
                    ),
                  ),
                  Text(
                    '@${widget.person.username}',
                    style: const TextStyle(fontSize: 10, color: mutedInk),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Start audio call',
            onPressed: () => Navigator.push<void>(
              context,
              MaterialPageRoute<void>(
                builder: (_) =>
                    CallScreen(person: widget.person, isVideo: false),
              ),
            ),
            icon: const Icon(Icons.call_outlined),
          ),
          IconButton(
            tooltip: 'Start video call',
            onPressed: () => Navigator.push<void>(
              context,
              MaterialPageRoute<void>(
                builder: (_) => CallScreen(person: widget.person),
              ),
            ),
            icon: const Icon(Icons.videocam_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: service.watchDirectMessages(widget.conversationId),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      _chatFailure(
                        snapshot.error,
                        'Messages could not be loaded. Check your connection.',
                      ),
                    ),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  );
                }
                final documents = snapshot.data!.docs;
                unawaited(_markSeen(documents, user.uid));
                if (documents.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(30),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.waving_hand_outlined,
                            color: violet,
                            size: 34,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Say hello to @${widget.person.username}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: ink,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Your messages are saved to this conversation.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12, color: mutedInk),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                return ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.fromLTRB(2, 12, 2, 12),
                  itemCount: documents.length,
                  itemBuilder: (context, index) {
                    final message = CommunityMessage.fromDocument(
                      documents[index],
                    );
                    return MessageBubble(
                      message: message,
                      currentUserId: user.uid,
                      recipientId: widget.person.id,
                      onEdit: () => _editMessage(message),
                      onDelete: () => _deleteMessage(message),
                    );
                  },
                );
              },
            ),
          ),
          StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance
                .collection('directMessages')
                .doc(widget.conversationId)
                .snapshots(),
            builder: (context, snapshot) {
              final typing = snapshot.data?.data()?['typing'];
              final isTyping =
                  typing is Map && typing[widget.person.id] == true;
              return AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: isTyping
                    ? const _TypingIndicator(key: ValueKey('typing'))
                    : const SizedBox(height: 4, key: ValueKey('not-typing')),
              );
            },
          ),
          if (_profileError != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Text(
                _profileError!,
                style: const TextStyle(color: Colors.red, fontSize: 11),
              ),
            ),
          _MessageComposer(
            controller: _message,
            enabled: !_sending && _username != null,
            isSending: _sending,
            onChanged: _updateTyping,
            onSend: _sendText,
            onPickImage: _pickAndSendImage,
          ),
        ],
      ),
    );
  }
}

String _chatFailure(Object? error, String fallback) {
  if (error is FirebaseException) {
    if (error.code == 'permission-denied') {
      return 'Firebase rules blocked this chat. Deploy the current Firestore rules.';
    }
    if (error.code == 'unavailable') {
      return 'Firebase is unavailable. Check your connection and retry.';
    }
  }
  return fallback;
}

Future<String?> _editMessageDialog(
  BuildContext context,
  CommunityMessage message,
) async {
  final controller = TextEditingController(text: message.text);
  final result = await showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Edit message'),
      content: TextField(
        controller: controller,
        autofocus: true,
        maxLength: 4000,
        maxLines: 5,
        minLines: 1,
        decoration: const InputDecoration(hintText: 'Message text'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, controller.text),
          child: const Text('Save'),
        ),
      ],
    ),
  );
  controller.dispose();
  return result;
}

Future<bool> _confirmMessageDelete(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete this message?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    ) ==
    true;

class ChannelChatScreen extends ConsumerStatefulWidget {
  const ChannelChatScreen({
    required this.community,
    required this.channel,
    required this.userId,
    super.key,
  });

  final Community community;
  final CommunityChannel channel;
  final String userId;

  @override
  ConsumerState<ChannelChatScreen> createState() => _ChannelChatScreenState();
}

class _ChannelChatScreenState extends ConsumerState<ChannelChatScreen> {
  final _message = TextEditingController();
  final _picker = ImagePicker();
  bool _sending = false;
  String? _username;
  String? _profileError;

  bool get _isModerator =>
      widget.community.ownerId == widget.userId ||
      widget.community.role == 'admin';

  @override
  void initState() {
    super.initState();
    _loadUsername();
  }

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  Future<void> _loadUsername() async {
    try {
      final profile = await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.userId)
          .get();
      final username = profile.data()?['username'] as String?;
      if (username == null || username.isEmpty) {
        throw StateError('The account does not have a Nexus username.');
      }
      if (mounted) setState(() => _username = username);
    } catch (error) {
      debugPrint('Could not load channel sender profile: $error');
      if (mounted) {
        setState(() => _profileError = 'Could not load your profile.');
      }
    }
  }

  Future<void> _sendText() async {
    final text = _message.text.trim();
    if (text.isEmpty || _sending || _username == null) return;
    _message.clear();
    await _send(text: text);
  }

  Future<void> _pickAndSendImage() async {
    if (_sending || _username == null) return;
    try {
      final image = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 65,
        maxWidth: 960,
        maxHeight: 960,
      );
      if (image == null) return;
      setState(() => _sending = true);
      final service = ref.read(communityServiceProvider);
      final imageUrl = await service.prepareChannelImage(image: image);
      await service.sendChannelMessage(
        communityId: widget.community.id,
        channelId: widget.channel.id,
        senderId: widget.userId,
        senderUsername: _username!,
        text: '',
        imageUrl: imageUrl,
      );
    } catch (error) {
      debugPrint('Could not share channel image: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is FormatException
                  ? error.message.toString()
                  : _chatFailure(
                      error,
                      'Could not share that image. Check your connection.',
                    ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _send({required String text}) async {
    if (_username == null) return;
    setState(() => _sending = true);
    try {
      await ref
          .read(communityServiceProvider)
          .sendChannelMessage(
            communityId: widget.community.id,
            channelId: widget.channel.id,
            senderId: widget.userId,
            senderUsername: _username!,
            text: text,
          );
    } catch (error) {
      debugPrint('Could not send channel message: $error');
      _message.text = text;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_chatFailure(error, 'Message could not be sent.')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _editMessage(CommunityMessage message) async {
    final text = await _editMessageDialog(context, message);
    if (text == null) return;
    if (text.trim().isEmpty && message.imageUrl == null) {
      _showMessageError('A text-only message cannot be empty.');
      return;
    }
    try {
      await ref
          .read(communityServiceProvider)
          .editChannelMessage(
            communityId: widget.community.id,
            channelId: widget.channel.id,
            messageId: message.id,
            text: text,
          );
    } catch (error) {
      debugPrint('Could not edit channel message: $error');
      _showMessageError('Could not edit that message.');
    }
  }

  Future<void> _deleteMessage(CommunityMessage message) async {
    if (!await _confirmMessageDelete(context)) return;
    try {
      await ref
          .read(communityServiceProvider)
          .deleteChannelMessage(
            communityId: widget.community.id,
            channelId: widget.channel.id,
            messageId: message.id,
          );
    } catch (error) {
      debugPrint('Could not delete channel message: $error');
      _showMessageError('Could not delete that message.');
    }
  }

  void _showMessageError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(communityServiceProvider);
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '# ${widget.channel.name}',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            Text(
              widget.community.name,
              style: const TextStyle(fontSize: 10, color: mutedInk),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: service.watchChannelMessages(
                communityId: widget.community.id,
                channelId: widget.channel.id,
              ),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      _chatFailure(
                        snapshot.error,
                        'Channel messages could not be loaded.',
                      ),
                    ),
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  );
                }
                final documents = snapshot.data!.docs;
                if (documents.isEmpty) {
                  return Center(
                    child: Text(
                      widget.channel.description.isEmpty
                          ? 'Start the conversation in #${widget.channel.name}.'
                          : widget.channel.description,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: mutedInk),
                    ),
                  );
                }
                return ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  itemCount: documents.length,
                  itemBuilder: (context, index) {
                    final message = CommunityMessage.fromDocument(
                      documents[index],
                    );
                    return MessageBubble(
                      message: message,
                      currentUserId: widget.userId,
                      showAuthor: true,
                      isModerator: _isModerator,
                      onEdit: () => _editMessage(message),
                      onDelete: () => _deleteMessage(message),
                    );
                  },
                );
              },
            ),
          ),
          if (_profileError != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Text(
                _profileError!,
                style: const TextStyle(color: Colors.red, fontSize: 11),
              ),
            ),
          _MessageComposer(
            controller: _message,
            enabled: !_sending && _username != null,
            isSending: _sending,
            onSend: _sendText,
            onPickImage: _pickAndSendImage,
          ),
        ],
      ),
    );
  }
}

class _MessageComposer extends StatelessWidget {
  const _MessageComposer({
    required this.controller,
    required this.enabled,
    required this.isSending,
    required this.onSend,
    required this.onPickImage,
    this.onChanged,
  });

  final TextEditingController controller;
  final bool enabled;
  final bool isSending;
  final VoidCallback onSend;
  final VoidCallback onPickImage;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(10, 5, 10, 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          IconButton(
            tooltip: 'Share an image',
            onPressed: enabled ? onPickImage : null,
            icon: const Icon(Icons.add_photo_alternate_outlined),
          ),
          Expanded(
            child: TextField(
              controller: controller,
              enabled: enabled,
              minLines: 1,
              maxLines: 5,
              onChanged: onChanged,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: 'Write a message',
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 15,
                  vertical: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: BorderSide.none,
                ),
              ),
              onSubmitted: (_) => onSend(),
            ),
          ),
          const SizedBox(width: 6),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) => IconButton.filled(
              tooltip: 'Send message',
              onPressed: enabled && value.text.trim().isNotEmpty
                  ? onSend
                  : null,
              icon: isSending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded, size: 19),
              style: IconButton.styleFrom(backgroundColor: violet),
            ),
          ),
        ],
      ),
    ),
  );
}

class _TypingIndicator extends StatefulWidget {
  const _TypingIndicator({super.key});

  @override
  State<_TypingIndicator> createState() => _TypingIndicatorState();
}

class _TypingIndicatorState extends State<_TypingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(17, 4, 17, 8),
    child: Row(
      children: [
        Text('typing', style: TextStyle(color: mutedInk, fontSize: 10)),
        const SizedBox(width: 4),
        ...List.generate(
          3,
          (index) => AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              final phase = (_controller.value * 3 - index)
                  .clamp(0.0, 1.0)
                  .toDouble();
              return Opacity(
                opacity: .35 + phase * .65,
                child: Container(
                  margin: const EdgeInsets.only(right: 2),
                  width: 4,
                  height: 4,
                  decoration: const BoxDecoration(
                    color: violet,
                    shape: BoxShape.circle,
                  ),
                ),
              );
            },
          ),
        ),
      ],
    ),
  );
}
