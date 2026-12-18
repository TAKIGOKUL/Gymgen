import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../data/onboarding_fields.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../state/gym_draft.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/form_fields.dart';
import '../../widgets/photo.dart';
import '../../widgets/walkthrough.dart';
import 'auth.dart';

/// Owner sign-up: gym details, optional profile, plans & trial/subscription, then "You're live!" hand-off.
class GymSetupScreen extends StatefulWidget {
  const GymSetupScreen({super.key});
  @override
  State<GymSetupScreen> createState() => _GymSetupScreenState();
}

/// The steps this setup shows. An owner adding another gym is already known,
/// so their name, number and email are not asked again.
List<StepSpec> setupSteps = onboardingSteps;

class _GymSetupScreenState extends State<GymSetupScreen> {
  static const _draftKey = 'gym_setup_draft_v1';
  final draft = GymDraft();
  bool paid = false;
  Gym? _created;

  @override
  void initState() {
    super.initState();
    final saved = context.read<AppState>().prefs?.getString(_draftKey);
    final s = context.read<AppState>();
    final adding = s.signedIn && s.role == Role.owner;
    setupSteps = [for (final st in onboardingSteps) if (!(adding && st.title == 'Owner contact')) st];
    if (adding) {
      // Adding another gym: same owner, same number.
      draft.setText(F.ownerName, s.me.name);
      draft.setText(F.ownerPhone, s.me.phone);
      draft.setText(F.email, s.gym.profile?.text[F.email] ?? '');
    } else if (saved != null && saved.isNotEmpty) {
      draft.loadJson(saved);
    }
  }

  @override
  void dispose() {
    draft.dispose();
    super.dispose();
  }

  Future<void> _saveExit() async {
    final s = context.read<AppState>();
    await s.prefs?.setString(_draftKey, draft.toJson());
    s.say('Setup draft saved');
    if (mounted) Navigator.pop(context);
  }

  Future<bool> _onBeforeLeave(int stepIndex) async {
    if (stepIndex < setupSteps.length && setupSteps[stepIndex].title == 'Membership plans' && draft.hasUnsavedPlan) {
      // A fully typed plan is saved for the owner instead of asking.
      if (draft.commitPendingPlan()) return true;
      final discard = await confirmAction(
        context,
        title: 'Discard unsaved plan?',
        message: 'This plan needs a name and a fee',
        confirm: 'Discard edits',
        cancel: 'Keep editing',
      );
      if (!discard) return false;
      draft.clearPendingPlan();
    }
    return true;
  }

  Future<void> _finish() async {
    final s = context.read<AppState>();
    final msg = ScaffoldMessenger.of(context);
    Gym? g;
    try {
      WelcomeScreen.signIn(() => g = s.createGym(draft.toProfile(DateTime.now()), draft.planMap, perks: draft.perkMap, months: draft.planMonths));
    } catch (e) {
      WelcomeScreen.takeHandoff();
      msg.showSnackBar(SnackBar(content: Text('Could not create the gym: $e')));
      return;
    }
    if (g == null) {
      WelcomeScreen.takeHandoff();
      msg.showSnackBar(const SnackBar(content: Text('Could not create the gym. Is that phone number already registered?')));
      return;
    }
    await s.prefs?.remove(_draftKey);
    if (mounted) setState(() => _created = g);
  }

