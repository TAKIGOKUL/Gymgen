import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/physics.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../../logic/streak.dart';
import '../../models/models.dart';
import '../../platform/system.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/deck.dart';

String _left(Duration d) => d.inHours >= 1 ? '${d.inHours}h left' : '${d.inMinutes.clamp(1, 59)}m left';

/// Story circles under the header. Tap to watch, hold your own to post.
class StoryRow extends StatelessWidget {
  /// Shows a last circle that tucks the row away.
  final VoidCallback? onHide;
  const StoryRow({super.key, this.onHide});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final groups = s.instantGroups;
    final mine = groups.where((g) => g.first.personId == s.instantId).firstOrNull;
    final others = groups.where((g) => g.first.personId != s.instantId).toList();
    if (!s.canPostInstant && others.isEmpty) return const SizedBox.shrink();
    // Unseen: the brand's colours chasing round the ring. Seen: a quiet grey that still reads.
    final fresh_ = SweepGradient(
      colors: c.isLight ? const [G.fill, G.primary, ember, G.fill] : const [G.signature, G.bright, ember, G.signature],
    );
    Widget circle(
      Person p, {
      required bool fresh,
      required String label,
      void Function(Rect)? onTap,
      VoidCallback? onHold,
      bool add = false,
      bool pinned = false,
    }) => Builder(
      builder: (cx) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: GestureDetector(
          onTap: onTap == null ? null : () => onTap(rectOf(cx)),
          onLongPress: onHold,
          child: Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2.5),
                      decoration: BoxDecoration(shape: BoxShape.circle, gradient: fresh ? fresh_ : null, color: fresh ? null : c.outline),
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(color: c.bg, shape: BoxShape.circle),
                        child: ClipOval(child: Avatar(p, size: 52)),
                      ),
                    ),
                    if (pinned)
                      Positioned(
                        right: -2,
                        top: -2,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            gradient: limeGradient,
                            shape: BoxShape.circle,
                            border: Border.all(color: c.bg, width: 2),
                          ),
                          child: const Icon(Icons.push_pin_rounded, size: 11, color: onLime),
                        ),
                      ),
                    if (add)
                      Positioned(
                        right: -2,
                        bottom: -2,
                        child: Container(
                          decoration: BoxDecoration(
                            color: accentFill,
                            shape: BoxShape.circle,
                            border: Border.all(color: c.bg, width: 2),
                          ),
                          child: const Icon(Icons.add_rounded, size: 16, color: Colors.white),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                SizedBox(
                  width: 62,
                  child: Fixed(
                    child: Text(p.first, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: T.body(c.muted, size: 12)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return SizedBox(
      height: 92,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        children: [
          if (s.canPostInstant)
            circle(
              s.instantAuthor(s.instantId!),
              fresh: false,
              pinned: AppState.isGymInstant(s.instantId!),
              add: true,
              label: mine == null ? 'Post a photo' : 'Your photos',
              onTap: (r) => mine == null ? postInstantFlow(context) : openInstants(context, s.instantId!, from: r),
              onHold: () => postInstantFlow(context),
            ),
          for (final g in others)
            circle(
              s.instantAuthor(g.first.personId),
              fresh: g.any((i) => !i.seenBy.contains(s.instantId)),
              pinned: AppState.isGymInstant(g.first.personId),
              label: '${AppState.isGymInstant(g.first.personId) ? 'Pinned, from' : 'Photos from'} ${s.instantAuthor(g.first.personId).name}',
              onTap: (r) => openInstants(context, g.first.personId, from: r),
            ),
          if (onHide != null)
            Semantics(
              button: true,
              label: 'Hide instants',
              excludeSemantics: true,
              child: GestureDetector(
                onTap: () {
                  HapticFeedback.lightImpact();
                  onHide!();
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 62,
                      height: 62,
                      decoration: BoxDecoration(color: c.control, shape: BoxShape.circle, boxShadow: c.lift),
                      child: Icon(Icons.keyboard_double_arrow_up_rounded, color: c.ink, size: 24),
                    ),
                    const SizedBox(height: 4),
                    Text('Hide', style: T.body(c.muted, size: 12)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

Rect rectOf(BuildContext context) {
  final box = context.findRenderObject() as RenderBox?;
  return box == null || !box.hasSize ? Rect.zero : box.localToGlobal(Offset.zero) & box.size;
}

/// Opens the stories, growing out of the circle that was tapped.
Future<void> openInstants(BuildContext context, String personId, {Rect from = Rect.zero}) {
  final size = MediaQuery.sizeOf(context);
  final centre = from == Rect.zero ? size.center(Offset.zero) : from.center;
  final align = Alignment(centre.dx / size.width * 2 - 1, centre.dy / size.height * 2 - 1);
  final start = from == Rect.zero ? 0.9 : (from.width / size.width).clamp(0.05, 1.0);
  return Navigator.of(context).push(
    PageRouteBuilder(
      opaque: false,
      transitionDuration: const Duration(milliseconds: 320),
      reverseTransitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (_, _, _) => InstantsScreen(start: personId),
      transitionsBuilder: (_, a, _, child) {
        final t = CurvedAnimation(parent: a, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
        return AnimatedBuilder(
          animation: t,
          child: child,
          builder: (_, child) => Opacity(
            opacity: (t.value * 3).clamp(0.0, 1.0),
            child: Transform.scale(
              scale: start + (1 - start) * t.value,
              alignment: align,
              child: ClipRRect(borderRadius: BorderRadius.circular(200 * (1 - t.value)), child: child),
            ),
          ),
        );
      },
    ),
  );
}

/// Full-screen photos. The screen cannot be captured while this is open.
class InstantsScreen extends StatefulWidget {
  final String? start;
  const InstantsScreen({super.key, this.start});
  @override
  State<InstantsScreen> createState() => _InstantsScreenState();
}

class _InstantsScreenState extends State<InstantsScreen> with TickerProviderStateMixin {
  late final _clock = AnimationController(vsync: this, duration: const Duration(seconds: 5))
    ..addStatusListener((st) {
      if (st == AnimationStatus.completed) _step(1);
    });
  late List<List<Instant>> _groups;
  int _g = 0, _i = 0;
  double _dy = 0, _raw = 0;
  bool _armed = false;
  static const exitAt = 110.0;

  /// Springs the photo back when a swipe down stops short.
  late final AnimationController _spring = AnimationController.unbounded(vsync: this)..addListener(() => setState(() => _dy = _spring.value));

  /// Pulling feels heavier the further it goes, like stretching a band.
  static double _band(double raw) => raw <= 0 ? 0 : 260 * (1 - 1 / (raw / 260 + 1));

  @override
  void initState() {
    super.initState();
    System.secure(true);
    final s = context.read<AppState>();
    _groups = s.instantGroups;
    // Start with the first group that has something new.
    final at = _groups.indexWhere((g) => g.first.personId == widget.start);
    if (at > 0) _g = at;
    if (_groups.isNotEmpty) {
      final first = _groups[_g].indexWhere((i) => !i.seenBy.contains(s.instantId));
      _i = first < 0 ? 0 : first;
      _show();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    _spring.dispose();
    System.secure(false);
    super.dispose();
  }

  Instant get _now => _groups[_g][_i];

  void _show() {
    _clock.forward(from: 0);
    final s = context.read<AppState>();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) s.seeInstant(_now);
    });
  }

  void _step(int by) {
    if (!mounted || _groups.isEmpty) return;
    var g = _g, i = _i + by;
    if (i >= _groups[g].length) {
      g++;
      i = 0;
    } else if (i < 0) {
      g--;
      i = g >= 0 ? _groups[g].length - 1 : 0;
    }
    if (g < 0) {
      _clock.forward(from: 0);
      return;
    }
    if (g >= _groups.length) {
      Navigator.maybePop(context);
      return;
    }
    setState(() {
      _g = g;
      _i = i;
    });
    _show();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    if (_groups.isEmpty) {
      return Scaffold(
        backgroundColor: night,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, color: cream, size: 28),
                ),
                const Spacer(),
                Text('No instants yet', style: T.h1(cream, size: 34)),
                const SizedBox(height: 10),
                Text('No photos yet', style: T.body(cream.withValues(alpha: 0.8), size: 16)),
                const SizedBox(height: 22),
                if (s.canPostInstant)
                  AppButton('Post a photo', icon: Icons.add_a_photo_outlined, expand: true, onTap: () => postInstantFlow(context, replace: true)),
                const Spacer(),
              ],
            ),
          ),
        ),
      );
    }
    final it = _now;
    final who = s.instantAuthor(it.personId);
    final mine = it.personId == s.instantId;
    final gone = it.at.add(AppState.instantLife).difference(s.now);
    return Scaffold(
      backgroundColor: G.abyss.withValues(alpha: (1 - _dy / 400).clamp(0.0, 1.0)),
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) => _step(d.localPosition.dx < MediaQuery.sizeOf(context).width / 3 ? -1 : 1),
        onLongPressStart: (_) => _clock.stop(),
        onLongPressEnd: (_) => _clock.forward(),
        onVerticalDragStart: (_) {
          _clock.stop();
          _spring.stop();
          _raw = _dy * 1.6;
        },
        onVerticalDragUpdate: (d) {
          _raw = (_raw + d.delta.dy).clamp(0, 900);
          final dy = _band(_raw);
          if (!_armed && dy >= exitAt) {
            _armed = true;
            HapticFeedback.mediumImpact();
          } else if (_armed && dy < exitAt) {
            _armed = false;
          }
          setState(() => _dy = dy);
        },
        onVerticalDragEnd: (d) {
          if (_dy >= exitAt || (d.primaryVelocity ?? 0) > 900) {
            Navigator.maybePop(context);
          } else {
            _armed = false;
            _spring.value = _dy;
            _spring
                .animateWith(SpringSimulation(const SpringDescription(mass: 1, stiffness: 420, damping: 26), _dy, 0, (d.primaryVelocity ?? 0) / 1000))
                .whenComplete(() {
                  if (mounted && _dy.abs() < 1) _clock.forward();
                });
          }
        },
        child: Transform.translate(
          offset: Offset(0, _dy),
          child: Transform.scale(
            scale: 1 - _dy.clamp(0, 400) / 900,
            child: ClipRRect(
              borderRadius: BorderRadius.circular((_dy / 3).clamp(0, 28)),
              child: ColoredBox(
                color: G.abyss,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _Photo(it, key: ValueKey(it.id)),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [G.abyss.withValues(alpha: 0.67), G.abyss.withValues(alpha: 0), G.abyss.withValues(alpha: 0), G.abyss.withValues(alpha: 0.8)],
                          stops: const [0, 0.22, 0.65, 1],
                        ),
                      ),
                    ),
                    SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                for (var k = 0; k < _groups[_g].length; k++)
                                  Expanded(
                                    child: Container(
                                      height: 3,
                                      margin: const EdgeInsets.symmetric(horizontal: 2),
                                      decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
                                      alignment: Alignment.centerLeft,
                                      child: k < _i
                                          ? Container(color: Colors.white)
                                          : k > _i
                                          ? null
                                          : AnimatedBuilder(
                                              animation: _clock,
                                              builder: (_, _) => FractionallySizedBox(
                                                widthFactor: _clock.value,
                                                child: Container(color: Colors.white),
                                              ),
                                            ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Ringed(who, gradient: limeGradient, size: 36),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(mine ? 'You' : who.name, style: T.title(Colors.white)),
                                      Text(
                                        '${agoText(it.at, s.now)} · ${_left(gone)} · ${AppState.isGymInstant(it.personId) ? 'Gym only' : 'Friends & Gym'}',
                                        style: T.body(Colors.white70, size: 12),
                                      ),
                                    ],
                                  ),
                                ),
                                if (mine)
                                  IconButton(
                                    tooltip: 'Delete this photo',
                                    onPressed: () async {
                                      _clock.stop();
                                      final ok = await confirmAction(
                                        context,
                                        title: 'Delete this photo?',
                                        message: 'This removes your instant photo from ${s.gym.name}.',
                                        confirm: 'Delete photo',
                                      );
                                      if (!context.mounted) return;
                                      if (ok) {
                                        s.removeInstant(it);
                                        Navigator.maybePop(context);
                                      } else {
                                        _clock.forward();
                                      }
                                    },
                                    icon: const Icon(Icons.delete_outline_rounded, color: Colors.white),
                                  )
                                else if (s.role == Role.owner || !AppState.isGymInstant(it.personId))
                                  IconButton(
                                    tooltip: 'More',
                                    onPressed: () async {
                                      _clock.stop();
                                      final owner = s.role == Role.owner;
                                      final pick = await sheet<String>(
                                        context,
                                        owner ? 'This photo' : 'Photo by ${who.first}',
                                        (ctx) => Column(
                                          children: [
                                            if (owner) ...[
                                              Line(
                                                lead: const IconTile(Icons.delete_outline_rounded),
                                                title: 'Take it down',
                                                sub: 'Removes photo and alerts the member',
                                                onTap: () => Navigator.pop(ctx, 'remove'),
                                              ),
                                              if (!AppState.isGymInstant(it.personId))
                                                Line(
                                                  lead: const IconTile(Icons.block_rounded),
                                                  title: 'Ban from posting instants',
                                                  sub: '1 week, 1 month, 90 days or custom date',
                                                  onTap: () => Navigator.pop(ctx, 'ban'),
                                                  last: true,
                                                ),
                                            ],
                                            if (!owner && !AppState.isGymInstant(it.personId))
                                              Line(
                                                lead: const IconTile(Icons.flag_outlined),
                                                title: 'Report to ${s.gym.name}',
                                                sub: 'The owner will look at it',
                                                onTap: () => Navigator.pop(ctx, 'report'),
                                              ),
                                            if (!owner && !AppState.isGymInstant(it.personId))
                                              Line(
                                                lead: const IconTile(Icons.block_rounded),
                                                title: 'Block ${who.first}',
                                                sub: 'You will not see their photos or messages',
                                                onTap: () => Navigator.pop(ctx, 'block'),
                                                last: true,
                                              ),
                                          ],
                                        ),
                                      );
                                      if (!context.mounted) return;
                                      switch (pick) {
                                        case 'remove':
                                          s.removeInstant(it);
                                          Navigator.maybePop(context);
                                        case 'ban':
                                          final banned = await _banInstantsSheet(context, s, who, it);
                                          if (!context.mounted) return;
                                          if (banned) {
                                            Navigator.maybePop(context);
                                          } else {
                                            _clock.forward();
                                          }
                                        case 'report':
                                          final ok = await confirmAction(
                                            context,
                                            title: 'Report this photo?',
                                            message: 'Send this instant to ${s.gym.name} for review?',
                                            confirm: 'Report photo',
                                          );
                                          if (!context.mounted) return;
                                          if (ok) s.report('instant', it.id, it.personId, it.caption);
                                          _clock.forward();
                                        case 'block':
                                          s.setBlocked(it.personId, true);
                                          Navigator.maybePop(context);
                                        default:
                                          _clock.forward();
                                      }
                                    },
                                    icon: const Icon(Icons.more_horiz_rounded, color: Colors.white),
                                  ),
                                IconButton(
                                  tooltip: 'Close',
                                  onPressed: () => Navigator.maybePop(context),
                                  icon: const Icon(Icons.close_rounded, color: Colors.white, size: 28),
                                ),
                              ],
                            ),
                            const Spacer(),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Expanded(child: Text(it.caption, style: T.h2(Colors.white, size: 20))),
                                if (mine)
                                  Semantics(
                                    label: '${it.seenBy.where((id) => id != s.instantId).length} views, ${it.likedBy.length} likes',
                                    excludeSemantics: true,
                                    button: true,
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(R.full),
                                      onTap: () => showViewers(context, it),
                                      child: Padding(
                                        padding: const EdgeInsets.all(10),
                                        child: Row(
                                          children: [
                                            const Icon(Icons.visibility_outlined, color: Colors.white70, size: 20),
                                            const SizedBox(width: 4),
                                            Text('${it.seenBy.where((id) => id != s.instantId).length}', style: T.title(Colors.white70, size: 14)),
                                            if (it.likedBy.isNotEmpty) ...[
                                              const SizedBox(width: 12),
                                              const Icon(Icons.favorite_rounded, color: heart, size: 18),
                                              const SizedBox(width: 4),
                                              Text('${it.likedBy.length}', style: T.title(Colors.white70, size: 14)),
                                            ],
                                            const Icon(Icons.keyboard_arrow_up_rounded, color: Colors.white70, size: 20),
                                          ],
                                        ),
                                      ),
                                    ),
                                  )
                                else
                                  IconButton(
                                    tooltip: it.likedBy.contains(s.instantId) ? 'Unlike' : 'Like',
                                    onPressed: () => s.likeInstant(it),
                                    icon: AnimatedSwitcher(
                                      duration: const Duration(milliseconds: 200),
                                      transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                                      child: it.likedBy.contains(s.instantId)
                                          ? const Icon(Icons.favorite_rounded, key: ValueKey(1), color: heart, size: 30)
                                          : const Icon(Icons.favorite_border_rounded, key: ValueKey(0), color: Colors.white, size: 30),
                                    ),
                                  ),
                              ],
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
      ),
    );
  }
}

