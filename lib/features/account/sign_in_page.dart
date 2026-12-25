import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../settings/settings_controller.dart';
import 'account_service.dart';

/// Asks for an email address and sends a sign-in link to it.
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

  final _email = TextEditingController();
  bool _sending = false;
  String? _sentTo, _problem;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final email = _email.text.trim();
    if (_sending) return;
    if (!_emailShape.hasMatch(email)) {
      setState(() => _problem = 'That doesn’t look like an email address.');
      return;
    }
    setState(() {
      _sending = true;
      _problem = null;
    });
    try {
      await ref.read(accountServiceProvider)!.sendLink(email);
      if (mounted) setState(() => _sentTo = email);
    } catch (error) {
      debugPrint('The sign-in link was not sent: $error');
      if (mounted) {
        setState(
          () => _problem = 'The link couldn’t be sent. Please try again later.',
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(accountEmailProvider, (_, email) {
      if (email == null) return;
      ref.read(settingsProvider.notifier).setWelcomed(true);
      Navigator.of(context).popUntil((route) => route.isFirst);
    });
    final p = Palette.of(context);
    final line = UnderlineInputBorder(
      borderSide: BorderSide(color: p.text, width: 2.5),
    );
    return SubPage(
      title: 'Sign in',
      children: _sentTo != null
          ? [
              const SizedBox(height: 16),
              Text('Check your email', style: display(28)),
              const SizedBox(height: 8),
              Text(
                'We sent a link to $_sentTo. Open it on this device to sign in.',
              ),
              const SizedBox(height: 24),
              BigButton(
                'Use a different email',
                quiet: true,
                onTap: () => setState(() => _sentTo = null),
              ),
            ]
          : [
              const SizedBox(height: 16),
              Text('No password needed', style: display(28)),
              const SizedBox(height: 8),
              const Text('We’ll email you a link that signs you in.'),
              const SizedBox(height: 20),
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                autocorrect: false,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                style: TextStyle(fontSize: 20, color: p.text),
                decoration: InputDecoration(
                  labelText: 'Email',
                  labelStyle: TextStyle(color: p.muted),
                  floatingLabelStyle: TextStyle(color: p.muted),
                  errorText: _problem,
                  errorMaxLines: 3,
                  enabledBorder: line,
                  focusedBorder: line,
                ),
              ),
              const SizedBox(height: 24),
              BigButton(
                _sending ? 'Sending' : 'Send me a link',
                onTap: _sending ? null : _send,
              ),
            ],
    );
  }
}
