import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexus/models/community.dart';
import 'package:nexus/models/nexus_user.dart';
import 'package:nexus/providers/app_providers.dart';
import 'package:nexus/screens/call_screen.dart';
import 'package:nexus/screens/calls_screen.dart';
import 'package:nexus/screens/chats_screen.dart';
import 'package:nexus/screens/communities_screen.dart';
import 'package:nexus/screens/profile_screen.dart';
import 'package:nexus/utils/app_theme.dart';

class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key});
  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  static const _pages = [
    CommunitiesScreen(),
    ChatsScreen(),
    CallsScreen(),
    ProfileScreen(),
  ];
  static const _items = [
    (Icons.hub_rounded, 'Communities'),
    (Icons.chat_bubble_outline_rounded, 'Messages'),
    (Icons.videocam_outlined, 'Calls'),
    (Icons.person_outline_rounded, 'Profile'),
  ];

  StreamSubscription<User?>? _authSubscription;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _callSubscription;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
  _directActivitySubscription;
  StreamSubscription<List<Community>>? _communitiesActivitySubscription;
  final Map<String, StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>
  _channelActivitySubscriptions = {};
  final Map<String, String?> _lastDirectMessageIds = {};
  final Map<String, Map<String, String?>> _lastChannelMessageIds = {};
  bool _directActivityReady = false;
  String? _shownCallId;

  @override
  void initState() {
    super.initState();
    if (ref.read(firebaseReadyProvider)) {
      _authSubscription = FirebaseAuth.instance.authStateChanges().listen(
        _watchIncomingCalls,
      );
    }
  }

  void _watchIncomingCalls(User? user) {
    _callSubscription?.cancel();
    _watchMessageActivity(user);
    if (user == null) return;
    _callSubscription = FirebaseFirestore.instance
        .collection('calls')
        .where('members', arrayContains: user.uid)
        .limit(10)
        .snapshots()
        .listen(
          (snapshot) {
            if (!mounted || _shownCallId != null) return;
            for (final call in snapshot.docs) {
              if (call.data()['recipientId'] == user.uid &&
                  call.data()['status'] == 'ringing') {
                _showIncomingCall(call);
                break;
              }
            }
          },
          onError: (Object error) =>
              debugPrint('Incoming call listener failed: $error'),
        );
  }

  void _watchMessageActivity(User? user) {
    _directActivitySubscription?.cancel();
    _communitiesActivitySubscription?.cancel();
    for (final subscription in _channelActivitySubscriptions.values) {
      subscription.cancel();
    }
    _channelActivitySubscriptions.clear();
    _lastDirectMessageIds.clear();
    _lastChannelMessageIds.clear();
    _directActivityReady = false;
    if (user == null) return;

    _directActivitySubscription = FirebaseFirestore.instance
        .collection('directMessages')
        .where('members', arrayContains: user.uid)
        .snapshots()
        .listen(
          (snapshot) {
            if (!_directActivityReady) {
              for (final document in snapshot.docs) {
                _lastDirectMessageIds[document.id] =
                    document.data()['lastMessageId'] as String?;
              }
              _directActivityReady = true;
              return;
            }
            for (final change in snapshot.docChanges) {
              if (change.type == DocumentChangeType.removed) continue;
              final data = change.doc.data();
              if (data == null) continue;
              final messageId = data['lastMessageId'] as String?;
              final previous = _lastDirectMessageIds[change.doc.id];
              _lastDirectMessageIds[change.doc.id] = messageId;
              if (messageId == null ||
                  messageId == previous ||
                  data['lastMessageSenderId'] == user.uid) {
                continue;
              }
              _showMessageNotification(
                title:
                    'Message from @${data['lastMessageSenderUsername'] ?? 'member'}',
                preview: data['lastMessage'] as String? ?? '',
              );
            }
          },
          onError: (Object error) =>
              debugPrint('Direct message notification listener failed: $error'),
        );

    _communitiesActivitySubscription = ref
        .read(communityServiceProvider)
        .watchMyCommunities(user.uid)
        .listen(
          (communities) =>
              _watchCommunityChannelActivity(user.uid, communities),
          onError: (Object error) =>
              debugPrint('Community notification listener failed: $error'),
        );
  }

  void _watchCommunityChannelActivity(
    String userId,
    List<Community> communities,
  ) {
    for (final subscription in _channelActivitySubscriptions.values) {
      subscription.cancel();
    }
    _channelActivitySubscriptions.clear();
    _lastChannelMessageIds.clear();
    final service = ref.read(communityServiceProvider);
    for (final community in communities) {
      var isInitialSnapshot = true;
      _channelActivitySubscriptions[community.id] = service
          .watchChannelActivity(community.id)
          .listen(
            (snapshot) {
              if (isInitialSnapshot) {
                _lastChannelMessageIds[community.id] = {
                  for (final channel in snapshot.docs)
                    channel.id: channel.data()['lastMessageId'] as String?,
                };
                isInitialSnapshot = false;
                return;
              }
              final knownMessages = _lastChannelMessageIds[community.id] ??= {};
              for (final change in snapshot.docChanges) {
                if (change.type == DocumentChangeType.removed) continue;
                final data = change.doc.data();
                if (data == null) continue;
                final messageId = data['lastMessageId'] as String?;
                final previous = knownMessages[change.doc.id];
                knownMessages[change.doc.id] = messageId;
                if (messageId == null ||
                    messageId == previous ||
                    data['lastMessageSenderId'] == userId) {
                  continue;
                }
                _showMessageNotification(
                  title: '${community.name} · #${data['name'] ?? 'channel'}',
                  preview: data['lastMessage'] as String? ?? '',
                );
              }
            },
            onError: (Object error) =>
                debugPrint('Channel notification listener failed: $error'),
          );
    }
  }

  void _showMessageNotification({
    required String title,
    required String preview,
  }) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
            if (preview.isNotEmpty)
              Text(preview, maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ),
        duration: const Duration(seconds: 4),
      ),
    );
  }

  Future<void> _showIncomingCall(
    QueryDocumentSnapshot<Map<String, dynamic>> call,
  ) async {
    _shownCallId = call.id;
    final data = call.data();
    final callerName = data['callerName'] as String? ?? 'Nexus member';
    final caller = NexusUser(
      id: data['callerId'] as String? ?? '',
      username: callerName,
      displayName: callerName,
      photoUrl: data['callerPhotoUrl'] as String? ?? '',
    );
    final isVideo = data['callType'] != 'audio';
    BuildContext? dialogContext;
    final dialogSubscription = FirebaseFirestore.instance
        .collection('calls')
        .doc(call.id)
        .snapshots()
        .listen((snapshot) {
          if (snapshot.data()?['status'] == 'ringing') return;
          final activeContext = dialogContext;
          if (activeContext != null && activeContext.mounted) {
            Navigator.of(activeContext).pop(false);
          }
        });
    bool? accepted;
    try {
      accepted = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (context) {
          dialogContext = context;
          return AlertDialog(
            icon: Icon(
              isVideo ? Icons.videocam_rounded : Icons.call_rounded,
              color: violet,
              size: 32,
            ),
            title: Text('Incoming ${isVideo ? 'video' : 'audio'} call'),
            content: Text('@${caller.username} is calling you.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Decline'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Answer'),
              ),
            ],
          );
        },
      );
    } finally {
      await dialogSubscription.cancel();
    }
    if (!mounted) return;
    try {
      if (accepted == true) {
        await Navigator.push<void>(
          context,
          MaterialPageRoute<void>(
            builder: (_) => CallScreen(
              person: caller,
              callId: call.id,
              incoming: true,
              isVideo: isVideo,
            ),
          ),
        );
      } else if ((await ref.read(callServiceProvider).getCall(call.id))
              .data()?['status'] ==
          'ringing') {
        await ref.read(callServiceProvider).updateStatus(call.id, 'declined');
      }
    } catch (error) {
      debugPrint('Could not handle incoming call: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not connect to that call.')),
        );
      }
    } finally {
      _shownCallId = null;
    }
  }

  @override
  void dispose() {
    _authSubscription?.cancel();
    _callSubscription?.cancel();
    _directActivitySubscription?.cancel();
    _communitiesActivitySubscription?.cancel();
    for (final subscription in _channelActivitySubscriptions.values) {
      subscription.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final selected = ref.watch(tabProvider);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          switchInCurve: Curves.easeOut,
          child: KeyedSubtree(key: ValueKey(selected), child: _pages[selected]),
        ),
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: ink.withValues(alpha: .05),
              blurRadius: 18,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: NavigationBar(
            height: 68,
            selectedIndex: selected,
            backgroundColor: Colors.white,
            indicatorColor: violet.withValues(alpha: .11),
            onDestinationSelected: (index) =>
                ref.read(tabProvider.notifier).select(index),
            destinations: _items
                .map(
                  (item) => NavigationDestination(
                    icon: Icon(item.$1, size: 22),
                    selectedIcon: Icon(item.$1, size: 22, color: violet),
                    label: item.$2,
                  ),
                )
                .toList(),
          ),
        ),
      ),
    );
  }
}