  @override
  Widget build(BuildContext context) {
    if (_created case final liveGym?) {
      return _LiveGymScreen(gym: liveGym);
    }
    final s = context.read<AppState>();
    final selectedTier = gymgenTiers.firstWhere((t) => t.name == draft.tier, orElse: () => gymgenTiers.first);
    final requiresPaid = selectedTier.pricePerMonth > 0 && (kDebugMode || s.demo);
    return Walkthrough(
      listen: draft,
      onBeforeLeave: _onBeforeLeave,
      onSaveExit: _saveExit,
      onDone: _finish,
      steps: [
        for (final st in setupSteps)
          WalkStep(st.title, st.blurb, (ctx) {
            if (st.title == 'Gym identity & contact') {
              final req = st.fields.where((f) => f.required).toList();
              final opt = st.fields.where((f) => !f.required).toList();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final f in req) FieldInput(f, draft, showErrors: walkTried(ctx)),
                  _OptionalAccordion(fields: opt, draft: draft, showErrors: walkTried(ctx)),
                ],
              );
            }
            if (st.title == 'Schedule & profile') {
              final profileFields = st.fields.where((f) => f.id == F.machines || f.id == F.facilities).toList();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _TimingsStep(st, draft, showErrors: walkTried(ctx)),
                  const SizedBox(height: 16),
                  _GymProfileStep(StepSpec('Gym profile', '', profileFields), draft),
                ],
              );
            }
            if (st.title == 'Timings') return _TimingsStep(st, draft, showErrors: walkTried(ctx));
            if (st.title == 'Gym profile') return _GymProfileStep(st, draft);
            if (st.title == 'Membership plans' || st.title == 'Join fee & UPI') return _PlansStep(st, draft, showErrors: walkTried(ctx));
            return Column(children: [for (final f in st.fields) FieldInput(f, draft, showErrors: walkTried(ctx))]);
          }, valid: () => draft.stepValid(st)),
        WalkStep(
          'Review & verify',
          'Check details. Proof is optional for now.',
          (ctx) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _ReviewSummary(draft),
              const SizedBox(height: 14),
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text('Proof of ownership', style: T.title(context.c.ink, size: 16))),
                        Tag(
                          draft[F.proof].trim().isEmpty ? 'Verify later' : 'Attached',
                          bg: draft[F.proof].trim().isEmpty ? context.c.warmBg : context.c.goodBg,
                          fg: draft[F.proof].trim().isEmpty ? context.c.warm : context.c.good,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      draft[F.proof].trim().isEmpty
                          ? 'Optional right now: skip to launch with a Pending verification badge. Plans, schedules & QR invites work immediately; public discovery & live member payments unlock after verification.'
                          : 'Proof attached — we will review it after you launch.',
                      style: T.body(context.c.muted, size: 12),
                    ),
                    const SizedBox(height: 12),
                    ProofUploadCard(
                      proofKind: draft.picked(F.proofKind).isEmpty ? '' : draft.picked(F.proofKind).first,
                      proofPath: draft[F.proof],
                      onKindChanged: (k) {
                        draft.picks[F.proofKind] = [k];
                        draft.setText(F.proof, draft[F.proof]);
                      },
                      onPathChanged: (p) => draft.setText(F.proof, p),
                    ),
                  ],
                ),
              ),
            ],
          ),
          valid: () => true,
        ),
        WalkStep(
          'GymGen plan',
          'Starter, Growth or Pro.',
          (ctx) => _SubscriptionStep(
            draft,
            tiersOnly: true,
            paid: paid,
            allowSimPay: kDebugMode || s.demo,
            showError: false,
            onTierChanged: (name) => setState(() {
              if (draft.tier != name) {
                draft.setTier(name);
                paid = false;
              }
            }),
            onPaid: () {},
          ),
          valid: () => true,
        ),
        WalkStep(
          'Payment',
          'Pay for your GymGen plan.',
          (ctx) => _SubscriptionStep(
            draft,
            paid: paid,
            allowSimPay: kDebugMode || s.demo,
            showError: walkTried(ctx) && requiresPaid && !paid,
            onTierChanged: (_) {},
            onPaid: () => setState(() => paid = true),
          ),
          valid: () => !requiresPaid || paid,
          next: 'Create my gym',
        ),
      ],
    );
  }
}

class _TimingsStep extends StatelessWidget {
  final StepSpec spec;
  final GymDraft draft;
  final bool showErrors;
  const _TimingsStep(this.spec, this.draft, {required this.showErrors});