class _Photo extends StatelessWidget {
  final Instant it;
  const _Photo(this.it, {super.key});
  @override
  Widget build(BuildContext context) {
    final f = it.path == null ? null : File(it.path!);
    if (f != null && f.existsSync()) {
      return Image.file(f, fit: BoxFit.contain, errorBuilder: (_, _, _) => const _Missing());
    }
    return Art(it.art, radius: 0, height: double.infinity);
  }
}

class _Missing extends StatelessWidget {
  const _Missing();
  @override
  Widget build(BuildContext context) => Center(child: Text('This photo is no longer on this phone', style: T.body(Colors.white70)));
}

/// Pick a photo, add a caption, post it for 48 hours.
Future<void> postInstantFlow(BuildContext context, {bool replace = false}) async {
  final s = context.read<AppState>();
  if (s.role != Role.owner && s.instantBanned(s.me)) {
    s.say('Instants paused until ${dateText(s.me.instantBanUntil!)}');
    return;
  }
  if (!s.canPostInstant) return;
  if (s.instantsLeft <= 0) {
    final next = s.nextInstantSlot;
    s.say(next == null ? 'Three photos per 48 hours' : 'Three photos per 48 hours. Next one in ${_left(next.difference(s.now))}');
    return;
  }
  final source = await sheet<ImageSource>(
    context,
    'Post an instant',
    (ctx) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(s.instantsLeft == 1 ? 'Last one for now' : '', style: T.body(ctx.c.muted)),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: AppButton('Camera', icon: Icons.photo_camera_outlined, expand: true, onTap: () => Navigator.pop(ctx, ImageSource.camera)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppButton(
                'Gallery',
                kind: Btn.outline,
                icon: Icons.photo_library_outlined,
                expand: true,
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text('Keep other people out of the frame unless they agree.', style: T.body(ctx.c.muted, size: 13)),
      ],
    ),
  );
  if (source == null) return;
  XFile? picked;
  try {
    picked = await ImagePicker().pickImage(source: source, maxWidth: 1600, maxHeight: 1600, imageQuality: 82);
  } catch (_) {
    s.say('Could not open the ${source == ImageSource.camera ? 'camera' : 'gallery'}');
    return;
  }
  if (picked == null || !context.mounted) return;
  // Keep a private copy; the picker's file lives in a cache that can be cleared.
  final dir = Directory('${(await getApplicationSupportDirectory()).path}/instants')..createSync(recursive: true);
  final path = '${dir.path}/${DateTime.now().millisecondsSinceEpoch}.jpg';
  await File(picked.path).copy(path);
  try {
    await File(picked.path).delete();
  } catch (_) {}
  if (!context.mounted) return;
  final caption = TextEditingController();
  final posted = await sheet<bool>(
    context,
    'Add a caption',
    (ctx) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRSuperellipse(
          borderRadius: BorderRadius.circular(R.l),
          child: Image.file(File(path), height: 220, width: double.infinity, fit: BoxFit.cover),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: caption,
          maxLength: 80,
          decoration: const InputDecoration(hintText: 'Optional, like "New personal best"'),
        ),
        const SizedBox(height: 6),
        AppButton('Post for 48 hours', icon: Icons.send_rounded, expand: true, onTap: () => Navigator.pop(ctx, true)),
      ],
    ),
  );
  if (posted != true) {
    File(path).deleteSync();
    return;
  }
  if (s.postInstant(path, caption: caption.text)) {
    s.say('Posted. Gone in 48 hours');
  } else {
    File(path).deleteSync();
  }
  if (replace && context.mounted) Navigator.pop(context);
}

