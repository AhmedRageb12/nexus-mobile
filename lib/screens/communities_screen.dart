import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexus/models/community.dart';
import 'package:nexus/providers/app_providers.dart';
import 'package:nexus/screens/chat_screen.dart';
import 'package:nexus/services/community_service.dart';
import 'package:nexus/utils/app_theme.dart';
import 'package:nexus/widgets/sign_in_prompt.dart';

class CommunitiesScreen extends ConsumerWidget {
  const CommunitiesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ready = ref.watch(firebaseReadyProvider);
    final user = ready ? FirebaseAuth.instance.currentUser : null;
    if (!ready || user == null) {
      return Scaffold(
        body: SignInPrompt(
          firebaseReady: ready,
          title: ready ? 'Find your community' : 'Connect Nexus to Firebase',
          message: ready
              ? 'Sign in to browse real communities, join servers, and keep your memberships synced.'
              : 'Add your Firebase configuration and deploy the rules in README.md to create accounts and sync community data.',
        ),
      );
    }

    final service = ref.watch(communityServiceProvider);
    return StreamBuilder<List<Community>>(
      stream: service.watchMyCommunities(user.uid),
      builder: (context, mineSnapshot) {
        if (mineSnapshot.hasError) {
          return _CommunityLoadError(
            message: _communityLoadError(
              'Your communities could not be loaded.',
              mineSnapshot.error,
            ),
            onRetry: () => ref.invalidate(communityServiceProvider),
          );
        }
        if (!mineSnapshot.hasData) {
          return _CommunityLoading(
            message: 'Waiting for your communities…',
            onRetry: () => ref.invalidate(communityServiceProvider),
          );
        }
        final mine = mineSnapshot.data!;
        final myIds = mine.map((community) => community.id).toSet();
        return StreamBuilder<List<Community>>(
          stream: service.watchPublicCommunities(),
          builder: (context, publicSnapshot) {
            if (publicSnapshot.hasError) {
              return _CommunityLoadError(
                message: _communityLoadError(
                  'Public communities could not be loaded.',
                  publicSnapshot.error,
                ),
                onRetry: () => ref.invalidate(communityServiceProvider),
              );
            }
            if (!publicSnapshot.hasData) {
              return _CommunityLoading(
                message: 'Waiting for the community directory…',
                onRetry: () => ref.invalidate(communityServiceProvider),
              );
            }
            final publicCommunities = publicSnapshot.data!
                .where((community) => !myIds.contains(community.id))
                .toList();
            return ListView(
              key: const PageStorageKey('communities'),
              padding: const EdgeInsets.fromLTRB(21, 22, 21, 30),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Communities',
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Your people, projects, and conversations.',
                            style: TextStyle(fontSize: 13, color: mutedInk),
                          ),
                        ],
                      ),
                    ),
                    IconButton.filledTonal(
                      tooltip: 'Join with invite code',
                      onPressed: () => _joinWithInvite(context, service, user),
                      icon: const Icon(Icons.key_rounded),
                    ),
                    const SizedBox(width: 6),
                    IconButton.filled(
                      tooltip: 'Create a community',
                      onPressed: () => _createCommunity(context, service, user),
                      icon: const Icon(Icons.add_rounded),
                      style: IconButton.styleFrom(backgroundColor: violet),
                    ),
                  ],
                ),
                const SizedBox(height: 23),
                _SectionHeading(
                  title: 'YOUR COMMUNITIES',
                  trailing: '${mine.length}',
                ),
                const SizedBox(height: 9),
                if (mine.isEmpty)
                  const _EmptyCommunityCard(
                    icon: Icons.groups_2_outlined,
                    title: 'You haven’t joined a community yet',
                    message: 'Create a server, join one from the public directory, or use an invite code.',
                  )
                else
                  ...mine.map(
                    (community) => _CommunityCard(
                      community: community,
                      actionLabel: 'Open',
                      actionIcon: Icons.arrow_forward_rounded,
                      onTap: () => _openCommunity(context, community, user.uid),
                    ),
                  ),
                const SizedBox(height: 23),
                _SectionHeading(
                  title: 'PUBLIC DIRECTORY',
                  trailing: '${publicCommunities.length}',
                ),
                const SizedBox(height: 9),
                if (publicCommunities.isEmpty)
                  const _EmptyCommunityCard(
                    icon: Icons.explore_outlined,
                    title: 'No public communities yet',
                    message: 'Be the first to create a public community for your group.',
                  )
                else
                  ...publicCommunities.map(
                    (community) => _CommunityCard(
                      community: community,
                      actionLabel: 'Join',
                      actionIcon: Icons.add_rounded,
                      onTap: () =>
                          _joinPublic(context, service, community, user.uid),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _createCommunity(
    BuildContext context,
    CommunityService service,
    User user,
  ) async {
    final name = TextEditingController();
    final description = TextEditingController();
    var inviteOnly = false;
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Create a community'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  maxLength: 60,
                  autofocus: true,
                  onChanged: (_) => setDialogState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Community name',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: description,
                  maxLength: 240,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'What is this community about?',
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Invite-only'),
                  subtitle: const Text('Members need an invite code to join.'),
                  value: inviteOnly,
                  onChanged: (value) =>
                      setDialogState(() => inviteOnly = value),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: name.text.trim().isEmpty
                  ? null
                  : () => Navigator.pop(dialogContext, true),
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
    if (result != true) {
      name.dispose();
      description.dispose();
      return;
    }
    try {
      final inviteCode = await service.createCommunity(
        ownerId: user.uid,
        name: name.text,
        description: description.text,
        inviteOnly: inviteOnly,
      );
      name.dispose();
      description.dispose();
      if (!context.mounted) return;
      if (inviteCode != null) {
        await showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Community created'),
            content: SelectableText(
              'Share this invite code with the people you want to join:\n\n$inviteCode',
            ),
            actions: [
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Done'),
              ),
            ],
          ),
        );
      }
    } catch (error) {
      name.dispose();
      description.dispose();
      if (context.mounted) {
        _showError(context, 'Could not create the community.', error);
      }
    }
  }

  Future<void> _joinWithInvite(
    BuildContext context,
    CommunityService service,
    User user,
  ) async {
    final code = TextEditingController();
    final shouldJoin = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Join with an invite'),
        content: TextField(
          controller: code,
          textCapitalization: TextCapitalization.characters,
          autocorrect: false,
          decoration: const InputDecoration(labelText: 'Invite code'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Join'),
          ),
        ],
      ),
    );
    if (shouldJoin != true) {
      code.dispose();
      return;
    }
    try {
      final community = await service.joinByInvite(
        code: code.text,
        userId: user.uid,
      );
      code.dispose();
      if (context.mounted) _openCommunity(context, community, user.uid);
    } catch (error) {
      code.dispose();
      if (context.mounted) _showError(context, 'Could not join.', error);
    }
  }

  Future<void> _joinPublic(
    BuildContext context,
    CommunityService service,
    Community community,
    String userId,
  ) async {
    try {
      await service.joinPublicCommunity(
        communityId: community.id,
        userId: userId,
      );
      if (context.mounted) _openCommunity(context, community, userId);
    } catch (error) {
      if (context.mounted) _showError(context, 'Could not join.', error);
    }
  }

  void _openCommunity(
    BuildContext context,
    Community community,
    String userId,
  ) {
    Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) =>
            CommunityDetailScreen(community: community, userId: userId),
      ),
    );
  }

  void _showError(BuildContext context, String prefix, Object error) {
    debugPrint('$prefix $error');
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$prefix ${error.toString()}')));
  }
}

