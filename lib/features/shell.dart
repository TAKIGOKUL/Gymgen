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
      ('Today', Icons.today_outlined, TodayTab()),
      ('Crew', Icons.groups_outlined, CrewTab()),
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
          child: Column(children: [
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
          ]),
        ),
        bottomNavigationBar: Container(
          padding: EdgeInsets.fromLTRB(6, 6, 6, MediaQuery.paddingOf(context).bottom + 6),
          decoration: BoxDecoration(color: c.bg, border: Border(top: BorderSide(color: c.line))),
          child: Row(
            children: [
              for (final (i, (label, icon, _)) in tabs.indexed)
                Expanded(
                  child: Semantics(
                    selected: i == s.tab,
                    button: true,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => s.go(i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              width: i == s.tab ? 24 : 0,
                              height: 3,
                              margin: const EdgeInsets.only(bottom: 5),
                              decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(2)),
                            ),
                            Badge(
                              isLabelVisible: label == 'Crew' && s.unread > 0 || label == 'People' && s.requests.isNotEmpty,
                              backgroundColor: accentFill,
                              smallSize: 8,
                              child: Icon(icon, size: 23, color: i == s.tab ? c.ink : c.muted),
                            ),
                            const SizedBox(height: 4),
                            Fixed(max: 1.1, child: Text(label, maxLines: 1, style: T.label(i == s.tab ? c.ink : c.muted, size: 11.5))),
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
    );
  }
}
