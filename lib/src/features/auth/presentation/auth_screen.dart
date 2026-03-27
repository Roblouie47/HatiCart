import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/widgets/app_page_layout.dart';
import '../../../core/widgets/gradient_header.dart';
import '../../settings/application/settings_provider.dart';
import '../application/auth_providers.dart';
import '../domain/auth_models.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key, this.redirectTo = '/dashboard'});

  final String redirectTo;

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _signInKey = GlobalKey<FormState>();
  final _signUpKey = GlobalKey<FormState>();
  final _signInEmailController = TextEditingController();
  final _signInPasswordController = TextEditingController();
  final _signUpNameController = TextEditingController();
  final _signUpEmailController = TextEditingController();
  final _signUpPasswordController = TextEditingController();

  bool _isRegister = false;
  bool _isSaving = false;

  @override
  void dispose() {
    _signInEmailController.dispose();
    _signInPasswordController.dispose();
    _signUpNameController.dispose();
    _signUpEmailController.dispose();
    _signUpPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authSessionProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: session.when(
        data: (value) {
          if (value.isAuthenticated) {
            return _SignedInState(
              session: value,
              onContinue: () => context.go(widget.redirectTo),
              onLogout: () async {
                await ref.read(authControllerProvider).signOut();
              },
            );
          }

          return AppPageLayout(
            topSafeArea: false,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            header: GradientHeader(
              title: 'Online households',
              subtitle: value.message,
            ),
            children: [
              if (!value.canUseOnlineSync)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Text(
                      'Add your real Firebase configuration later to enable online accounts and syncing. Local HatiCart features still work now.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                )
              else
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      children: [
                        SegmentedButton<bool>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment<bool>(
                              value: false,
                              label: Text('Sign in'),
                            ),
                            ButtonSegment<bool>(
                              value: true,
                              label: Text('Create'),
                            ),
                          ],
                          selected: {_isRegister},
                          onSelectionChanged: (selection) {
                            setState(() => _isRegister = selection.first);
                          },
                        ),
                        const SizedBox(height: 20),
                        _isRegister ? _buildSignUpForm() : _buildSignInForm(),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
        loading: () => const AppPageLayout(
          topSafeArea: false,
          padding: EdgeInsets.fromLTRB(20, 12, 20, 32),
          header: GradientHeader(
            title: 'Online households',
            subtitle: 'Checking your account status.',
          ),
          children: [Center(child: CircularProgressIndicator())],
        ),
        error: (error, _) => AppPageLayout(
          topSafeArea: false,
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          header: const GradientHeader(
            title: 'Online households',
            subtitle: 'There was a problem loading your account.',
          ),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Text(error.toString()),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSignInForm() {
    return Form(
      key: _signInKey,
      child: Column(
        children: [
          TextFormField(
            controller: _signInEmailController,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.username],
            decoration: const InputDecoration(labelText: 'Email'),
            validator: _validateEmail,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _signInPasswordController,
            obscureText: true,
            autofillHints: const [AutofillHints.password],
            decoration: const InputDecoration(labelText: 'Password'),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Password is required';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _isSaving ? null : _signIn,
            child: Text(_isSaving ? 'Signing in...' : 'Sign in'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: _isSaving ? null : _showResetDialog,
            child: const Text('Forgot password?'),
          ),
        ],
      ),
    );
  }

  Widget _buildSignUpForm() {
    return Form(
      key: _signUpKey,
      child: Column(
        children: [
          TextFormField(
            controller: _signUpNameController,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Display name'),
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return 'Display name is required';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _signUpEmailController,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Email'),
            validator: _validateEmail,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _signUpPasswordController,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Password'),
            validator: (value) {
              if (value == null || value.trim().length < 6) {
                return 'Use at least 6 characters';
              }
              return null;
            },
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _isSaving ? null : _signUp,
            child: Text(_isSaving ? 'Creating...' : 'Create account'),
          ),
        ],
      ),
    );
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty || !email.contains('@')) {
      return 'Enter a valid email';
    }
    return null;
  }

  Future<void> _signIn() async {
    if (!_signInKey.currentState!.validate()) {
      return;
    }
    await _runGuarded(() async {
      await ref
          .read(authControllerProvider)
          .signIn(
            email: _signInEmailController.text,
            password: _signInPasswordController.text,
          );
      await ref
          .read(settingsControllerProvider)
          .update(onboardingCompleted: true);
      if (!mounted) {
        return;
      }
      context.go(widget.redirectTo);
    });
  }

  Future<void> _signUp() async {
    if (!_signUpKey.currentState!.validate()) {
      return;
    }
    await _runGuarded(() async {
      await ref
          .read(authControllerProvider)
          .signUp(
            email: _signUpEmailController.text,
            password: _signUpPasswordController.text,
            displayName: _signUpNameController.text,
          );
      await ref
          .read(settingsControllerProvider)
          .update(onboardingCompleted: true);
      if (!mounted) {
        return;
      }
      context.go(widget.redirectTo);
    });
  }

  Future<void> _showResetDialog() async {
    final controller = TextEditingController(text: _signInEmailController.text);
    final messenger = ScaffoldMessenger.of(context);
    final email = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Reset password'),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Email'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.of(dialogContext).pop(controller.text.trim()),
              child: const Text('Send'),
            ),
          ],
        );
      },
    );
    controller.dispose();

    if (email == null || email.isEmpty) {
      return;
    }

    await _runGuarded(() async {
      await ref.read(authControllerProvider).sendPasswordReset(email);
      messenger.showSnackBar(
        SnackBar(content: Text('Reset email sent to $email.')),
      );
    });
  }

  Future<void> _runGuarded(Future<void> Function() action) async {
    setState(() => _isSaving = true);
    try {
      await action();
    } catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.toString())));
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }
}

class _SignedInState extends StatelessWidget {
  const _SignedInState({
    required this.session,
    required this.onContinue,
    required this.onLogout,
  });

  final AuthSession session;
  final VoidCallback onContinue;
  final Future<void> Function() onLogout;

  @override
  Widget build(BuildContext context) {
    final profile = session.profile!;

    return AppPageLayout(
      topSafeArea: false,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      header: const GradientHeader(
        title: 'Online households',
        subtitle: 'Your account is ready for shared syncing.',
      ),
      children: [
        Card(
          child: ListTile(
            leading: const CircleAvatar(child: Icon(Icons.person_outline)),
            title: Text(profile.displayName),
            subtitle: Text(profile.email),
          ),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: onContinue,
          child: const Text('Continue'),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: onLogout,
          child: const Text('Log out'),
        ),
      ],
    );
  }
}