class CommunityDetailScreen extends ConsumerWidget {
  const CommunityDetailScreen({
    required this.community,
    required this.userId,
    super.key,
  });

  final Community community;
  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final service = ref.watch(communityServiceProvider);
    final isOwner = community.ownerId == userId;
    final isModerator = isOwner || community.role == 'admin';
    return Scaffold(
      appBar: AppBar(
        title: Text(community.name),
        actions: [
          if (community.isPrivate && isOwner)
            IconButton(
              tooltip: 'Show invite code',
              onPressed: () => _showInviteCode(context, service),
              icon: const Icon(Icons.key_rounded),
            ),
          if (isModerator)
            IconButton(
              tooltip: 'Create a channel',
              onPressed: () => _createChannel(context, service),
              icon: const Icon(Icons.add_rounded),
            ),
          if (isOwner)
            IconButton(
              tooltip: 'Manage members',
              onPressed: () => _manageMembers(context, service),
              icon: const Icon(Icons.group_outlined),
            ),
          if (isModerator)
            PopupMenuButton<String>(
              tooltip: 'Community options',
              onSelected: (action) {
                if (action == 'delete') {
                  _deleteCommunity(context, service);
                } else if (action == 'leave') {
                  _leave(context, service);
                }
              },
              itemBuilder: (context) => [
                if (!isOwner)
                  const PopupMenuItem(
                    value: 'leave',
                    child: Text('Leave community'),
                  ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Text('Delete community'),
                ),
              ],
            ),
          if (!isOwner)
            if (!isModerator)
              IconButton(
                tooltip: 'Leave community',
                onPressed: () => _leave(context, service),
                icon: const Icon(Icons.logout_rounded),
              ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (community.description.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 17),
              child: Text(
                community.description,
                style: const TextStyle(fontSize: 13, color: mutedInk),
              ),
            ),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: Text(
              'TEXT CHANNELS',
              style: TextStyle(
                fontSize: 10,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w800,
                color: mutedInk,
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<List<CommunityChannel>>(
              stream: service.watchChannels(community.id),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      _communityLoadError(
                        'Channels could not be loaded.',
                        snapshot.error,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  );
                }
                if (!snapshot.hasData) {
                  return _CommunityLoading(
                    message: 'Waiting for community channels…',
                    onRetry: () => ref.invalidate(communityServiceProvider),
                  );
                }
                final channels = snapshot.data!;
                if (channels.isEmpty) {
                  return Center(
                    child: Text(
                      isModerator
                          ? 'Create a channel to start the conversation.'
                          : 'This community has no text channels yet.',
                      style: const TextStyle(color: mutedInk),
                    ),
                  );
                }
                return ListView.builder(
                  itemCount: channels.length,
                  itemBuilder: (context, index) {
                    final channel = channels[index];
                    return ListTile(
                      leading: const Icon(
                        Icons.tag_rounded,
                        color: violet,
                        size: 21,
                      ),
                      title: Text(
                        channel.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: ink,
                        ),
                      ),
                      subtitle: channel.description.isEmpty
                          ? null
                          : Text(channel.description),
                      trailing: isModerator
                          ? PopupMenuButton<String>(
                              tooltip: 'Channel options',
                              onSelected: (action) {
                                if (action == 'delete') {
                                  _deleteChannel(context, service, channel);
                                }
                              },
                              itemBuilder: (context) => const [
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text('Delete channel'),
                                ),
                              ],
                            )
                          : const Icon(
                              Icons.chevron_right_rounded,
                              color: mutedInk,
                            ),
                      onTap: () => Navigator.push<void>(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => ChannelChatScreen(
                            community: community,
                            channel: channel,
                            userId: userId,
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showInviteCode(
    BuildContext context,
    CommunityService service,
  ) async {
    try {
      final code = await service.getOrCreateInviteCode(
        communityId: community.id,
        ownerId: userId,
      );
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Invite code'),
          content: SelectableText(
            'Share this code with people you want to invite:\n\n$code',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Done'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not load invite code: $error')),
        );
      }
    }
  }

  Future<void> _createChannel(
    BuildContext context,
    CommunityService service,
  ) async {
    final name = TextEditingController();
    final description = TextEditingController();
    final create = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Create a text channel'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'Channel name',
                prefixText: '# ',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: description,
              maxLength: 120,
              decoration: const InputDecoration(labelText: 'Topic (optional)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    if (create != true) {
      name.dispose();
      description.dispose();
      return;
    }
    try {
      await service.createChannel(
        communityId: community.id,
        userId: userId,
        name: name.text,
        description: description.text,
      );
      name.dispose();
      description.dispose();
    } catch (error) {
      name.dispose();
      description.dispose();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not create channel: $error')),
        );
      }
    }
  }

  Future<void> _deleteChannel(
    BuildContext context,
    CommunityService service,
    CommunityChannel channel,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete channel?'),
        content: Text(
          'Delete #${channel.name} and all of its messages? This cannot be undone.',
        ),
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
    );
    if (confirmed != true) return;
    try {
      await service.deleteChannel(
        communityId: community.id,
        channelId: channel.id,
      );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not delete the channel: $error')),
        );
      }
    }
  }

