import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'watch.dart';

/// Play, pause and skip whatever music is playing on the phone, and open the
/// member's own music app. Works with any player that takes media keys.
class Music {
  static const _ch = WatchButton.channel;

  static Future<void> key(String which) async {
    try {
      await _ch.invokeMethod('media', which);
    } on Object {
      // No player to talk to.
    }
  }

  static Future<bool> playing() async {
    try {
      return await _ch.invokeMethod<bool>('playing') ?? false;
    } on Object {
      return false;
    }
  }
}

/// A round music button for Train and its workout pages.
class MusicButton extends StatelessWidget {
  const MusicButton({super.key});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: RoundIcon(Icons.music_note_rounded, tip: 'Music', onTap: () => sheet(context, 'Music', (_) => const _MusicPanel())),
    );
  }
}

class _MusicPanel extends StatefulWidget {
  const _MusicPanel();
  @override
  State<_MusicPanel> createState() => _MusicPanelState();
}

class _MusicPanelState extends State<_MusicPanel> {
  bool _on = false;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _check();
    _poll = Timer.periodic(const Duration(seconds: 2), (_) => _check());
  }

  Future<void> _check() async {
    final on = await Music.playing();
    if (mounted && on != _on) setState(() => _on = on);
  }

  Future<void> _press(String k) async {
    HapticFeedback.selectionClick();
    if (k == 'toggle') setState(() => _on = !_on);
    await Music.key(k);
    await Future<void>.delayed(const Duration(milliseconds: 400));
    _check();
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = context.c;
    final set = s.musicApp.isNotEmpty;
    Widget small(IconData i, String tip, String k) => IconButton(
      tooltip: tip,
      iconSize: 34,
      onPressed: () => _press(k),
      icon: Icon(i, color: c.ink),
    );
    return Column(
      children: [
        Text(_on ? 'Playing' : 'Paused', style: T.body(c.muted)),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            small(Icons.skip_previous_rounded, 'Previous', 'prev'),
            const SizedBox(width: 18),
            Semantics(
              button: true,
              label: _on ? 'Pause' : 'Play',
              excludeSemantics: true,
              child: GestureDetector(
                onTap: () => _press('toggle'),
                child: AnimatedContainer(
                  duration: M.base,
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    color: lime,
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: lime.withValues(alpha: 0.4), blurRadius: 18)],
                  ),
                  child: Icon(_on ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 42, color: onLime),
                ),
              ),
            ),
            const SizedBox(width: 18),
            small(Icons.skip_next_rounded, 'Next', 'next'),
          ],
        ),
        const SizedBox(height: 20),
        AppButton(
          set ? 'Open ${s.musicLabel}' : 'Choose your music app',
          icon: Icons.open_in_new_rounded,
          lead: true,
          expand: true,
          onTap: () async {
            if (!set) return pickApp(context, music: true);
            if (!await WatchButton.open(s.musicApp) && context.mounted) pickApp(context, music: true);
          },
        ),
        if (set)
          TextButton(
            onPressed: () => pickApp(context, music: true),
            child: Text('Change music app', style: T.title(c.muted, size: 14)),
          ),
      ],
    );
  }
}
