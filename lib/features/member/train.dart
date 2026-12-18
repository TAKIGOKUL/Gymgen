import 'music.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/catalog.dart';
import '../../data/coach_lines.dart';
import '../../data/level_workouts.dart';
import '../../widgets/confetti.dart';
import '../../data/library.dart';
import '../../logic/levels.dart';
import 'library_view.dart';
import '../../logic/streak.dart';
import '../../models/models.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../platform/system.dart';
import '../../widgets/common.dart';
import 'crew.dart';
import '../../widgets/deck.dart';

class TrainTab extends StatefulWidget {
  const TrainTab({super.key});

  /// Set by holding the Train tab: open the page with search ready to type.
  static final searchAsked = ValueNotifier<bool>(false);
  @override
  State<TrainTab> createState() => _TrainTabState();
}

class _TrainTabState extends State<TrainTab> {
  final _q = TextEditingController();

  /// The search bar stays hidden until the page is pulled down at the top.
  var _searchOpen = false;
  double _pull = 0;

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    if (n is OverscrollNotification && n.overscroll < 0 && n.dragDetails != null) {
      _pull += -n.overscroll;
      if (!_searchOpen && _pull > 24) setState(() => _searchOpen = true);
    } else if (n is ScrollUpdateNotification && n.metrics.pixels < 0 && n.dragDetails != null) {
      if (!_searchOpen && n.metrics.pixels < -24) setState(() => _searchOpen = true);
    } else if (n is ScrollEndNotification) {
      _pull = 0;
    } else if (n is ScrollUpdateNotification && n.metrics.pixels > 80 && _searchOpen && _q.text.isEmpty && !_focus.hasFocus) {
      setState(() => _searchOpen = false);
    }
    return false;
  }
  final _focus = FocusNode();

  void _onSearchAsked() {
    if (!TrainTab.searchAsked.value) return;
    TrainTab.searchAsked.value = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _searchOpen = true);
      _focus.requestFocus();
    });
  }
  var _view = LibView.exercises;
  static const _viewKey = 'gymgen.trainView';

  @override
  void initState() {
    super.initState();
    TrainTab.searchAsked.addListener(_onSearchAsked);
    _onSearchAsked();
    // Reopen the filter the member last used.
    SharedPreferences.getInstance().then((p) {
      final i = p.getInt(_viewKey);
      if (mounted && i != null && i >= 0 && i < LibView.values.length) setState(() => _view = LibView.values[i]);
    });
  }

  void _setView(LibView v) {
    setState(() => _view = v);
    SharedPreferences.getInstance().then((p) => p.setInt(_viewKey, v.index));
  }

  final _sections = <String, GlobalKey>{};
  GlobalKey _sectionKey(String k) => _sections.putIfAbsent(k, GlobalKey.new);

  /// From search: open the muscle or machine section [k].
  void _jump(LibView v, String k) {
    _q.clear();
    FocusScope.of(context).unfocus();
    _setView(v);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _sectionKey(k).currentContext;
      if (c != null) Scrollable.ensureVisible(c, duration: const Duration(milliseconds: 350), curve: Curves.easeOutCubic);
    });
  }

  @override
  void dispose() {
    TrainTab.searchAsked.removeListener(_onSearchAsked);
    _focus.dispose();
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final q = _q.text.trim().toLowerCase();
    bool hit(String t) => t.toLowerCase().replaceAll('\n', ' ').contains(q);
    final bar = Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
      child: SearchBox(hint: 'Search exercises, muscles or machines', controller: _q, focusNode: _focus, onChanged: (_) => setState(() {})),
    );
    final search = ClipRect(
      child: AnimatedSize(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: _searchOpen || q.isNotEmpty ? bar : const SizedBox(width: double.infinity),
      ),
    );

    final me = s.myLevel.level;
    final myWorkouts = levelWorkouts(me, s.me.aim);
    final myPrograms = [levelProgram(me)];
    final saved = myWorkouts.where((w) => s.savedWorkouts.contains(w.id)).toList();
    if (q.isNotEmpty) {
      final w = myWorkouts.where((w) => hit('${w.title} ${w.level} ${w.exercises.map((e) => '${e.name} ${e.muscle}').join(' ')}')).toList();
      final p = myPrograms.where((p) => hit('${p.title} ${p.level}')).toList();
      final lib = levelLib(me).where((e) => hit('${e.name} ${e.muscle} ${e.equipment} ${e.level.label}')).toList();
      final mus = libKeys(me, muscles: true).where(hit).toList();
      final mac = libKeys(me, muscles: false).where(hit).toList();
      int count(bool m, String k) => library.where((e) => e.level == me && (m ? e.muscle : e.equipment) == k).length;
      Widget jumps(String title, LibView v, List<String> ks, int rowOff) => Padding(
            padding: pad,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Head(title, top: 16),
              JumpGrid(
                items: [for (final k in ks) (k, count(v == LibView.muscles, k))],
                startRow: rowOff,
                onTap: (k) => _jump(v, k),
              ),
            ]),
          );
      return NotificationListener<ScrollNotification>(onNotification: _onScroll, child: TabPage(
        title: 'Train',
        actions: [MusicButton(showHint: s.tab == 1, active: s.tab == 1)],
        children: [
          search,
          if (mus.isNotEmpty) jumps('Muscles', LibView.muscles, mus, 0),
          if (mac.isNotEmpty) jumps('Machines', LibView.machines, mac, LibTileGrid.rowsFor(mus.length)),
          Padding(
            padding: pad,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (w.isEmpty && p.isEmpty && lib.isEmpty && mus.isEmpty && mac.isEmpty) const Empty('Nothing matches', 'Try a muscle, such as back, or a move, such as squat.'),
                if (w.isNotEmpty) const Head('Workouts'),
              ],
            ),
          ),
          if (w.isNotEmpty) CardGrid(seed: 3, children: [for (final x in w) WorkoutCard(x, height: cardH)]),
          if (p.isNotEmpty) ...[
            const Padding(padding: pad, child: Head('Programs')),
            CardGrid(seed: 5, children: [for (final x in p) _ProgramCard(x)]),
          ],
          if (lib.isNotEmpty) Padding(padding: pad, child: LibGroupList(lib, (e) => '${e.muscle} · ${e.equipment}')),
        ],
      ));
    }

    final filters = FilterChips(
      options: const [(LibView.exercises, 'Exercises'), (LibView.muscles, 'Muscles'), (LibView.machines, 'Machines')],
      value: _view,
      onChanged: _setView,
    );
    final keys = libKeys(me, muscles: _view == LibView.muscles);

    return NotificationListener<ScrollNotification>(onNotification: _onScroll, child: TabPage(
      title: 'Train',
      actions: [
        // Like the Instants button on Home: stands in for the hidden search bar.
        AnimatedSwitcher(
          duration: M.base,
          transitionBuilder: (w, a) => ScaleTransition(scale: a, child: FadeTransition(opacity: a, child: w)),
          child: _searchOpen
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: RoundIcon(Icons.search_rounded, tip: 'Search', onTap: () {
                    setState(() => _searchOpen = true);
                    _focus.requestFocus();
                  }),
                ),
        ),
        MusicButton(showHint: s.tab == 1, active: s.tab == 1),
        const TrainerChip(),
      ],
      children: [
        search,
        filters,
        if (_view == LibView.exercises && s.me.program.isNotEmpty) ...[
          const Padding(padding: pad, child: Head('From your trainer', top: 16)),
          CardGrid(seed: 1, children: [
            for (final id in s.me.program)
              if (workoutById(id, s.me.aim) case final w?) WorkoutCard(w, height: cardH),
          ]),
        ],
        if (_view == LibView.exercises) ...[
          if (saved.isNotEmpty) ...[
            const Padding(padding: pad, child: Head('Saved', top: 16)),
            CardGrid(seed: 2, children: [for (final w in saved) WorkoutCard(w, height: cardH)]),
          ],
          Padding(padding: pad, child: Head('Workouts', top: saved.isEmpty ? 16 : S.section)),
          CardGrid(seed: 3, children: [for (final w in myWorkouts) WorkoutCard(w, height: cardH)]),
          Padding(padding: pad, child: Head('${me.label} exercises')),
          CardGrid(seed: 4, children: [for (final e in levelLib(me)) LibCard(e)]),
        ] else
          () {
            var row = 0;
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (i, k) in keys.indexed)
                () {
                  final items = levelLib(me).where((e) => (_view == LibView.muscles ? e.muscle : e.equipment) == k).toList();
                  final start = row;
                  row += LibTileGrid.rowsFor(items.length);
                  return Padding(
                    padding: pad,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Head(k, key: _sectionKey(k), top: i == 0 ? 16 : 20),
                      LibTileGrid(items: items, startRow: start, sub: (e) => _view == LibView.muscles ? e.equipment : e.muscle),
                    ]),
                  );
                }(),
            ]);
          }(),
        if (_view == LibView.exercises) ...[
          const Padding(padding: pad, child: Head('Programs')),
          CardGrid(seed: 5, children: [for (final p in myPrograms) _ProgramCard(p)]),
        ],
        const SizedBox(height: S.section),
      ],
    ));
  }
}