  Future<void> _manageMembers(
    BuildContext context,
    CommunityService service,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * .72,
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.all(18),
                child: Text(
                  'Manage members',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ),
              Expanded(
                child: StreamBuilder(
                  stream: service.watchCommunityMembers(community.id),
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return const Center(
                        child: Text('Members could not be loaded.'),
                      );
                    }
                    if (!snapshot.hasData) {
                      return const Center(
                        child: CircularProgressIndicator(strokeWidth: 2),
                      );
                    }
                    final members = snapshot.data!.docs;
                    return ListView.builder(
                      itemCount: members.length,
                      itemBuilder: (context, index) {
                        final member = members[index];
                        final memberId = member.id;
                        final role =
                            member.data()['role'] as String? ?? 'member';
                        return FutureBuilder<String?>(
                          future: service.getUsername(memberId),
                          builder: (context, profile) {
                            final username = profile.data ?? 'Nexus member';
                            return ListTile(
                              leading: const CircleAvatar(
                                child: Icon(Icons.person_outline_rounded),
                              ),
                              title: Text('@$username'),
                              subtitle: Text(role),
                              trailing:
                                  memberId == community.ownerId ||
                                      memberId == userId
                                  ? null
                                  : PopupMenuButton<String>(
                                      tooltip: 'Manage @$username',
                                      onSelected: (action) async {
                                        try {
                                          if (action == 'admin' ||
                                              action == 'member') {
                                            await service.setMemberRole(
                                              communityId: community.id,
                                              userId: memberId,
                                              role: action,
                                            );
                                          } else if (action == 'remove') {
                                            await _removeMember(
                                              sheetContext,
                                              service,
                                              memberId,
                                              username,
                                            );
                                          }
                                        } catch (error) {
                                          if (sheetContext.mounted) {
                                            ScaffoldMessenger.of(
                                              sheetContext,
                                            ).showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  'Could not update member: $error',
                                                ),
                                              ),
                                            );
                                          }
                                        }
                                      },
                                      itemBuilder: (context) => [
                                        if (role != 'admin')
                                          const PopupMenuItem(
                                            value: 'admin',
                                            child: Text('Make admin'),
                                          ),
                                        if (role == 'admin')
                                          const PopupMenuItem(
                                            value: 'member',
                                            child: Text('Remove admin'),
                                          ),
                                        const PopupMenuItem(
                                          value: 'remove',
                                          child: Text('Remove from community'),
                                        ),
                                      ],
                                    ),
                            );
                          },
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _removeMember(
    BuildContext context,
    CommunityService service,
    String memberId,
    String username,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove member?'),
        content: Text('@$username will lose access to ${community.name}.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await service.removeMember(communityId: community.id, userId: memberId);
  }

  Future<void> _deleteCommunity(
    BuildContext context,
    CommunityService service,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete community?'),
        content: Text(
          'Delete ${community.name}, its channels, messages, and memberships? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete community'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await service.deleteCommunity(
        communityId: community.id,
        actingUserId: userId,
      );
      if (context.mounted) Navigator.pop(context);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not delete community: $error')),
        );
      }
    }
  }

  Future<void> _leave(BuildContext context, CommunityService service) async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Leave this community?'),
        content: Text('You can rejoin ${community.name} later.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    if (leave != true) return;
    try {
      await service.leaveCommunity(community: community, userId: userId);
      if (context.mounted) Navigator.pop(context);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not leave the community: $error')),
        );
      }
    }
  }
}