  Widget _overnightBadge(BuildContext context, bool on) {
    if (!on) return const SizedBox.shrink();
    final c = context.c;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Tag('Next day · late-night hours', bg: c.goodBg, fg: c.good),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final opens = spec.fields.firstWhere((f) => f.id == F.opens);
    final closes = spec.fields.firstWhere((f) => f.id == F.closes);
    final days = spec.fields.firstWhere((f) => f.id == F.openDays);
    Widget pair(Widget l, Widget r) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: l),
        const SizedBox(width: S.gutter),
        Expanded(child: r),
      ],
    );
    Widget head(String t, IconData i) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(i, size: 16, color: c.accent),
          const SizedBox(width: 6),
          Flexible(
            child: Text(t, overflow: TextOverflow.ellipsis, style: T.label(c.muted)),
          ),
        ],
      ),
    );
    final split = draft.splitShift;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Segmented(options: const ['One shift', 'Two shifts'], selected: split ? 1 : 0, onChanged: (i) => draft.setSplitShift(i == 1)),
        const SizedBox(height: S.card),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (split) pair(head('Morning shift', Icons.wb_sunny_outlined), head('Evening shift', Icons.nights_stay_outlined)),
              split
                  ? pair(
                      FieldInput(opens, draft, showErrors: showErrors),
                      FieldInput(const FieldSpec(F.opens2, 'Opens', FieldKind.time, required: true), draft, showErrors: showErrors),
                    )
                  : FieldInput(opens, draft, showErrors: showErrors),
              split
                  ? pair(
                      FieldInput(closes, draft, showErrors: showErrors),
                      FieldInput(const FieldSpec(F.closes2, 'Closes', FieldKind.time, required: true), draft, showErrors: showErrors),
                    )
                  : FieldInput(closes, draft, showErrors: showErrors),
              _overnightBadge(context, draft.isOvernight || (split && draft.isOvernight2)),
            ],
          ),
        ),
        const SizedBox(height: S.card),
        Text('Weekends & holidays', style: T.label(c.muted)),
        const SizedBox(height: 8),
        _Segmented(options: const ['Same every day', 'Different hours'], selected: draft.weekendDiff ? 1 : 0, onChanged: (i) => draft.setWeekendDiff(i == 1)),
        if (draft.weekendDiff) ...[
          const SizedBox(height: S.gutter),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                pair(
                  FieldInput(const FieldSpec(F.weekendOpens, 'Weekend opens', FieldKind.time, required: true), draft, showErrors: showErrors),
                  FieldInput(const FieldSpec(F.weekendCloses, 'Weekend closes', FieldKind.time, required: true), draft, showErrors: showErrors),
                ),
                _overnightBadge(context, draft.isWeekendOvernight),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        FieldInput(days, draft, showErrors: showErrors),
      ],
    );
  }
}

class _GymProfileStep extends StatelessWidget {
  final StepSpec spec;
  final GymDraft draft;
  const _GymProfileStep(this.spec, this.draft);

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          color: c.goodBg,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Starter presets (one tap)', style: T.title(c.good, size: 14)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final b in gymBundles)
                    Choice(b.name, on: b.machines.every((m) => draft.picked(F.machines).contains(m)), onTap: () => draft.applyBundle(b)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        for (final f in spec.fields) FieldInput(f, draft),
      ],
    );
  }
}

