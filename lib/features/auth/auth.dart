import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../logic/streak.dart';
import '../../data/catalog.dart';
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
                            AppButton('Sign in with your phone', icon: Icons.arrow_forward_rounded, expand: true, onTap: () => push(context, const SignInScreen())),
                            const SizedBox(height: 10),
                            AppButton('New here? Join with a gym code', kind: Btn.light, small: true, expand: true, onTap: () => push(context, const JoinScreen())),
                            if (s.demo) ...[
                              const SizedBox(height: 22),
                              Text('Or look around the demo as', style: T.title(cream.withValues(alpha: 0.8), size: 13)),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  for (final (r, label) in [(Role.member, 'Member'), (Role.trainer, 'Trainer'), (Role.owner, 'Owner')])
                                    Expanded(
                                      child: Padding(
                                        padding: EdgeInsets.only(right: r == Role.owner ? 0 : 8),
                                        child: AppButton(label, kind: Btn.light, small: true, expand: true, onTap: () => s.enter(r)),
                                      ),
                                    ),
                                ],
                              ),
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
  final _age = TextEditingController(), _cm = TextEditingController(), _kg = TextEditingController();
  int _goal = 3;
  String? _plan;
  String _gender = '', _aim = '', _level = 'Beginner';
  final Set<String> _health = {};

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    _phone.dispose();
    _age.dispose();
    _cm.dispose();
    _kg.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final c = context.c;
    final gym = s.gymByCode(_code.text);
    return Form(
      key: _form,
      autovalidateMode: AutovalidateMode.disabled,
      child: SubPage(
        title: 'Join your gym',
        footer: AppButton(
          'Send join request',
          icon: Icons.arrow_forward_rounded,
          expand: true,
          onTap: () {
            if (!_form.currentState!.validate()) return;
            Navigator.of(context).popUntil((r) => r.isFirst);
            s.join(
              gym!,
              _name.text,
              _phone.text,
              _goal,
              plan: _plan ?? gym.plans.keys.first,
              age: int.tryParse(_age.text),
              heightCm: int.tryParse(_cm.text),
              weightKg: int.tryParse(_kg.text),
              gender: _gender,
              aim: _aim,
              level: _level,
              health: _health,
            );
          },
        ),
        children: [
          const SizedBox(height: 12),
          Text('Get the code at the front desk', style: T.body(c.muted)),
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
              child: Row(
                children: [
                  Icon(Icons.check_circle_rounded, color: c.good, size: 20),
                  const SizedBox(width: 8),
                  Expanded(child: Text('${gym.name}, ${gym.area}', style: T.title(c.good))),
                ],
              ),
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
            inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
            decoration: const InputDecoration(labelText: 'Phone number', prefixText: '+91 ', floatingLabelBehavior: FloatingLabelBehavior.always, helperText: 'Your sign-in'),
            onChanged: (_) => setState(() {}),
            validator: (_) => !AppState.validPhone(_phone.text)
                ? 'Enter a 10-digit mobile number'
                : s.byPhone(_phone.text) != null
                ? 'This number already has an account. Sign in instead.'
                : null,
          ),
          if (gym != null) ...[
            const Head('Pick a plan'),
            PlanPicker(plans: gym.plans, value: _plan ?? gym.plans.keys.first, onChanged: (p) => setState(() => _plan = p)),
            const SizedBox(height: 6),
          ],
          const Head('Days a week'),
          GoalPicker(value: _goal.clamp(1, gym == null ? 7 : s.openDays(gym.id)), max: gym == null ? 7 : s.openDays(gym.id), onChanged: (g) => setState(() => _goal = g)),
          const Head('About you'),
          Text('Only your trainer sees this', style: T.body(c.muted, size: 13)),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final (i, (ctl, label, lo, hi)) in [(_age, 'Age', 12, 100), (_cm, 'Height, cm', 100, 250), (_kg, 'Weight, kg', 25, 300)].indexed) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: TextFormField(
                    controller: ctl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
                    decoration: InputDecoration(labelText: label),
                    validator: (v) {
                      final n = int.tryParse(v ?? '');
                      return (v ?? '').isEmpty || (n != null && n >= lo && n <= hi) ? null : '$lo to $hi';
                    },
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 8, children: [for (final g in genders) Choice(g, on: _gender == g, onTap: () => setState(() => _gender = _gender == g ? '' : g))]),
          const Head('Your aim'),
          Wrap(spacing: 8, runSpacing: 8, children: [for (final a in aims) Choice('$a · ${aimWords[a]}', on: _aim == a, onTap: () => setState(() => _aim = _aim == a ? '' : a))]),
          const Head('Experience'),
          Wrap(spacing: 8, runSpacing: 8, children: [for (final l in levels) Choice(l, on: _level == l, onTap: () => setState(() => _level = l))]),
          const Head('Health'),
          Text('Anything your trainer should plan around', style: T.body(c.muted, size: 13)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Choice('None', on: _health.isEmpty, onTap: () => setState(_health.clear)),
              for (final h in conditions) Choice(h, on: _health.contains(h), onTap: () => setState(() => _health.contains(h) ? _health.remove(h) : _health.add(h))),
            ],
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

class GoalPicker extends StatelessWidget {
  final int value;
  final ValueChanged<int> onChanged;
  final int max;
  const GoalPicker({super.key, required this.value, required this.onChanged, this.max = 7});
  static const _words = {1: 'Just show up', 2: 'An easy start', 3: 'Steady', 4: 'Committed', 5: 'Strong', 6: 'Most days', 7: 'Every day'};

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final lo = value <= HabitRules.minGoal, hi = value >= max;
    Widget round(IconData icon, String tip, bool off, int to) => IconButton(
      tooltip: tip,
      onPressed: off
          ? null
          : () {
              buzz();
              onChanged(to);
            },
      style: IconButton.styleFrom(backgroundColor: c.surface, disabledBackgroundColor: c.surface.withValues(alpha: 0.5), fixedSize: const Size(52, 52)),
      icon: Icon(icon, color: off ? c.muted : c.ink),
    );
    return Semantics(
      slider: true,
      value: '$value days a week',
      increasedValue: hi ? null : '${value + 1} days a week',
      decreasedValue: lo ? null : '${value - 1} days a week',
      onIncrease: hi ? null : () => onChanged(value + 1),
      onDecrease: lo ? null : () => onChanged(value - 1),
      child: Column(
        children: [
          Row(
            children: [
              round(Icons.remove_rounded, 'Fewer days', lo, value - 1),
              Expanded(
                child: ExcludeSemantics(
                  child: Column(
                    children: [
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        transitionBuilder: (w, a) => ScaleTransition(scale: a, child: w),
                        child: Text('$value', key: ValueKey(value), style: T.number(c.ink, size: 54)),
                      ),
                      Text('days a week, ${_words[value] ?? ''}'.toLowerCase(), style: T.body(c.muted, size: 13.5)),
                    ],
                  ),
                ),
              ),
              round(Icons.add_rounded, 'More days', hi, value + 1),
            ],
          ),
          const SizedBox(height: 14),
          ExcludeSemantics(
            child: Row(
              children: [
                for (var i = 0; i < max; i++)
                  Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      height: 10,
                      margin: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(gradient: i < value ? limeGradient : null, color: i < value ? null : c.surface, borderRadius: BorderRadius.circular(5)),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Fee plans side by side, with the monthly price so they compare fairly.
class PlanPicker extends StatelessWidget {
  final Map<String, int> plans;
  final String value;
  final String? current;
  final ValueChanged<String> onChanged;
  const PlanPicker({super.key, required this.plans, required this.value, required this.onChanged, this.current});

  static int months(String plan) => switch (plan) {
    'Quarterly' => 3,
    'Yearly' => 12,
    _ => 1,
  };

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final base = plans['Monthly'];
    // Side by side normally; stacked when large text would squeeze them.
    final wide = MediaQuery.textScalerOf(context).scale(10) <= 11.5;
    Widget slot(Widget w) => wide ? Expanded(child: w) : w;
    final flex = Flex(
      direction: wide ? Axis.horizontal : Axis.vertical,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, e) in plans.entries.indexed) ...[
          if (i > 0) const SizedBox(width: 8, height: 8),
          slot(
            Builder(
              builder: (context) {
                final on = e.key == value;
                final per = (e.value / months(e.key)).round();
                final save = base == null || e.key == 'Monthly' ? 0 : (100 - per * 100 / base).round();
                return Semantics(
                  selected: on,
                  button: true,
                  label: '${e.key}, ₹${money(e.value)}${save > 0 ? ', save $save percent' : ''}',
                  excludeSemantics: true,
                  child: GestureDetector(
                    onTap: () => onChanged(e.key),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
                      decoration: BoxDecoration(
                        color: on ? c.goodBg : c.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: on ? c.good : Colors.transparent, width: 2),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(e.key, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.title(on ? c.good : c.ink, size: 13.5)),
                              ),
                            ],
                          ),
                          if (e.key == current) Fixed(child: Text('Current', style: T.label(c.muted, size: 10.5))),
                          const SizedBox(height: 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text('₹${money(e.value)}', style: T.h2(c.ink, size: 19)),
                          ),
                          Text(months(e.key) == 1 ? 'per month' : '₹${money(per)}/month', style: T.body(c.muted, size: 11.5)),
                          if (save > 0) ...[
                            const SizedBox(height: 4),
                            Fixed(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Tag.raw('Save $save%', ember.withValues(alpha: 0.25), c.warm))),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ],
    );
    return wide ? IntrinsicHeight(child: flex) : flex;
  }
}

/// Your phone number is your login. The live version confirms it with a
/// one-time code; the demo skips that step and says so.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});
  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final _form = GlobalKey<FormState>();
  final _phone = TextEditingController();

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final c = context.c;
    return Form(
      key: _form,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: SubPage(
        title: 'Sign in',
        footer: AppButton(
          s.demo ? 'Demo: sign in without a code' : 'Send me a code',
          icon: Icons.arrow_forward_rounded,
          expand: true,
          onTap: () {
            if (!_form.currentState!.validate()) return;
            if (!s.demo) {
              s.say('Sign-in codes are sent by the live version');
              return;
            }
            Navigator.of(context).popUntil((r) => r.isFirst);
            s.signInDemo(_phone.text);
          },
        ),
        children: [
          const SizedBox(height: 12),
          Text('The number you joined with', style: T.body(c.muted)),
          const SizedBox(height: 18),
          TextFormField(
            controller: _phone,
            autofocus: true,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'Phone number', prefixText: '+91 ', floatingLabelBehavior: FloatingLabelBehavior.always),
            validator: (v) => !AppState.validPhone(v ?? '')
                ? 'Enter a 10-digit mobile number'
                : s.byPhone(v!) == null
                ? 'No account uses this number. Join with your gym code first.'
                : null,
          ),
          if (s.demo) ...[const SizedBox(height: 12), Text('Demo: 90000 10000 (member), 90000 10037 (trainer)', style: T.body(c.muted, size: 13))],
        ],
      ),
    );
  }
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
              Text('Waiting for the front desk to accept you', style: T.body(c.muted, size: 16)),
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
