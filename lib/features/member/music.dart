import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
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

/// A round music button for Train and its workout pages. Tap goes straight
/// into the member's music app; press and hold pauses or resumes the music.
class MusicButton extends StatelessWidget {
  const MusicButton({super.key});

  /// Sends the key at once; the note only says which way it went after.
  static void _toggle(BuildContext context) {
    HapticFeedback.mediumImpact();
    final s = context.read<AppState>();
    Music.key('toggle');
    Future<void>.delayed(const Duration(milliseconds: 350), () async => s.say(await Music.playing() ? 'Music playing' : 'Music paused'));
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final set = s.musicApp.isNotEmpty;
    Future<void> open() async {
      if (!set) return pickApp(context, music: true);
      if (!await WatchButton.open(s.musicApp) && context.mounted) {
        s.say('${s.musicLabel} is not on this phone any more');
        pickApp(context, music: true);
      }
    }

    return Padding(
      padding: const EdgeInsets.only(left: 8, right: 12),
      child: Semantics(
        button: true,
        label: set ? 'Open ${s.musicLabel}. Hold to pause or play' : 'Choose your music app. Hold to pause or play',
        excludeSemantics: true,
        child: RawGestureDetector(
          gestures: {
            // A shorter hold than the usual half second, so pause feels instant.
            LongPressGestureRecognizer: GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
              () => LongPressGestureRecognizer(duration: const Duration(milliseconds: 300)),
              (g) => g.onLongPress = () => _toggle(context),
            ),
            TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(TapGestureRecognizer.new, (g) => g.onTap = open),
          },
          child: Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: limeGradient,
              boxShadow: [BoxShadow(color: lime.withValues(alpha: 0.35), blurRadius: 12, offset: const Offset(0, 3))],
            ),
            child: const Icon(Icons.music_note_rounded, color: onLime, size: 24),
          ),
        ),
      ),
    );
  }
}
