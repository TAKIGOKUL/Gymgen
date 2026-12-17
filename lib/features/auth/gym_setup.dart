import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../data/onboarding_fields.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../state/gym_draft.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/form_fields.dart';
import '../../widgets/walkthrough.dart';
import 'auth.dart';

/// Owner sign-up: gym details, then the GymGen subscription plan, then the gym is created.
class GymSetupScreen extends StatefulWidget {
  const GymSetupScreen({super.key});
  @override
  State<GymSetupScreen> createState() => _GymSetupScreenState();
}

class _GymSetupScreenState extends State<GymSetupScreen> {
  final draft = GymDraft();
  bool paid = false;

  @override
  void dispose() {
    draft.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    draft.commitPendingPlan();
    final s = context.read<AppState>();
    final nav = Navigator.of(context), msg = ScaffoldMessenger.of(context);
    Gym? g;
    try {
      WelcomeScreen.signIn(() => g = s.createGym(draft.toProfile(DateTime.now()), draft.planMap, perks: draft.perkMap));
    } catch (e) {
      debugPrint('createGym failed: $e');
      g = null;
    }
    if (g == null) {
      WelcomeScreen.takeHandoff();
      msg.showSnackBar(const SnackBar(content: Text('Could not create the gym. Is that phone number already registered?')));
      return;
    }
    nav.popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) => Walkthrough(
    listen: draft,
    onLeaveStep: (_) => draft.commitPendingPlan(),
    onDone: _finish,
    steps: [
      for (final st in onboardingSteps)
        WalkStep(
          st.title,
          st.blurb,
          (ctx) => Column(children: [for (final f in st.fields) FieldInput(f, draft, showErrors: walkTried(ctx))]),
          valid: () => draft.stepValid(st),
        ),
      WalkStep(
        'Choose your GymGen plan',
        'Starter, Growth or Pro. You can upgrade any time.',
        (ctx) => _TierStep(
          draft,
          onTierChanged: (name) => setState(() {
            if (draft.tier != name) {
              draft.setTier(name);
              paid = false;
            }
          }),
        ),
        valid: () => true,
      ),
      WalkStep(
        'Review',
        'Check your gym details, then pay to go live. Ownership proof can be added from the dashboard.',
        (ctx) => _ReviewStep(draft, paid: paid, showError: walkTried(ctx) && !paid, onPaid: () => setState(() => paid = true)),
        valid: () => paid,
        next: 'Create my gym',
      ),
    ],
  );
}

class _TierStep extends StatelessWidget {
  final GymDraft draft;
  final ValueChanged<String> onTierChanged;
  const _TierStep(this.draft, {required this.onTierChanged});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final tiers = [...gymgenTiers]..sort((a, b) => a.pricePerMonth.compareTo(b.pricePerMonth));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final tier in tiers)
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
                  Text('₹${tier.pricePerMonth}/mo', style: T.title(c.ink)),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _ReviewStep extends StatelessWidget {
  final GymDraft draft;
  final bool paid, showError;
  final VoidCallback onPaid;
  const _ReviewStep(this.draft, {required this.paid, required this.showError, required this.onPaid});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final t = gymgenTiers.firstWhere((t) => t.name == draft.tier);
    String hours() {
      final d = draft;
      var h = d[F.shifts] == '1'
          ? 'Morning ${d[F.opens]}–${d[F.closes]}, Evening ${d[F.pmOpens]}–${d[F.pmCloses]}'
          : '${d[F.opens]}–${d[F.closes]}';
      if (d[F.weekend] == '1') h += '\nWeekend ${d[F.weOpens]}–${d[F.weCloses]}';
      return h;
    }

    final rows = <(String, String)>[
      ('Gym', draft[F.gymName]),
      ('Area', draft[F.area]),
      ('Owner', '${draft[F.ownerName]}  ${draft[F.ownerPhone]}'),
      ('Hours', hours()),
      ('Open days', draft[F.openDays]),
      ('Plans', [for (final (n, f, _) in draft.allPlans) '$n ₹$f'].join(', ')),
      ('Joining fee', draft[F.entryFee].isEmpty || draft[F.entryFee] == '0' ? 'None' : '₹${draft[F.entryFee]}'),
      if (draft[F.upi].isNotEmpty) ('UPI', draft[F.upi]),
      ('GymGen plan', '${t.name} · ₹${t.pricePerMonth}/mo'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, (k, v)) in rows.indexed)
                Padding(
                  padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: 100, child: Text(k, style: T.body(c.muted, size: 13))),
                      Expanded(child: Text(v.isEmpty ? '—' : v, style: T.body(c.ink, size: 14))),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('GymGen ${t.name} subscription', style: T.title(c.ink, size: 16)),
              const SizedBox(height: 4),
              Text('₹${t.pricePerMonth} / month', style: T.body(c.muted, size: 13)),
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
          ),
        ),
      ],
    );
  }
}
