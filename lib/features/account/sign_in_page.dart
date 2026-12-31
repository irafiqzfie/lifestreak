import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../settings/settings_controller.dart';
import 'account_service.dart';
import 'apple_button.dart';

/// Signs in or creates an account with an email address and a password.
class SignInPage extends ConsumerStatefulWidget {
  const SignInPage({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const SignInPage()));

  @override
  ConsumerState<SignInPage> createState() => _SignInPageState();
}

class _SignInPageState extends ConsumerState<SignInPage> {
  static final _emailShape = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$');
  static const _shortest = 8;

  final _email = TextEditingController(), _password = TextEditingController();
  bool _creating = false, _busy = false;
  String? _emailProblem, _passwordProblem, _note;
  int _wrongFields = 0, _wrongNotes = 0;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _switch() => setState(() {
    _creating = !_creating;
    _emailProblem = _passwordProblem = _note = null;
  });

  Future<void> _run(Future<void> Function(String email) action) =>
      _attempt(() async {
        final email = _email.text.trim();
        if (!_emailShape.hasMatch(email)) {
          _emailProblem = 'That doesn’t look like an email address.';
        } else {
          await action(email);
        }
      });

  Future<void> _attempt(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _emailProblem = _passwordProblem = _note = null;
    });
    var failed = false;
    try {
      await action();
    } on AccountProblem catch (problem) {
      failed = true;
      switch (problem) {
        case AccountProblem.wrongDetails:
          _passwordProblem = 'That email and password don’t match.';
        case AccountProblem.emailTaken:
          _emailProblem = 'This email already has an account. Try signing in.';
        case AccountProblem.weakPassword:
          _passwordProblem = 'Please choose a longer password.';
        case AccountProblem.tooManyTries:
          _note = 'Too many tries. Please wait a few minutes.';
        case AccountProblem.cancelled:
          break;
        case AccountProblem.offline:
          _note = 'You seem to be offline. Please try again later.';
        case AccountProblem.other:
          _note = 'That didn’t work. Please try again later.';
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          if (_emailProblem != null || _passwordProblem != null) {
            _wrongFields++;
          } else if (failed && _note != null) {
            _wrongNotes++;
          }
        });
      }
    }
  }

  Future<void> _submit() => _run((email) async {
    final service = ref.read(accountServiceProvider)!;
    final password = _password.text;
    if (_creating && password.length < _shortest) {
      _passwordProblem = 'Use at least $_shortest characters.';
    } else if (password.isEmpty) {
      _passwordProblem = 'Enter your password.';
    } else {
      await (_creating
          ? service.create(email, password)
          : service.signIn(email, password));
      TextInput.finishAutofillContext();
    }
  });

  Future<void> _reset() => _run((email) async {
    await ref.read(accountServiceProvider)!.resetPassword(email);
    _note =
        'If $email has an account, a link to choose a new password is on '
        'its way.';
  });

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(accountServiceProvider)!;
    ref.listen(accountProvider, (_, account) {
      if (account == null) return;
      ref.read(settingsProvider.notifier).setWelcomed(true);
      Navigator.of(context).popUntil((route) => route.isFirst);
    });
    return SubPage(
      title: _creating ? 'Create account' : 'Sign in',
      children: [
        const SizedBox(height: 16),
        Rolling(
          _creating ? 'Take your habits anywhere' : 'Welcome back',
          align: Alignment.centerLeft,
          style: display(28),
        ),
        const SizedBox(height: 8),
        const Text('An account keeps your habits the same on every device.'),
        const SizedBox(height: 20),
        if (service.offersApple) ...[
          AppleButton(
            onTap: _busy ? null : () => _attempt(service.signInWithApple),
          ),
          const SizedBox(height: 20),
          const Muted('Or use your email', align: TextAlign.center),
          const SizedBox(height: 4),
        ],
        Shake(
          count: _wrongFields,
          child: AutofillGroup(
            child: Column(
              children: [
                AccountField(
                  label: 'Email',
                  controller: _email,
                  problem: _emailProblem,
                ),
                const SizedBox(height: 12),
                AccountField(
                  label: 'Password',
                  controller: _password,
                  problem: _passwordProblem,
                  secret: true,
                  isNew: _creating,
                  onSubmit: _submit,
                ),
              ],
            ),
          ),
        ),
        Notice(
          _note,
          problems: _wrongNotes,
          padding: const EdgeInsets.only(top: 16),
          align: TextAlign.start,
        ),
        const SizedBox(height: 24),
        BigButton(
          _busy
              ? 'One moment'
              : _creating
              ? 'Create account'
              : 'Sign in',
          onTap: _busy ? null : _submit,
        ),
        BigButton(
          _creating ? 'I already have an account' : 'I’m new here',
          quiet: true,
          onTap: _busy ? null : _switch,
        ),
        Reveal(
          child: _creating
              ? null
              : BigButton(
                  'Forgot your password?',
                  quiet: true,
                  onTap: _busy ? null : _reset,
                ),
        ),
      ],
    );
  }
}

/// An email or password box.
class AccountField extends StatelessWidget {
  const AccountField({
    super.key,
    required this.label,
    required this.controller,
    this.problem,
    this.secret = false,
    this.isNew = false,
    this.onSubmit,
  });

  final String label;
  final TextEditingController controller;
  final String? problem;
  final bool secret, isNew;
  final VoidCallback? onSubmit;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final line = UnderlineInputBorder(
      borderSide: BorderSide(color: p.text, width: 2.5),
    );
    return TextField(
      controller: controller,
      obscureText: secret,
      keyboardType: secret
          ? TextInputType.visiblePassword
          : TextInputType.emailAddress,
      autofillHints: [
        if (!secret)
          AutofillHints.email
        else if (isNew)
          AutofillHints.newPassword
        else
          AutofillHints.password,
      ],
      autocorrect: false,
      enableSuggestions: false,
      textInputAction: secret ? TextInputAction.done : TextInputAction.next,
      onSubmitted: onSubmit == null ? null : (_) => onSubmit!(),
      style: TextStyle(fontSize: 20, color: p.text),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: p.muted),
        floatingLabelStyle: TextStyle(color: p.muted),
        errorText: problem,
        errorMaxLines: 3,
        enabledBorder: line,
        focusedBorder: line,
      ),
    );
  }
}
