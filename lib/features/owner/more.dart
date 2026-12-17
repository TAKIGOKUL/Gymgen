import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../data/onboarding_fields.dart';
import '../../logic/desk_code.dart';
import '../../models/models.dart';
import '../../services/share.dart';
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
                      decoration: sq(color: Colors.white, borderRadius: BorderRadius.circular(R.m)),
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
                    Line(
                      lead: const IconTile(Icons.qr_code_scanner_rounded),
                      title: 'Front desk code',
                      sub: 'Show on a tablet for check-ins',
                      onTap: () => push(context, const DeskCodePage()),
                    ),
                    Line(
                      lead: const IconTile(Icons.assignment_ind_outlined),
                      title: 'Trainers',
                      sub: '${s.trainers.length} trainers',
                      onTap: () => push(context, const _Trainers()),
                    ),
                    Line(
                      lead: const IconTile(Icons.badge_outlined),
                      title: 'Trainer code',
                      sub: g.trainerCode.isEmpty ? 'Not set. Trainers need it to join' : g.trainerCode,
                      trail: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (g.trainerCode.isNotEmpty) ...[
                            IconButton(
                              tooltip: 'Copy trainer code',
                              icon: Icon(Icons.copy_rounded, size: 18, color: c.muted),
                              onPressed: () {
                                Clipboard.setData(ClipboardData(text: g.trainerCode));
                                s.say('Trainer code copied');
                              },
                            ),
                            IconButton(
                              tooltip: 'Share trainer QR',
                              icon: Icon(Icons.qr_code_2_rounded, size: 19, color: c.muted),
                              onPressed: () => _trainerCodeSheet(context, s),
                            ),
                          ],
                          IconButton(
                            tooltip: g.trainerCode.isEmpty ? 'Make trainer code' : 'Refresh trainer code',
                            icon: Icon(Icons.refresh_rounded, size: 19, color: c.muted),
                            onPressed: () => _confirmResetTrainerCode(context, s),
                          ),
                        ],
                      ),
                      last: true,
                      onTap: () {
                        if (g.trainerCode.isEmpty) {
                          _confirmResetTrainerCode(context, s);
                        } else {
                          _trainerCodeSheet(context, s);
                        }
                      },
                    ),
                  ],
                ),
              ),
              const Head('Hours and days'),
              Panel(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Column(
                  children: [
                    for (final (i, f) in [F.opens, F.closes].indexed)
                      Line(
                        lead: IconTile(i == 0 ? Icons.wb_sunny_outlined : Icons.nightlight_outlined),
                        title: onboardingSteps.expand((st) => st.fields).firstWhere((x) => x.id == f).label,
                        sub: g.profile?.text[f]?.isNotEmpty == true ? g.profile!.text[f]! : 'Not set',
                        onTap: () async {
                          final t = await showTimePicker(
                            context: context,
                            initialTime: TimeOfDay(hour: i == 0 ? 6 : 22, minute: 0),
                          );
                          if (t != null && context.mounted) s.setGymText(f, t.format(context));
                        },
                        last: i == 1,
                      ),
                  ],
                ),
              ),
              const SizedBox(height: S.gutter),
              Row(
                children: [
                  for (final (i, d) in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'].indexed)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Semantics(
                          button: true,
                          selected: !s.offDaysOf(g.id).contains(i + 1),
                          label:
                              '${['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'][i]}, ${s.offDaysOf(g.id).contains(i + 1) ? 'closed' : 'open'}',
                          excludeSemantics: true,
                          child: GestureDetector(
                            onTap: () => s.setOffDay(i + 1, !s.offDaysOf(g.id).contains(i + 1)),
                            child: AnimatedContainer(
                              duration: M.quick,
                              height: 44,
                              alignment: Alignment.center,
                              decoration: sq(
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
                    for (final e in g.plans.entries.toList()..sort((a, b) => a.value.compareTo(b.value)))
                      Line(
                        lead: const IconTile(Icons.receipt_long_outlined),
                        title: e.key,
                        sub: [
                          _duration(AppState.monthsOf(e.key, g)),
                          if (_saving(g, e.key, e.value) > 0) 'Save ${_saving(g, e.key, e.value)}%',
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
                        last: false,
                      ),
                    Line(
                      lead: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(gradient: limeGradient, borderRadius: BorderRadius.circular(R.m)),
                        child: const Icon(Icons.add_rounded, color: onLime),
                      ),
                      title: 'Add a plan',
                      sub: 'Name, price and how many months it covers',
                      onTap: () => _price(context, null, 0),
                      last: true,
                    ),
                  ],
                ),
              ),
              const Head('Collecting fees'),
              Panel(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                child: Line(
                  lead: const IconTile(Icons.payments_outlined),
                  title: 'Payments and fees',
                  sub: [g.upi.isEmpty ? 'Add UPI ID' : 'UPI set', 'Grace ${g.grace} days', 'Referral ${g.referPct}%'].join(' \u00b7 '),
                  trail: Icon(Icons.chevron_right_rounded, color: c.muted),
                  onTap: () => push(context, const _FeeCollectionPage()),
                  last: true,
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
                        'GymGen subscription',
                        (ctx) => Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(switch (g.status) {
                              GymStatus.active => 'Your plan is active. Members, payments and check-ins all work.',
                              GymStatus.grace => 'Your GymGen payment is late. Everything works for 7 more days.',
                              GymStatus.readOnly => 'Your owner tools are paused until the plan is renewed. Members can still check in and pay you.',
                            }, style: T.body(ctx.c.ink)),
                            const SizedBox(height: 12),
                            Text('This changes only when GymGen receives your payment. It cannot be edited here.', style: T.body(ctx.c.muted, size: 13)),
                          ],
                        ),
                      ),
                      last: true,
                    ),
                  ],
                ),
              ),
              if (s.watchApp.isNotEmpty || s.musicApp.isNotEmpty) ...[
                const Head('Linked apps'),
                Panel(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: Column(
                    children: [
                      if (s.watchApp.isNotEmpty)
                        Line(
                          lead: const IconTile(Icons.watch_outlined),
                          title: s.watchLabel,
                          sub: 'Watch / fitness app',
                          trail: TextButton(
                            onPressed: s.clearWatchApp,
                            child: Text('Reset', style: T.title(c.bad, size: 13)),
                          ),
                          last: s.musicApp.isEmpty,
                        ),
                      if (s.musicApp.isNotEmpty)
                        Line(
                          lead: const IconTile(Icons.music_note_rounded),
                          title: s.musicLabel,
                          sub: 'Music app',
                          trail: TextButton(
                            onPressed: s.clearMusicApp,
                            child: Text('Reset', style: T.title(c.bad, size: 13)),
                          ),
                          last: true,
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),
              AppButton('Log out', kind: Btn.outline, icon: Icons.logout_rounded, lead: true, expand: true, onTap: s.signOut),
              const SizedBox(height: S.section),
            ],
          ),
        ),
      ],
    );
  }
}

