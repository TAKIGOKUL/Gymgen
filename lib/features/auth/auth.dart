import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../logic/streak.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: night,
        body: Art(
          0,
          radius: 0,
          height: double.infinity,
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight - 48),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('GymGen', style: T.h2(cream, size: 22)),
                      Padding(
                        padding: const EdgeInsets.only(top: 160),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Turn up.\nKeep going.', style: T.display(cream, size: 54)),
                            const SizedBox(height: 14),
                            Text('Your gym, your buddies and your streak in one place.', style: T.body(cream.withValues(alpha: 0.8), size: 16)),
                            const SizedBox(height: 26),
                            AppButton('Join with a gym code', icon: Icons.arrow_forward_rounded, expand: true, onTap: () => push(context, const JoinScreen())),
                            if (s.demo) ...[
                            const SizedBox(height: 22),
                            Text('Or look around the demo as', style: T.title(cream.withValues(alpha: 0.8), size: 13)),
                            const SizedBox(height: 10),
                            Row(children: [
                              for (final (r, label) in [(Role.member, 'Member'), (Role.trainer, 'Trainer'), (Role.owner, 'Owner')])
                                Expanded(
                                  child: Padding(
                                    padding: EdgeInsets.only(right: r == Role.owner ? 0 : 8),
                                    child: AppButton(label, kind: Btn.light, small: true, expand: true, onTap: () => s.enter(r)),
                                  ),
                                ),
                            ]),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class JoinScreen extends StatefulWidget {
  const JoinScreen({super.key});
  @override
  State<JoinScreen> createState() => _JoinScreenState();
}

class _JoinScreenState extends State<JoinScreen> {
  final _form = GlobalKey<FormState>();
  final _code = TextEditingController(), _name = TextEditingController(), _phone = TextEditingController();
  int _goal = 3;

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final c = context.c;
    final gym = s.gymByCode(_code.text);
    return Form(
      key: _form,
      child: SubPage(
        title: 'Join your gym',
        footer: AppButton('Send join request', icon: Icons.arrow_forward_rounded, expand: true, onTap: () {
          if (!_form.currentState!.validate()) return;
          Navigator.of(context).popUntil((r) => r.isFirst);
          s.join(gym!, _name.text, _phone.text, _goal);
        }),
        children: [
          const SizedBox(height: 12),
          Text('Ask the front desk for the code. GymGen is free for you because your gym pays for it.', style: T.body(c.muted)),
          const SizedBox(height: 18),
          TextFormField(
            controller: _code,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(labelText: 'Gym code', hintText: 'Try IRON24 or PULSE7'),
            onChanged: (_) => setState(() {}),
            validator: (v) => s.gymByCode(v ?? '') == null ? 'No gym uses this code. Check it with the front desk.' : null,
          ),
          if (gym != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(children: [
                Icon(Icons.check_circle_rounded, color: c.good, size: 20),
                const SizedBox(width: 8),
                Expanded(child: Text('${gym.name}, ${gym.area}', style: T.title(c.good))),
              ]),
            ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            decoration: const InputDecoration(labelText: 'Your name'),
            validator: (v) => (v ?? '').trim().isEmpty ? 'Enter your name' : null,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'Phone number'),
            validator: (v) => (v ?? '').replaceAll(RegExp(r'\D'), '').length < 10 ? 'Enter a 10-digit phone number' : null,
          ),
          const Head('How many days a week?'),
          Text('Start with something you can do in a bad week. Two visits already keep your streak.', style: T.body(c.muted)),
          const SizedBox(height: 12),
          GoalPicker(value: _goal, onChanged: (g) => setState(() => _goal = g)),
        ],
      ),
    );
  }
}

class GoalPicker extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;
  const GoalPicker({super.key, required this.value, required this.onChanged});
  @override
  Widget build(BuildContext context) => Segments(
    options: [for (var i = HabitRules.minGoal; i <= HabitRules.maxGoal; i++) (i, '$i days')],
    value: value,
    onChanged: onChanged,
  );
}

class PendingScreen extends StatelessWidget {
  const PendingScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Spacer(),
              Text('Request sent to ${s.gym.name}', style: T.h1(c.ink, size: 36)),
              const SizedBox(height: 12),
              Text('The gym accepts new members at the front desk. Your first visit is waiting, ${s.me.first}.', style: T.body(c.muted, size: 16)),
              const Spacer(),
              AppButton('Demo: accept as the gym', icon: Icons.check_rounded, expand: true, onTap: s.demoAcceptMe),
              const SizedBox(height: 10),
              AppButton('Sign out', kind: Btn.outline, expand: true, onTap: s.signOut),
            ],
          ),
        ),
      ),
    );
  }
}