/// Body map of how recently each muscle was trained. Lives on the You page.
class MusclesCard extends StatelessWidget {
  const MusclesCard({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    if (s.meId == null) return const SizedBox.shrink();
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          BodyMap({for (final m in muscles) m: s.muscleAge(s.meId!, m)}),
          const SizedBox(height: S.gutter),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              for (final (d, label) in [(0, 'Today'), (3, '2–3 days'), (5, '4–6 days'), (null, 'Longer')])
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(color: BodyMap.tone(c, d), borderRadius: BorderRadius.circular(4)),
                    ),
                    const SizedBox(width: 6),
                    Text(label, style: T.body(c.muted, size: 13)),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProgramCard extends StatelessWidget {
  final Program p;
  const _ProgramCard(this.p);
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GestureDetector(
      onTap: () => push(
        context,
        SubPage(
          title: p.title,
          actions: const [MusicButton()],
          children: [
            const SizedBox(height: 8),
            Text('${p.blurb} ${p.weeks} weeks, ${p.perWeek} days a week.', style: T.body(context.c.muted)),
            for (final (i, id) in p.workoutIds.indexed) ...[Head('Day ${i + 1}'), WorkoutCard(workoutById(id, context.read<AppState>().me.aim)!)],
          ],
        ),
      ),
      child: Art(p.art + 1, height: cardH, border: lime, quiet: true, child: ArtText(p.title, '${p.weeks} wk · ${p.perWeek} days/wk', compact: true)),
    ),
  );
}

/// Compact card size used across the Train page.
const cardH = 112.0;

/// Title and line over an art card; smaller text on compact cards.
class ArtText extends StatelessWidget {
  final String title, sub;
  final bool compact;
  const ArtText(this.title, this.sub, {super.key, this.compact = false});
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.all(compact ? 11 : 18),
    child: LayoutBuilder(
      builder: (context, box) {
        // Narrow cards shrink the title until it fits whole on two lines, instead of cutting words off.
        var size = compact ? 19.0 : 28.0;
        final scaler = MediaQuery.textScalerOf(context);
        while (compact && size > 14) {
          final tp = TextPainter(text: TextSpan(text: title, style: T.h1(Colors.white, size: size)), maxLines: 2, textDirection: TextDirection.ltr, textScaler: scaler)
            ..layout(maxWidth: box.maxWidth);
          final longestWord = title.split(RegExp(r'\s+')).map((w) => (TextPainter(text: TextSpan(text: w, style: T.h1(Colors.white, size: size)), textDirection: TextDirection.ltr, textScaler: scaler)..layout()).width).fold(0.0, (a, b) => a > b ? a : b);
          if (!tp.didExceedMaxLines && longestWord <= box.maxWidth) break;
          size -= 1;
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.h1(Colors.white, size: size)),
            SizedBox(height: compact ? 3 : 5),
            Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.title(Colors.white.withValues(alpha: 0.9), size: compact ? 12 : 13.5)),
          ],
        );
      },
    ),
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
      child: Art(w.art, height: height, border: lime, quiet: height < 140, child: ArtText(w.title, height < 140 ? '${w.minutes} min · ${w.exercises.length} moves' : '${w.minutes} min, ${w.level.toLowerCase()}, ${w.exercises.length} exercises', compact: height < 140)),
    ),
  );
}