Future<void> _confirmResetTrainerCode(BuildContext context, AppState s) async {
  final empty = s.gym.trainerCode.isEmpty;
  final ok = await showDialog<bool>(
    context: context,
    builder: (d) => AlertDialog(
      title: Text(empty ? 'Make a trainer code?' : 'Refresh trainer code?'),
      content: const Text('The old code stops working. Give the new one only to your staff.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
        TextButton(onPressed: () => Navigator.pop(d, true), child: Text(empty ? 'Make code' : 'Refresh code')),
      ],
    ),
  );
  if (ok == true) s.resetTrainerCode();
}

void _trainerCodeSheet(BuildContext context, AppState s) {
  sheet(
    context,
    'Trainer code',
    (ctx) => Consumer<AppState>(
      builder: (ctx, st, _) {
        final c = ctx.c;
        final g = st.gym;
        final qrData = 'gymgen:trainer:${g.code}:${g.trainerCode}';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Share this code or QR only with trainers joining ${g.name}.', style: T.body(c.muted, size: 13)),
            const SizedBox(height: 16),
            Center(
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: sq(color: Colors.white, borderRadius: BorderRadius.circular(R.l)),
                child: QrImageView(data: qrData, size: 180, padding: EdgeInsets.zero),
              ),
            ),
            const SizedBox(height: 14),
            Center(child: Text(g.trainerCode, style: T.h1(c.ink, size: 28))),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    'Copy code',
                    kind: Btn.outline,
                    small: true,
                    icon: Icons.copy_rounded,
                    lead: true,
                    expand: true,
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: g.trainerCode));
                      st.say('Trainer code copied');
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AppButton(
                    'Share',
                    small: true,
                    icon: Icons.ios_share_rounded,
                    lead: true,
                    expand: true,
                    onTap: () => Outside.shareText('Join ${g.name} as a trainer on GymGen.\nGym code: ${g.code}\nTrainer code: ${g.trainerCode}'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () => _confirmResetTrainerCode(ctx, st),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Refresh trainer code'),
            ),
          ],
        );
      },
    ),
  );
}

