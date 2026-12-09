import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../member/shop.dart';
import '../member/you.dart';
import 'people.dart';

class MoreTab extends StatelessWidget {
  const MoreTab({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final g = s.gym;
    return TabPage(
      title: 'More',
      children: [
        Padding(
          padding: pad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 14),
              Panel(
                child: Row(children: [
                  Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)), child: QrImageView(data: 'gymgen:join:${g.code}', size: 96, padding: EdgeInsets.zero)),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('Join code', style: T.body(c.muted)),
                      FittedBox(fit: BoxFit.scaleDown, child: Text(g.code, style: T.h1(c.ink))),
                      const SizedBox(height: 8),
                      AppButton('Copy code', small: true, kind: Btn.outline, onTap: () {
                        Clipboard.setData(ClipboardData(text: g.code));
                        s.say('Code copied');
                      }),
                    ]),
                  ),
                ]),
              ),
              const SizedBox(height: 8),
              Line(lead: const IconTile(Icons.qr_code_scanner_rounded), title: 'Front desk code', sub: 'Show this on a tablet for check-ins', onTap: () => push(context, const DeskCodePage())),
              Line(lead: const IconTile(Icons.assignment_ind_outlined), title: 'Trainers', sub: '${s.trainers.length} with the trainer tag', onTap: () => push(context, const _Trainers())),
              Line(lead: const IconTile(Icons.storefront_outlined), title: 'GymGen shop', sub: 'The same hand-picked products for every gym', onTap: () => push(context, const Scaffold(body: ToastHost(child: ShopTab())))),
              const Head('Open days'),
              Row(children: [
                for (final (i, d) in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'].indexed)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Semantics(
                        button: true,
                        selected: !s.offDaysOf(g.id).contains(i + 1),
                        label: '${['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'][i]}, ${s.offDaysOf(g.id).contains(i + 1) ? 'closed' : 'open'}',
                        excludeSemantics: true,
                        child: GestureDetector(
                          onTap: () => s.setOffDay(i + 1, !s.offDaysOf(g.id).contains(i + 1)),
                          child: AnimatedContainer(
                            duration: M.quick,
                            height: 44,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              gradient: s.offDaysOf(g.id).contains(i + 1) ? null : limeGradient,
                              color: s.offDaysOf(g.id).contains(i + 1) ? c.surface : null,
                              borderRadius: BorderRadius.circular(R.m),
                            ),
                            child: Text(d, style: T.title(s.offDaysOf(g.id).contains(i + 1) ? c.muted : onLime)),
                          ),
                        ),
                      ),
                    ),
                  ),
              ]),
              const Head('Fee plans'),
              for (final e in g.plans.entries) Line(title: e.key, trail: Text('₹${money(e.value)}', style: T.title(c.ink))),
              const Head('GymGen subscription'),
              Text(switch (g.status) {
                GymStatus.active => 'Active. Every member has full access.',
                GymStatus.grace => 'Payment missed. You have 7 days before the gym becomes read-only.',
                GymStatus.readOnly => 'Read-only. Members keep their history and streaks.',
              }, style: T.title(g.status == GymStatus.active ? c.good : c.bad)),
              const SizedBox(height: 10),
              Segments(options: const [(GymStatus.active, 'Active'), (GymStatus.grace, '7-day grace'), (GymStatus.readOnly, 'Read-only')], value: g.status, onChanged: s.setGymStatus),
              const SizedBox(height: 6),
              Text('Demo switch. In the live app only GymGen can change this.', style: T.body(c.muted, size: 13)),
              const Head('Look at another gym'),
              for (final o in s.gyms.where((o) => o.id != g.id))
                Line(title: o.name, sub: 'Demo only. Each gym sees only its own people and money.', onTap: () => s.enter(Role.owner, gym: o.id)),
              const Head('Appearance'),
              const ThemePicker(),
              const SizedBox(height: 20),
              const SessionButtons(),
            ],
          ),
        ),
      ],
    );
  }
}

class _Trainers extends StatelessWidget {
  const _Trainers();
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return SubPage(title: 'Trainers', children: [
      for (final t in s.trainers) Line(lead: Avatar(t), title: t.name, sub: '${s.clientsOf(t.id).length} clients', onTap: () => push(context, PersonPage(t))),
      const SizedBox(height: 14),
      Text('To add one, open a person and turn on the trainer tag.', style: T.body(context.c.muted)),
    ]);
  }
}

class DeskCodePage extends StatefulWidget {
  const DeskCodePage({super.key});
  @override
  State<DeskCodePage> createState() => _DeskCodePageState();
}

class _DeskCodePageState extends State<DeskCodePage> {
  late final Timer _t = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  @override
  void initState() {
    super.initState();
    _t.isActive;
  }

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final sec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    return Scaffold(
      backgroundColor: night,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(children: [
            Align(alignment: Alignment.centerLeft, child: IconButton(tooltip: 'Close', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded, color: cream, size: 28))),
            const Spacer(),
            Text('Scan to check in', style: T.h1(cream, size: 34)),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(28)),
              child: QrImageView(data: 'gymgen:demo-checkin:${s.gymId}:${sec ~/ 30}', size: 240, padding: EdgeInsets.zero),
            ),
            const SizedBox(height: 20),
            Text('New code in ${30 - sec % 30} seconds', style: T.title(cream, size: 16)),
            const Spacer(),
            Text('Demo code. The live app uses signed codes from the server, so nobody can make their own.', textAlign: TextAlign.center, style: T.body(cream.withValues(alpha: 0.75))),
          ]),
        ),
      ),
    );
  }
}