class WorkoutPage extends StatelessWidget {
  final Workout w;
  const WorkoutPage(this.w, {super.key});

  static String _equipmentFor(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('dumbbell')) return 'Dumbbells';
    if (lower.contains('cable') || lower.contains('pulldown') || lower.contains('pushdown')) return 'Cable';
    if (lower.contains('barbell') || lower.contains('bench') || lower.contains('squat') || lower.contains('deadlift') || lower.contains('overhead')) return 'Barbell';
    return 'Bodyweight / Mat';
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final saved = s.savedWorkouts.contains(w.id);
    final muscles = {for (final e in w.exercises) e.muscle};
    final isMedical = w.level.toLowerCase().contains('medical') || w.level.toLowerCase().contains('physio') || w.id.startsWith('med');
    return SubPage(
      title: w.title.replaceAll('\n', ' '),
      actions: const [MusicButton()],
      footer: Row(
        children: [
          IconButton(
            tooltip: saved ? 'Remove from saved' : 'Save workout',
            style: IconButton.styleFrom(backgroundColor: c.surface, fixedSize: const Size(54, 54), shape: squircle(R.l)),
            onPressed: () {
              s.toggleSaved(w.id);
              s.say(saved ? 'Removed from saved' : 'Saved to workouts');
            },
            icon: Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, color: c.ink),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: AppButton('Start workout', icon: Icons.play_arrow_rounded, expand: true, onTap: () => push(context, PlayerPage(w))),
          ),
        ],
      ),
      children: [
        const SizedBox(height: 8),
        Panel(
          child: Row(
            children: [
              BodyFocus(muscles, height: 132),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${w.minutes} minutes', style: T.h2(c.ink, size: 22)),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        Tag('${w.exercises.length} moves', bg: c.goodBg, fg: c.good),
                        Tag(w.level),
                        for (final m in muscles.take(2)) Tag(m),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (isMedical) ...[
          const SizedBox(height: 12),
          Panel(
            color: c.warmBg,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.health_and_safety_outlined, color: c.warm, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Medical / Physiotherapy note: Stop immediately if you feel sharp pain and consult your trainer or physiotherapist.',
                    style: T.body(c.ink, size: 13),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        Text(w.blurb, style: T.body(c.ink, size: 16)),
        const SizedBox(height: S.gutter),
        for (final (i, e) in w.exercises.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Panel(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: c.goodBg, shape: BoxShape.circle),
                    child: Text('${i + 1}', style: T.title(c.good, size: 13)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text(e.name, style: T.title(c.ink, size: 15))),
                            Text(e.name == 'Plank' ? '${e.sets} × ${e.reps} s' : '${e.sets} × ${e.reps}', style: T.title(c.good, size: 14)),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(e.cue, style: T.body(c.muted, size: 13)),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            Tag(e.muscle),
                            Tag(_equipmentFor(e.name)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: S.gutter),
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
  int _weightKg = 0;
  DateTime? _restUntil;
  Timer? _timer;
  int _left = 0;
  bool _restPaused = false;
  bool _finished = false;
  int _sessionLogged = 0;
  final _mine = <SetLog>[];
  int _repsDone = 0, _kgMoved = 0;
  final _started = DateTime.now();

  /// The exercise just finished, for the rest screen's look back.
  Exercise? _last;
  int _lastReps = 0, _lastKg = 0;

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
    if (state == AppLifecycleState.resumed && !_restPaused) _tick();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  void _tick() {
    if (_restUntil == null || _restPaused || !mounted) return;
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

  void _adjustRest(int deltaSec) {
    if (_restUntil == null) return;
    setState(() {
      _left = (_left + deltaSec).clamp(5, 600);
      if (!_restPaused) {
        _restUntil = DateTime.now().add(Duration(seconds: _left));
      }
    });
  }

  void _toggleRestPause() {
    if (_restUntil == null) return;
    setState(() {
      _restPaused = !_restPaused;
      if (!_restPaused) {
        _restUntil = DateTime.now().add(Duration(seconds: _left));
      }
    });
  }

  Future<void> _confirmLeave() async {
    if (_finished || _sessionLogged == 0) {
      if (mounted) Navigator.pop(context);
      return;
    }
    final choice = await sheet<String>(
      context,
      'Leave workout?',
      (ctx) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('You have logged $_sessionLogged set(s) so far.', style: T.body(ctx.c.muted, size: 14)),
          const SizedBox(height: 16),
          AppButton('Save partial progress', expand: true, onTap: () => Navigator.pop(ctx, 'save')),
          const SizedBox(height: 8),
          AppButton('Discard', kind: Btn.outline, expand: true, onTap: () => Navigator.pop(ctx, 'discard')),
          const SizedBox(height: 8),
          AppButton('Keep going', kind: Btn.outline, expand: true, onTap: () => Navigator.pop(ctx, 'stay')),
        ],
      ),
    );
    if (!mounted) return;
    if (choice == 'save') {
      Navigator.pop(context);
    } else if (choice == 'discard') {
      context.read<AppState>().unlogSets(_mine);
      Navigator.pop(context);
    }
  }

  void _done() {
    final s = context.read<AppState>();
    _mine.add(s.logSet(e, _reps));
    _sessionLogged++;
    _repsDone += _reps;
    _kgMoved += _reps * _weightKg;
    _last = e;
    _lastReps = _reps;
    _lastKg = _weightKg;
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
      HapticFeedback.heavyImpact();
      s.say('Workout saved');
      setState(() {});
      return;
    }
    _left = rest;
    _restPaused = false;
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
    return PopScope(
      canPop: _finished || _sessionLogged == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _confirmLeave();
      },
      child: Scaffold(
        backgroundColor: night,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Leave workout',
                      onPressed: _confirmLeave,
                      icon: const Icon(Icons.close_rounded, color: cream, size: 28),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: LinearProgressIndicator(
                        value: done / total,
                        minHeight: 8,
                        borderRadius: BorderRadius.circular(4),
                        color: Palette.dark.accent,
                        backgroundColor: cream.withValues(alpha: 0.14),
                      ),
                    ),
                    const MusicButton(),
                    const SizedBox(width: 12),
                    Text('$done of $total', style: T.title(cream, size: 13)),
                  ],
                ),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      child: SizedBox(
                        width: double.infinity,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: _finished
                              ? [() {
                                  // The whole workout today, including sets saved before the app was reopened.
                                  final st = context.read<AppState>();
                                  final names = {for (final x in widget.w.exercises) x.name};
                                  final today = st.logs.where((l) => l.person == st.meId && names.contains(l.exercise) && dayOf(l.at) == st.today).toList();
                                  final first = today.isEmpty ? _started : today.map((l) => l.at).reduce((a, b) => a.isBefore(b) ? a : b);
                                  final reps = today.fold(0, (a, l) => a + l.reps);
                                  return _Celebrate(sets: total, reps: reps > _repsDone ? reps : _repsDone, minutes: st.now.difference(first).inMinutes, kg: _kgMoved, seed: _started.millisecond);
                                }()]
                              : resting
                              ? [
                                  Text(_restPaused ? 'Rest (paused)' : 'Rest', style: T.h2(soft)),
                                  Text('$_left', style: T.display(cream, size: 120)),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      AppButton('-15s', small: true, kind: Btn.outline, onTap: () => _adjustRest(-15)),
                                      const SizedBox(width: 8),
                                      AppButton(
                                        _restPaused ? 'Resume' : 'Pause',
                                        small: true,
                                        kind: Btn.outline,
                                        icon: _restPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                                        onTap: _toggleRestPause,
                                      ),
                                      const SizedBox(width: 8),
                                      AppButton('+15s', small: true, kind: Btn.outline, onTap: () => _adjustRest(15)),
                                    ],
                                  ),
                                  const SizedBox(height: 14),
                                  Text('Next: ${e.name}, set ${_set + 1} of ${e.sets}', style: T.title(cream, size: 17)),
                                  const SizedBox(height: 22),
                                  if (_last != null) ...[
                                    _RestNote(
                                      icon: Icons.insights_rounded,
                                      label: 'Last set',
                                      text: lookBack(name: _last!.name, done: _lastReps, target: _last!.reps, kg: _lastKg, timed: _last!.name == 'Plank'),
                                    ),
                                    const SizedBox(height: 10),
                                  ],
                                  _RestNote(
                                    icon: Icons.lightbulb_rounded,
                                    label: 'Next up',
                                    text: lookAhead(name: e.name, cue: e.cue, set: _set + 1, sets: e.sets, newExercise: _last != null && _last!.name != e.name),
                                  ),
                                  const SizedBox(height: 10),
                                  _RestNote(icon: Icons.self_improvement_rounded, label: 'While you rest', text: restCues[(_sessionLogged + _ex) % restCues.length]),
                                  const SizedBox(height: 12),
                                  _RestQuote(quotes[(_sessionLogged + _started.second) % quotes.length]),
                                ]
                              : [
                                  Text('Set ${_set + 1} of ${e.sets}', style: T.title(Palette.dark.accent, size: 16)),
                                  const SizedBox(height: 6),
                                  Text(e.name, style: T.display(cream, size: 46)),
                                  const SizedBox(height: 14),
                                  Text(e.cue, style: T.body(soft, size: 16)),
                                  const SizedBox(height: 28),
                                  Row(
                                    children: [
                                      _step(Icons.remove_rounded, 'Fewer', () => setState(() => _reps = (_reps - 1).clamp(1, 300))),
                                      Expanded(
                                        child: Column(
                                          children: [
                                            Text('$_reps', style: T.display(cream, size: 72)),
                                            Text(e.name == 'Plank' ? 'seconds' : 'reps', style: T.title(soft)),
                                          ],
                                        ),
                                      ),
                                      _step(Icons.add_rounded, 'More', () => setState(() => _reps = (_reps + 1).clamp(1, 300))),
                                    ],
                                  ),
                                  if (e.name != 'Plank') ...[
                                    const SizedBox(height: 18),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        IconButton(
                                          tooltip: 'Less weight',
                                          onPressed: () => setState(() => _weightKg = (_weightKg - 2).clamp(0, 300)),
                                          style: IconButton.styleFrom(backgroundColor: cream.withValues(alpha: 0.12)),
                                          icon: const Icon(Icons.remove_rounded, color: cream),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 18),
                                          child: Text(
                                            _weightKg == 0 ? 'Bodyweight' : '$_weightKg kg',
                                            style: T.title(cream, size: 16),
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: 'More weight',
                                          onPressed: () => setState(() => _weightKg = (_weightKg + 2).clamp(0, 300)),
                                          style: IconButton.styleFrom(backgroundColor: cream.withValues(alpha: 0.12)),
                                          icon: const Icon(Icons.add_rounded, color: cream),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                        ),
                      ),
                    ),
                  ),
                ),
                _finished
                    ? AppButton('Close', kind: Btn.light, expand: true, onTap: () => Navigator.pop(context))
                    : resting
                    ? AppButton(
                        'Skip rest',
                        kind: Btn.light,
                        expand: true,
                        onTap: () {
                          _timer?.cancel();
                          setState(() {
                            _restUntil = null;
                            _restPaused = false;
                          });
                        },
                      )
                    : AppButton('Set done', icon: Icons.check_rounded, expand: true, onTap: _done),
              ],
            ),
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

