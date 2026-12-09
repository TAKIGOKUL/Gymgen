import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'auth/auth.dart';
import 'member/crew.dart';
import 'member/shop.dart';
import 'member/today.dart';
import 'member/train.dart';
import 'member/you.dart';
import 'owner/desk.dart';
import 'owner/more.dart';
import 'owner/money.dart';
import 'owner/people.dart';
import 'trainer/trainer.dart';

class Shell extends StatelessWidget {
  const Shell({super.key});

  static const _tabs = {
    Role.member: [
      ('Home', Icons.home_rounded, TodayTab()),
      ('Train', Icons.fitness_center_outlined, TrainTab()),
      ('Shop', Icons.storefront_outlined, ShopTab()),
      ('You', Icons.person_outline_rounded, YouTab()),
    ],
    Role.trainer: [
      ('Home', Icons.home_rounded, TrainerToday()),
      ('Crew', Icons.groups_outlined, CrewTab()),
      ('Shop', Icons.storefront_outlined, ShopTab()),
      ('You', Icons.person_outline_rounded, YouTab()),
    ],
    Role.owner: [
      ('Desk', Icons.space_dashboard_outlined, DeskTab()),
      ('People', Icons.groups_outlined, PeopleTab()),
      ('Money', Icons.currency_rupee_rounded, MoneyTab()),
      ('Broadcast', Icons.campaign_outlined, BroadcastTab()),
      ('More', Icons.menu_rounded, MoreTab()),
    ],
  };

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    if (s.role != Role.owner && !s.me.approved) return const PendingScreen();
    final tabs = _tabs[s.role]!;
    return PopScope(
      canPop: s.tab == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) s.go(0);
      },
      child: Scaffold(
        body: ToastHost(
          child: Column(
            children: [
              if (s.locked)
                Container(
                  width: double.infinity,
                  color: c.badBg,
                  padding: EdgeInsets.fromLTRB(20, MediaQuery.paddingOf(context).top + 10, 20, 10),
                  child: Text('${s.gym.name} is read-only. Your history and streak are safe.', style: T.title(c.bad, size: 13)),
                ),
              Expanded(
                child: MediaQuery.removePadding(
                  context: context,
                  removeTop: s.locked,
                  child: TabPager(key: ValueKey(s.role), tab: s.tab, onTab: s.go, pages: [for (final t in tabs) t.$3]),
                ),
              ),
            ],
          ),
        ),
        extendBody: true,
        bottomNavigationBar: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [c.bg.withValues(alpha: 0), c.bg], stops: const [0, 0.35]),
          ),
          child: Container(
            margin: EdgeInsets.fromLTRB(S.edge, 24, S.edge, MediaQuery.paddingOf(context).bottom + 12),
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(28), boxShadow: softShadow),
            child: Row(
              children: [
                for (final (i, (label, icon, _)) in tabs.indexed)
                  Expanded(
                    child: Semantics(
                      selected: i == s.tab,
                      button: true,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(22),
                        onTap: () => s.go(i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(color: i == s.tab ? c.goodBg : c.goodBg.withValues(alpha: 0), borderRadius: BorderRadius.circular(22)),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Badge(
                                isLabelVisible: label == 'Crew' && s.unread > 0 || label == 'People' && s.requests.isNotEmpty,
                                backgroundColor: c.warm,
                                smallSize: 8,
                                child: Icon(icon, size: 23, color: i == s.tab ? c.good : c.muted),
                              ),
                              const SizedBox(height: 3),
                              Fixed(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(label, maxLines: 1, style: T.label(i == s.tab ? c.good : c.muted, size: 11.5)),
                                ),
                              ),
                            ],
                          ),
                        ),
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
}

/// The tabs side by side: swipe between them, or tap the bar.
class TabPager extends StatefulWidget {
  final int tab;
  final ValueChanged<int> onTab;
  final List<Widget> pages;
  const TabPager({super.key, required this.tab, required this.onTab, required this.pages});
  @override
  State<TabPager> createState() => _TabPagerState();
}

class _TabPagerState extends State<TabPager> {
  late final _pages = PageController(initialPage: widget.tab);

  @override
  void didUpdateWidget(TabPager old) {
    super.didUpdateWidget(old);
    if (old.tab != widget.tab) _sync();
  }

  /// Follows a tab change from the bar or the app. If the pages are not laid
  /// out yet, tries again after the next frame so no change is lost.
  void _sync([int tries = 5]) {
    if (!_pages.hasClients || !_pages.position.haveDimensions) {
      if (tries > 0) WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _sync(tries - 1) : null);
      return;
    }
    final at = _pages.page?.round() ?? widget.tab;
    if (at == widget.tab) return;
    if ((at - widget.tab).abs() > 1 || MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(widget.tab);
    } else {
      _pages.animateToPage(widget.tab, duration: M.slow, curve: Curves.easeOutCubic);
    }
  }


  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PageView(
    controller: _pages,
    onPageChanged: (i) {
      if (i != widget.tab) widget.onTab(i);
    },
    children: widget.pages,
  );
}
