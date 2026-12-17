import 'dart:io';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../data/onboarding_fields.dart' show weekdays;

import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../logic/comeback.dart';
import '../../logic/streak.dart';
import '../../data/catalog.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/walkthrough.dart';
import '../../widgets/photo.dart';
import '../../widgets/scan_frame.dart';
import '../../widgets/face.dart';
import 'gym_setup.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  /// Off in widget tests so they need not wait; a test can turn it on.
  static bool animate = !Platform.environment.containsKey('FLUTTER_TEST');

  /// Signs in at once. The opening screen then carries on from this plate,
  /// so welcome, opening and home read as one moment.
  static void signIn(VoidCallback then) {
    _handoff = true;
    then();
  }

  static bool _handoff = false;

  /// True once, right after a sign-in from here.
  static bool takeHandoff() {
    final h = _handoff;
    _handoff = false;
    return h;
  }

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> with SingleTickerProviderStateMixin {
  // The plate's rings grow in slowly and softly over five seconds.
  late final _grow = AnimationController(vsync: this, duration: const Duration(seconds: 5));
  late final _soft = CurvedAnimation(parent: _grow, curve: Curves.easeInOutCubic);
  bool _creating = false;

  @override
  void initState() {
    super.initState();
    if (WelcomeScreen.animate) {
      _grow.forward();
    } else {
      _grow.value = 1;
    }
  }

  @override
  void dispose() {
    _soft.dispose();
    _grow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final content = SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('GymGen', style: T.h2(cream, size: 22)),
            const Spacer(),
            Text('Turn up.\nKeep going.', style: T.display(cream, size: 52)),
            const SizedBox(height: 28),
            AppButton('Sign in with your phone', icon: Icons.arrow_forward_rounded, expand: true, onTap: () => push(context, const SignInScreen())),
            const SizedBox(height: 10),
            AnimatedSwitcher(
              duration: M.base,
              transitionBuilder: (w, a) => FadeTransition(opacity: a, child: w),
              child: !_creating
                  ? AppButton(
                      'Create a new account',
                      key: const ValueKey('create_one'),
                      kind: Btn.light,
                      small: true,
                      expand: true,
                      onTap: () => setState(() => _creating = true),
                    )
                  : Row(
                      key: const ValueKey('create_split'),
                      children: [
                        Expanded(
                          child: AppButton(
                            'Gym member',
                            kind: Btn.light,
                            small: true,
                            expand: true,
                            icon: Icons.person_outline_rounded,
                            lead: true,
                            onTap: () => push(context, const JoinScreen()),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: AppButton(
                            'Gym owner',
                            kind: Btn.light,
                            small: true,
                            expand: true,
                            icon: Icons.storefront_rounded,
                            lead: true,
                            onTap: () => push(context, const GymSetupScreen()),
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: night,
        resizeToAvoidBottomInset: false,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Only the painting redraws each frame; the buttons above never rebuild.
            RepaintBoundary(
              child: AnimatedBuilder(
                animation: _soft,
                builder: (context, _) => Art(0, radius: 0, height: double.infinity, grow: _soft.value),
              ),
            ),
            RepaintBoundary(child: content),
          ],
        ),
      ),
    );
  }
}

class JoinScreen extends StatefulWidget {
  final bool initialTrainer;
  const JoinScreen({super.key, this.initialTrainer = false});
  @override
  State<JoinScreen> createState() => _JoinScreenState();
}

class _JoinScreenState extends State<JoinScreen> {
  final _form = GlobalKey<FormState>();
  final _scroll = ScrollController();
  final _code = TextEditingController(),
      _name = TextEditingController(),
      _phone = TextEditingController(),
      _utr = TextEditingController(),
      _tcode = TextEditingController();
  final _age = TextEditingController(), _cm = TextEditingController(), _kg = TextEditingController();
  int _goal = 3;
  Set<int> _days = {};
  String? _plan;
  String _gender = '', _aim = '', _level = 'Beginner';
  String? _photo;
  String? _shot;
  final Set<String> _health = {};
  final List<String> _customHealth = [];
  bool _faceOk = true, _healthOk = true;
  late bool _trainer = widget.initialTrainer;
  int _step = 0, _maxStep = 0;
  final Set<int> _triedSteps = {};

  void _goStep(int step) {
    // Drop the old field's keyboard so the next field opens its own
    // (the number pad for the phone step, not the leftover letters).
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _step = step;
      if (step > _maxStep) _maxStep = step;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  String? _bmiSummary() {
    final cm = int.tryParse(_cm.text), kg = int.tryParse(_kg.text);
    if (cm == null || kg == null || cm < minCm || kg < minKg || !bodyMakesSense(cm, kg)) return null;
    final m = cm / 100;
    final bmi = kg / (m * m);
    final tag = bmi < 18.5
        ? 'Underweight'
        : bmi < 25
        ? 'Healthy'
        : bmi < 30
        ? 'Overweight'
        : 'Obese';
    return 'BMI ${bmi.toStringAsFixed(1)} · $tag';
  }

  @override
  void dispose() {
    _scroll.dispose();
    _code.dispose();
    _name.dispose();
    _phone.dispose();
    _age.dispose();
    _cm.dispose();
    _kg.dispose();
    _utr.dispose();
    _tcode.dispose();
    super.dispose();
  }

  Future<void> _addCustomCondition() async {
    final ctl = TextEditingController();
    final added = await sheet<String>(
      context,
      'Add medical condition',
      (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: ctl,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            maxLength: 40,
            decoration: const InputDecoration(labelText: 'Condition', hintText: 'e.g. Knee injury, Sciatica'),
          ),
          const SizedBox(height: 12),
          AppButton('Add', expand: true, onTap: () => Navigator.pop(ctx, ctl.text)),
        ],
      ),
    );
    final v = clean(added ?? '', 40);
    if (v.isEmpty) return;
    setState(() {
      if (!conditions.contains(v) && !_customHealth.contains(v)) _customHealth.add(v);
      _health.add(v);
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final c = context.c;
    final gym = s.gymByCode(_code.text);
    if (gym == null) {
      return JoinScan(
        onGym: (code, [trainerCode]) => setState(() {
          _code.text = code;
          if (trainerCode != null && trainerCode.isNotEmpty) {
            _trainer = true;
            _tcode.text = trainerCode;
          }
        }),
      );
    }
    final screens = [
      ('role', 'Your gym'),
      ('name', 'Your name'),
      ('phone', 'Your phone'),
      if (!_trainer) ('plan', 'Pick a plan'),
      ('days', _trainer ? 'Days you come in' : 'Days a week'),
      ('body', 'About you'),
      if (!_trainer) ('aim', 'Your aim'),
      if (!_trainer) ('level', 'Experience'),
      ('health', 'Health'),
      ('photo', 'Photo & consent'),
      if (gym.entryFee > 0 && !_trainer) ('fee', 'Entry fee'),
    ];
    if (_step >= screens.length) _step = screens.length - 1;
    final id = screens[_step].$1;
    final last = _step == screens.length - 1;
    final tried = _triedSteps.contains(_step);

    void nextOrSubmit() {
      if (!tried) setState(() => _triedSteps.add(_step));
      final formOk = _form.currentState!.validate();
      String? err;
      if (!formOk) {
        err = 'Please fix the highlighted field';
      } else if (id == 'name' && clean(_name.text, 40).isEmpty) {
        err = 'Enter your name';
      } else if (id == 'phone' && !(AppState.validPhone(_phone.text) && s.byPhone(_phone.text) == null)) {
        err = 'Please fix the highlighted field';
      } else if (id == 'role' && _trainer && !s.trainerCodeOk(gym, _tcode.text)) {
        err = 'Wrong trainer code. Ask the owner.';
      } else if (id == 'days' && _trainer && _days.isEmpty) {
        err = 'Pick the days you come in';
      } else if (id == 'body' && (int.tryParse(_age.text) == null || int.tryParse(_cm.text) == null || int.tryParse(_kg.text) == null || _gender.isEmpty)) {
        err = _gender.isEmpty
            ? 'Pick your gender'
            : int.tryParse(_age.text) == null
                ? 'Enter your age'
                : int.tryParse(_cm.text) == null
                    ? 'Enter your height'
                    : 'Enter your weight';
      } else if (id == 'aim' && _aim.isEmpty) {
        err = 'Pick your aim to continue';
      } else if (id == 'photo' && _photo == null) {
        err = 'A photo of your face is needed to join';
      } else if (id == 'fee' && _utr.text.trim().length < 6 && _shot == null) {
        err = 'Add the reference or a screenshot';
      }
      if (err != null) {
        s.say(err);
        return;
      }
      if (!last) {
        _goStep(_step + 1);
        return;
      }
      final joinErr = s.join(
        gym,
        _name.text,
        _phone.text,
        _goal,
        plan: _plan ?? gym.planList.first.key,
        age: int.tryParse(_age.text),
        heightCm: int.tryParse(_cm.text),
        weightKg: int.tryParse(_kg.text),
        gender: _gender,
        aim: _trainer ? '' : _aim,
        level: _trainer ? '' : _level,
        health: _health,
        photo: _photo,
        consent: {if (_faceOk) 'face', if (_healthOk && _health.isNotEmpty) 'health'},
        entryRef: _utr.text,
        entryShot: _shot,
        asTrainer: _trainer,
        workDays: _days,
        trainerCode: _tcode.text,
      );
      if (joinErr != null) {
        s.say(joinErr);
        return;
      }
      Navigator.of(context).popUntil((r) => r.isFirst);
    }

    final footerLabel = !last
        ? 'Next'
        : _trainer
        ? 'Send trainer request'
        : gym.entryFee > 0
        ? 'Pay ₹${gym.entryFee} & send request'
        : 'Send join request';

    return PopScope(
      canPop: _step == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && _step > 0) _goStep(_step - 1);
      },
      child: Form(
        key: _form,
        autovalidateMode: AutovalidateMode.disabled,
        child: SubPage(
          controller: _scroll,
          title: 'Join your gym',
          subtitle: 'Step ${_step + 1} of ${screens.length} · ${screens[_step].$2}',
          footer: Row(
            children: [
              if (_step > 0) ...[
                AppButton('Back', icon: Icons.arrow_back_rounded, kind: Btn.outline, onTap: () => _goStep(_step - 1)),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: AppButton(footerLabel, icon: Icons.arrow_forward_rounded, expand: true, onTap: nextOrSubmit),
              ),
            ],
          ),
          children: [
            const SizedBox(height: 8),
            // Map of every step: done ones are ticked and can be jumped back to.
            StepCurve(labels: [for (final x in screens) x.$2], current: _step, reached: _maxStep, onTap: (i) => i <= _maxStep ? _goStep(i) : null),
            const SizedBox(height: 8),
            // The step sits mid-screen and re-centres when the keyboard opens.
            ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (MediaQuery.sizeOf(context).height - MediaQuery.viewInsetsOf(context).bottom - MediaQuery.paddingOf(context).top - 300).clamp(
                  0,
                  double.infinity,
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(screens[_step].$2, style: T.title(c.ink, size: 22)),
                  const SizedBox(height: 14),
                  if (id == 'role') ...[
                    Panel(
                      child: Row(
                        children: [
                          Icon(Icons.check_circle_rounded, color: c.good, size: 24),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(gym.name, style: T.title(c.ink, size: 16)),
                                Text(gym.area, style: T.body(c.muted, size: 13)),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () => setState(_code.clear),
                            child: Text('Change', style: T.title(c.good, size: 14)),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Panel(
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('Joining as a trainer?', style: T.title(c.ink, size: 16)),
                        subtitle: Text(
                          _trainer ? 'No plan or fee. The owner must confirm you are on staff.' : 'Turn on only if you coach at this gym',
                          style: T.body(c.muted, size: 13),
                        ),
                        value: _trainer,
                        onChanged: (v) => setState(() => _trainer = v),
                      ),
                    ),
                    if (_trainer) ...[
                      const SizedBox(height: 12),
                      Panel(
                        child: TextFormField(
                          controller: _tcode,
                          textCapitalization: TextCapitalization.characters,
                          inputFormatters: [_UpperCaseFormatter()],
                          decoration: const InputDecoration(labelText: 'Trainer code', hintText: 'Ask the owner for this gym’s trainer code'),
                          validator: (v) => s.trainerCodeOk(gym, v ?? '') ? null : 'Wrong trainer code. Ask the owner.',
                        ),
                      ),
                    ],
                  ] else if (id == 'name') ...[
                    TextFormField(
                      controller: _name,
                      autofocus: true,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(labelText: 'Your name'),
                      validator: (v) => (v ?? '').trim().isEmpty ? 'Enter your name' : null,
                    ),
                  ] else if (id == 'phone') ...[
                    TextFormField(
                      key: const ValueKey('join_phone'),
                      controller: _phone,
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
                      decoration: const InputDecoration(
                        labelText: 'Phone number',
                        prefixText: '+91 ',
                        floatingLabelBehavior: FloatingLabelBehavior.always,
                        helperText: 'Your sign-in',
                      ),
                      onChanged: (_) => setState(() {}),
                      validator: (_) => !AppState.validPhone(_phone.text)
                          ? 'Enter a 10-digit mobile number'
                          : s.byPhone(_phone.text) != null
                          ? 'This number already has an account. Sign in instead.'
                          : null,
                    ),
                  ] else if (id == 'plan') ...[
                    PlanPicker(
                      plans: gym.plans,
                      perks: gym.perks,
                      months: gym.months,
                      value: _plan ?? gym.planList.first.key,
                      onChanged: (p) => setState(() => _plan = p),
                    ),
                  ] else if (id == 'days') ...[
                    if (_trainer) ...[
                      WeekdayPicker(value: _days, closed: s.offDaysOf(gym.id), onChanged: (d) => setState(() => _days = d)),
                    ] else ...[
                      Text('Your gym is open ${s.openDays(gym.id)} days a week', style: T.body(c.muted, size: 13)),
                      const SizedBox(height: 12),
                      GoalPicker(value: _goal.clamp(1, s.openDays(gym.id)), max: s.openDays(gym.id), onChanged: (g) => setState(() => _goal = g)),
                    ],
                  ] else if (id == 'body') ...[
                    Text('Only your trainer sees this', style: T.body(c.muted, size: 13)),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        for (final (i, (ctl, label, unit, lo, hi)) in [
                          (_age, 'Age', 'years', minAge, maxAge),
                          (_cm, 'Height', 'cm', minCm, maxCm),
                          (_kg, 'Weight', 'kg', minKg, maxKg),
                        ].indexed) ...[
                          if (i > 0) const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: ctl,
                              keyboardType: TextInputType.number,
                              autovalidateMode: AutovalidateMode.onUserInteraction,
                              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
                              decoration: InputDecoration(labelText: label, suffixText: unit, errorMaxLines: 2),
                              onChanged: (_) => setState(() {}),
                              validator: (v) {
                                final n = int.tryParse(v ?? '');
                                if ((v ?? '').isEmpty) return 'Required';
                                if (n == null || n < lo || n > hi) return '$lo to $hi';
                                return ctl == _kg && !bodyMakesSense(int.tryParse(_cm.text), n) ? 'Check height and weight' : null;
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (_bmiSummary() case final bmiText?) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: sq(color: c.goodBg, borderRadius: BorderRadius.circular(R.m)),
                        child: Text(bmiText, style: T.label(c.good, size: 12)),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final g in genders)
                          Choice(
                            g,
                            on: _gender == g,
                            onTap: () => setState(() {
                              _gender = _gender == g ? '' : g;
                              if (_gender == 'Male') _health.removeAll(femaleConditions);
                            }),
                          ),
                      ],
                    ),
                  ] else if (id == 'aim') ...[
                    FormField<String>(
                      validator: (_) => _aim.isEmpty ? 'Pick your aim to continue' : null,
                      builder: (field) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              for (final (i, a) in aims.indexed) ...[
                                if (i > 0) const SizedBox(width: 8),
                                Expanded(
                                  child: OptionCard(
                                    a,
                                    aimWords[a]!,
                                    on: _aim == a,
                                    onTap: () {
                                      final next = _aim == a ? '' : a;
                                      setState(() => _aim = next);
                                      field.didChange(next);
                                    },
                                  ),
                                ),
                              ],
                            ],
                          ),
                          if (field.hasError || (tried && _aim.isEmpty))
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(field.errorText ?? 'Pick your aim to continue', style: T.body(c.bad, size: 12)),
                            ),
                        ],
                      ),
                    ),
                  ] else if (id == 'level') ...[
                    Segments(options: [for (final l in levels) (l, l)], value: _level, onChanged: (l) => setState(() => _level = l)),
                  ] else if (id == 'health') ...[
                    Text('Anything your trainer should plan around', style: T.body(c.muted, size: 13)),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        Choice('None', on: _health.isEmpty, onTap: () => setState(_health.clear)),
                        for (final h in [...conditionsFor(_gender), ..._customHealth])
                          Choice(h, on: _health.contains(h), onTap: () => setState(() => _health.contains(h) ? _health.remove(h) : _health.add(h))),
                        Choice('+ Add custom', on: false, onTap: _addCustomCondition),
                      ],
                    ),
                  ] else if (id == 'photo') ...[
                    Text('Used to identify you at the front desk. You can turn off desk display anytime in Privacy.', style: T.body(c.muted, size: 13)),
                    const SizedBox(height: 12),
                    FormField<String>(
                      validator: (_) => _photo == null ? 'A photo of your face is needed to join' : null,
                      builder: (field) => FacePhotoField(
                        photo: _photo,
                        error: field.errorText ?? (tried && _photo == null ? 'A photo of your face is needed to join' : null),
                        onPhoto: (p) {
                          setState(() => _photo = p);
                          field.didChange(p);
                        },
                      ),
                    ),
                    const Head('Your consent'),
                    _Consent(
                      on: _faceOk,
                      title: 'Show my photo at the front desk',
                      sub: '${gym.name} can display your face photo at check-in. You can turn this off any time in Privacy.',
                      onChanged: (v) => setState(() => _faceOk = v),
                    ),
                    if (_health.isNotEmpty)
                      _Consent(
                        on: _healthOk,
                        title: 'Share my health details with my trainer',
                        sub: 'Only your own trainer sees them, to plan around them. Nobody else.',
                        onChanged: (v) => setState(() => _healthOk = v),
                      ),
                  ] else if (id == 'fee') ...[
                    ...[
                      Panel(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Entry fee  ₹${gym.entryFee}', style: T.title(c.ink, size: 16)),
                            const SizedBox(height: 4),
                            Text(
                              gym.upi.isEmpty
                                  ? 'Pay the one-time entry fee at the desk, then enter the receipt number.'
                                  : 'Pay once to ${gym.upi} by UPI. The owner sees your request after this.',
                              style: T.body(c.muted, size: 13),
                            ),
                            const SizedBox(height: 10),
                            TextFormField(
                              controller: _utr,
                              decoration: const InputDecoration(labelText: 'Payment reference (UTR)', hintText: 'Or add a screenshot below'),
                              validator: (v) => (v ?? '').trim().length < 6 && _shot == null ? 'Add the reference or a screenshot' : null,
                            ),
                            const SizedBox(height: 10),
                            if (_shot == null)
                              AppButton(
                                'Upload payment screenshot',
                                icon: Icons.add_photo_alternate_outlined,
                                kind: Btn.outline,
                                expand: true,
                                onTap: () async {
                                  final p = await pickPhoto(context, 'payments');
                                  if (p != null && mounted) setState(() => _shot = p);
                                },
                              )
                            else
                              Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(R.s),
                                    child: SizedBox(width: 54, height: 72, child: LocalPhoto(_shot!)),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(child: Text('Screenshot added', style: T.title(c.good, size: 14))),
                                  IconButton(
                                    tooltip: 'Remove screenshot',
                                    onPressed: () => setState(() => _shot = null),
                                    icon: Icon(Icons.close_rounded, color: c.muted),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                  const SizedBox(height: 12),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Weekday chips, 1 = Mon .. 7 = Sun. Days the gym is shut cannot be picked.
class WeekdayPicker extends StatelessWidget {
  final Set<int> value, closed;
  final ValueChanged<Set<int>> onChanged;
  const WeekdayPicker({super.key, required this.value, required this.onChanged, this.closed = const {}});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var d = 1; d <= 7; d++)
          FilterChip(
            label: Text(weekdays[d - 1]),
            selected: value.contains(d),
            showCheckmark: false,
            selectedColor: c.good.withValues(alpha: 0.25),
            tooltip: closed.contains(d) ? 'Gym closed' : null,
            onSelected: closed.contains(d)
                ? null
                : (on) {
                    buzz();
                    onChanged(on ? {...value, d} : ({...value}..remove(d)));
                  },
          ),
      ],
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
                      Text('days a week, ${_words[value] ?? ''}'.toLowerCase(), style: T.body(c.muted, size: 13)),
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
                      decoration: sq(gradient: i < value ? limeGradient : null, color: i < value ? null : c.surface, borderRadius: BorderRadius.circular(R.xs)),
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

  /// Benefits per plan, one a line, shown under the cards for the chosen one.
  final Map<String, String> perks;

  /// Optional custom durations (months per plan name).
  final Map<String, int> months;
  const PlanPicker({super.key, required this.plans, required this.value, required this.onChanged, this.current, this.perks = const {}, this.months = const {}});

  int durationOf(String plan) =>
      months[plan] ??
      switch (plan) {
        'Quarterly' => 3,
        'Half-yearly' => 6,
        'Yearly' => 12,
        _ => 1,
      };

  @override
  Widget build(BuildContext context) {
    final base = plans['Monthly'];
    final sorted = plans.entries.toList()..sort((a, b) => a.value.compareTo(b.value));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final e in sorted)
          Builder(
            builder: (context) {
              final on = e.key == value;
              final dur = durationOf(e.key);
              final per = (e.value / dur).round();
              final save = base == null || e.key == 'Monthly' || dur <= 1 ? 0 : (100 - per * 100 / base).round();
              final lines = (perks[e.key] ?? '').split('\n').where((l) => l.trim().isNotEmpty).toList();
              final dim = cream.withValues(alpha: 0.72);
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Semantics(
                  selected: on,
                  button: true,
                  label: '${e.key}, ₹${money(e.value)}${save > 0 ? ', save $save percent' : ''}',
                  excludeSemantics: true,
                  child: GestureDetector(
                    onTap: () => onChanged(e.key),
                    child: AnimatedContainer(
                      duration: M.base,
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
                      decoration: sq(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: on
                              ? const [Color(0xFF2E8B3A), Color(0xFF14532D), Color(0xFF052E16)]
                              : const [Color(0xFF1B4D25), Color(0xFF0E2E15), Color(0xFF07170B)],
                          stops: const [0, 0.55, 1],
                        ),
                        borderRadius: BorderRadius.circular(R.xl),
                        border: Border.all(color: on ? G.signature : cream.withValues(alpha: 0.08), width: on ? 2 : 1),
                        boxShadow: on
                            ? [BoxShadow(color: G.signature.withValues(alpha: 0.28), blurRadius: 24, offset: const Offset(0, 8))]
                            : const [BoxShadow(color: Color(0x2205200A), blurRadius: 12, offset: Offset(0, 4))],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AnimatedSwitcher(
                                duration: M.quick,
                                child: Icon(
                                  on ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                                  key: ValueKey(on),
                                  color: on ? G.signature : dim,
                                  size: 22,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(e.key, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.h2(cream, size: 21)),
                                    if (e.key == current) Text('Current', style: T.label(dim, size: 11)),
                                    if (save > 0)
                                      Padding(
                                        padding: const EdgeInsets.only(top: 4),
                                        child: Tag.raw('Save $save%', G.signature.withValues(alpha: 0.2), G.signature),
                                      ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text('₹${money(e.value)}', style: T.number(on ? G.signature : cream, size: 30)),
                                  Text(dur == 1 ? 'per month' : '₹${money(per)}/month', style: T.body(dim, size: 11.5)),
                                ],
                              ),
                            ],
                          ),
                          if (lines.isNotEmpty) ...[
                            const SizedBox(height: 16),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final l in lines)
                                  Container(
                                    padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
                                    decoration: BoxDecoration(
                                      color: cream.withValues(alpha: on ? 0.12 : 0.07),
                                      borderRadius: BorderRadius.circular(R.full),
                                      border: Border.all(color: cream.withValues(alpha: 0.1)),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 18,
                                          height: 18,
                                          decoration: BoxDecoration(color: G.signature.withValues(alpha: on ? 1 : 0.25), shape: BoxShape.circle),
                                          child: Icon(Icons.check_rounded, size: 12, color: on ? onLime : G.signature),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(l.trim(), style: T.title(cream, size: 13)),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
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
  final _phone = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  /// Resolves once the keyboard has fully slid away (plus a beat), at most 1.2 s.
  Future<String?> _keyboardGone() async {
    final view = View.of(context);
    await Future<void>.delayed(const Duration(milliseconds: 60));
    for (var i = 0; i < 70 && view.viewInsets.bottom > 0; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 16));
    }
    await Future<void>.delayed(const Duration(milliseconds: 120));
    return null;
  }

  Future<void> _go() async {
    final s = context.read<AppState>();
    if (_busy) return;
    if (!AppState.validPhone(_phone.text)) {
      setState(() => _error = 'Enter a 10-digit number');
      return;
    }
    final phone = _phone.text;
    final nav = Navigator.of(context);
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    // Let the keyboard finish sliding away before screens change, so the
    // two animations never run at once (that was the dropped frames).
    final res = await Future.wait([s.signInCloud(phone), _keyboardGone()]);
    final err = res.first;
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    nav.popUntil((r) => r.isFirst);
    WelcomeScreen.signIn(() => s.signInDemo(phone));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final c = context.c;
    final ready = _phone.text.length == 10;
    return SubPage(
      title: '',
      footer: AppButton(
        _busy ? 'Signing in…' : 'Continue',
        icon: _busy ? Icons.hourglass_top_rounded : Icons.arrow_forward_rounded,
        expand: true,
        onTap: ready && !_busy ? _go : null,
      ),
      children: [
        const SizedBox(height: 8),
        Text('Welcome back', style: T.h1(c.ink, size: 30)),
        const SizedBox(height: 28),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
          decoration: sq(
            color: c.card,
            borderRadius: BorderRadius.circular(R.l),
            border: Border.all(color: _error != null ? c.bad : (ready ? c.good : c.line), width: 1.5),
          ),
          child: Row(
            children: [
              Text('+91', style: T.title(c.muted, size: 22)),
              const SizedBox(width: 12),
              Container(width: 1, height: 28, color: c.line),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _phone,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.go,
                  style: T.title(c.ink, size: 24).copyWith(letterSpacing: 2),
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
                  decoration: const InputDecoration(
                    hintText: '98765 43210',
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 14),
                  ),
                  onChanged: (_) => setState(() => _error = null),
                  onSubmitted: (_) => _go(),
                ),
              ),
              if (ready && !_busy) Icon(Icons.check_circle_rounded, color: c.good),
              if (_busy) const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
            ],
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 10, left: 4),
            child: Text(_error!, style: T.body(c.bad, size: 13)),
          ),
        if (s.demo) ...[const SizedBox(height: 16), Text('Demo: 9000010000 · 9000010037', style: T.body(c.muted, size: 12))],
      ],
    );
  }
}

/// While the gym decides, the new member makes their promise: why they are
/// starting, an "I'm committed" moment, then the offer of reminders. Only
/// "Remind me" brings up Android's permission box, so it is asked once,
/// with a reason. Then the usual waiting screen.
class PendingScreen extends StatefulWidget {
  const PendingScreen({super.key});
  @override
  State<PendingScreen> createState() => _PendingScreenState();
}

class _PendingScreenState extends State<PendingScreen> {
  final Set<String> _why = {};
  int _step = 0;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final goal = s.streak(s.me).goal;
    final step = s.me.isTrainer && _step < 2
        ? 2
        : s.me.committed != null && _step < 2
        ? (s.remind.isEmpty ? 2 : 3)
        : _step;
    Widget page({required String over, required String title, String? sub, Widget? body, VoidCallback? onSkip, required List<Widget> buttons}) => Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (onSkip != null)
                    TextButton(
                      onPressed: onSkip,
                      child: Text('Skip', style: T.title(c.good, size: 14)),
                    )
                  else
                    const SizedBox.shrink(),
                  TextButton(
                    onPressed: s.signOut,
                    child: Text('Sign out', style: T.title(c.muted, size: 14)),
                  ),
                ],
              ),
              const Spacer(),
              Text(over, style: T.title(c.good, size: 14)),
              const SizedBox(height: 8),
              Text(title, style: T.h1(c.ink, size: 32)),
              if (sub != null) ...[const SizedBox(height: 12), Text(sub, style: T.body(c.muted, size: 16))],
              if (body != null) ...[const SizedBox(height: 20), body],
              const Spacer(),
              for (final (i, b) in buttons.indexed) ...[if (i > 0) const SizedBox(height: 10), b],
            ],
          ),
        ),
      ),
    );
    switch (step) {
      case 0:
        return page(
          over: 'Request sent to ${s.gym.name}',
          title: 'Why are you starting?',
          sub: 'Pick any. We will remind you of it on the hard days.',
          onSkip: () => setState(() => _step = 2),
          body: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final w in whys) Choice(w, on: _why.contains(w), onTap: () => setState(() => _why.contains(w) ? _why.remove(w) : _why.add(w)))],
          ),
          buttons: [AppButton('Continue', expand: true, onTap: _why.isEmpty ? null : () => setState(() => _step = 1))],
        );
      case 1:
        return page(
          over: 'Your promise',
          title: '$goal ${goal == 1 ? 'day' : 'days'} a week',
          sub:
              'That is ${goal * 4} sessions in your first month, enough to feel the change. '
              'Most people who quit do it in the first three weeks; showing up matters more than a perfect workout.',
          onSkip: () => setState(() => _step = 2),
          body: Text(_why.isEmpty ? 'Showing up builds the habit.' : 'You are starting to ${whyPhrase(_why.first)}.', style: T.title(c.ink, size: 16)),
          buttons: [
            AppButton(
              'I\'m committed',
              expand: true,
              onTap: () {
                s.commitTo(_why);
                setState(() => _step = 2);
              },
            ),
          ],
        );
      case 2:
        return page(
          over: 'One last thing',
          title: 'I\'ll remind you on your gym days',
          sub: 'Around ${s.usualTime}, only on days you plan to come, never on rest days. Turn it off any time in Settings.',
          buttons: [
            AppButton(
              'Remind me',
              icon: Icons.notifications_active_outlined,
              expand: true,
              onTap: () {
                s.answerRemind(true);
                setState(() => _step = 3);
              },
            ),
            AppButton(
              'Not now',
              kind: Btn.outline,
              expand: true,
              onTap: () {
                s.answerRemind(false);
                setState(() => _step = 3);
              },
            ),
          ],
        );
    }
    final me = s.me, g = s.gym;
    final fee = s.payments.where((x) => x.personId == me.id && x.plan == 'Entry fee').firstOrNull;
    final perks = me.isTrainer ? <String>[] : g.perksOf(me.plan);
    Widget row(IconData i, String k, String v) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(i, size: 20, color: c.muted),
          const SizedBox(width: 12),
          Expanded(child: Text(k, style: T.body(c.muted, size: 14))),
          Flexible(
            child: Text(v, textAlign: TextAlign.end, style: T.title(c.ink, size: 14)),
          ),
        ],
      ),
    );
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: s.signOut,
                child: Text('Sign out', style: T.title(c.muted, size: 14)),
              ),
            ),
            Row(
              children: [
                SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: c.good)),
                const SizedBox(width: 10),
                Text('Waiting for acceptance', style: T.title(c.good, size: 14)),
              ],
            ),
            const SizedBox(height: 10),
            Text(g.name, style: T.h1(c.ink, size: 32)),
            if (g.area.isNotEmpty) Text(g.area, style: T.body(c.muted, size: 16)),
            const SizedBox(height: 12),
            Text(
              me.isTrainer
                  ? 'The owner will confirm you are on staff. This page opens your trainer view once they do.'
                  : 'The owner checks your request at the desk. This page opens your membership once they accept.',
              style: T.body(c.muted, size: 15),
            ),
            const SizedBox(height: 20),
            Panel(
              child: Column(
                children: [
                  row(
                    Icons.badge_outlined,
                    'Joining as',
                    me.isTrainer
                        ? 'Trainer'
                        : me.plan.isEmpty
                        ? 'Member'
                        : '${me.plan} plan',
                  ),
                  row(Icons.calendar_month_outlined, 'Open', '${s.openDays(g.id)} days a week'),
                  if (fee != null) row(Icons.receipt_long_outlined, 'Entry fee paid', '₹${fee.amount} · UTR ${fee.ref}'),
                ],
              ),
            ),
            if (fee != null) ...[const SizedBox(height: 8), Text('If the gym declines you, the entry fee is returned.', style: T.body(c.muted, size: 13))],
            if (perks.isNotEmpty) ...[
              const SizedBox(height: 20),
              Text('What you get', style: T.title(c.ink, size: 16)),
              const SizedBox(height: 8),
              for (final p in perks)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.check_rounded, size: 18, color: c.good),
                      const SizedBox(width: 8),
                      Expanded(child: Text(p, style: T.body(c.ink, size: 14))),
                    ],
                  ),
                ),
            ],
            if (!s.me.isTrainer && s.promise(me).isNotEmpty) ...[
              const SizedBox(height: 20),
              Panel(child: Text(s.promise(me).trim(), style: T.title(c.good, size: 15))),
            ],
            const SizedBox(height: 20),
            if (!me.isTrainer && g.entryFee > 0) ...[
              AppButton(
                'Update UTR receipt',
                kind: Btn.outline,
                icon: Icons.receipt_long_outlined,
                lead: true,
                expand: true,
                onTap: () {
                  final ctl = TextEditingController(text: fee?.ref ?? '');
                  sheet(
                    context,
                    'Update UTR receipt',
                    (ctx) => StatefulBuilder(
                      builder: (ctx, setSheet) => Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextField(
                            controller: ctl,
                            autofocus: true,
                            decoration: const InputDecoration(labelText: 'Payment reference (UTR)', hintText: 'From your UPI app’s receipt'),
                            onChanged: (_) => setSheet(() {}),
                          ),
                          const SizedBox(height: 12),
                          AppButton(
                            'Save UTR',
                            expand: true,
                            onTap: ctl.text.trim().length < 6
                                ? null
                                : () {
                                    s.updateEntryRef(ctl.text);
                                    Navigator.pop(ctx);
                                  },
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 10),
            ],
            AppButton(
              'Cancel request',
              kind: Btn.outline,
              icon: Icons.close_rounded,
              lead: true,
              expand: true,
              onTap: () async {
                final ok = await confirmAction(
                  context,
                  title: 'Cancel join request?',
                  message: 'This removes your pending request to ${g.name}.',
                  confirm: 'Cancel request',
                );
                if (ok && context.mounted) s.cancelPending();
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Sensible body numbers for someone signing up at a gym.
const minAge = 10, maxAge = 90, minCm = 120, maxCm = 230, minKg = 30, maxKg = 250;

/// False when height and weight together are not believable, which is
/// almost always a typo such as weight in pounds or height in inches.
bool bodyMakesSense(int? cm, int? kg) {
  if (cm == null || kg == null || cm < minCm) return true;
  final m = cm / 100, bmi = kg / (m * m);
  return bmi >= 12 && bmi <= 65;
}

/// A tappable card with a word and a short line under it.
class OptionCard extends StatelessWidget {
  final String title, sub;
  final bool on;
  final VoidCallback onTap;
  const OptionCard(this.title, this.sub, {super.key, required this.on, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: on ? c.goodBg : c.control,
        elevation: !on && c.isLight ? 1.5 : 0,
        shadowColor: shade(0.4),
        borderRadius: BorderRadius.circular(R.l),
        child: InkWell(
          borderRadius: BorderRadius.circular(R.l),
          onTap: onTap,
          child: AnimatedContainer(
            duration: M.quick,
            constraints: const BoxConstraints(minHeight: 72),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: sq(
              borderRadius: BorderRadius.circular(R.l),
              border: Border.all(color: on ? c.good : Colors.transparent, width: 2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(title, style: T.title(on ? c.good : c.ink, size: 16)),
                const SizedBox(height: 2),
                Text(sub, style: T.body(c.muted, size: 12)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Step one of joining: scan the QR code the gym shows at the front desk.
/// Typing the code is there for when the camera cannot read it.
class JoinScan extends StatefulWidget {
  final void Function(String gymCode, [String? trainerCode]) onGym;
  const JoinScan({super.key, required this.onGym});
  @override
  State<JoinScan> createState() => _JoinScanState();
}

class _JoinScanState extends State<JoinScan> {
  static final _inTest = Platform.environment.containsKey('FLUTTER_TEST');
  MobileScannerController? _cam;
  bool _done = false;
  bool _torch = false;

  @override
  void initState() {
    super.initState();
    if (!_inTest) _cam = MobileScannerController();
  }

  @override
  void dispose() {
    _cam?.dispose();
    super.dispose();
  }

  Future<void> _toggleTorch() async {
    final next = !_torch;
    setState(() => _torch = next);
    await _cam?.toggleTorch();
  }

  /// Reads `gymgen:join:CODE`, `gymgen:trainer:GYMCODE:TRAINERCODE`, or a bare code.
  Future<void> _read(String raw) async {
    if (_done) return;
    final s = context.read<AppState>();
    final trimmed = raw.trim();
    String code = trimmed;
    String? trainerCode;
    if (trimmed.startsWith('gymgen:trainer:')) {
      final parts = trimmed.split(':');
      if (parts.length >= 4) {
        code = parts[2];
        trainerCode = parts[3].toUpperCase();
      }
    } else if (trimmed.startsWith('gymgen:join:')) {
      code = trimmed.substring(12);
    }
    final gym = await s.findGym(code);
    if (!mounted || _done) return;
    if (gym == null) {
      s.say('That is not a GymGen gym code');
      return;
    }
    _done = true;
    HapticFeedback.mediumImpact();
    widget.onGym(gym.code, trainerCode);
  }

  void _type() {
    final s = context.read<AppState>();
    final ctl = TextEditingController();
    sheet(
      context,
      'Gym code',
      (ctx) => StatefulBuilder(
        builder: (ctx, set) {
          final gym = s.gymByCode(ctl.text);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('It is printed under the QR code at the front desk', style: T.body(ctx.c.muted, size: 13)),
              const SizedBox(height: 12),
              TextField(
                controller: ctl,
                autofocus: true,
                textCapitalization: TextCapitalization.characters,
                inputFormatters: [_UpperCaseFormatter()],
                decoration: InputDecoration(
                  labelText: 'Gym code',
                  helperText: gym == null ? null : '${gym.name}, ${gym.area}',
                  errorText: ctl.text.length >= 4 && gym == null ? 'No gym uses this code' : null,
                ),
                onChanged: (v) {
                  set(() {});
                  if (v.trim().length >= 4 && s.gymByCode(v) == null) {
                    s.findGym(v).then((_) => ctx.mounted ? set(() {}) : null);
                  }
                },
              ),
              const SizedBox(height: 12),
              AppButton(
                'Continue',
                expand: true,
                onTap: gym == null
                    ? null
                    : () {
                        Navigator.pop(ctx);
                        _read(gym.code);
                      },
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: night,
        body: ToastHost(
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        tooltip: 'Back',
                        style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
                        onPressed: () => Navigator.maybePop(context),
                        icon: const Icon(Icons.arrow_back_rounded, color: cream),
                      ),
                      IconButton(
                        tooltip: 'Toggle flashlight',
                        style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
                        onPressed: _toggleTorch,
                        icon: Icon(_torch ? Icons.flash_on_rounded : Icons.flash_off_rounded, color: _torch ? G.bright : cream),
                      ),
                    ],
                  ),
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.zero,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ScanFrame(
                            controller: _cam,
                            onCode: _read,
                            cameraOff: 'Camera is off. Allow it in settings, or type the code.',
                            fallbackAction: AppButton('Enter code manually', kind: Btn.light, small: true, onTap: _type),
                          ),
                          const SizedBox(height: 28),
                          Text('Scan your gym\u2019s QR code', textAlign: TextAlign.center, style: T.h2(cream, size: 24)),
                          const SizedBox(height: 8),
                          Text('It is at the front desk', textAlign: TextAlign.center, style: T.body(cream.withValues(alpha: 0.75))),
                          const SizedBox(height: 24),
                          Center(
                            child: AppButton('Type the code instead', kind: Btn.light, small: true, icon: Icons.keyboard_rounded, lead: true, onTap: _type),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _UpperCaseFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) => newValue.copyWith(text: newValue.text.toUpperCase());
}

class _Consent extends StatelessWidget {
  final bool on;
  final String title, sub;
  final ValueChanged<bool> onChanged;
  const _Consent({required this.on, required this.title, required this.sub, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Semantics(
      checked: on,
      label: title,
      child: InkWell(
        borderRadius: BorderRadius.circular(R.m),
        onTap: () => onChanged(!on),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Checkbox(
                value: on,
                onChanged: (v) => onChanged(v ?? false),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
                side: BorderSide(color: c.outline, width: 1.6),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: T.title(c.ink, size: 15)),
                      const SizedBox(height: 2),
                      Text(sub, style: T.body(c.muted, size: 13)),
                    ],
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
