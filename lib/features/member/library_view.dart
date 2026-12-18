import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/library.dart';
import '../../logic/levels.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'train.dart' show ArtText, cardH;
import 'you.dart' show LeaguePage;

/// The dose to show for [e]: sets × reps, or time for cardio and mobility.
String doseOf(LibExercise e, String aim, Level l) {
  if (e.muscle == 'Conditioning') return l.index < 2 ? '15 min' : (l.index < 4 ? '20 min' : '25 min');
  if (e.muscle == 'Mobility') return '2 × 30 s';
  final (sets, reps) = prescription(aim, l);
  return '$sets × $reps';
}

/// Train page views of the exercise library.
enum LibView { exercises, muscles, machines }

/// Exercises at [l], A to Z.
List<LibExercise> levelLib(Level l) => library.where((e) => e.level == l).toList()..sort((a, b) => a.name.compareTo(b.name));

/// Primary muscles or equipment at [level], most exercises first.
List<String> libKeys(Level level, {required bool muscles}) {
  String key(LibExercise e) => muscles ? e.muscle : e.equipment;
  final n = <String, int>{};
  for (final e in library.where((e) => e.level == level)) {
    n[key(e)] = (n[key(e)] ?? 0) + 1;
  }
  return n.keys.toList()..sort((a, b) => n[b]!.compareTo(n[a]!));
}


/// Your training level, at the top of the Train page.
class LevelCard extends StatelessWidget {
  const LevelCard({super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final st = s.myLevel;
    final n = st.next;
    final (rank, of) = s.leagueRank(s.me);
    return Material(
      color: c.card,
      shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(R.l), side: BorderSide(color: lime.withValues(alpha: .55))),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => push(context, const LeaguePage()),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(shape: BoxShape.circle, gradient: limeGradient),
              child: Center(child: Text('${st.level.index + 1}', style: T.h1(onLime, size: 20))),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                  Text(st.level.label, style: T.h2(c.ink, size: 18)),
                  const Spacer(),
                  Text('${st.points.round()}', style: T.title(c.ink, size: 15)),
                  Text(n == null ? ' pts' : ' / ${n.threshold}', style: T.label(c.muted, size: 11)),
                ]),
                const SizedBox(height: 7),
                ClipRRect(
                  borderRadius: BorderRadius.circular(R.full),
                  child: LinearProgressIndicator(value: n == null ? 1 : st.progress, minHeight: 5, color: lime, backgroundColor: c.line),
                ),
                const SizedBox(height: 5),
                Text(n == null ? 'Top level' : 'Next: ${n.label}', style: T.label(c.muted, size: 11)),
                for (final al in st.alerts.take(1)) ...[
                  const SizedBox(height: 4),
                  Text(alertText(al, st), style: T.label(c.warm, size: 11), maxLines: 2),
                ],
              ]),
            ),
            const SizedBox(width: 14),
            Column(mainAxisSize: MainAxisSize.min, children: [
              Text(rank > 0 ? '#$rank' : '—', style: T.h1(c.good, size: 22)),
              Text(of > 0 ? 'of $of' : 'Rank', style: T.label(c.muted, size: 11)),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// One library exercise, in the same art card as the workouts.
class LibCard extends StatelessWidget {
  final LibExercise e;
  const LibCard(this.e, {super.key});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final dose = doseOf(e, s.me.aim, s.myLevel.level);
    return Semantics(
    button: true,
    child: GestureDetector(
      onTap: () => openLibExercise(context, e),
      child: Art(library.indexOf(e), height: cardH, border: lime, quiet: true, child: ArtText(e.name, '$dose · ${e.muscle.toLowerCase()}', compact: true)),
    ),
  );
  }
}

/// One library exercise as a list row (muscle and machine views).
class LibRow extends StatelessWidget {
  final LibExercise e;
  final String sub;
  const LibRow(this.e, this.sub, {super.key});
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return InkWell(
      onTap: () => openLibExercise(context, e),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.name, style: T.title(c.ink, size: 15)),
              Text(sub, style: T.label(c.accent, size: 12)),
              const SizedBox(height: 2),
              Text(e.cue, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.body(c.muted, size: 12)),
            ]),
          ),
          Icon(Icons.chevron_right_rounded, color: c.muted),
        ]),
      ),
    );
  }
}

void openLibExercise(BuildContext context, LibExercise e) {
  sheet<void>(context, e.name, (context) {
    final c = context.c;
    final s = context.read<AppState>();
    Widget line(String k, String v) => Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 90, child: Text(k, style: T.label(c.muted, size: 13))),
        Expanded(child: Text(v, style: T.body(c.ink, size: 14))),
      ]),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      line('Do', doseOf(e, s.me.aim, s.myLevel.level)),
      line('Level', e.level.label),
      line('Muscle', e.muscle),
      if (e.also.isNotEmpty) line('Also', e.also.join(', ')),
      line('Machine', e.equipment),
      line('Cue', e.cue),
      const SizedBox(height: 8),
      AppButton('Watch form', icon: Icons.play_arrow_rounded, lead: true, expand: true, onTap: () {
        final q = Uri.encodeQueryComponent('how to do ${e.name} proper form');
        launchUrl(Uri.parse('https://www.youtube.com/results?search_query=$q'), mode: LaunchMode.externalApplication);
      }),
    ]);
  });
}