/// Your trainer in the header. Green ring when they are at the gym.
class TrainerChip extends StatelessWidget {
  const TrainerChip({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final t = s.me.trainerId == null ? null : s.person(s.me.trainerId!);
    if (t == null) return const SizedBox.shrink();
    final here = s.inNow(t);
    return Semantics(
      button: true,
      label: '${t.name}, your trainer${here ? ', at the gym now' : ''}',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: () => _sheet(context, t),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                AnimatedContainer(
                  duration: M.slow,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: here ? [BoxShadow(color: lime.withValues(alpha: 0.67), blurRadius: 16, spreadRadius: 2)] : null,
                  ),
                  child: Ringed(t, ring: here ? lime : context.c.line, size: 36),
                ),
                if (_unread(s, t))
                  Positioned(
                    right: -2,
                    top: -2,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: context.c.good,
                        shape: BoxShape.circle,
                        border: Border.all(color: context.c.bg, width: 1.5),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static bool _unread(AppState s, Person t) {
    final chat = s.crews.where((x) => x.id == 'dm:${t.id}:${s.meId}').firstOrNull;
    return chat != null && s.unseen(chat);
  }

  void _sheet(BuildContext context, Person t) => sheet(context, t.name, (ctx) {
    final s = context.read<AppState>();
    final c = ctx.c;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(s.inNow(t) ? 'Your trainer, at the gym now' : 'Your trainer', style: T.body(c.muted)),
        const SizedBox(height: 16),
        AppButton(
          'Call ${t.first}',
          icon: Icons.call_rounded,
          lead: true,
          expand: true,
          onTap: () async {
            if (!await System.dial(t.phone)) s.say('Could not open the dialler');
          },
        ),
        const SizedBox(height: 10),
        AppButton(
          'Message ${t.first}',
          icon: Icons.chat_bubble_outline_rounded,
          lead: true,
          kind: Btn.outline,
          expand: true,
          onTap: () {
            Navigator.pop(ctx);
            openChat(context, t);
          },
        ),
      ],
    );
  });
}


/// Train cards two to a row: five, then a More card the same size that shows the rest.
class CardGrid extends StatefulWidget {
  final List<Widget> children;
  final int seed;
  const CardGrid({super.key, required this.children, this.seed = 0});
  @override
  State<CardGrid> createState() => _CardGridState();
}

class _CardGridState extends State<CardGrid> {
  var _open = false;
  static const _shown = 5;

