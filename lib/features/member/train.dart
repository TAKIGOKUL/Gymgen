import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../data/catalog.dart';
import '../../logic/streak.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

class TrainTab extends StatefulWidget {
  const TrainTab({super.key});
  @override
  State<TrainTab> createState() => _TrainTabState();
}

class _TrainTabState extends State<TrainTab> {
  int _view = 0;
  String _level = 'All levels', _muscle = 'All muscles';

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final trainer = s.me.trainerId == null ? null : s.person(s.me.trainerId!);
    bool fits(String l) => _level == 'All levels' || l == _level;
    final saved = workouts.where((w) => s.savedWorkouts.contains(w.id)).toList();
    return TabPage(
      title: 'Train',
      below: ChoiceRow(options: const [(0, 'Workouts'), (1, 'Programs'), (2, 'Techniques'), (3, 'Exercises')], value: _view, onChanged: (v) => setState(() => _view = v)),
      children: [
        const SizedBox(height: 10),
        ChoiceRow(
          options: [for (final l in _view == 3 ? ['All muscles', ...muscles] : ['All levels', 'Beginner', 'Intermediate', 'Advanced']) (l, l)],
          value: _view == 3 ? _muscle : _level,
          onChanged: (v) => setState(() => _view == 3 ? _muscle = v : _level = v),
        ),
        Padding(
          padding: pad,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_view == 0) ...[
                const SizedBox(height: 14),
                Panel(
                  child: trainer == null
                      ? Row(children: [
                          const IconTile(Icons.assignment_ind_outlined),
                          const SizedBox(width: 12),
                          Expanded(child: Text('Training on your own. That works too.', style: T.title(c.ink, size: 14))),
                          const SizedBox(width: 8),
                          AppButton('Ask for a trainer', small: true, kind: Btn.outline, onTap: () => s.say('Ask at the front desk. They assign trainers')),
                        ])
                      : Row(children: [
                          Avatar(trainer, size: 46),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('${trainer.name} is your trainer', style: T.title(c.ink)),
                              Text(s.me.note.isEmpty ? (s.inNow(trainer) ? 'At the gym now' : 'Ask about your form today') : s.me.note, style: T.body(c.muted, size: 13)),
                            ]),
                          ),
                        ]),
                ),
                if (saved.isNotEmpty) ...[const Head('Saved'), for (final w in saved) _WorkoutLine(w)],
                const Head('Workouts'),
                for (final w in workouts.where((w) => fits(w.level))) Padding(padding: const EdgeInsets.only(bottom: 12), child: WorkoutCard(w)),
                const Head('Muscles you trained'),
                BodyMap({for (final m in muscles) m: s.muscleAge(s.meId!, m)}),
                const SizedBox(height: 10),
                Wrap(spacing: 14, runSpacing: 6, children: [
                  for (final (d, label) in [(0, 'Today or yesterday'), (3, '2 to 3 days'), (5, '4 to 6 days'), (null, 'Longer')])
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Container(width: 12, height: 12, decoration: BoxDecoration(color: BodyMap.tone(c, d), borderRadius: BorderRadius.circular(4))),
                      const SizedBox(width: 6),
                      Text(label, style: T.body(c.muted, size: 13)),
                    ]),
                ]),
              ],
              if (_view == 1)
                for (final p in programs.where((p) => fits(p.level)))
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: GestureDetector(
                      onTap: () => push(context, SubPage(title: p.title, children: [
                        const SizedBox(height: 8),
                        Text('${p.blurb} ${p.weeks} weeks, ${p.perWeek} days a week.', style: T.body(c.muted)),
                        for (final (i, id) in p.workoutIds.indexed) ...[Head('Day ${i + 1}'), WorkoutCard(workouts.firstWhere((w) => w.id == id))],
                      ])),
                      child: Art(p.art + 1, height: 190, child: _ArtText(p.title, '${p.level}, ${p.weeks} weeks, ${p.perWeek} days a week')),
                    ),
                  ),
              if (_view == 2)
                for (final t in techniques.where((t) => fits(t.level)))
                  Line(lead: const IconTile(Icons.school_outlined), title: t.title, sub: '${t.level}, ${t.muscle.toLowerCase()}', onTap: () => _technique(context, t)),
              if (_view == 3)
                for (final e in exercises.where((e) => _muscle == 'All muscles' || e.muscle == _muscle))
                  Line(title: e.name, sub: '${e.muscle}. ${e.cue}'),
            ],
          ),
        ),
      ],
    );
  }

  void _technique(BuildContext context, Technique t) => push(context, SubPage(title: t.title, children: [
    const SizedBox(height: 12),
    for (final (i, step) in t.steps.indexed)
      Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 34, child: Text('${i + 1}', style: T.h1(context.c.accent, size: 26))),
          Expanded(child: Padding(padding: const EdgeInsets.only(top: 4), child: Text(step, style: T.body(context.c.ink, size: 16)))),
        ]),
      ),
    Panel(
      color: context.c.badBg,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Common mistake', style: T.title(context.c.bad)),
        Text(t.mistake, style: T.body(context.c.bad)),
      ]),
    ),
  ]));
}

