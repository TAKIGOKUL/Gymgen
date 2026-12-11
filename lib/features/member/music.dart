import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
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

/// A round music button for Train and its workout pages. Tap goes straight
/// into the member's music app; press and hold pauses or resumes the music.
class MusicButton extends StatelessWidget {
  const MusicButton({super.key});

  static Future<void> _toggle(BuildContext context) async {
    HapticFeedback.mediumImpact();
    final s = context.read<AppState>();
    final was = await Music.playing();
    await Music.key('toggle');
    s.say(was ? 'Music paused' : 'Music playing');
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final set = s.musicApp.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(left: 8, right: 12),
      child: GestureDetector(
        onLongPress: () => _toggle(context),
        child: RoundIcon(
          Icons.music_note_rounded,
          tip: set ? 'Open ${s.musicLabel}. Hold to pause or play' : 'Choose your music app. Hold to pause or play',
          onTap: () async {
            if (!set) return pickApp(context, music: true);
            if (!await WatchButton.open(s.musicApp) && context.mounted) {
              s.say('${s.musicLabel} is not on this phone any more');
              pickApp(context, music: true);
            }
          },
        ),
      ),
    );
  }
}
