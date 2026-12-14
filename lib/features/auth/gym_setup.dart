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
    WelcomeScreen.signIn(() => g = s.createGym(draft.toProfile(DateTime.now()), draft.planMap, perks: draft.perkMap));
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
        'GymGen subscription',
        'Pick your GymGen plan and pay the subscription fee to go live.',
        (ctx) => _SubscriptionStep(
          draft,
          paid: paid,
          showError: walkTried(ctx) && !paid,
          onTierChanged: (name) => setState(() {
            if (draft.tier != name) {
              draft.setTier(name);
              paid = false;
            }
          }),
          onPaid: () => setState(() => paid = true),
        ),
        valid: () => paid,
        next: 'Create my gym',
      ),
    ],
  );
}

class _SubscriptionStep extends StatelessWidget {
  final GymDraft draft;
  final bool paid, showError;
  final ValueChanged<String> onTierChanged;
  final VoidCallback onPaid;
  const _SubscriptionStep(
    this.draft, {
    required this.paid,
    required this.showError,
    required this.onTierChanged,
    required this.onPaid,
  });

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final t = gymgenTiers.firstWhere((t) => t.name == draft.tier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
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
                  Text('₹${tier.pricePerMonth}/mo', style: T.title(c.ink)),
                ],
              ),
            ),
          ),
        const SizedBox(height: 8),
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
