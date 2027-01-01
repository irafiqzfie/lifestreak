import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../friends/friends_controller.dart';
import '../friends/friends_page.dart';
import '../habits/habit_form.dart';
import '../habits/today_page.dart';
import '../heatmap/heatmap_page.dart';
import '../settings/settings_page.dart';

/// The main pages, side by side. Swipe or use the bar to move between them.
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  final _pages = PageController();
  int _page = 0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  /// Where between the pages we are, from 0 to 2.
  double get _place =>
      (_pages.hasClients && _pages.position.hasContentDimensions
              ? _pages.page ?? _page.toDouble()
              : _page.toDouble())
          .clamp(0, 2);

  void _go(int page) {
    final time = motion(context, Pace.move + 100);
    if (time == Duration.zero) {
      _pages.jumpToPage(page);
    } else {
      _pages.animateToPage(page, duration: time, curve: Pace.glide);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final news = ref.watch(
      friendsProvider.select(
        (s) => s.asking.length + s.offered.length + s.challenging.length,
      ),
    );
    final shadow = [
      BoxShadow(color: p.shadow, blurRadius: 32, offset: const Offset(0, 12)),
    ];
    Widget tab(int i, String name, Ico icon) => Expanded(
      child: Press(
        label: i == 2 && news > 0 ? '$name, $news waiting for you' : name,
        selected: _page == i,
        onTap: () {
          if (_page != i) Feel.choose();
          _go(i);
        },
        child: SizedBox(
          height: 54,
          child: IconTheme(
            data: const IconThemeData(),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Badge(
                  isLabelVisible: i == 2 && news > 0,
                  backgroundColor: p.button,
                  smallSize: 9,
                  child: LineIcon(icon, color: _page == i ? p.text : p.muted),
                ),
                Text(
                  name,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.3,
                    fontWeight: FontWeight.w700,
                    color: _page == i ? p.text : p.muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: maxContentWidth),
          child: Stack(
            children: [
              PageView(
                controller: _pages,
                onPageChanged: (page) => setState(() => _page = page),
                children: const [TodayPage(), HeatmapPage(), FriendsPage()],
              ),
              Positioned(
                left: 16,
                right: 16,
                bottom: 14 + MediaQuery.paddingOf(context).bottom,
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: p.surface,
                          borderRadius: BorderRadius.circular(32),
                          boxShadow: shadow,
                        ),
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: AnimatedBuilder(
                                animation: _pages,
                                // Moves along with the page, under a finger
                                // as well.
                                builder: (context, child) => Align(
                                  alignment: Alignment(_place - 1, 0),
                                  child: child,
                                ),
                                child: FractionallySizedBox(
                                  widthFactor: 1 / 3,
                                  heightFactor: 1,
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: p.inset,
                                      borderRadius: BorderRadius.circular(27),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Row(
                              children: [
                                tab(0, 'Today', Ico.today),
                                tab(1, 'Heatmap', Ico.grid),
                                tab(2, 'Friends', Ico.people),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Press(
                      label: 'New habit',
                      onTap: () => HabitForm.open(context),
                      child: Container(
                        width: 64,
                        height: 64,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: p.button,
                          shape: BoxShape.circle,
                          boxShadow: shadow,
                        ),
                        child: LineIcon(
                          Ico.plus,
                          size: 28,
                          weight: 2.4,
                          color: p.onButton,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The scrolling body of a main page, clear of the bar at the bottom.
class MainPageList extends StatelessWidget {
  const MainPageList({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);
    return ListView(
      padding: EdgeInsets.fromLTRB(16, safe.top + 14, 16, safe.bottom + 100),
      children: children,
    );
  }
}

class SettingsButton extends StatelessWidget {
  const SettingsButton({super.key});

  @override
  Widget build(BuildContext context) => RoundButton(
    icon: Ico.gear,
    label: 'Settings',
    onTap: () => SettingsPage.open(context),
  );
}