  /// An opened grid folds back after this long off screen.
  static const _idle = Duration(minutes: 2);
  Timer? _watch;
  var _seen = DateTime.now();

  void _setOpen(bool v) {
    setState(() => _open = v);
    _watch?.cancel();
    if (v) {
      _seen = DateTime.now();
      _watch = Timer.periodic(const Duration(seconds: 5), (_) => _check());
    }
  }

  bool get _onScreen {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.attached) return false;
    final r = box.localToGlobal(Offset.zero) & box.size;
    return (Offset.zero & MediaQuery.sizeOf(context)).overlaps(r);
  }

  void _check() {
    if (!mounted) return;
    if (_onScreen) {
      _seen = DateTime.now();
      return;
    }
    if (DateTime.now().difference(_seen) < _idle) return;
    // Fold without moving what is on screen: if the grid is above, scroll up by what it lost.
    final box = context.findRenderObject() as RenderBox?;
    final pos = Scrollable.maybeOf(context)?.position;
    final above = box != null && box.localToGlobal(Offset.zero).dy < 0;
    final before = box?.size.height ?? 0;
    _setOpen(false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final after = (context.findRenderObject() as RenderBox?)?.size.height ?? before;
      if (above && pos != null && pos.hasPixels) pos.jumpTo((pos.pixels - (before - after)).clamp(pos.minScrollExtent, pos.maxScrollExtent));
    });
  }

  @override
  void dispose() {
    _watch?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.children;
    final fold = all.length > _shown + 1;
    Widget toggle(String title, IconData icon) => Semantics(
      button: true,
      child: GestureDetector(
        onTap: () => _setOpen(!_open),
        child: Container(
          height: cardH,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(R.l),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [G.bright, G.signature, Color(0xFF1F5A14)],
            ),
          ),
          alignment: Alignment.center,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Flexible(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.h1(G.abyss, size: 20).copyWith(fontWeight: FontWeight.w900))),
            const SizedBox(width: 6),
            Icon(icon, size: 22, color: G.abyss),
          ]),
        ),
      ),
    );
    final cards = [
      ...(fold && !_open ? all.take(_shown) : all),
      if (fold) _open ? toggle('Less', Icons.keyboard_arrow_up_rounded) : toggle('${all.length - _shown} more', Icons.arrow_forward_rounded),
    ];
    return Padding(
      padding: pad,
      child: Column(children: [
        for (var i = 0; i < cards.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(children: [
              Expanded(child: cards[i]),
              const SizedBox(width: 10),
              Expanded(child: i + 1 < cards.length ? cards[i + 1] : const SizedBox()),
            ]),
          ),
      ]),
    );
  }
}