class _ArtText extends StatelessWidget {
  final String title, sub;
  const _ArtText(this.title, this.sub);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(18),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.end, children: [
      Text(title, style: T.h1(Colors.white, size: 28)),
      const SizedBox(height: 5),
      Text(sub, style: T.title(Colors.white.withValues(alpha: 0.88), size: 13.5)),
    ]),
  );
}

class WorkoutCard extends StatelessWidget {
  final Workout w;
  final double height;
  const WorkoutCard(this.w, {super.key, this.height = 170});
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      onTap: () => push(context, WorkoutPage(w)),
      child: Art(w.art, height: height, child: _ArtText(w.title, '${w.minutes} min, ${w.level.toLowerCase()}, ${w.exercises.length} exercises')),
    ),
  );
}

class _WorkoutLine extends StatelessWidget {
  final Workout w;
  const _WorkoutLine(this.w);
  @override
  Widget build(BuildContext context) => Line(
    lead: const IconTile(Icons.bookmark_rounded),
    title: w.title.replaceAll('\n', ' '),
    sub: '${w.minutes} min, ${w.level.toLowerCase()}',
    onTap: () => push(context, WorkoutPage(w)),
  );
}

class WorkoutPage extends StatelessWidget {
  final Workout w;
  const WorkoutPage(this.w, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final saved = s.savedWorkouts.contains(w.id);
    return SubPage(
      title: w.title.replaceAll('\n', ' '),
      footer: Row(children: [
        IconButton(
          tooltip: saved ? 'Remove from saved' : 'Save workout',
          style: IconButton.styleFrom(backgroundColor: c.surface, fixedSize: const Size(54, 54), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
          onPressed: () => s.toggleSaved(w.id),
          icon: Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, color: c.ink),
        ),
        const SizedBox(width: 10),
        Expanded(child: AppButton('Start workout', icon: Icons.play_arrow_rounded, expand: true, onTap: () => push(context, PlayerPage(w)))),
      ]),
      children: [
        const SizedBox(height: 8),
        Art(w.art, height: 190, child: _ArtText('${w.minutes} minutes', w.level)),
        const SizedBox(height: 14),
        Text(w.blurb, style: T.body(c.ink, size: 16)),
        const SizedBox(height: 8),
        for (final e in w.exercises)
          Line(title: e.name, sub: e.cue, trail: Text(e.name == 'Plank' ? '${e.sets} × ${e.reps} s' : '${e.sets} × ${e.reps}', style: T.title(c.ink))),
      ],
    );
  }
}

class PlayerPage extends StatefulWidget {
  final Workout w;
  const PlayerPage(this.w, {super.key});
  @override
  State<PlayerPage> createState() => _PlayerPageState();
}

class _PlayerPageState extends State<PlayerPage> with WidgetsBindingObserver {
  int _ex = 0, _set = 0;
  late int _reps = widget.w.exercises.first.reps;
  DateTime? _restUntil;
  Timer? _timer;
  int _left = 0;
  bool _finished = false;