/// Collapsed stories: up to three small overlapping faces, like Telegram.
class StoryStack extends StatelessWidget {
  final VoidCallback onTap;
  const StoryStack({super.key, required this.onTap});
  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final others = s.instantGroups.where((g) => g.first.personId != s.instantId).toList();
    final groups = others.isNotEmpty ? others : (s.role == Role.owner ? s.instantGroups : const <List<Instant>>[]);
    if (groups.isEmpty) {
      if (s.role != Role.owner) return const SizedBox.shrink();
      return Semantics(
        button: true,
        label: 'Show instants',
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: c.control, borderRadius: BorderRadius.circular(R.full), boxShadow: c.lift),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.photo_camera_outlined, size: 16, color: c.ink),
                    const SizedBox(width: 4),
                    Text('Instants', style: T.label(c.ink, size: 11)),
                    Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: c.muted),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    final fresh = groups.any((g) => g.any((i) => !i.seenBy.contains(s.instantId)));
    final faces = groups.take(3).toList();
    const d = 32.0, step = 22.0;
    // Unseen: the brand's colours chasing round the ring. Seen: a quiet grey that still reads.
    final fresh_ = SweepGradient(
      colors: c.isLight ? const [G.fill, G.primary, ember, G.fill] : const [G.signature, G.bright, ember, G.signature],
    );
    return Semantics(
      button: true,
      label: 'Stories from ${groups.length} ${groups.length == 1 ? 'person' : 'people'}',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
              decoration: BoxDecoration(color: c.control, borderRadius: BorderRadius.circular(R.full), boxShadow: c.lift),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: d + step * (faces.length - 1),
                    height: d,
                    child: Stack(
                      children: [
                        for (var k = faces.length - 1; k >= 0; k--)
                          Positioned(
                            left: step * k,
                            child: Container(
                              padding: const EdgeInsets.all(1.5),
                              decoration: BoxDecoration(shape: BoxShape.circle, gradient: fresh ? fresh_ : null, color: fresh ? null : c.outline),
                              child: Container(
                                padding: const EdgeInsets.all(1.5),
                                decoration: BoxDecoration(color: c.control, shape: BoxShape.circle),
                                child: ClipOval(child: Avatar(s.instantAuthor(faces[k].first.personId), size: d - 6)),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: c.muted),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Shared pull-to-reveal and swipe-up-to-tuck behaviour for the [StoryRow] shelf.
mixin StoryShelfMixin<T extends StatefulWidget> on State<T> {
  static const revealAt = 72.0, openAt = 104.0;

  bool get storiesStartOpen => false;
  late bool stories = storiesStartOpen;
  bool snap = false;
  final storyList = ScrollController();
  final storyRowKey = GlobalKey();
  double pull = 0, _maxPull = 0;
  bool _dragging = false, _armed = false;
  bool get storyDragging => _dragging;

  @override
  void dispose() {
    storyList.dispose();
    super.dispose();
  }

  void showStories() {
    HapticFeedback.selectionClick();
    setState(() => stories = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (storyList.hasClients && storyList.offset > 0) {
        storyList.animateTo(0, duration: M.base, curve: Curves.easeOutCubic);
      }
    });
  }

  void hideStories() => setState(() => stories = false);

  void _release() {
    final went = _maxPull;
    _dragging = false;
    _maxPull = 0;
    _armed = false;
    if (!stories && went >= revealAt) {
      setState(() => stories = true);
    } else if (stories && went >= openAt) {
      final s = context.read<AppState>();
      final groups = s.instantGroups;
      if (groups.isNotEmpty) {
        openInstants(context, groups.first.first.personId);
      } else if (s.canPostInstant) {
        postInstantFlow(context);
      }
    }
  }

  bool onStoryScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    if (n is ScrollStartNotification && n.dragDetails != null) _dragging = true;
    if (n is ScrollUpdateNotification || n is OverscrollNotification) {
      final p = n.metrics.pixels < 0 ? -n.metrics.pixels : 0.0;
      final held = n is ScrollUpdateNotification ? n.dragDetails != null : (n as OverscrollNotification).dragDetails != null;
      if (_dragging && !held) _release();
      if (_dragging) {
        _maxPull = p > _maxPull ? p : _maxPull;
        final at = stories ? openAt : revealAt;
        if (!_armed && p >= at) {
          _armed = true;
          HapticFeedback.mediumImpact();
        } else if (_armed && p < at) {
          _armed = false;
          HapticFeedback.selectionClick();
        }
      }
      if (p != pull) setState(() => pull = p);
    }
    if (n is ScrollEndNotification && _dragging) _release();
    if (stories && n is ScrollUpdateNotification && n.dragDetails != null && (n.scrollDelta ?? 0) > 0 && n.metrics.pixels > 0) {
      // Once the stories have scrolled out of sight, tuck them away and
      // shift the list by the same amount so nothing on screen moves.
      final h = storyRowKey.currentContext?.size?.height ?? 0;
      if (h > 0 && n.metrics.pixels > h) {
        HapticFeedback.lightImpact();
        setState(() {
          stories = false;
          snap = true;
        });
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (storyList.hasClients) storyList.jumpTo((storyList.offset - (h - 14)).clamp(0, storyList.position.maxScrollExtent));
          if (mounted) setState(() => snap = false);
        });
      }
    }
    return false;
  }

  Widget buildStoryShelf({double topPad = 10, double bottomPad = 6, double collapsedHeight = 14}) => KeyedSubtree(
    key: storyRowKey,
    child: snap
        ? SizedBox(width: double.infinity, height: collapsedHeight)
        : AnimatedSize(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: stories
                ? Padding(
                    padding: EdgeInsets.only(top: topPad, bottom: bottomPad),
                    child: StoryRow(onHide: hideStories),
                  )
                : SizedBox(width: double.infinity, height: collapsedHeight),
          ),
  );
}

/// Sits in the gap the stretch opens above the list and says what letting go
/// will do. Grows and fills in as you pull.
class PullHint extends StatelessWidget {
  final double pull;
  final bool stories, armed;
  const PullHint({super.key, required this.pull, required this.stories, required this.armed});
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final at = stories ? StoryShelfMixin.openAt : StoryShelfMixin.revealAt;
    final p = (pull / at).clamp(0.0, 1.0);
    return SizedBox(
      height: 0,
      child: OverflowBox(
        alignment: Alignment.bottomCenter,
        maxHeight: 200,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: SizedBox(
            height: pull.clamp(0, 200),
            child: pull < 8
                ? null
                : Center(
                    child: Opacity(
                      opacity: p,
                      child: Transform.scale(
                        scale: 0.7 + 0.3 * p,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              width: 26,
                              height: 26,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  CircularProgressIndicator(value: p, strokeWidth: 3, color: armed ? c.good : c.muted, backgroundColor: c.line),
                                  AnimatedScale(
                                    duration: const Duration(milliseconds: 180),
                                    curve: Curves.easeOutBack,
                                    scale: armed ? 1 : 0.6,
                                    child: Icon(
                                      stories ? Icons.play_arrow_rounded : Icons.keyboard_arrow_down_rounded,
                                      size: 16,
                                      color: armed ? c.good : c.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              armed
                                  ? (stories ? 'Let go to open instants' : 'Let go to show instants')
                                  : (stories ? 'Pull more to open yours' : 'Pull for instants'),
                              style: T.title(armed ? c.good : c.muted, size: 13),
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

Future<bool> _banInstantsSheet(BuildContext context, AppState s, Person who, Instant it) async {
  var alsoRemove = true;
  DateTime? until;
  final picked = await sheet<bool>(
    context,
    'Ban ${who.first} from instants',
    (ctx) => StatefulBuilder(
      builder: (ctx, set) {
        final c = ctx.c;
        final choices = [
          ('1 week', addDays(s.today, 7)),
          ('1 month', AppState.addMonths(s.today, 1)),
          ('90 days', addDays(s.today, 90)),
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('They can still check in and view instants, just not post new ones.', style: T.body(c.muted, size: 13)),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (label, day) in choices) Choice(label, on: until == day, onTap: () => set(() => until = day)),
                Choice(
                  until != null && !choices.any((x) => x.$2 == until) ? dateText(until!) : 'Custom date…',
                  on: until != null && !choices.any((x) => x.$2 == until),
                  onTap: () async {
                    final d = await showDatePicker(
                      context: ctx,
                      initialDate: until ?? addDays(s.today, 14),
                      firstDate: addDays(s.today, 1),
                      lastDate: addDays(s.today, 730),
                    );
                    if (d != null) set(() => until = dayOf(d));
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Also remove this photo', style: T.title(c.ink, size: 15)),
              value: alsoRemove,
              onChanged: (v) => set(() => alsoRemove = v),
            ),
            const SizedBox(height: 12),
            AppButton(
              until == null ? 'Pick a duration' : 'Ban until ${dateText(until!)}',
              kind: Btn.dark,
              expand: true,
              onTap: until == null
                  ? null
                  : () {
                      s.banInstants(who, until!, alsoRemove: alsoRemove ? it : null);
                      Navigator.pop(ctx, true);
                    },
            ),
          ],
        );
      },
    ),
  );
  return picked == true;
}

/// Who viewed your instant and who liked it. Opened from the view count.
Future<void> showViewers(BuildContext context, Instant it) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final list = s.instantViewers(it);
    final likes = list.where((v) => v.liked).length;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              '${list.length} ${list.length == 1 ? 'view' : 'views'}${likes > 0 ? ' · $likes ${likes == 1 ? 'like' : 'likes'}' : ''}',
              style: T.h2(c.ink, size: 20),
            ),
          ),
          if (list.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              child: Text('No one has seen it yet.', style: T.body(c.muted)),
            )
          else
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.only(bottom: 24),
                children: [
                  for (final v in list)
                    ListTile(
                      leading: ClipOval(child: Avatar(v.who, size: 40)),
                      title: Text(v.who.name, style: T.title(c.ink)),
                      trailing: v.liked ? Icon(Icons.favorite_rounded, color: heart, semanticLabel: 'Liked') : null,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  },
);
