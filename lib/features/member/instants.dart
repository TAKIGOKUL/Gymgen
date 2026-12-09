import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../../models/models.dart';
import '../../platform/system.dart';
import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/deck.dart';

String _left(Duration d) => d.inHours >= 1 ? '${d.inHours} h' : '${d.inMinutes.clamp(1, 59)} min';

/// Floating button on the home page. Drag it anywhere; it settles on an edge.
class InstantsBubble extends StatefulWidget {
  const InstantsBubble({super.key});
  @override
  State<InstantsBubble> createState() => _InstantsBubbleState();
}

class _InstantsBubbleState extends State<InstantsBubble> {
  static const size = 58.0, margin = 12.0;
  bool _dragging = false;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final fresh = s.unseenInstants;
    final groups = s.instantGroups;
    final latest = groups.where((g) => g.first.personId != s.meId).firstOrNull?.first.personId;
    return LayoutBuilder(
      builder: (context, box) {
        final maxX = box.maxWidth - size - margin, maxY = box.maxHeight - size - margin - 8;
        final at = s.bubbleAt ?? Offset(maxX, maxY);
        return Stack(
          children: [
            AnimatedPositioned(
              duration: _dragging ? Duration.zero : const Duration(milliseconds: 280),
              curve: Curves.easeOutBack,
              left: at.dx.clamp(margin, maxX),
              top: at.dy.clamp(margin + 60, maxY),
              child: Semantics(
                button: true,
                label: fresh > 0 ? 'Instants, $fresh new photos from your gym' : 'Instants from your gym',
                hint: 'Double tap to view. Long press to post.',
                excludeSemantics: true,
                child: GestureDetector(
                  onTap: () => openInstants(context),
                  onLongPress: () => postInstantFlow(context),
                  onPanStart: (_) => setState(() => _dragging = true),
                  onPanUpdate: (d) => s.bubbleAt = (s.bubbleAt ?? at) + d.delta,
                  onPanEnd: (_) => setState(() {
                    _dragging = false;
                    final p = s.bubbleAt ?? at;
                    s.bubbleAt = Offset(p.dx + size / 2 < box.maxWidth / 2 ? margin : maxX, p.dy.clamp(margin + 60, maxY));
                  }),
                  child: SizedBox.square(
                    dimension: size,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: fresh > 0 ? const SweepGradient(colors: [lime, ember, Color(0xFFFF6A4D), lime]) : null,
                            color: fresh > 0 ? null : c.surface,
                            boxShadow: const [BoxShadow(color: Color(0x40105008), blurRadius: 18, offset: Offset(0, 8))],
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: c.bg, width: 2.5),
                              gradient: fieldGradient,
                            ),
                            child: latest == null ? const Icon(Icons.camera_rounded, color: cream, size: 26) : ClipOval(child: Center(child: Avatar(s.person(latest), size: 46))),
                          ),
                        ),
                        if (fresh > 0)
                          Positioned(
                            right: -2,
                            top: -2,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE5321B),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: c.bg, width: 2),
                              ),
                              child: Fixed(child: Text('$fresh', style: T.label(Colors.white, size: 11))),
                            ),
                          ),
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: -14,
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1.5),
                              decoration: BoxDecoration(color: c.ink, borderRadius: BorderRadius.circular(8)),
                              child: Fixed(child: Text('Instants', style: T.label(c.bg, size: 10))),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

Future<void> openInstants(BuildContext context) => Navigator.of(context).push(
  PageRouteBuilder(
    opaque: true,
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (_, _, _) => const InstantsScreen(),
    transitionsBuilder: (_, a, _, child) => FadeTransition(
      opacity: a,
      child: ScaleTransition(scale: Tween(begin: 0.94, end: 1.0).animate(a), child: child),
    ),
  ),
);

/// Full-screen photos. The screen cannot be captured while this is open.
class InstantsScreen extends StatefulWidget {
  const InstantsScreen({super.key});
  @override
  State<InstantsScreen> createState() => _InstantsScreenState();
}