class _PlansStep extends StatelessWidget {
  final StepSpec spec;
  final GymDraft draft;
  final bool showErrors;
  const _PlansStep(this.spec, this.draft, {required this.showErrors});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    FieldSpec? pick(String id) => spec.fields.where((f) => f.id == id).firstOrNull;
    final plans = pick(F.plans);
    final entry = pick(F.entryFee);
    final upi = pick(F.upi);
    final upiVal = draft[F.upi].trim();
    final upiValid = upi != null && upiVal.isNotEmpty && draft.error(upi) == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (plans != null) FieldInput(plans, draft, showErrors: showErrors),
        if (entry != null)
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.how_to_reg_outlined, size: 18, color: c.accent),
                    const SizedBox(width: 8),
                    Expanded(child: Text('Joining fee', style: T.title(c.ink, size: 15))),
                  ],
                ),
                const SizedBox(height: 4),
                Text(draft.chargeJoinFee ? 'Collected once, when a member joins' : 'Joining is free', style: T.body(c.muted, size: 12)),
                const SizedBox(height: S.gutter),
                _Segmented(options: const ['Free', 'Charge a fee'], selected: draft.chargeJoinFee ? 1 : 0, onChanged: (i) => draft.setChargeJoinFee(i == 1)),
                if (draft.chargeJoinFee) ...[const SizedBox(height: 8), FieldInput(entry, draft, showErrors: showErrors)],
              ],
            ),
          ),
        if (upi != null) ...[const SizedBox(height: 16), FieldInput(upi, draft, showErrors: showErrors)],
        if (upiValid)
          Align(
            alignment: Alignment.centerLeft,
            child: AppButton(
              'Copy / Test UPI link',
              small: true,
              kind: Btn.outline,
              icon: Icons.link_rounded,
              onTap: () {
                final uri = 'upi://pay?pa=$upiVal&pn=${Uri.encodeComponent(draft[F.gymName].isEmpty ? 'Gym' : draft[F.gymName])}&cu=INR';
                Clipboard.setData(ClipboardData(text: uri));
                context.read<AppState>().say('Copied test link: $upiVal');
              },
            ),
          ),
      ],
    );
  }
}

class _SubscriptionStep extends StatelessWidget {
  final GymDraft draft;
  final bool paid, showError, allowSimPay;

