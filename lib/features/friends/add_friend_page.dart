import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';
import '../../core/widgets.dart';
import 'attempts.dart';
import 'friends_controller.dart';
import 'friends_remote.dart';

InputDecoration _line(BuildContext context, String hint) {
  final p = Palette.of(context);
  final border = UnderlineInputBorder(
    borderSide: BorderSide(color: p.text, width: 2.5),
  );
  return InputDecoration(
    counterText: '',
    hintText: hint,
    hintStyle: display(26, color: p.ring),
    enabledBorder: border,
    focusedBorder: border,
  );
}

/// My code to give away, and a place to type someone else's.
class AddFriendPage extends ConsumerStatefulWidget {
  const AddFriendPage({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const AddFriendPage()));

  @override
  ConsumerState<AddFriendPage> createState() => _AddFriendPageState();
}

class _AddFriendPageState extends ConsumerState<AddFriendPage> with Attempts {
  final _code = TextEditingController();
  bool _copied = false, _naming = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _ask() => attempt(() async {
    if (FriendsController.cleanCode(_code.text).length != 8) {
      return 'A friend code has 8 letters and numbers.';
    }
    final result = await ref.read(friendsProvider.notifier).ask(_code.text);
    if (result case Asked.sent || Asked.nowFriends) {
      good = true;
      Feel.reward();
      _code.clear();
    }
    return switch (result) {
      Asked.sent => 'Sent. You’ll be friends as soon as they say yes.',
      Asked.nowFriends => 'They had asked you too, so you’re friends now.',
      Asked.waiting => 'You already asked. They haven’t answered yet.',
      Asked.friendsAlready => 'You’re already friends.',
      Asked.unknownCode => 'Nobody has that code. Check it with your friend.',
      Asked.yourself => 'That’s your own code. Type your friend’s.',
    };
  });

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(friendsProvider.select((s) => s.profile));
    if (profile == null) {
      return const SubPage(title: 'Add a friend', children: [NameForm()]);
    }
    final code = '${profile.code.substring(0, 4)} ${profile.code.substring(4)}';
    return SubPage(
      title: 'Add a friend',
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Muted('Give this code to your friend', size: 15),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Semantics(
                  label: 'Your code, ${profile.code.split('').join(' ')}',
                  excludeSemantics: true,
                  child: Text(code, style: display(38)),
                ),
              ),
              const SizedBox(height: 14),
              SmallButton(
                _copied ? 'Copied' : 'Copy code',
                sent: _copied,
                quiet: true,
                onTap: () async {
                  Feel.mark();
                  await Clipboard.setData(ClipboardData(text: code));
                  if (mounted) setState(() => _copied = true);
                },
              ),
            ],
          ),
        ),
        const SectionTitle('Or type theirs'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Semantics(
            label: 'Friend’s code',
            child: TextField(
              controller: _code,
              maxLength: 12,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _ask(),
              style: display(26, color: Palette.of(context).text),
              decoration: _line(context, 'ABCD 2345'),
            ),
          ),
        ),
        noteLine(),
        const SizedBox(height: 18),
        BigButton(
          busy ? 'One moment' : 'Ask to be friends',
          onTap: busy ? null : _ask,
        ),
        const SizedBox(height: 14),
        const Muted(
          'Friends see how many habits you did each day, your streaks and '
          'your name. They never see your habits’ names or your email.',
          align: TextAlign.center,
        ),
        const SizedBox(height: 10),
        Swap(
          id: _naming,
          child: _naming
              ? Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: NameForm(
                    onDone: () => setState(() => _naming = false),
                  ),
                )
              : BigButton(
                  'Friends see you as ${profile.name}. Change',
                  quiet: true,
                  onTap: () => setState(() => _naming = true),
                ),
        ),
      ],
    );
  }
}

/// Asks what friends should call me.
class NameForm extends ConsumerStatefulWidget {
  const NameForm({super.key, this.onDone});
  final VoidCallback? onDone;

  @override
  ConsumerState<NameForm> createState() => _NameFormState();
}

class _NameFormState extends ConsumerState<NameForm> with Attempts {
  late final _name = TextEditingController(
    text: ref.read(friendsProvider).profile?.name,
  );

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() => attempt(() async {
    if (_name.text.trim().isEmpty) return 'Type a name first.';
    await ref.read(friendsProvider.notifier).setName(_name.text);
    widget.onDone?.call();
    return null;
  });

  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('What do friends call you?', style: display(20)),
        const SizedBox(height: 6),
        const Muted('Only people you accept as friends or ask will see it.'),
        const SizedBox(height: 8),
        Semantics(
          label: 'Your name',
          child: TextField(
            controller: _name,
            maxLength: 30,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _save(),
            style: display(26, color: Palette.of(context).text),
            decoration: _line(context, 'Your name'),
          ),
        ),
        noteLine(),
        const SizedBox(height: 18),
        BigButton(busy ? 'One moment' : 'Save', onTap: busy ? null : _save),
      ],
    ),
  );
}
