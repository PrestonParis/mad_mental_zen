import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/app_services.dart';
import '../services/auth_service.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});
  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _creating = false;
  bool _busy = false;
  String? _error;
  String? _info;

  Future<void> _run(Future<String?> Function() action, {String? success, String? event}) async {
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    final err = await action();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = err;
      if (err == null) _info = success;
    });
    if (err == null && event != null) {
      final a = context.read<AppServices>().analytics;
      event == 'sign_up' ? a.signUp('password') : a.login(event);
    }
  }

  void _submit() {
    final v = validateCredentials(_email.text, _password.text);
    if (v != null) {
      setState(() => _error = v);
      return;
    }
    final auth = context.read<AuthService>();
    _creating
        ? _run(() => auth.signUp(_email.text, _password.text), event: 'sign_up')
        : _run(() => auth.signIn(_email.text, _password.text), event: 'password');
  }

  void _reset() {
    if (!_email.text.contains('@')) {
      setState(() => _error = 'Enter your email first, then tap "Forgot password".');
      return;
    }
    _run(() => context.read<AuthService>().resetPassword(_email.text),
        success: 'If an account exists for that email, a reset link is on its way.');
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.spa, size: 56),
                  const SizedBox(height: 8),
                  Text('Mental Zen', style: t.headlineMedium, textAlign: TextAlign.center),
                  Text('A private place to check in with yourself.', textAlign: TextAlign.center, style: t.bodyMedium),
                  const SizedBox(height: 24),
                  TextField(
                    key: const Key('email'),
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('password'),
                    controller: _password,
                    obscureText: true,
                    decoration: const InputDecoration(labelText: 'Password', border: OutlineInputBorder()),
                    onSubmitted: (_) => _submit(),
                  ),
                  const SizedBox(height: 12),
                  if (_error != null)
                    Text(_error!, key: const Key('auth-error'), style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  if (_info != null) Text(_info!),
                  const SizedBox(height: 12),
                  FilledButton(
                    key: const Key('submit'),
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : Text(_creating ? 'Create account' : 'Sign in'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : () => _run(() => context.read<AuthService>().signInWithGoogle(), event: 'google'),
                    icon: const Icon(Icons.g_mobiledata),
                    label: const Text('Continue with Google'),
                  ),
                  TextButton(
                    onPressed: () => setState(() {
                      _creating = !_creating;
                      _error = null;
                    }),
                    child: Text(_creating ? 'I already have an account' : 'Create a new account'),
                  ),
                  if (!_creating) TextButton(onPressed: _busy ? null : _reset, child: const Text('Forgot password')),
                  const SizedBox(height: 12),
                  Text(
                    'Your journal and moods are private to your account. Mental Zen is not a medical service.',
                    textAlign: TextAlign.center,
                    style: t.bodySmall,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