  /// True: only the tier list. False: only the payment for the picked tier.
  final bool tiersOnly;
  final ValueChanged<String> onTierChanged;
  final VoidCallback onPaid;
  const _SubscriptionStep(
    this.draft, {
    this.tiersOnly = false,
    required this.paid,
    required this.allowSimPay,
    required this.showError,
    required this.onTierChanged,
    required this.onPaid,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final t = gymgenTiers.firstWhere((t) => t.name == draft.tier, orElse: () => gymgenTiers.first);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (tiersOnly)
          for (final tier in gymgenTiers)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Panel(
                onTap: () => onTierChanged(tier.name),
                child: Row(
                  children: [
                    Icon(draft.tier == tier.name ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: c.ink),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(tier.name, style: T.title(c.ink)),
                          Text(tier.blurb, style: T.body(c.muted, size: 13)),
                        ],
                      ),
                    ),
                    Text(tier.pricePerMonth == 0 ? 'Free' : '₹${tier.pricePerMonth}/mo', style: T.title(tier.pricePerMonth == 0 ? c.good : c.ink)),
                  ],
                ),
              ),
            ),
        if (!tiersOnly)
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('GymGen ${t.name}', style: T.title(c.ink, size: 16)),
                const SizedBox(height: 4),
                Text(
                  t.pricePerMonth == 0 ? 'Free Starter Trial · upgrade only when you hit member or trainer caps.' : '₹${t.pricePerMonth} / month',
                  style: T.body(c.muted, size: 13),
                ),
                if (t.pricePerMonth > 0 && allowSimPay) ...[
                  const SizedBox(height: 14),
                  paid
                      ? Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: sq(color: c.goodBg, borderRadius: BorderRadius.circular(R.m)),
                          child: Row(
                            children: [
                              Icon(Icons.check_circle_rounded, color: c.good, size: 20),
                              const SizedBox(width: 8),
                              Text('Subscription paid ✓', style: T.title(c.good)),
                            ],
                          ),
                        )
                      : AppButton('Pay ₹${t.pricePerMonth} via UPI', icon: Icons.lock_rounded, kind: Btn.dark, expand: true, onTap: onPaid),
                  if (showError)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text('Complete the GymGen subscription payment above first.', style: T.body(c.bad, size: 12)),
                    ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _LiveGymScreen extends StatelessWidget {
  final Gym gym;
  const _LiveGymScreen({required this.gym});

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final c = context.c;
    return SubPage(
      title: "You're live!",
      footer: AppButton(
        'Go to Owner Dashboard',
        icon: Icons.arrow_forward_rounded,
        expand: true,
        onTap: () => Navigator.of(context).popUntil((r) => r.isFirst),
      ),
      children: [
        const SizedBox(height: 8),
        Panel(
          color: gym.verified ? c.goodBg : c.warmBg,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(gym.name, style: T.h1(gym.verified ? c.good : c.ink, size: 26))),
                  if (!gym.verified) Tag('Pending verification', bg: c.card, fg: c.warm),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                gym.verified ? 'Share these QR codes so members and trainers can join right away.' : 'Plans, schedules & invite QRs are ready now. Upload ownership proof from Desk anytime to unlock public discovery & live member payments.',
                style: T.body(c.ink, size: 14),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Panel(
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: sq(color: Colors.white, borderRadius: BorderRadius.circular(R.m)),
                child: QrImageView(data: 'gymgen:join:${gym.code}', size: 96, padding: EdgeInsets.zero),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Member join QR', style: T.label(c.muted)),
                    Text(gym.code, style: T.h1(c.ink, size: 24)),
                    const SizedBox(height: 8),
                    AppButton(
                      'Copy gym code',
                      small: true,
                      kind: Btn.outline,
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: gym.code));
                        s.say('Gym code copied');
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (gym.trainerCode.isNotEmpty) ...[
          const SizedBox(height: 12),
          Panel(
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: sq(color: Colors.white, borderRadius: BorderRadius.circular(R.m)),
                  child: QrImageView(data: 'gymgen:trainer:${gym.code}:${gym.trainerCode}', size: 96, padding: EdgeInsets.zero),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Trainer invite QR', style: T.label(c.muted)),
                      Text(gym.trainerCode, style: T.h1(c.ink, size: 22)),
                      const SizedBox(height: 8),
                      AppButton(
                        'Copy trainer code',
                        small: true,
                        kind: Btn.outline,
                        onTap: () {
                          Clipboard.setData(ClipboardData(text: gym.trainerCode));
                          s.say('Trainer code copied');
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _OptionalAccordion extends StatefulWidget {
  final List<FieldSpec> fields;
  final GymDraft draft;
  final bool showErrors;
  const _OptionalAccordion({required this.fields, required this.draft, required this.showErrors});

  @override
  State<_OptionalAccordion> createState() => _OptionalAccordionState();
}

class _OptionalAccordionState extends State<_OptionalAccordion> {
  late bool _open = widget.fields.any((f) => widget.draft[f.id].isNotEmpty || widget.draft.error(f) != null);

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final hasError = widget.showErrors && widget.fields.any((f) => widget.draft.error(f) != null);
    final expanded = _open || hasError;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(R.m),
            onTap: () => setState(() => _open = !expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Add more details', style: T.title(c.ink, size: 15)),
                        Text(widget.fields.map((f) => f.label).join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(c.muted, size: 12)),
                      ],
                    ),
                  ),
                  Icon(expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: c.muted),
                ],
              ),
            ),
          ),
          if (expanded) ...[const SizedBox(height: 12), for (final f in widget.fields) FieldInput(f, widget.draft, showErrors: widget.showErrors)],
        ],
      ),
    );
  }
}

String _maskPhone(String v) {
  final d = v.replaceAll(RegExp(r'\D'), '');
  return d.length < 4 ? (d.isEmpty ? '—' : '••••') : '•••••• ${d.substring(d.length - 4)}';
}

String _maskUpi(String v) {
  final t = v.trim();
  final at = t.indexOf('@');
  if (at < 0) return t.isEmpty ? 'Not added' : '••••';
  final user = t.substring(0, at);
  return '••••${user.length > 4 ? user.substring(user.length - 4) : ''}${t.substring(at)}';
}

/// Review page: one Panel per step with an Edit link that jumps back (walkJump).
class _ReviewSummary extends StatelessWidget {
  final GymDraft draft;
  const _ReviewSummary(this.draft);

