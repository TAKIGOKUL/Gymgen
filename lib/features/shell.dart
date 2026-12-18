import 'member/pay.dart';
import 'member/checkin.dart';
import 'member/instants.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';


import '../data/level_workouts.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'auth/auth.dart';
import 'member/crew.dart';
import 'member/notifications.dart';
import 'member/shop.dart';
import 'member/today.dart';
import 'member/train.dart';
import 'member/you.dart';
import 'owner/desk.dart';
import 'owner/more.dart';
import 'owner/money.dart';
import 'owner/people.dart';
import 'trainer/coach_crew.dart';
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
      ('Clients', Icons.people_outline_rounded, TrainerClientsTab()),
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

  /// Opens what a tapped notification points at: back to the tabs first,
  /// then the tab, or the chat, news or workout on top of Home.
  static void _open(BuildContext context, AppState s, String route) {
    Navigator.of(context).popUntil((r) => r.isFirst);
    final [kind, ...rest] = route.split(':');
    final arg = rest.join(':');
    final i = _tabs[s.role]!.indexWhere((t) => t.$1 == arg);
    switch (kind) {
      case 'tab' when i >= 0:
        s.go(i);
      case 'news':
        s.go(0);
        push(context, const NewsPage());
      case 'chat':
        final crew = s.crews.where((c) => c.id == arg && c.members.contains(s.meId)).firstOrNull ?? s.myCrews.firstOrNull;
        if (crew != null) push(context, CrewPage(crew));
      case 'checkin':
        s.go(0);
        if (!s.visitedOn(s.me, s.today)) push(context, const CheckInScreen());
      case 'pay':
        s.go(0);
        paySheet(context);
      case 'instant':
        final it = s.instants.where((x) => x.id == arg && x.personId == s.instantId).firstOrNull;
        s.go(0);
        if (it != null) showViewers(context, it);
      case 'workout':
        final w = workoutById(arg, s.me.aim);
        if (w != null) push(context, WorkoutPage(w));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    if (s.role != Role.owner && !s.me.approved) return const PendingScreen();
    final tabs = _tabs[s.role]!;
    if (s.openTo case final route?) {
      s.openTo = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) _open(context, s, route);
      });
    }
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
                  child: TabPager(key: ValueKey(s.role), tab: s.tab.clamp(0, tabs.length - 1), onTab: s.go, pages: [for (final t in tabs) t.$3]),
                ),
              ),
            ],
          ),
        ),
        extendBody: true,
        // Out of the way while typing, so text boxes at the bottom stay visible.
        bottomNavigationBar: MediaQuery.viewInsetsOf(context).bottom > 0
            ? null
            : DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [c.bg.withValues(alpha: 0), c.bg],
                    stops: const [0, 0.35],
                  ),
                ),
                child: Container(
                  margin: EdgeInsets.fromLTRB(S.edge, 24, S.edge, navGap(context)),
                  padding: const EdgeInsets.all(6),
                  decoration: sq(color: c.card, borderRadius: BorderRadius.circular(R.xxl), boxShadow: softShadow),
                  child: LayoutBuilder(
                    builder: (context, box) {
                      final w = box.maxWidth / tabs.length;
                      return ValueListenableBuilder<double>(
                        valueListenable: TabPager.pos,
                        builder: (context, pos, _) {
                          final p = pos.clamp(0.0, tabs.length - 1.0);
                          final at = p.round();
                          return Stack(
                            children: [
                              // The highlight slides with your finger instead of jumping.
                              Positioned(
                                left: p * w,
                                top: 0,
                                bottom: 0,
                                width: w,
                                child: DecoratedBox(
                                  decoration: sq(color: c.goodBg, borderRadius: BorderRadius.circular(R.xl)),
                                ),
                              ),
                              Row(
                                children: [
                                  for (final (i, (label, icon, _)) in tabs.indexed)
                                    Expanded(
                                      child: Semantics(
                                        selected: i == at,
                                        button: true,
                                        child: _TabButton(
                                          label: label,
                                          icon: icon,
                                          selected: i == at,
                                          badge: (label == 'Crew' || label == 'Clients') && s.unread > 0 || label == 'People' && s.requests.isNotEmpty,
                                          onTap: () {
                                            // Switching tabs never carries an open keyboard along.
                                            FocusManager.instance.primaryFocus?.unfocus();
                                            s.go(i);
                                          },
                                          onHold: s.role == Role.member && label == 'Train'
                                              ? () {
                                                  TrainTab.searchAsked.value = true;
                                                  s.go(i);
                                                }
                                              : null,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          );
                        },
                      );
                    },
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

  /// Where the pages are, as a fractional tab index. The bar's highlight follows it.
  static final pos = _Pos(0);

  @override
  State<TabPager> createState() => _TabPagerState();
}

class _Pos extends ValueNotifier<double> {
  _Pos(super.value);
  bool get listened => hasListeners;
}

class _TabPagerState extends State<TabPager> with TickerProviderStateMixin {
  late final _pages = PageController(initialPage: widget.tab);

  /// A tap: the new page slides a little and fades in from the side you are heading.
  late final _enter = AnimationController(vsync: this, duration: const Duration(milliseconds: 280), value: 1);
  var _from = 0.0;

  /// A tap: the bar's highlight glides to the new tab.
  late final _glide = AnimationController.unbounded(vsync: this);
  bool _tapping = false;

  @override
  void initState() {
    super.initState();
    _glide.value = widget.tab.toDouble();
    _glide.addListener(() => TabPager.pos.value = _glide.value);
    if (!TabPager.pos.listened) {
      TabPager.pos.value = widget.tab.toDouble();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => TabPager.pos.value = widget.tab.toDouble());
    }
    _pages.addListener(() {
      if (!_tapping && _pages.hasClients && _pages.position.haveDimensions) TabPager.pos.value = _pages.page ?? TabPager.pos.value;
    });
  }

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
    final at = _pages.page ?? widget.tab.toDouble();
    if ((at - widget.tab).abs() < 0.01 || widget.tab < 0 || widget.tab >= widget.pages.length) return;
    final quiet = MediaQuery.disableAnimationsOf(context);
    // Every tap moves the same way, near or far: the page arrives from the
    // side you are heading, and the highlight glides along the bar.
    _tapping = true;
    _pages.jumpToPage(widget.tab);
    _tapping = false;
    if (quiet) {
      TabPager.pos.value = widget.tab.toDouble();
      return;
    }
    _from = widget.tab > at ? 1 : -1;
    _enter.forward(from: 0);
    _glide.value = TabPager.pos.value;
    _glide.animateTo(widget.tab.toDouble(), duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);
  }

  @override
  void dispose() {
    _enter.dispose();
    _glide.dispose();
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _enter,
    builder: (_, child) {
      final t = Curves.easeOutCubic.transform(_enter.value);
      return Transform.translate(offset: Offset(24 * _from * (1 - t), 0), child: child);
    },
    child: NotificationListener<ScrollEndNotification>(
      // The tab is set once the swipe has settled, so nothing rebuilds mid-gesture
      // or synchronously while jumpToPage runs inside didUpdateWidget.
      onNotification: (n) {
        if (n.depth != 0 || _tapping) return false;
        final i = (_pages.page ?? widget.tab.toDouble()).round();
        if (i != widget.tab) widget.onTab(i);
        return false;
      },
      // Like a PageView, but every tab is built and laid out up front (while
      // the opening screen plays), so a swipe only ever moves finished pages.
      child: Scrollable(
        axisDirection: AxisDirection.right,
        controller: _pages,
        physics: const _TabPhysics(),
        viewportBuilder: (context, position) => Viewport(
          axisDirection: AxisDirection.right,
          offset: position,
          scrollCacheExtent: ScrollCacheExtent.viewport(widget.pages.length.toDouble()),
          slivers: [
            SliverFillViewport(
              delegate: SliverChildBuilderDelegate((_, i) => _Keep(child: widget.pages[i]), childCount: widget.pages.length),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Page snapping with a critically damped settle: no wobble, no bounce at the ends.
class _TabPhysics extends PageScrollPhysics {
  const _TabPhysics({super.parent = const ClampingScrollPhysics()});
  @override
  _TabPhysics applyTo(ScrollPhysics? ancestor) => _TabPhysics(parent: buildParent(ancestor));
  @override
  SpringDescription get spring => SpringDescription.withDampingRatio(mass: 0.5, stiffness: 180, ratio: 1);
}

/// Keeps a tab alive off screen, so swiping never rebuilds it or loses its scroll.
class _Keep extends StatefulWidget {
  final Widget child;
  const _Keep({required this.child});
  @override
  State<_Keep> createState() => _KeepState();
}

class _KeepState extends State<_Keep> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}


/// A bottom bar tab. With [onHold], holding it for 0.6 seconds runs [onHold]:
/// a ring fills while the icon turns into a search icon. The icon also shows
/// the search icon once shortly after launch, as a hint.
class _TabButton extends StatefulWidget {
  final String label;
  final IconData icon;
  final bool selected, badge;
  final VoidCallback onTap;
  final VoidCallback? onHold;
  const _TabButton({required this.label, required this.icon, required this.selected, required this.badge, required this.onTap, this.onHold});
  @override
  State<_TabButton> createState() => _TabButtonState();
}

class _TabButtonState extends State<_TabButton> with TickerProviderStateMixin {
  late final _hold = AnimationController(vsync: this, duration: const Duration(milliseconds: 600), reverseDuration: const Duration(milliseconds: 250))
    ..addStatusListener(_held);
  late final _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200));
  var _fired = false;

  static var _introShown = false;

  @override
  void initState() {
    super.initState();
    if (widget.onHold != null && !_introShown) {
      _introShown = true;
      Future.delayed(const Duration(milliseconds: 1400), () {
        if (mounted) _intro.forward();
      });
    }
  }

  void _held(AnimationStatus st) {
    if (st != AnimationStatus.completed) return;
    _fired = true;
    HapticFeedback.mediumImpact();
    widget.onHold!();
    _hold.reverse();
  }

  @override
  void dispose() {
    _hold.dispose();
    _intro.dispose();
    super.dispose();
  }

  /// 0 shows the tab icon, 1 the search icon.
  double get _morph {
    final h = (_hold.value / .6).clamp(0.0, 1.0);
    final t = _intro.value;
    final i = t < .25 ? t / .25 : (t < .7 ? 1.0 : 1 - (t - .7) / .3);
    return Curves.easeInOutCubic.transform(h > i ? h : i.clamp(0.0, 1.0));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final col = widget.selected ? c.good : c.muted;
    final hold = widget.onHold != null;
    return InkWell(
      borderRadius: BorderRadius.circular(R.xl),
      onTap: () {
        if (_fired) return;
        widget.onTap();
      },
      onTapDown: hold
          ? (_) {
              _fired = false;
              _hold.forward();
            }
          : null,
      onTapUp: hold ? (_) => _hold.isCompleted ? null : _hold.reverse() : null,
      onTapCancel: hold ? () => _hold.isCompleted ? null : _hold.reverse() : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Badge(
              isLabelVisible: widget.badge,
              backgroundColor: c.warm,
              smallSize: 8,
              child: !hold
                  ? Icon(widget.icon, size: 23, color: col)
                  : AnimatedBuilder(
                      animation: Listenable.merge([_hold, _intro]),
                      builder: (context, _) {
                        final m = _morph;
                        return SizedBox.square(
                          dimension: 23,
                          child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
                            if (_hold.value > 0)
                              Positioned(
                                left: -6,
                                top: -6,
                                right: -6,
                                bottom: -6,
                                child: CircularProgressIndicator(value: _hold.value, strokeWidth: 2.2, color: c.good, backgroundColor: c.good.withValues(alpha: .15)),
                              ),
                            Opacity(
                              opacity: 1 - m,
                              child: Transform.rotate(angle: m * 1.6, child: Transform.scale(scale: 1 - .6 * m, child: Icon(widget.icon, size: 23, color: col))),
                            ),
                            Opacity(
                              opacity: m,
                              child: Transform.rotate(angle: (1 - m) * -1.6, child: Transform.scale(scale: .4 + .6 * m, child: Icon(Icons.search_rounded, size: 23, color: m > .5 ? c.good : col))),
                            ),
                          ]),
                        );
                      },
                    ),
            ),
            const SizedBox(height: 3),
            Fixed(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(widget.label, maxLines: 1, style: T.label(col, size: 11.5)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
