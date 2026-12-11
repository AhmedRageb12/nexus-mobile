import 'package:material_ui/material_ui.dart';
import 'package:nexus/screens/auth_screen.dart';
import 'package:nexus/utils/app_theme.dart';

class SignInPrompt extends StatelessWidget {
  const SignInPrompt({
    required this.firebaseReady,
    required this.title,
    required this.message,
    super.key,
  });

  final bool firebaseReady;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 66,
            height: 66,
            decoration: BoxDecoration(
              color: violet.withValues(alpha: .1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(
              firebaseReady
                  ? Icons.lock_person_outlined
                  : Icons.cloud_off_outlined,
              color: violet,
              size: 31,
            ),
          ),
          const SizedBox(height: 17),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, height: 1.5, color: mutedInk),
          ),
          if (firebaseReady) ...[
            const SizedBox(height: 17),
            FilledButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => const AuthScreen()),
              ),
              child: const Text('Sign in or create account'),
            ),
          ],
        ],
      ),
    ),
  );
}