/// A coaching tip on the rest screen.
class _RestNote extends StatelessWidget {
  final String label, text;
  final IconData icon;
  const _RestNote({required this.label, required this.text, this.icon = Icons.lightbulb_rounded});
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: cream.withValues(alpha: .08),
      borderRadius: BorderRadius.circular(R.l),
      border: Border.all(color: lime.withValues(alpha: .5)),
    ),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, color: lime, size: 22),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: T.label(lime, size: 12.5)),
          const SizedBox(height: 4),
          Text(text, style: T.body(cream, size: 17)),
        ]),
      ),
    ]),
  );
}

/// A motivation quote on the rest screen.
class _RestQuote extends StatelessWidget {
  final (String, String) q;
  const _RestQuote(this.q);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('\u201C${q.$1}\u201D', style: T.title(cream.withValues(alpha: .92), size: 17).copyWith(fontStyle: FontStyle.italic, height: 1.35)),
      const SizedBox(height: 6),
      Text(q.$2, style: T.label(cream.withValues(alpha: .6), size: 12)),
    ]),
  );
}

/// The finish screen: confetti, a trophy, praise and the session in numbers.
class _Celebrate extends StatefulWidget {
  final int sets, reps, minutes, kg, seed;
  const _Celebrate({required this.sets, required this.reps, required this.minutes, required this.kg, required this.seed});
  @override
  State<_Celebrate> createState() => _CelebrateState();
}