/// A plain list of library exercises.
class LibGroupList extends StatelessWidget {
  final List<LibExercise> items;
  final String Function(LibExercise) sub;
  const LibGroupList(this.items, this.sub, {super.key});
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    if (items.isEmpty) return const SizedBox.shrink();
    return Panel(
      padding: EdgeInsets.zero,
      child: Column(children: [
        for (final (i, e) in items.indexed) ...[
          if (i > 0) Divider(height: 1, color: c.line),
          LibRow(e, sub(e)),
        ],
      ]),
    );
  }
}

/// Tile looks in three families: greens, light neutrals, darks. Each is (background, text).
const _families = [
  [(G.signature, G.abyss), (G.bright, G.abyss)],
  [(Color(0xFFF4F7F4), G.abyss), (Color(0xFFC6CCC7), G.abyss)],
  [(Color(0xFF0D100E), Colors.white), (Color(0xFF4A504C), Colors.white)],
];

/// Look for the tile at [row], [col] of the page's tile grid. Neighbours side by
/// side differ by 2 families, above and below by 1, so touching tiles never share
/// a family; the shade inside the family alternates every few rows.
/// The tile border: lime on dark tiles, deep green on light ones, so it never vanishes.
Color tileEdge(Color bg) => bg.computeLuminance() > .35 ? const Color(0xFF1F5A14) : lime;

(Color, Color) tileLook(int row, int col) {
  final f = (row + 2 * col) % 3;
  return _families[f][((row + col) ~/ 3) % 2];
}

IconData _iconFor(String k) {
  final s = k.toLowerCase();
  if (s.contains('core') || s.contains('oblique') || s.contains('back') && s.contains('lower')) return Icons.accessibility_new_rounded;
  if (s.contains('conditioning') || s.contains('treadmill') || s.contains('bike') || s.contains('rowing') || s.contains('stair') || s.contains('elliptical') || s.contains('rope')) {
    return Icons.directions_run_rounded;
  }
  if (s.contains('mobility') || s.contains('band') || s.contains('ball')) return Icons.self_improvement_rounded;
  if (s.contains('power') || s.contains('box') || s.contains('sled')) return Icons.bolt_rounded;
  if (s.contains('bodyweight') || s.contains('pull-up') || s.contains('suspension')) return Icons.sports_gymnastics_rounded;
  return Icons.fitness_center_rounded;
}

/// Exercises as green tiles, two a row. Tapping one opens its details.
class LibTileGrid extends StatelessWidget {
  final List<LibExercise> items;
  final String Function(LibExercise) sub;

  /// Rows of tiles above this grid on the page, so colours keep alternating across sections.
  final int startRow;
  const LibTileGrid({super.key, required this.items, required this.sub, this.startRow = 0});

  static int rowsFor(int n) => (n + 1) ~/ 2;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final lv = s.myLevel.level;
    Widget tile(int i) {
      final e = items[i];
      final (bg, fg) = tileLook(startRow + i ~/ 2, i % 2);
      return Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(R.m),
          side: BorderSide(color: tileEdge(bg), width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openLibExercise(context, e),
          child: SizedBox(
            height: 104,
            child: Stack(children: [
              Positioned(
                right: -10,
                bottom: -12,
                child: Transform.rotate(angle: .42, child: Icon(_iconFor('${e.muscle} ${e.equipment}'), size: 64, color: fg.withValues(alpha: .18))),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(e.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.title(fg, size: 15)),
                  const Spacer(),
                  Text(doseOf(e, s.me.aim, lv), style: T.h2(fg, size: 17)),
                  Padding(
                    padding: const EdgeInsets.only(right: 34),
                    child: Text(sub(e), maxLines: 1, overflow: TextOverflow.ellipsis, style: T.label(fg.withValues(alpha: .75), size: 11)),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      );
    }

    return Column(children: [
      for (var i = 0; i < items.length; i += 2)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(children: [
            Expanded(child: tile(i)),
            const SizedBox(width: 10),
            Expanded(child: i + 1 < items.length ? tile(i + 1) : const SizedBox()),
          ]),
        ),
    ]);
  }
}

/// Search results that open a muscle or machine section: name and exercise count.
class JumpGrid extends StatelessWidget {
  final List<(String, int)> items;
  final ValueChanged<String> onTap;
  final int startRow;
  const JumpGrid({super.key, required this.items, required this.onTap, this.startRow = 0});

  @override
  Widget build(BuildContext context) {
    Widget tile(int i) {
      final (k, n) = items[i];
      final (bg, fg) = tileLook(startRow + i ~/ 2, i % 2);
      return Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(R.m),
          side: BorderSide(color: tileEdge(bg), width: 1.5),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onTap(k),
          child: SizedBox(
            height: 64,
            child: Stack(children: [
              Positioned(
                right: -8,
                bottom: -10,
                child: Transform.rotate(angle: .42, child: Icon(_iconFor(k), size: 48, color: fg.withValues(alpha: .18))),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text(k, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.title(fg, size: 15)),
                  Row(children: [
                    Text('$n', style: T.h2(fg, size: 15)),
                    Text('  exercises', style: T.label(fg.withValues(alpha: .75), size: 11)),
                    const Spacer(),
                    Icon(Icons.arrow_forward_rounded, size: 16, color: fg),
                  ]),
                ]),
              ),
            ]),
          ),
        ),
      );
    }

    return Column(children: [
      for (var i = 0; i < items.length; i += 2)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(children: [
            Expanded(child: tile(i)),
            const SizedBox(width: 10),
            Expanded(child: i + 1 < items.length ? tile(i + 1) : const SizedBox()),
          ]),
        ),
    ]);
  }
}