  Exercise get e => widget.w.exercises[_ex];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _resume();
  }

  /// Sets are saved as they are tapped, so a closed app continues from here.
  void _resume() {
    final s = context.read<AppState>();
    for (final (i, x) in widget.w.exercises.indexed) {
      final n = s.logs.where((l) => l.person == s.meId && l.exercise == x.name && dayOf(l.at) == s.today).length;
      if (n < x.sets) {
        _ex = i;
        _set = n;
        _reps = x.reps;
        return;
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _tick();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  void _tick() {
    if (_restUntil == null || !mounted) return;
    final left = (_restUntil!.difference(DateTime.now()).inMilliseconds / 1000).ceil();
    if (left != _left && left > 0 && left <= 3) SystemSound.play(SystemSoundType.click);
    if (left <= 0) {
      _timer?.cancel();
      HapticFeedback.vibrate();
      SystemSound.play(SystemSoundType.alert);
      setState(() => _restUntil = null);
    } else {
      setState(() => _left = left);
    }
  }

  void _done() {
    final s = context.read<AppState>()..logSet(e, _reps);
    buzz();
    final rest = e.rest;
    if (_set + 1 < e.sets) {
      _set++;
    } else if (_ex + 1 < widget.w.exercises.length) {
      _ex++;
      _set = 0;
      _reps = e.reps;
    } else {
      _finished = true;
      s.say('Workout saved');
      setState(() {});
      return;
    }
    _left = rest;
    _restUntil = DateTime.now().add(Duration(seconds: rest));
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 250), (_) => _tick());
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.w.exercises.fold(0, (a, x) => a + x.sets);
    final done = _finished ? total : widget.w.exercises.take(_ex).fold(0, (a, x) => a + x.sets) + _set;
    final soft = cream.withValues(alpha: 0.78);
    final resting = _restUntil != null;
    return Scaffold(
      backgroundColor: night,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                IconButton(tooltip: 'Leave workout', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded, color: cream, size: 28)),
                const SizedBox(width: 8),
                Expanded(child: LinearProgressIndicator(value: done / total, minHeight: 8, borderRadius: BorderRadius.circular(4), color: Palette.dark.accent, backgroundColor: cream.withValues(alpha: 0.14))),
                const SizedBox(width: 12),
                Text('$done of $total', style: T.title(cream, size: 13)),
              ]),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    child: SizedBox(
                      width: double.infinity,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: _finished
                            ? [
                                Text('Workout done.', style: T.display(cream, size: 48)),
                                const SizedBox(height: 12),
                                Text('Every set is saved. Your body map is up to date.', style: T.body(soft, size: 16)),
                              ]
                            : resting
                            ? [
                                Text('Rest', style: T.h2(soft)),
                                Text('$_left', style: T.display(cream, size: 130)),
                                const SizedBox(height: 10),
                                Text('Next: ${e.name}, set ${_set + 1} of ${e.sets}', style: T.title(cream, size: 17)),
                              ]
                            : [
                                Text('Set ${_set + 1} of ${e.sets}', style: T.title(Palette.dark.accent, size: 16)),
                                const SizedBox(height: 6),
                                Text(e.name, style: T.display(cream, size: 46)),
                                const SizedBox(height: 14),
                                Text(e.cue, style: T.body(soft, size: 16)),
                                const SizedBox(height: 34),
                                Row(children: [
                                  _step(Icons.remove_rounded, 'Fewer', () => setState(() => _reps = (_reps - 1).clamp(1, 300))),
                                  Expanded(
                                    child: Column(children: [
                                      Text('$_reps', style: T.display(cream, size: 80)),
                                      Text(e.name == 'Plank' ? 'seconds' : 'reps', style: T.title(soft)),
                                    ]),
                                  ),
                                  _step(Icons.add_rounded, 'More', () => setState(() => _reps = (_reps + 1).clamp(1, 300))),
                                ]),
                              ],
                      ),
                    ),
                  ),
                ),
              ),
              _finished
                  ? AppButton('Close', kind: Btn.light, expand: true, onTap: () => Navigator.pop(context))
                  : resting
                  ? AppButton('Skip rest', kind: Btn.light, expand: true, onTap: () {
                      _timer?.cancel();
                      setState(() => _restUntil = null);
                    })
                  : AppButton('Set done', icon: Icons.check_rounded, expand: true, onTap: _done),
            ],
          ),
        ),
      ),
    );
  }

  Widget _step(IconData i, String tip, VoidCallback f) => IconButton(
    tooltip: tip,
    onPressed: f,
    style: IconButton.styleFrom(backgroundColor: cream.withValues(alpha: 0.12), fixedSize: const Size(64, 64)),
    icon: Icon(i, color: cream, size: 30),
  );
}