void _customReferPct(BuildContext context, AppState s, int current) {
  final ctl = TextEditingController(text: '$current');
  sheet(
    context,
    'Custom referral offer',
    (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final v = int.tryParse(ctl.text.trim());
        final ok = v != null && v >= 5 && v <= 100;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: ctl,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
              decoration: InputDecoration(
                labelText: 'Friend discount (%)',
                suffixText: '%',
                helperText: '5% to 100% off one month for the invited friend',
                errorText: ctl.text.isEmpty || ok ? null : 'Enter 5 to 100',
              ),
              onChanged: (_) => set(() {}),
            ),
            const SizedBox(height: 14),
            AppButton(
              'Save',
              expand: true,
              onTap: ok
                  ? () {
                      final entered = int.tryParse(ctl.text.trim());
                      if (entered == null || entered < 5 || entered > 100) return;
                      s.setGymPay(referPct: entered);
                      Navigator.pop(ctx);
                    }
                  : null,
            ),
          ],
        );
      },
    ),
  );
}

void _price(BuildContext context, String? plan, int now) {
  final s = context.read<AppState>();
  final adding = plan == null;
  final name = TextEditingController(text: plan ?? '');
  final ctl = TextEditingController(text: adding ? '' : '$now');
  final perks = TextEditingController(text: adding ? '' : (s.gym.perks[plan] ?? ''));
  var months = adding ? 1 : AppState.monthsOf(plan, s.gym);
  final users = adding ? 0 : s.members.where((p) => p.plan == plan).length;
  final canRemove = !adding && users == 0 && s.gym.plans.length > 1;
  sheet(
    context,
    adding ? 'New plan' : plan,
    (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final v = int.tryParse(ctl.text);
        final ok = v != null && v >= 100 && v <= 200000;
        final n = name.text.trim();
        final nameOk =
            RegExp(r"^[A-Za-z0-9 '+\-]{2,24}$").hasMatch(n) &&
            (n.toLowerCase() == plan?.toLowerCase() || !s.gym.plans.keys.any((k) => k.toLowerCase() == n.toLowerCase()));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: name,
              textCapitalization: TextCapitalization.words,
              inputFormatters: [LengthLimitingTextInputFormatter(24)],
              decoration: InputDecoration(
                labelText: 'Plan name',
                hintText: 'Student monthly',
                errorText: n.isEmpty || nameOk ? null : 'Use 2 to 24 letters, and a name not taken',
              ),
              onChanged: (_) => set(() {}),
            ),
            if (adding) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in const ['Starter', 'Basic', 'Standard', 'Pro', 'Advanced'])
                    if (!s.gym.plans.keys.any((k) => k.toLowerCase() == t.toLowerCase())) ActionChip(label: Text(t), onPressed: () => set(() => name.text = t)),
                ],
              ),
            ],
            const SizedBox(height: 14),
            TextField(
              controller: ctl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
              decoration: InputDecoration(
                prefixText: '₹ ',
                labelText: 'Price',
                helperText: 'New members and plan changes pay this',
                errorText: ctl.text.isEmpty || ok ? null : '₹100 to ₹2,00,000',
              ),
              onChanged: (_) => set(() {}),
            ),
            if (adding) ...[
              const SizedBox(height: 14),
              Text('Covers', style: T.body(context.c.muted, size: 13)),
              ChoiceRow<int>(
                options: const [(1, '1 month'), (3, '3 months'), (6, '6 months'), (12, '12 months')],
                value: months,
                onChanged: (m) => set(() => months = m),
              ),
            ],
            const SizedBox(height: 14),
            TextField(
              controller: perks,
              minLines: 3,
              maxLines: 8,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'What it includes',
                hintText: 'One benefit a line\nFull gym access\nLocker room',
                alignLabelWithHint: true,
                helperText: 'Members see this when they pick a plan',
              ),
            ),
            const SizedBox(height: 14),
            AppButton(
              adding ? 'Add plan' : 'Save',
              expand: true,
              onTap: ok && nameOk
                  ? () {
                      if (adding) {
                        s.addPlan(n, v, months);
                        s.setPlanPerks(n, perks.text);
                      } else {
                        if (n != plan) s.renamePlan(plan, n);
                        if (v != now) s.setPlanPrice(n, v);
                        s.setPlanPerks(n, perks.text);
                      }
                      Navigator.pop(ctx);
                    }
                  : null,
            ),
            if (canRemove) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: () {
                  s.removePlan(plan);
                  Navigator.pop(ctx);
                },
                child: Text('Remove this plan', style: T.body(context.c.bad, size: 14)),
              ),
            ],
          ],
        );
      },
    ),
  );
}

