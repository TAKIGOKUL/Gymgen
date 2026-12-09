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
      actions: [RoundIcon(Icons.settings_outlined, tip: 'Settings', onTap: () => push(context, const SettingsPage()))],
      children: [
        Padding(
          padding: pad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 14),
              Panel(
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                      child: QrImageView(data: 'gymgen:join:${g.code}', size: 96, padding: EdgeInsets.zero),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Join code', style: T.body(c.muted)),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(g.code, style: T.h1(c.ink)),
                          ),
                          const SizedBox(height: 8),
                          AppButton(
                            'Copy code',
                            small: true,
                            kind: Btn.outline,
                            onTap: () {
                              Clipboard.setData(ClipboardData(text: g.code));
                              s.say('Code copied');
                            },
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: S.gutter),
              Panel(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Column(
                  children: [
                    Line(lead: const IconTile(Icons.qr_code_scanner_rounded), title: 'Front desk code', sub: 'Show on a tablet for check-ins', onTap: () => push(context, const DeskCodePage())),
                    Line(lead: const IconTile(Icons.assignment_ind_outlined), title: 'Trainers', sub: '${s.trainers.length} trainers', onTap: () => push(context, const _Trainers()), last: true),
                  ],
                ),
              ),
              const Head('Open days'),
              Row(
                children: [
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
                ],
              ),
              const Head('Fee plans'),
              Panel(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Column(
                  children: [
                    for (final (i, e) in g.plans.entries.indexed)
                      Line(
                        lead: const IconTile(Icons.receipt_long_outlined),
                        title: e.key,
                        sub: [
                        '${s.members.where((p) => p.plan == e.key).length} members',
                        if (g.perksOf(e.key).isNotEmpty) '${g.perksOf(e.key).length} benefits' else 'Add benefits',
                      ].join(' \u00b7 '),
                        trail: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('₹${money(e.value)}', style: T.title(c.ink, size: 15)),
                            const SizedBox(width: 4),
                            Icon(Icons.edit_outlined, size: 18, color: c.muted),
                          ],
                        ),
                        onTap: () => _price(context, e.key, e.value),
                        last: i == g.plans.length - 1,
                      ),
                  ],
                ),
              ),
              const Head('GymGen'),
              Panel(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Column(
                  children: [
                    Line(
                      lead: const IconTile(Icons.storefront_outlined),
                      title: 'GymGen shop',
                      sub: 'Run by GymGen for every gym',
                      trail: Tag('By GymGen', bg: c.goodBg, fg: c.good),
                      onTap: () => push(context, const Scaffold(body: ToastHost(child: ShopTab()))),
                    ),
                    Line(
                      lead: const IconTile(Icons.verified_outlined),
                      title: 'Subscription',
                      sub: switch (g.status) {
                        GymStatus.active => 'Members have full access',
                        GymStatus.grace => '7 days left to pay',
                        GymStatus.readOnly => 'History kept, changes paused',
                      },
                      trail: switch (g.status) {
                        GymStatus.active => Tag('Active', bg: c.goodBg, fg: c.good),
                        GymStatus.grace => Tag('Grace', bg: c.warmBg, fg: c.warm),
                        GymStatus.readOnly => Tag('Read-only', bg: c.badBg, fg: c.bad),
                      },
                      onTap: () => sheet(
                        context,
                        'Subscription (demo)',
                        (ctx) => Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Only GymGen changes this in the live app', style: T.body(ctx.c.muted, size: 13)),
                            const SizedBox(height: 12),
                            Consumer<AppState>(
                              builder: (ctx, s, _) => Segments(
                                options: const [(GymStatus.active, 'Active'), (GymStatus.grace, 'Grace'), (GymStatus.readOnly, 'Read-only')],
                                value: s.gym.status,
                                onChanged: s.setGymStatus,
                              ),
                            ),
                          ],
                        ),
                      ),
                      last: true,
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

void _price(BuildContext context, String plan, int now) {
  final s = context.read<AppState>();
  final ctl = TextEditingController(text: '$now');
  final perks = TextEditingController(text: s.gym.perks[plan] ?? '');
  sheet(context, plan, (ctx) => StatefulBuilder(
    builder: (ctx, set) {
      final v = int.tryParse(ctl.text);
      final ok = v != null && v >= 100 && v <= 200000;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextField(
          controller: ctl,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
          decoration: InputDecoration(prefixText: '₹ ', labelText: 'Price', helperText: 'New members and plan changes pay this', errorText: ctl.text.isEmpty || ok ? null : '₹100 to ₹2,00,000'),
          onChanged: (_) => set(() {}),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: perks,
          minLines: 3,
          maxLines: 8,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'What it includes', hintText: 'One benefit a line\nFull gym access\nLocker room', alignLabelWithHint: true, helperText: 'Members see this when they pick a plan'),
        ),
        const SizedBox(height: 14),
        AppButton('Save', expand: true, onTap: ok ? () {
          if (v != now) s.setPlanPrice(plan, v);
          s.setPlanPerks(plan, perks.text);
          Navigator.pop(ctx);
        } : null),
      ]);
    },
  ));
}

class _Trainers extends StatelessWidget {
  const _Trainers();
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    return SubPage(
      title: 'Trainers',
      actions: [RoundIcon(Icons.add_rounded, tip: 'Add a trainer', onTap: () => _add(context))],
      children: [
        const SizedBox(height: 8),
        if (s.trainers.isEmpty) const Empty('No trainers yet', 'Tap + to pick a member who trains others.'),
        for (final t in s.trainers)
          Line(
            lead: Avatar(t),
            title: t.name,
            sub: '${s.clientsOf(t.id).length} clients',
            onTap: () => push(context, PersonPage(t)),
            trail: IconButton(
              tooltip: 'Remove ${t.first} as trainer',
              icon: Icon(Icons.remove_circle_outline_rounded, color: c.muted),
              onPressed: () => sheet(
                context,
                'Remove ${t.first}?',
                (ctx) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('${t.first} becomes a member again. Their ${s.clientsOf(t.id).length} clients go without a trainer until you assign one.', style: T.body(ctx.c.muted)),
                    const SizedBox(height: 16),
                    AppButton(
                      'Remove as trainer',
                      expand: true,
                      kind: Btn.dark,
                      onTap: () {
                        s.setTrainer(t, false);
                        Navigator.pop(ctx);
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// Members of this gym who could become trainers.
  static void _add(BuildContext context) {
    final s = context.read<AppState>();
    sheet(context, 'Add a trainer', (ctx) {
      final c = ctx.c;
      final pick = s.members;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Pick someone who already joined ${s.gym.name}', style: T.body(c.muted, size: 13)),
          const SizedBox(height: 8),
          if (pick.isEmpty) Text('No members yet', style: T.body(c.muted)),
          for (final m in pick)
            Line(
              lead: Avatar(m, size: 40),
              title: m.name,
              sub: m.plan,
              trail: AppButton(
                'Make trainer',
                small: true,
                kind: Btn.outline,
                onTap: () {
                  s.setTrainer(m, true);
                  Navigator.pop(ctx);
                  s.say('${m.first} is now a trainer');
                },
              ),
            ),
        ],
      );
    });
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
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, color: cream, size: 28),
                ),
              ),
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
            ],
          ),
        ),
      ),
    );
  }
}
