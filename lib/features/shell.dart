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
      ('Today', Icons.today_outlined, TrainerToday()),
      ('Clients', Icons.assignment_ind_outlined, ClientsTab()),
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
                  child: KeyedSubtree(key: ValueKey((s.role, s.tab)), child: tabs[s.tab].$3),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: ColoredBox(
          color: c.bg,
          child: Container(
            margin: EdgeInsets.fromLTRB(12, 4, 12, MediaQuery.paddingOf(context).bottom + 10),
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
