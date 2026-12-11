import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexus/providers/app_providers.dart';
import 'package:nexus/services/ocr_service.dart';
import 'package:nexus/utils/app_theme.dart';
import 'package:nexus/widgets/profile_avatar.dart';
import 'package:nexus/widgets/sign_in_prompt.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _picker = ImagePicker();
  final _ocr = OcrService();
  bool _recognizing = false;
  String? _recognizedText;

  @override
  void dispose() {
    _ocr.dispose();
    super.dispose();
  }

  Future<void> _scanImage() async {
    XFile? image;
    try {
      image = await _picker.pickImage(source: ImageSource.gallery);
    } catch (error) {
      debugPrint('OCR image picker failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open your photos.')),
        );
      }
      return;
    }
    if (image == null) return;
    setState(() => _recognizing = true);
    try {
      final text = await _ocr.recognize(File(image.path));
      if (mounted) {
        setState(
          () => _recognizedText = text.isEmpty
              ? 'No readable text found in this image.'
              : text,
        );
      }
    } catch (error) {
      debugPrint('On-device text recognition failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not read text from that image.')),
        );
      }
    } finally {
      if (mounted) setState(() => _recognizing = false);
    }
  }

  Future<void> _signOut() async {
    try {
      await ref.read(authServiceProvider).signOut();
    } catch (error) {
      debugPrint('Sign out failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Could not sign out.')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready = ref.watch(firebaseReadyProvider);
    final user = ready ? FirebaseAuth.instance.currentUser : null;
    if (user == null) {
      return Scaffold(
        body: SignInPrompt(
          firebaseReady: ready,
          title: ready ? 'Your Nexus account' : 'Firebase setup required',
          message: ready
              ? 'Sign in to manage your account and keep your Nexus data synced.'
              : 'Configure Firebase before creating an account. Follow the setup guide in README.md.',
        ),
      );
    }
    return ListView(
      key: const PageStorageKey('profile'),
      padding: const EdgeInsets.fromLTRB(21, 22, 21, 30),
      children: [
        Text('Your account', style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 6),
        const Text(
          'Manage your Nexus profile and preferences.',
          style: TextStyle(fontSize: 13, color: mutedInk),
        ),
        const SizedBox(height: 20),
        _accountCard(user),
        const SizedBox(height: 24),
        const Text(
          'TOOLS',
          style: TextStyle(
            fontSize: 10,
            letterSpacing: 1.3,
            fontWeight: FontWeight.w800,
            color: mutedInk,
          ),
        ),
        const SizedBox(height: 7),
        _SettingTile(
          icon: Icons.document_scanner_outlined,
          title: 'Read text from an image',
          subtitle: 'On-device text recognition using ML Kit',
          trailing: _recognizing
              ? const SizedBox(
                  width: 17,
                  height: 17,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : null,
          onTap: _recognizing ? null : _scanImage,
        ),
        if (_recognizedText != null)
          Container(
            margin: const EdgeInsets.only(top: 5, bottom: 12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(15),
            ),
            child: SelectableText(
              _recognizedText!,
              style: const TextStyle(fontSize: 12, color: ink),
            ),
          ),
        _SettingTile(
          icon: Icons.notifications_none_rounded,
          title: 'In-app notifications',
          subtitle: 'Message alerts appear while Nexus is open. Background push is not configured.',
          onTap: () => showDialog<void>(
            context: context,
            builder: (dialogContext) => AlertDialog(
              title: const Text('In-app notifications'),
              content: const Text(
                'Nexus shows new direct and community messages while the app is open. Background push notifications require a trusted server to send them.',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('OK'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Center(
          child: TextButton.icon(
            onPressed: _signOut,
            icon: const Icon(Icons.logout_rounded, size: 18),
            label: const Text('Sign out'),
          ),
        ),
        const Center(
          child: Text(
            'NEXUS · GAMERS AND DEVELOPERS',
            style: TextStyle(fontSize: 8, letterSpacing: 1.1, color: mutedInk),
          ),
        ),
      ],
    );
  }

  Widget _accountCard(User user) =>
      StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .snapshots(),
        builder: (context, snapshot) {
          final profile = snapshot.data?.data();
          final username = profile?['username'] as String?;
          final displayName = profile?['displayName'] as String?;
          final photoUrl =
              profile?['photoUrl'] as String? ?? user.photoURL ?? '';
          return Container(
            padding: const EdgeInsets.all(17),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              children: [
                ProfileAvatar(imageUrl: photoUrl, size: 56),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayName?.isNotEmpty == true
                            ? displayName!
                            : (username == null
                                  ? 'Loading profile…'
                                  : '@$username'),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: ink,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        username == null
                            ? user.email ?? ''
                            : '@$username  ·  ${user.email ?? ''}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 10, color: mutedInk),
                      ),
                      if (snapshot.hasError)
                        const Text(
                          'Profile could not be loaded.',
                          style: TextStyle(fontSize: 10, color: Colors.red),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      );
}

class _SettingTile extends StatelessWidget {
  const _SettingTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
    leading: Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: violet.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Icon(icon, size: 20, color: violet),
    ),
    title: Text(
      title,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
    ),
    subtitle: Text(
      subtitle,
      style: const TextStyle(fontSize: 10, color: mutedInk),
    ),
    trailing:
        trailing ?? const Icon(Icons.chevron_right_rounded, color: mutedInk),
    onTap: onTap,
  );
}
