import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/auth_providers.dart';
import '../../services/auth_service.dart';
import 'auth_scaffold.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;

    setState(() => _submitting = true);
    try {
      await ref
          .read(authServiceProvider)
          .register(email: _email.text, password: _password.text);
      // On success the AuthGate lands on the Dashboard; pop the register route
      // so back doesn't return here.
      if (mounted) Navigator.of(context).pop();
    } on AuthFailure catch (f) {
      if (mounted) setState(() => _error = f.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Create your account',
      subtitle: 'One account controls your curtain from anywhere.',
      formKey: _formKey,
      error: _error,
      children: [
        AuthTextField(
          controller: _email,
          label: 'Email',
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          validator: (v) =>
              (v == null || !v.contains('@')) ? 'Enter a valid email' : null,
        ),
        const SizedBox(height: 14),
        AuthTextField(
          controller: _password,
          label: 'Password',
          obscure: true,
          textInputAction: TextInputAction.next,
          // Validate at least 6 characters before calling Firebase (Section 4).
          validator: (v) =>
              (v == null || v.length < 6) ? 'Use at least 6 characters' : null,
        ),
        const SizedBox(height: 14),
        AuthTextField(
          controller: _confirm,
          label: 'Confirm password',
          obscure: true,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
          validator: (v) =>
              v != _password.text ? 'Passwords don\'t match' : null,
        ),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox(
                  height: 22,
                  width: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Create account'),
        ),
        const SizedBox(height: 8),
        AuthFooterLink(
          leading: 'Already have an account?',
          action: 'Sign in',
          onTap: _submitting ? null : () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