void _entryFee(BuildContext context, int now) {
  final s = context.read<AppState>();
  final ctl = TextEditingController(text: now > 0 ? '$now' : '');
  sheet(
    context,
    'Entry fee',
    (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final v = ctl.text.isEmpty ? 0 : int.tryParse(ctl.text);
        final ok = v != null && v >= 0 && v <= 50000;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: ctl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(5)],
              decoration: InputDecoration(
                prefixText: '₹ ',
                labelText: 'One-time entry fee',
                helperText: 'New members pay this before they can send a join request. Leave empty for none',
                helperMaxLines: 2,
                errorText: ok ? null : 'Up to ₹50,000',
              ),
              onChanged: (_) => set(() {}),
            ),
            const SizedBox(height: 14),
            AppButton(
              'Save',
              expand: true,
              onTap: ok
                  ? () {
                      s.setEntryFee(v);
                      Navigator.pop(ctx);
                    }
                  : null,
            ),
          ],
        );
      },
    ),
  );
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
                    Text(
                      '${t.first} becomes a member again. Their ${s.clientsOf(t.id).length} clients go without a trainer until you assign one.',
                      style: T.body(ctx.c.muted),
                    ),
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
    final until = DeskCode.expiresAt(s.now).toLocal();
    final short = s.deskShort();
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
                decoration: sq(color: Colors.white, borderRadius: BorderRadius.circular(R.xxl)),
                child: QrImageView(data: s.deskCode(), size: 240, padding: EdgeInsets.zero),
              ),
              const SizedBox(height: 20),
              Text('Or type $short', style: T.title(cream, size: 22)),
              const SizedBox(height: 6),
              Text(
                'Works until ${until.hour.toString().padLeft(2, '0')}:${until.minute.toString().padLeft(2, '0')}',
                style: T.body(cream.withValues(alpha: 0.75)),
              ),
              const Spacer(),
              Text(
                'Each code is signed for this gym and lasts 6 hours, so an old photo of it stops working.',
                textAlign: TextAlign.center,
                style: T.body(cream.withValues(alpha: 0.75)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A one-field editor in a sheet.
void _text(BuildContext context, String title, String now, String hint, void Function(String) save) {
  final ctl = TextEditingController(text: now);
  sheet(
    context,
    title,
    (ctx) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: ctl,
          autofocus: true,
          decoration: InputDecoration(hintText: hint),
        ),
        const SizedBox(height: 14),
        AppButton(
          'Save',
          expand: true,
          onTap: () {
            save(ctl.text);
            Navigator.pop(ctx);
          },
        ),
      ],
    ),
  );
}