  int _step(String title) => setupSteps.indexWhere((s) => s.title == title);

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    String or(String v, [String none = '—']) => v.trim().isEmpty ? none : v.trim();
    final sections = <(String, String, List<(String, String)>)>[
      ('Your gym', 'Gym', [('Name', or(draft[F.gymName])), ('Phone', or(draft[F.gymPhone])), ('Image', draft[F.photo].isEmpty ? 'None' : 'Added'), ('Address', or(draft[F.area])), ('PIN code', or(draft[F.pin]))]),
      ('Owner contact', 'Owner', [('Name', or(draft[F.ownerName])), ('Phone', _maskPhone(draft[F.ownerPhone])), ('Email', or(draft[F.email]))]),
      (
        'Partner & links',
        'Partner & links',
        [
          ('Partner', or(draft[F.partnerName], 'None')),
          ('Desk phone', draft[F.deskPhone].isEmpty ? 'None' : _maskPhone(draft[F.deskPhone])),
          ('Links', [if (draft[F.maps].isNotEmpty) 'Maps', if (draft[F.instagram].isNotEmpty) 'Instagram'].join(' · ').ifEmpty('None')),
        ],
      ),
      ('Timings', 'Timings', [('Hours', '${or(draft[F.opens])} – ${or(draft[F.closes])}')]),
      (
        'Gym profile',
        'Equipment & amenities',
        [('Machines', '${draft.picks[F.machines]?.length ?? 0}'), ('Facilities', '${draft.picks[F.facilities]?.length ?? 0}')],
      ),
      ('Membership plans', 'Plans', [('Saved', '${draft.plans.length} plan(s)')]),
      ('Join fee & UPI', 'Fees', [('Join fee', draft.chargeJoinFee ? '₹${or(draft[F.entryFee], '0')}' : 'Free'), ('UPI', _maskUpi(draft[F.upi]))]),
    ];
    // Receipt look (tokens: c.surface, c.line, R.l, S.card, T.h2/title/body) — deliberately unlike the plan cards.
    final rows = sections.where((s) => s.$2 != 'Plans').toList();
    Widget sectionHead(String step, String label) => Row(
      children: [
        Expanded(child: Text(label, style: T.label(c.muted))),
        GestureDetector(
          onTap: _step(step) < 0 ? null : () => walkJump(context, _step(step)),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Icon(Icons.edit_outlined, size: 16, color: c.accent),
          ),
        ),
      ],
    );
    return Container(
      padding: const EdgeInsets.all(S.card),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(R.l),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(Icons.receipt_long_outlined, color: c.accent, size: 28),
          const SizedBox(height: 8),
          Text(or(draft[F.gymName], 'Your gym'), textAlign: TextAlign.center, style: T.h2(c.ink)),
          Text(or(draft[F.area], ''), textAlign: TextAlign.center, style: T.body(c.muted, size: 13)),
          const SizedBox(height: S.card),
          for (final (step, label, kv) in rows) ...[
            Divider(color: c.line, height: 24),
            sectionHead(step, label),
            for (final (k, v) in kv)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    Text(k, style: T.body(c.muted, size: 13)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(v, textAlign: TextAlign.right, style: T.body(c.ink, size: 13), overflow: TextOverflow.ellipsis),
                    ),
                  ],
                ),
              ),
          ],
          Divider(color: c.line, height: 24),
          sectionHead('Membership plans', 'Plans'),
          if (draft.plans.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('No plans yet', style: T.body(c.bad, size: 13)),
            ),
          for (final (name, fee, _) in draft.plans)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                children: [
                  Expanded(child: Text(name, style: T.body(c.ink, size: 14))),
                  Text('₹${money(fee)}', style: T.title(c.ink, size: 15)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

/// Two-or-more option pill switch (tokens: R.full, c.accent, c.surface, c.line, M.base).
class _Segmented extends StatelessWidget {
  final List<String> options;
  final int selected;
  final ValueChanged<int> onChanged;
  const _Segmented({required this.options, required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(R.full),
        border: Border.all(color: c.line),
      ),
      child: Row(
        children: [
          for (var i = 0; i < options.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: M.base,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(color: i == selected ? c.accent : Colors.transparent, borderRadius: BorderRadius.circular(R.full)),
                  alignment: Alignment.center,
                  child: Text(options[i], style: T.title(i == selected ? Colors.white : c.muted, size: 14)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