class _InstantsScreenState extends State<InstantsScreen> with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(vsync: this, duration: const Duration(seconds: 5))
    ..addStatusListener((st) {
      if (st == AnimationStatus.completed) _step(1);
    });
  late List<List<Instant>> _groups;
  int _g = 0, _i = 0;

  @override
  void initState() {
    super.initState();
    System.secure(true);
    final s = context.read<AppState>();
    _groups = s.instantGroups;
    // Start with the first group that has something new.
    final fresh = _groups.indexWhere((g) => g.any((i) => !i.seenBy.contains(s.meId)));
    if (fresh > 0) _g = fresh;
    if (_groups.isNotEmpty) {
      final first = _groups[_g].indexWhere((i) => !i.seenBy.contains(s.meId));
      _i = first < 0 ? 0 : first;
      _show();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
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
                Text('Photos from ${s.gym.name} appear here for 48 hours, then disappear. Be the first today.', style: T.body(cream.withValues(alpha: 0.8), size: 16)),
                const SizedBox(height: 22),
                if (s.canPostInstant) AppButton('Post a photo', icon: Icons.add_a_photo_outlined, expand: true, onTap: () => postInstantFlow(context, replace: true)),
                const Spacer(),
              ],
            ),
          ),
        ),
      );
    }
    final it = _now;
    final who = s.person(it.personId);
    final mine = it.personId == s.meId;
    final gone = it.at.add(AppState.instantLife).difference(s.now);
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) => _step(d.localPosition.dx < MediaQuery.sizeOf(context).width / 3 ? -1 : 1),
        onLongPressStart: (_) => _clock.stop(),
        onLongPressEnd: (_) => _clock.forward(),
        onVerticalDragEnd: (d) {
          if ((d.primaryVelocity ?? 0) > 300) Navigator.maybePop(context);
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            _Photo(it, key: ValueKey(it.id)),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xAA000000), Color(0x00000000), Color(0x00000000), Color(0xCC000000)],
                  stops: [0, 0.22, 0.65, 1],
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
                              Text('${agoText(it.at, s.now)}, gone in ${_left(gone)}', style: T.body(Colors.white70, size: 12.5)),
                            ],
                          ),
                        ),
                        if (mine)
                          IconButton(
                            tooltip: 'Delete this photo',
                            onPressed: () {
                              _clock.stop();
                              s.removeInstant(it);
                              Navigator.maybePop(context);
                            },
                            icon: const Icon(Icons.delete_outline_rounded, color: Colors.white),
                          ),
                        IconButton(
                          tooltip: 'Close',
                          onPressed: () => Navigator.maybePop(context),
                          icon: const Icon(Icons.close_rounded, color: Colors.white, size: 28),
                        ),
                      ],
                    ),
                    const Spacer(),
                    if (it.caption.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Text(it.caption, textAlign: TextAlign.center, style: T.h2(Colors.white, size: 22)),
                      ),
                    Row(
                      children: [
                        const Icon(Icons.lock_outline_rounded, color: Colors.white54, size: 16),
                        const SizedBox(width: 6),
                        Expanded(child: Text('Only ${s.gym.name}. No screenshots.', style: T.body(Colors.white54, size: 12.5))),
                        if (s.canPostInstant)
                          AppButton(
                            s.instantsLeft > 0 ? 'Add yours, ${s.instantsLeft} left' : 'Limit reached',
                            small: true,
                            kind: Btn.light,
                            icon: Icons.add_a_photo_outlined,
                            onTap: s.instantsLeft > 0 ? () => postInstantFlow(context) : null,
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
    return Art(
      it.art,
      radius: 0,
      height: double.infinity,
      child: const Padding(padding: EdgeInsets.fromLTRB(16, 0, 16, 120), child: Tag('Sample photo')),
    );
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
        Text('Everyone at ${s.gym.name} can see it for 48 hours. You have ${s.instantsLeft} of ${AppState.instantLimit} left.', style: T.body(ctx.c.muted)),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: AppButton('Camera', icon: Icons.photo_camera_outlined, expand: true, onTap: () => Navigator.pop(ctx, ImageSource.camera)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppButton('Gallery', kind: Btn.outline, icon: Icons.photo_library_outlined, expand: true, onTap: () => Navigator.pop(ctx, ImageSource.gallery)),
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
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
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
