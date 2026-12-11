import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexus/models/direct_conversation.dart';
import 'package:nexus/models/nexus_user.dart';
import 'package:nexus/providers/app_providers.dart';
import 'package:nexus/screens/chat_screen.dart';
import 'package:nexus/services/community_service.dart';
import 'package:nexus/utils/app_theme.dart';
import 'package:nexus/widgets/profile_avatar.dart';
import 'package:nexus/widgets/sign_in_prompt.dart';

class ChatsScreen extends ConsumerStatefulWidget {
  const ChatsScreen({super.key});

  @override
  ConsumerState<ChatsScreen> createState() => _ChatsScreenState();
}

class _ChatsScreenState extends ConsumerState<ChatsScreen> {
  final _username = TextEditingController();
  NexusUser? _foundUser;
  bool _searching = false;
  bool _searched = false;
  String? _searchError;
  int _streamVersion = 0;

  @override
  void dispose() {
    _username.dispose();
    super.dispose();
  }

  Future<void> _searchUser() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _searching = true;
      _searched = false;
      _foundUser = null;
      _searchError = null;
    });
    try {
      final result = await ref
          .read(communityServiceProvider)
          .findUserByUsername(_username.text);
      if (!mounted) return;
      setState(() {
        _foundUser = result;
        _searched = true;
      });
    } catch (error) {
      debugPrint('Username lookup failed: $error');
      if (mounted) {
        setState(() {
          _searched = true;
          _searchError = 'Could not search usernames. Check your connection.';
        });
      }
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _openConversation(
    NexusUser person,
    String currentUserId,
    CommunityService service,
  ) async {
    if (person.id == currentUserId) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('That is your own username.')),
      );
      return;
    }
    try {
      await service.ensureDirectConversation(
        firstUserId: currentUserId,
        secondUserId: person.id,
      );
      if (!mounted) return;
      await Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ChatScreen(
            person: person,
            conversationId: service.conversationId(currentUserId, person.id),
          ),
        ),
      );
      if (mounted) setState(() => _streamVersion++);
    } catch (error) {
      debugPrint('Could not open direct conversation: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not open this conversation. Check your connection.',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready = ref.watch(firebaseReadyProvider);
    final currentUser = ready ? FirebaseAuth.instance.currentUser : null;
    if (!ready || currentUser == null) {
      return Scaffold(
        body: SignInPrompt(
          firebaseReady: ready,
          title: ready ? 'Messages stay yours' : 'Connect Nexus to Firebase',
          message: ready
              ? 'Sign in to find someone by username and keep your conversations synced across devices.'
              : 'Configure Firebase to create real accounts and deliver messages between users. Setup steps are in README.md.',
        ),
      );
    }

    final service = ref.watch(communityServiceProvider);
    return ListView(
      key: const PageStorageKey('messages'),
      padding: const EdgeInsets.fromLTRB(21, 22, 21, 30),
      children: [
        Text('Messages', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 6),
        const Text(
          'Start a real conversation by username.',
          style: TextStyle(fontSize: 13, color: mutedInk),
        ),
        const SizedBox(height: 18),
        TextField(
          controller: _username,
          textCapitalization: TextCapitalization.none,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _searchUser(),
          decoration: InputDecoration(
            hintText: 'Find someone by username',
            prefixIcon: const Icon(Icons.alternate_email_rounded),
            suffixIcon: IconButton(
              tooltip: 'Search users',
              onPressed: _searching ? null : _searchUser,
              icon: _searching
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.search_rounded),
            ),
          ),
        ),
        if (_searched) ...[
          const SizedBox(height: 10),
          if (_searchError != null)
            _SearchResultMessage(message: _searchError!)
          else if (_foundUser == null)
            const _SearchResultMessage(
              message: 'No Nexus account was found with that username.',
            )
          else
            _UserSearchResult(
              person: _foundUser!,
              onTap: () =>
                  _openConversation(_foundUser!, currentUser.uid, service),
            ),
        ],
        const SizedBox(height: 25),
        const Text(
          'YOUR CONVERSATIONS',
          style: TextStyle(
            fontSize: 10,
            letterSpacing: 1.3,
            fontWeight: FontWeight.w800,
            color: mutedInk,
          ),
        ),
        const SizedBox(height: 9),
        StreamBuilder<List<DirectConversation>>(
          key: ValueKey(_streamVersion),
          stream: service.watchDirectConversations(currentUser.uid),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _SearchResultMessage(
                message: 'Your conversations could not be loaded. Check your connection.',
                action: TextButton(
                  onPressed: () => setState(() => _streamVersion++),
                  child: const Text('Try again'),
                ),
              );
            }
            if (!snapshot.hasData) {
              return const Padding(
                padding: EdgeInsets.all(28),
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              );
            }
            final conversations = snapshot.data!;
            if (conversations.isEmpty) {
              return const _SearchResultMessage(
                message: 'No conversations yet. Search for a username above to start one.',
              );
            }
            return Column(
              children: conversations
                  .map(
                    (conversation) => _ConversationTile(
                      conversation: conversation,
                      onTap: () => _openConversation(
                        conversation.otherUser,
                        currentUser.uid,
                        service,
                      ),
                    ),
                  )
                  .toList(),
            );
          },
        ),
      ],
    );
  }
}

class _UserSearchResult extends StatelessWidget {
  const _UserSearchResult({required this.person, required this.onTap});

  final NexusUser person;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    elevation: 0,
    color: Colors.white,
    child: ListTile(
      leading: ProfileAvatar(imageUrl: person.photoUrl, size: 44),
      title: Text(
        person.displayName.isEmpty ? '@${person.username}' : person.displayName,
        style: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 13,
          color: ink,
        ),
      ),
      subtitle: Text('@${person.username}'),
      trailing: const Icon(Icons.chat_bubble_outline_rounded, color: violet),
      onTap: onTap,
    ),
  );
}

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({required this.conversation, required this.onTap});

  final DirectConversation conversation;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    elevation: 0,
    color: Colors.white,
    margin: const EdgeInsets.only(bottom: 7),
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 3),
      leading: ProfileAvatar(
        imageUrl: conversation.otherUser.photoUrl,
        size: 48,
      ),
      title: Text(
        conversation.otherUser.displayName.isEmpty
            ? '@${conversation.otherUser.username}'
            : conversation.otherUser.displayName,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: ink,
        ),
      ),
      subtitle: Text(
        conversation.lastMessage.isEmpty
            ? 'Start your conversation'
            : conversation.lastMessage,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 11, color: mutedInk),
      ),
      trailing: const Icon(Icons.chevron_right_rounded, color: mutedInk),
      onTap: onTap,
    ),
  );
}

class _SearchResultMessage extends StatelessWidget {
  const _SearchResultMessage({required this.message, this.action});

  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(17),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(17),
    ),
    child: Column(
      children: [
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, color: mutedInk),
        ),
        ?action,
      ],
    ),
  );
}
