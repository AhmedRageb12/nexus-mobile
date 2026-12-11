import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nexus/providers/app_providers.dart';
import 'package:nexus/services/firebase_services.dart';
import 'package:nexus/utils/username.dart';
import 'package:nexus/utils/app_theme.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});
  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _creating = false;
  bool _busy = false;
  bool _obscure = true;

  @override
  void dispose() {
    _username.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit({bool google = false}) async {
    if (!google && !_formKey.currentState!.validate()) return;
    if (!ref.read(firebaseReadyProvider)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Add Firebase configuration to enable account sign-in.',
          ),
        ),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final service = ref.read(authServiceProvider);
      if (google) {
        await service.signInWithGoogle();
      } else if (_creating) {
        await service.createAccount(
          _email.text.trim(),
          _password.text,
          _username.text,
        );
      } else {
        await service.signIn(_email.text.trim(), _password.text);
      }
      if (mounted) Navigator.pop(context);
    } catch (error) {
      debugPrint('Authentication failed: $error');
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_authError(error))));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _authError(Object error) {
    if (error is UsernameAlreadyTaken) {
      return 'That username is already in use. Try another one.';
    }
    if (error is FormatException) return error.message.toString();
    final message = error.toString().toLowerCase();
    if (message.contains('wrong-password') ||
        message.contains('invalid-credential')) {
      return 'That email and password combination didn’t work.';
    }
    if (message.contains('email-already-in-use')) {
      return 'An account already uses this email.';
    }
    if (message.contains('weak-password')) {
      return 'Choose a stronger password with at least 6 characters.';
    }
    if (message.contains('network-request-failed')) {
      return 'You seem to be offline. Try again when you’re connected.';
    }
    if (message.contains('permission-denied')) {
      return 'Firebase rules rejected this account setup. Deploy the Nexus rules and try again.';
    }
    return 'We couldn’t complete sign-in. Please try again.';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        onPressed: () => Navigator.pop(context),
        icon: const Icon(Icons.close_rounded),
      ),
    ),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 22, 24, 30),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: violet.withValues(alpha: .11),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Icon(Icons.hub_rounded, color: violet, size: 29),
              ),
              const SizedBox(height: 20),
              Text(
                _creating ? 'Join your community.' : 'Welcome back.',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 8),
              Text(
                _creating
                    ? 'Create your account and choose a username people can find.'
                    : 'Sign in to your communities and conversations.',
                style: const TextStyle(fontSize: 13, color: mutedInk),
              ),
              const SizedBox(height: 27),
              if (_creating) ...[
                TextFormField(
                  controller: _username,
                  textCapitalization: TextCapitalization.none,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: const InputDecoration(
                    labelText: 'Username',
                    prefixText: '@',
                    prefixIcon: Icon(Icons.alternate_email_rounded),
                  ),
                  validator: (value) => value == null || !isValidUsername(value)
                      ? 'Use 3–20 characters: letters, numbers, underscores; start with a letter.'
                      : null,
                ),
                const SizedBox(height: 13),
              ],
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                decoration: const InputDecoration(
                  labelText: 'Email address',
                  prefixIcon: Icon(Icons.mail_outline_rounded),
                ),
                validator: (value) => value == null || !value.contains('@')
                    ? 'Enter a valid email address.'
                    : null,
              ),
              const SizedBox(height: 13),
              TextFormField(
                controller: _password,
                obscureText: _obscure,
                autofillHints: const [AutofillHints.password],
                decoration: InputDecoration(
                  labelText: 'Password',
                  prefixIcon: const Icon(Icons.lock_outline_rounded),
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
                validator: (value) => value == null || value.length < 6
                    ? 'Use at least 6 characters.'
                    : null,
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: _busy ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: violet,
                  minimumSize: const Size.fromHeight(52),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
                child: _busy
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : Text(
                        _creating ? 'Create account' : 'Sign in',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
              ),
              const SizedBox(height: 18),
              const Row(
                children: [
                  Expanded(child: Divider()),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      'OR',
                      style: TextStyle(fontSize: 10, color: mutedInk),
                    ),
                  ),
                  Expanded(child: Divider()),
                ],
              ),
              const SizedBox(height: 17),
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _submit(google: true),
                icon: const Icon(Icons.g_mobiledata_rounded, size: 25),
                label: const Text('Continue with Google'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  foregroundColor: ink,
                  side: BorderSide(color: ink.withValues(alpha: .12)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() => _creating = !_creating),
                child: Text(
                  _creating
                      ? 'Already have an account? Sign in'
                      : 'New here? Create an account',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