class _CommunityCard extends StatelessWidget {
  const _CommunityCard({
    required this.community,
    required this.actionLabel,
    required this.actionIcon,
    required this.onTap,
  });

  final Community community;
  final String actionLabel;
  final IconData actionIcon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 9),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
    ),
    child: ListTile(
      contentPadding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
      leading: CircleAvatar(
        backgroundColor: violet.withValues(alpha: .1),
        child: Icon(
          community.isPrivate ? Icons.lock_outline : Icons.groups_2_outlined,
          color: violet,
        ),
      ),
      title: Text(
        community.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 14,
          color: ink,
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Text(
        community.description.isEmpty
            ? (community.isPrivate ? 'Invite-only' : 'Public community')
            : community.description,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 11, color: mutedInk),
      ),
      trailing: TextButton.icon(
        onPressed: onTap,
        icon: Icon(actionIcon, size: 16),
        label: Text(actionLabel),
      ),
      onTap: onTap,
    ),
  );
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, required this.trailing});

  final String title;
  final String trailing;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Text(
        title,
        style: const TextStyle(
          fontSize: 10,
          letterSpacing: 1.3,
          fontWeight: FontWeight.w800,
          color: mutedInk,
        ),
      ),
      const SizedBox(width: 8),
      Text(
        trailing,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: violet,
        ),
      ),
    ],
  );
}

class _EmptyCommunityCard extends StatelessWidget {
  const _EmptyCommunityCard({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(19),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: violet, size: 22),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: ink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                message,
                style: const TextStyle(
                  fontSize: 11,
                  height: 1.4,
                  color: mutedInk,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _CommunityLoadError extends StatelessWidget {
  const _CommunityLoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(25),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Try again'),
          ),
        ],
      ),
    ),
  );
}

String _communityLoadError(String message, Object? error) {
  if (error is FirebaseException) return '$message (${error.code})';
  if (error is TimeoutException) {
    return '$message (Firebase did not respond in time)';
  }
  return message;
}

class _CommunityLoading extends StatefulWidget {
  const _CommunityLoading({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  State<_CommunityLoading> createState() => _CommunityLoadingState();
}

class _CommunityLoadingState extends State<_CommunityLoading> {
  Timer? _timer;
  bool _timedOut = false;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 15), () {
      if (mounted) setState(() => _timedOut = true);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_timedOut) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }
    return _CommunityLoadError(
      message: '${widget.message} Check your connection, then retry.',
      onRetry: () {
        setState(() => _timedOut = false);
        _startTimer();
        widget.onRetry();
      },
    );
  }
}
