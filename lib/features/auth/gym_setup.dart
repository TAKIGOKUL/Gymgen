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

/// Owner sign-up: every gym detail, a GymGen plan, a demo payment, then the profile is created.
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
    onDone: _finish,
    steps: [
      for (final st in onboardingSteps)
        WalkStep(
          st.title,
          st.blurb,
          (ctx) => Column(children: [for (final f in st.fields) FieldInput(f, draft, showErrors: walkTried(ctx))]),
          valid: () => draft.stepValid(st),
        ),
      WalkStep('Pick your GymGen plan', 'Billed monthly. Change it any time.', (ctx) => _TierPicker(draft), valid: () => true),
      WalkStep(
        'Pay and go live',
        'Demo payment — no money moves.',
        (ctx) => _DemoPay(draft, paid: paid, onPaid: () => setState(() => paid = true)),
        valid: () => paid,
        next: 'Create my gym',
      ),
    ],
  );
}

class _TierPicker extends StatelessWidget {
  final GymDraft draft;
  const _TierPicker(this.draft);
  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final t in gymgenTiers)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Panel(
            onTap: () => draft.setTier(t.name),
            child: Row(
              children: [
                Icon(draft.tier == t.name ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: context.c.ink),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.name, style: T.title(context.c.ink)),
                      Text(t.blurb, style: T.body(context.c.muted, size: 13)),
                    ],
                  ),
                ),
                Text('₹${t.pricePerMonth}/mo', style: T.title(context.c.ink)),
              ],
            ),
          ),
        ),
    ],
  );
}

class _DemoPay extends StatelessWidget {
  final GymDraft draft;
  final bool paid;
  final VoidCallback onPaid;
  const _DemoPay(this.draft, {required this.paid, required this.onPaid});
  @override
  Widget build(BuildContext context) {
    final t = gymgenTiers.firstWhere((t) => t.name == draft.tier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(draft[F.gymName], style: T.h2(context.c.ink)),
              const SizedBox(height: 4),
              Text('GymGen ${t.name} · ₹${t.pricePerMonth} / month', style: T.body(context.c.muted)),
            ],
          ),
        ),
        const SizedBox(height: 16),
        paid
            ? Text('Payment received ✓', style: T.title(context.c.good))
            : AppButton('Pay ₹${t.pricePerMonth} via UPI (demo)', icon: Icons.lock_rounded, kind: Btn.dark, expand: true, onTap: onPaid),
      ],
    );
  }
}
