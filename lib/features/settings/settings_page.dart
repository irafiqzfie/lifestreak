import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/icons.dart';
import '../../core/store.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../account/account_service.dart';
import '../account/sign_in_page.dart';
import '../export/export_section.dart';
import '../friends/friends_controller.dart';
import '../habits/habit_form.dart';
import '../habits/habits_controller.dart';
import '../pro/pro_controller.dart';
import '../pro/pro_page.dart';
import '../pro/shop.dart';
import '../reminders/reminder_section.dart';
import '../sync/sync_controller.dart';
import 'legal_page.dart';
import 'settings_controller.dart';

class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const SettingsPage()));

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  bool _erasing = false;

  Future<void> _erase() async {
    Feel.remove();
    final settings = ref.read(settingsProvider.notifier);
    await ref.read(friendsProvider.notifier).leaveAll();
    await ref.read(habitsProvider.notifier).deleteAll();
    await settings.setWelcomed(false);
    if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final settings = ref.watch(settingsProvider);
    final change = ref.read(settingsProvider.notifier);
    final habits = ref.watch(allHabitsProvider).habits;
    final shares = habits.any((habit) => habit.partner != null);
    final signedIn = ref.watch(accountProvider) != null;

    Widget colours(HeatColours value, String name, List<Color> ramp) {
      final on = settings.colours == value;
      return Expanded(
        child: Press(
          label: name,
          selected: on,
          onTap: () {
            if (!on) Feel.choose();
            change.setColours(value);
          },
          child: ChoiceEdge(
            on: on,
            radius: 26,
            minHeight: 96,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    for (final i in const [0, 3, 5, 6])
                      Container(
                        width: 22,
                        height: 22,
                        margin: const EdgeInsets.only(right: 4),
                        decoration: BoxDecoration(
                          color: ramp[i],
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ),
      );
    }

    return SubPage(
      title: 'Settings',
      children: [
        if (ref.watch(shopProvider) != null)
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
            child: Press(
              label: 'Lifestreak Pro',
              onTap: () => ProPage.open(context),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 64),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Lifestreak Pro', style: display(18)),
                          Muted(
                            ref.watch(proProvider) ? 'Yearly plan, active' : 'Unlimited habits, more reminders and friends',
                          ),
                        ],
                      ),
                    ),
                    LineIcon(Ico.go, size: 20, color: p.muted),
                  ],
                ),
              ),
            ),
          ),
        const ReminderSection(),
        const SectionTitle('Appearance'),
        Choices(
          options: const {
            ThemeMode.light: 'Light',
            ThemeMode.dark: 'Dark',
            ThemeMode.system: 'System',
          },
          value: settings.theme,
          onPick: change.setTheme,
        ),
        const SectionTitle('Heatmap colours'),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              colours(HeatColours.green, 'Green', greenRamp),
              const SizedBox(width: 10),
              colours(HeatColours.redToGreen, 'Red to green', redToGreenRamp),
            ],
          ),
        ),
        const SectionTitle('Week starts on'),
        Choices(
          options: const {false: 'Monday', true: 'Sunday'},
          value: settings.weekStartsSunday,
          onPick: change.setWeekStartsSunday,
        ),
        if (habits.isNotEmpty) ...[
          const SectionTitle('Your habits'),
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
            child: Column(
              children: [
                for (final habit in habits)
                  Press(
                    label: 'Edit ${habit.name}',
                    onTap: () => HabitForm.open(context, habit: habit),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 56),
                      child: Row(
                        children: [
                          LineIcon(habitIcon(habit.icon), size: 24),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              habit.name,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          LineIcon(Ico.go, size: 20, color: p.muted),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
        const _AccountSection(),
        const ExportSection(),
        const SectionTitle('About'),
        Panel(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
          child: Column(
            children: [
              for (final text in LegalText.values)
                _LinkRow(
                  text.title,
                  onTap: () => LegalPage.open(context, text),
                ),
              const _LinkRow('Support', trailing: SelectableText(supportEmail)),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Muted(
          signedIn
              ? 'Your habits are saved on this device and in your account.'
              : ref.watch(storeProvider).isPermanent
              ? 'Your habits are saved on this device only.'
              : 'This browser isn’t letting Lifestreak save. '
                    'Your habits will be gone when you close it.',
          align: TextAlign.center,
        ),
        const SizedBox(height: 4),
        AskFirst(
          asking: _erasing,
          button: BigButton(
            'Erase everything',
            quiet: true,
            onTap: () => setState(() => _erasing = true),
          ),
          question: Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Erase everything?', style: display(18)),
                  const SizedBox(height: 4),
                  Muted(
                    'All your habits and their history will be deleted'
                    '${signedIn ? ', on your other devices too' : ''}. '
                    '${shares ? 'Friends keep the habits you shared. ' : ''}'
                    'This can’t be undone.',
                    size: 15,
                  ),
                  const SizedBox(height: 14),
                  BigButton('Erase', color: Palette.danger, onTap: _erase),
                  BigButton(
                    'Keep my habits',
                    quiet: true,
                    onTap: () => setState(() => _erasing = false),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _LinkRow extends StatelessWidget {
  const _LinkRow(this.text, {this.onTap, this.trailing});
  final String text;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 12),
          if (trailing case final trailing?)
            Flexible(flex: 2, child: trailing)
          else
            LineIcon(Ico.go, size: 20, color: Palette.of(context).muted),
        ],
      ),
    );
    return onTap == null ? row : Press(label: text, onTap: onTap, child: row);
  }
}

/// Signing in or out, and deleting the account. Hidden without accounts.
class _AccountSection extends ConsumerStatefulWidget {
  const _AccountSection();

  @override
  ConsumerState<_AccountSection> createState() => _AccountSectionState();
}

class _AccountSectionState extends ConsumerState<_AccountSection> {
  final _password = TextEditingController();
  bool _asking = false, _busy = false;
  String? _problem;
  int _problems = 0;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action, String problem) async {
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      await action();
    } catch (error) {
      debugPrint('$problem $error');
      if (mounted) {
        setState(
          () => _problem = switch (error) {
            AccountProblem.wrongDetails => 'That password isn’t right.',
            AccountProblem.cancelled => null,
            AccountProblem.tooManyTries =>
              'Too many tries. Please wait a few minutes.',
            AccountProblem.offline =>
              'You seem to be offline. Please try again later.',
            _ => problem,
          },
        );
        if (_problem != null) setState(() => _problems++);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    // The account goes first, so a failure leaves everything as it was.
    final service = ref.read(accountServiceProvider)!;
    final friends = ref.read(friendsProvider.notifier);
    // Ending friendships turns shared habits into my own. Those must not be
    // saved to an account that is being deleted.
    await ref
        .read(syncProvider.notifier)
        .hold(
          () => friends.hold(
            () => service.deleteAccount(
              service.usesApple ? null : _password.text,
            ),
          ),
        );
    await ref.read(habitsProvider.notifier).clear();
    await ref.read(friendsProvider.notifier).clear();
    await ref.read(settingsProvider.notifier).setWelcomed(false);
    if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final service = ref.watch(accountServiceProvider);
    if (service == null) return const SizedBox.shrink();
    final email = ref.watch(accountProvider)?.email;
    final sync = ref.watch(syncProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle('Account'),
        Panel(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: email == null
                ? [
                    _LinkRow('Sign in', onTap: () => SignInPage.open(context)),
                    const Muted(
                      'An account keeps your habits the same on every device.',
                    ),
                    const SizedBox(height: 8),
                  ]
                : [
                    const SizedBox(height: 8),
                    Text(
                      email,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (service.usesApple)
                      const Muted('Using Sign in with Apple'),
                    Semantics(
                      liveRegion: true,
                      child: Muted(switch (sync) {
                        SyncStatus.off ||
                        SyncStatus.synced => 'Your habits are up to date',
                        SyncStatus.syncing => 'Syncing',
                        SyncStatus.waiting =>
                          'Not synced yet. Your changes are safe on this '
                              'device and will be sent later.',
                        SyncStatus.otherAccount =>
                          'The habits on this device belong to another '
                              'account, so they aren’t being synced.',
                      }),
                    ),
                    if (sync == SyncStatus.waiting)
                      BigButton(
                        'Try again',
                        quiet: true,
                        onTap: ref.read(syncProvider.notifier).sync,
                      ),
                    if (sync == SyncStatus.otherAccount) ...[
                      const SizedBox(height: 12),
                      BigButton(
                        'Show this account’s habits',
                        onTap: ref.read(syncProvider.notifier).useThisAccount,
                      ),
                      const SizedBox(height: 6),
                      const Muted(
                        'This removes the other account’s habits from this '
                        'device, with any changes not yet synced.',
                      ),
                    ],
                    Notice(
                      _problem,
                      problems: _problems,
                      padding: const EdgeInsets.only(top: 8),
                      align: TextAlign.start,
                    ),
                    AskFirst(
                      asking: _asking,
                      button: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          BigButton(
                            'Sign out',
                            quiet: true,
                            onTap: _busy
                                ? null
                                : () => _run(
                                    service.signOut,
                                    'You couldn’t be signed out. Please try again.',
                                  ),
                          ),
                          BigButton(
                            'Delete account',
                            quiet: true,
                            onTap: _busy
                                ? null
                                : () => setState(() => _asking = true),
                          ),
                        ],
                      ),
                      question: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 12),
                          Text(
                            'Your account, your friends and all your habits will '
                            'be deleted. This can’t be undone. '
                            '${service.usesApple ? 'Apple will ask you to confirm it’s you.' : 'Enter your password to go ahead.'}',
                          ),
                          if (!service.usesApple)
                            AccountField(
                              label: 'Password',
                              controller: _password,
                              secret: true,
                            ),
                          const SizedBox(height: 16),
                          BigButton(
                            _busy ? 'Deleting' : 'Delete account for good',
                            color: Palette.danger,
                            onTap: _busy
                                ? null
                                : () => _run(
                                    _delete,
                                    'Your account couldn’t be deleted completely. '
                                    'The habits on this device are still here. '
                                    'Please try again.',
                                  ),
                          ),
                          BigButton(
                            'Keep my account',
                            quiet: true,
                            onTap: _busy
                                ? null
                                : () => setState(() {
                                    _asking = false;
                                    _problem = null;
                                    _password.clear();
                                  }),
                          ),
                        ],
                      ),
                    ),
                  ],
          ),
        ),
      ],
    );
  }
}