String _duration(int m) => switch (m) {
  1 => '1 month',
  12 => '1 year',
  _ => '$m months',
};

/// Percent saved against the cheapest one-month plan for the same months.
int _saving(Gym g, String plan, int price) {
  final m = AppState.monthsOf(plan, g);
  if (m <= 1) return 0;
  final monthly = g.plans.entries.where((e) => AppState.monthsOf(e.key, g) == 1).map((e) => e.value);
  if (monthly.isEmpty) return 0;
  final base = monthly.reduce((a, b) => a < b ? a : b) * m;
  final pct = ((base - price) * 100 / base).round();
  return pct > 0 ? pct : 0;
}

class _FeeCollectionPage extends StatelessWidget {
  const _FeeCollectionPage();
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final g = s.gym;
    return SubPage(
      title: 'Payments and fees',
      children: [
        const SizedBox(height: S.gutter),
        Panel(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: Column(
            children: [
              Line(
                lead: const IconTile(Icons.account_balance_outlined),
                title: 'UPI ID',
                sub: g.upi.isEmpty ? 'Members pay you here' : g.upi,
                trail: Icon(Icons.edit_outlined, size: 18, color: c.muted),
                onTap: () => _text(context, 'UPI ID', g.upi, 'name@bank', (v) => s.setGymPay(upi: v)),
              ),
              Line(
                lead: const IconTile(Icons.how_to_reg_outlined),
                title: 'Entry fee',
                sub: g.entryFee > 0 ? '₹${money(g.entryFee)} once, paid before the join request' : 'None. Joining is free',
                trail: Icon(Icons.edit_outlined, size: 18, color: c.muted),
                onTap: () => _entryFee(context, g.entryFee),
              ),
              Line(
                lead: const IconTile(Icons.description_outlined),
                title: 'GST number',
                sub: g.gstin.isEmpty ? 'Add it to send tax invoices' : g.gstin,
                trail: Icon(Icons.edit_outlined, size: 18, color: c.muted),
                onTap: () => _text(context, 'GST number', g.gstin, '15 characters, like 32ABCDE1234F1Z5', (v) => s.setGymPay(gstin: v)),
              ),
              const Line(
                lead: IconTile(Icons.hourglass_bottom_rounded),
                title: 'Grace after the due date',
                sub: 'Members can still check in, then it stops until they pay',
                last: true,
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Segments<int>(
                  options: const [(7, '7 days'), (10, '10 days')],
                  value: g.grace,
                  onChanged: (v) => s.setGymPay(grace: v),
                ),
              ),
              const Line(
                lead: IconTile(Icons.card_giftcard_rounded),
                title: 'Referral offer',
                sub: 'A friend\'s discount on one month. The member who invited them gets a month free. You approve each one',
                last: true,
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Segments<int>(
                  options: [
                    const (30, '30%'),
                    const (40, '40%'),
                    const (50, '50%'),
                    (-1, const [30, 40, 50].contains(g.referPct) ? 'Custom' : '${g.referPct}%'),
                  ],
                  value: const [30, 40, 50].contains(g.referPct) ? g.referPct : -1,
                  onChanged: (v) {
                    if (v == -1) {
                      _customReferPct(context, s, g.referPct);
                    } else {
                      s.setGymPay(referPct: v);
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