class _CelebrateState extends State<_Celebrate> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (head, line) = praise[widget.seed % praise.length];
    final pop = CurvedAnimation(parent: _c, curve: Curves.elasticOut);
    final fade = CurvedAnimation(parent: _c, curve: const Interval(.3, 1, curve: Curves.easeOut));
    Widget stat(String n, String label) => Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(color: cream.withValues(alpha: .08), borderRadius: BorderRadius.circular(R.l), border: Border.all(color: lime.withValues(alpha: .4))),
        child: Column(children: [
          Text(n, style: T.display(lime, size: 30)),
          const SizedBox(height: 2),
          Text(label, style: T.label(cream.withValues(alpha: .75), size: 12)),
        ]),
      ),
    );
    return Confetti(
      child: Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
        const SizedBox(height: 8),
        ScaleTransition(
          scale: pop,
          child: Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const RadialGradient(colors: [G.bright, G.signature, Color(0xFF1F5A14)]),
              boxShadow: [BoxShadow(color: lime.withValues(alpha: .45), blurRadius: 40, spreadRadius: 4)],
            ),
            child: const Icon(Icons.emoji_events_rounded, size: 68, color: G.abyss),
          ),
        ),
        const SizedBox(height: 24),
        FadeTransition(
          opacity: fade,
          child: Column(children: [
            Text(head, textAlign: TextAlign.center, style: T.display(cream, size: 40)),
            const SizedBox(height: 12),
            Text(line, textAlign: TextAlign.center, style: T.body(cream.withValues(alpha: .85), size: 17)),
            const SizedBox(height: 28),
            Row(children: [
              stat('${widget.sets}', 'Sets'),
              const SizedBox(width: 10),
              stat('${widget.reps}', 'Reps'),
              const SizedBox(width: 10),
              stat('${widget.minutes < 1 ? 1 : widget.minutes}', 'Min'),
              if (widget.kg > 0) ...[const SizedBox(width: 10), stat('${widget.kg}', 'Kg')],
            ]),
          ]),
        ),
      ]),
    );
  }
}
