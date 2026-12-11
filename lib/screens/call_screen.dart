import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexus/models/nexus_user.dart';
import 'package:nexus/providers/app_providers.dart';
import 'package:nexus/services/firebase_services.dart';
import 'package:nexus/utils/app_theme.dart';
import 'package:nexus/widgets/profile_avatar.dart';

class CallScreen extends ConsumerStatefulWidget {
  const CallScreen({
    required this.person,
    this.callId,
    this.incoming = false,
    this.isVideo = true,
    super.key,
  });

  final NexusUser person;
  final String? callId;
  final bool incoming;
  final bool isVideo;

  @override
  ConsumerState<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends ConsumerState<CallScreen> {
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _callSubscription;
  CallService? _calls;
  String? _activeCallId;
  String? _callStatus;
  String? _setupError;
  bool _muted = false;
  bool _remoteMuted = false;
  bool _closing = false;
  bool _allowPop = false;
  final Stopwatch _duration = Stopwatch();
  Timer? _clockTimer;

  @override
  void initState() {
    super.initState();
    _startCall();
  }

  Future<void> _startCall() async {
    if (!ref.read(firebaseReadyProvider) ||
        FirebaseAuth.instance.currentUser == null) {
      setState(
        () => _setupError =
            'Sign in and connect Firebase to start a simulated call.',
      );
      return;
    }

    final user = FirebaseAuth.instance.currentUser!;
    final calls = ref.read(callServiceProvider);
    _calls = calls;
    try {
      if (widget.incoming) {
        final callId = widget.callId;
        if (callId == null) {
          throw StateError('The incoming call is missing its ID.');
        }
        final call = await calls.getCall(callId);
        final data = call.data();
        if (!call.exists ||
            data == null ||
            data['status'] != 'ringing' ||
            data['members'] is! List ||
            !(data['members'] as List).contains(user.uid)) {
          throw StateError('This call is no longer available.');
        }
        _activeCallId = callId;
        await calls.updateStatus(callId, 'active');
      } else {
        final communityService = ref.read(communityServiceProvider);
        final conversationId = calls.conversationId(user.uid, widget.person.id);
        await communityService.ensureDirectConversation(
          firstUserId: user.uid,
          secondUserId: widget.person.id,
        );
        _activeCallId = await calls.createCall(
          callerId: user.uid,
          callerName:
              user.displayName ??
              user.email?.split('@').first ??
              'Nexus member',
          callerPhotoUrl: user.photoURL ?? '',
          recipientId: widget.person.id,
          conversationId: conversationId,
          video: widget.isVideo,
        );
      }

      if (!mounted) {
        await _endCall();
        return;
      }
      _callSubscription = FirebaseFirestore.instance
          .collection('calls')
          .doc(_activeCallId)
          .snapshots()
          .listen(
            _handleCallUpdate,
            onError: (Object error) {
              debugPrint('Simulated call listener failed: $error');
              if (mounted) {
                setState(
                  () => _setupError =
                      'Call updates stopped. Check your connection.',
                );
              }
            },
          );
    } catch (error) {
      final callId = _activeCallId;
      if (callId != null) {
        try {
          await calls.updateStatus(callId, 'ended');
        } catch (statusError) {
          debugPrint('Could not close the failed call: $statusError');
        }
      }
      debugPrint('Simulated call setup failed: $error');
      if (mounted) {
        setState(
          () => _setupError = 'Could not start the call. Check your connection and Firestore rules.',
        );
      }
    }
  }

  void _handleCallUpdate(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    if (!snapshot.exists) {
      unawaited(_closeCall());
      return;
    }
    final data = snapshot.data();
    final status = data?['status'] as String?;
    if (status == 'ended' || status == 'declined') {
      unawaited(_closeCall());
      return;
    }
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;
    final mutedBy = data?['mutedBy'];
    final remoteMuted =
        currentUserId != null &&
        mutedBy is Map &&
        mutedBy.entries.any(
          (entry) => entry.key != currentUserId && entry.value == true,
        );

    if (status == 'active' && !_duration.isRunning) {
      _duration.start();
      _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    }
    if (mounted) {
      setState(() {
        _callStatus = status;
        _remoteMuted = remoteMuted;
        _muted = mutedBy is Map && mutedBy[currentUserId] == true;
      });
    }
  }

  Future<void> _toggleMute() async {
    final callId = _activeCallId;
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (callId == null || userId == null || _closing) return;
    final nextMuted = !_muted;
    setState(() => _muted = nextMuted);
    try {
      await _calls!.setMuted(callId: callId, userId: userId, muted: nextMuted);
    } catch (error) {
      debugPrint('Could not update simulated mute state: $error');
      if (mounted) {
        setState(() => _muted = !nextMuted);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not sync mute status. Try again.'),
          ),
        );
      }
    }
  }

  Future<void> _endCall() async {
    if (_closing) return;
    final callId = _activeCallId;
    if (callId == null) {
      await _closeCall();
      return;
    }
    try {
      await _calls!.updateStatus(callId, 'ended');
      await _closeCall();
    } catch (error) {
      debugPrint('Could not end simulated call: $error');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not end the call for both people. Try again.'),
          ),
        );
      }
    }
  }

  Future<void> _closeCall() async {
    if (_closing) return;
    _closing = true;
    _duration.stop();
    _clockTimer?.cancel();
    await _callSubscription?.cancel();
    if (!mounted) return;
    setState(() => _allowPop = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    });
  }

  @override
  void dispose() {
    _duration.stop();
    _clockTimer?.cancel();
    _callSubscription?.cancel();
    final callId = _activeCallId;
    if (callId != null && !_closing) {
      _calls!.updateStatus(callId, 'ended').catchError((Object error) {
        debugPrint('Could not end simulated call while leaving: $error');
      });
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope<void>(
    canPop: _allowPop,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) unawaited(_endCall());
    },
    child: Scaffold(
      backgroundColor: const Color(0xFF171723),
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(28, 40, 28, 170),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ProfileAvatar(
                        imageUrl: widget.person.photoUrl,
                        size: 138,
                        border: true,
                      ),
                      const SizedBox(height: 20),
                      Text(
                        widget.person.displayName,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 23,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _statusLabel(),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                        ),
                      ),
                      if (_remoteMuted) ...[
                        const SizedBox(height: 12),
                        Text(
                          '@${widget.person.username} muted their microphone',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                      if (_setupError != null) ...[
                        const SizedBox(height: 14),
                        Text(
                          _setupError!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 18,
              right: 18,
              bottom: 132,
              child: Text(
                'SIMULATED ${widget.isVideo ? 'VIDEO' : 'AUDIO'} CALL · NO MEDIA IS TRANSMITTED',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white54,
                  fontSize: 9,
                  letterSpacing: 1,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 35,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _CallControl(
                    icon: _muted ? Icons.mic_off_rounded : Icons.mic_rounded,
                    label: _muted ? 'Unmute' : 'Mute',
                    active: _muted,
                    onTap: () => unawaited(_toggleMute()),
                  ),
                  const SizedBox(width: 38),
                  GestureDetector(
                    onTap: () => unawaited(_endCall()),
                    child: Container(
                      width: 61,
                      height: 61,
                      decoration: const BoxDecoration(
                        color: Color(0xFFE7565A),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.call_end_rounded,
                        color: Colors.white,
                        size: 27,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              top: 10,
              left: 10,
              child: IconButton(
                onPressed: () => unawaited(_endCall()),
                icon: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: Colors.white,
                  size: 30,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  String _statusLabel() {
    if (_setupError != null) return 'Call unavailable';
    if (_callStatus == 'active') {
      return 'Connected · ${_formatDuration(_duration.elapsed)}';
    }
    if (_callStatus == 'ringing') return 'Ringing @${widget.person.username}…';
    return 'Starting simulated call…';
  }

  String _formatDuration(Duration duration) =>
      '${duration.inMinutes.toString().padLeft(2, '0')}:${(duration.inSeconds % 60).toString().padLeft(2, '0')}';
}

class _CallControl extends StatelessWidget {
  const _CallControl({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Column(
      children: [
        Container(
          width: 53,
          height: 53,
          decoration: BoxDecoration(
            color: active ? Colors.white : Colors.white.withValues(alpha: .16),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: active ? ink : Colors.white, size: 22),
        ),
        const SizedBox(height: 7),
        Text(
          label,
          style: const TextStyle(fontSize: 10, color: Colors.white70),
        ),
      ],
    ),
  );
}
