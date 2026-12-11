import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexus/providers/app_providers.dart';
import 'package:nexus/screens/auth_screen.dart';
import 'package:nexus/utils/app_theme.dart';

class CallsScreen extends ConsumerWidget {
  const CallsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final firebaseReady = ref.watch(firebaseReadyProvider);
    final user = firebaseReady ? FirebaseAuth.instance.currentUser : null;
    return ListView(
      key: const PageStorageKey('calls'),
      padding: const EdgeInsets.fromLTRB(22, 24, 22, 30),
      children: [
        Text('Calls', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 7),
        const Text(
          'Talk face to face with people you already know on Nexus.',
          style: TextStyle(fontSize: 13, color: mutedInk),
        ),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.all(21),
          decoration: BoxDecoration(
            color: const Color(0xFFECE9FF),
            borderRadius: BorderRadius.circular(23),
          ),
          child: const Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Make it face to face.',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: ink,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Start a private video call from any direct conversation.',
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.4,
                        color: Color(0xFF686381),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: 12),
              Icon(Icons.videocam_rounded, color: violet, size: 34),
            ],
          ),
        ),
        const SizedBox(height: 25),
        const Text(
          'RECENT CALLS',
          style: TextStyle(
            fontSize: 10,
            letterSpacing: 1.3,
            fontWeight: FontWeight.w800,
            color: mutedInk,
          ),
        ),
        const SizedBox(height: 9),
        if (!firebaseReady)
          const _CallsMessage(
            text: 'Connect a Firebase project to save and receive calls.',
          )
        else if (user == null)
          _CallsMessage(
            text: 'Sign in to see your call history.',
            action: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => const AuthScreen()),
              ),
              child: const Text('Sign in'),
            ),
          )
        else
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance
                .collection('calls')
                .where('members', arrayContains: user.uid)
                .limit(30)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const _CallsMessage(
                  text: 'Call history could not be loaded. Check your connection and retry.',
                );
              }
              if (!snapshot.hasData) {
                return const Padding(
                  padding: EdgeInsets.all(28),
                  child: Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                );
              }
              final calls = snapshot.data!.docs.toList()
                ..sort((first, second) {
                  final firstTime = first.data()['createdAt'] as Timestamp?;
                  final secondTime = second.data()['createdAt'] as Timestamp?;
                  return (secondTime?.millisecondsSinceEpoch ?? 0).compareTo(
                    firstTime?.millisecondsSinceEpoch ?? 0,
                  );
                });
              if (calls.isEmpty) {
                return const _CallsMessage(
                  text: 'Your completed and missed calls will appear here.',
                );
              }
              return Column(
                children: calls.map((call) {
                  final data = call.data();
                  final outgoing = data['callerId'] == user.uid;
                  final status = data['status'] as String? ?? 'ended';
                  final isVideo = data['callType'] != 'audio';
                  final icon = status == 'declined'
                      ? Icons.call_missed_rounded
                      : outgoing
                      ? Icons.call_made_rounded
                      : Icons.call_received_rounded;
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(vertical: 3),
                    leading: CircleAvatar(
                      backgroundColor: violet.withValues(alpha: .1),
                      child: Icon(icon, color: violet),
                    ),
                    title: Text(
                      '${outgoing ? 'Outgoing' : 'Incoming'} ${isVideo ? 'video' : 'audio'} call',
                      style: const TextStyle(
                        color: ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      status == 'declined' ? 'Missed or declined' : status,
                      style: const TextStyle(fontSize: 11, color: mutedInk),
                    ),
                    trailing: Icon(
                      isVideo ? Icons.videocam_outlined : Icons.call_outlined,
                      color: mutedInk,
                    ),
                  );
                }).toList(),
              );
            },
          ),
        const SizedBox(height: 20),
        const Center(
          child: Text(
            'Calls are private and never recorded.',
            style: TextStyle(fontSize: 10, color: mutedInk),
          ),
        ),
      ],
    );
  }
}

class _CallsMessage extends StatelessWidget {
  const _CallsMessage({required this.text, this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      children: [
        Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, color: mutedInk),
        ),
        ?action,
      ],
    ),
  );
}
