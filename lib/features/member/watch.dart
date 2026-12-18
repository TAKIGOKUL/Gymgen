import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../state/app_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';

/// Opens the member's own watch or health app. GymGen reads nothing from it:
/// with hundreds of watch brands, the member simply picks the app they use.
class WatchButton extends StatelessWidget {
  const WatchButton({super.key});
  static const channel = MethodChannel('gymgen/apps');

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final set = s.watchApp.isNotEmpty;
    return GestureDetector(
      onLongPress: set ? () => pickWatchApp(context) : null,
      child: RoundIcon(
        Icons.watch_outlined,
        tip: set ? 'Open ${s.watchLabel}. Long press to change' : 'Choose your watch app',
        onTap: () async {
          if (!set) return pickWatchApp(context);
          final ok = await open(s.watchApp);
          if (!ok && context.mounted) {
            s.say('${s.watchLabel} is not on this phone any more');
            pickWatchApp(context);
          }
        },
      ),
    );
  }

  static DateTime? _opening;

  /// Opens [package]. Extra taps while another app is starting are ignored,
  /// so a slow launch never opens it twice.
  static Future<bool> open(String package) async {
    final now = DateTime.now();
    if (_opening != null && now.difference(_opening!) < const Duration(seconds: 2)) return true;
    _opening = now;
    HapticFeedback.selectionClick();
    try {
      return await channel.invokeMethod<bool>('open', package) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}

/// Watch and health apps are listed first, then everything else.
const _healthWords = [
  'health',
  'fit',
  'watch',
  'wear',
  'band',
  'sleep',
  'heart',
  'garmin',
  'amazfit',
  'zepp',
  'huawei',
  'noise',
  'boat',
  'fire-boltt',
  'firebolt',
  'galaxy',
  'oura',
  'whoop',
  'polar',
  'suunto',
  'coros',
  'strava',
  'withings',
];

const _musicWords = ['music', 'spotify', 'wynk', 'gaana', 'jiosaavn', 'saavn', 'youtube', 'amazon', 'player', 'audio', 'soundcloud', 'apple'];

bool _looksHealthy(String label, String package, {bool music = false}) {
  final t = '$label $package'.toLowerCase();
  return (music ? _musicWords : _healthWords).any(t.contains);
}

Future<void> pickWatchApp(BuildContext context) => pickApp(context);

/// Lists the phone's apps to pick the watch app, or the music app.
Future<void> pickApp(BuildContext context, {bool music = false}) async {
  List<(String, String, Uint8List?)> apps;
  try {
    final raw = await WatchButton.channel.invokeListMethod<Map>('list') ?? const [];
    apps = [for (final m in raw) (m['label'] as String, m['package'] as String, m['icon'] as Uint8List?)];
  } on Object {
    apps = const [];
  }
  if (!context.mounted) return;
  final s = context.read<AppState>();
  sheet(
    context,
    music ? 'Your music app' : 'Your watch app',
    (ctx) => _Picker(
      apps,
      music: music,
      onPick: (label, package) {
        music ? s.setMusicApp(package, label) : s.setWatchApp(package, label);
        Navigator.pop(ctx);
        s.say(music ? 'Music now opens $label. Hold to pause or play' : 'The watch button now opens $label');
        if (music) WatchButton.open(package);
      },
    ),
  );
}

class _Picker extends StatefulWidget {
  final List<(String, String, Uint8List?)> apps;
  final void Function(String label, String package) onPick;
  final bool music;
  const _Picker(this.apps, {required this.onPick, this.music = false});
  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  String _q = '';
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final s = context.watch<AppState>();
    final shown = widget.apps.where((a) => '${a.$1} ${a.$2}'.toLowerCase().contains(_q.toLowerCase())).toList();
    final top = shown.where((a) => _looksHealthy(a.$1, a.$2, music: widget.music)).toList();
    final rest = shown.where((a) => !_looksHealthy(a.$1, a.$2, music: widget.music)).toList();
    Widget row((String, String, Uint8List?) a) => Line(
      lead: ClipRSuperellipse(
        borderRadius: BorderRadius.circular(R.m),
        child: a.$3 == null ? IconTile(Icons.apps_rounded) : Image.memory(a.$3!, width: 40, height: 40, gaplessPlayback: true),
      ),
      title: a.$1,
      trail: (widget.music ? s.musicApp : s.watchApp) == a.$2 ? Icon(Icons.check_rounded, color: c.good) : null,
      onTap: () => widget.onPick(a.$1, a.$2),
    );
    final linked = widget.music ? s.musicApp.isNotEmpty : s.watchApp.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.music
              ? 'Pick the app you play music with. The music button opens it from now on'
              : 'Pick the app your watch or band uses. The watch button opens it from now on',
          style: T.body(c.muted, size: 13),
        ),
        if (linked) ...[
          const SizedBox(height: 10),
          AppButton(
            widget.music ? 'Reset ${s.musicLabel}' : 'Reset ${s.watchLabel}',
            small: true,
            kind: Btn.outline,
            icon: Icons.link_off_rounded,
            lead: true,
            onTap: () {
              widget.music ? s.clearMusicApp() : s.clearWatchApp();
              Navigator.pop(context);
            },
          ),
        ],
        const SizedBox(height: 12),
        if (widget.apps.isEmpty)
          Text('Could not list the apps on this phone', style: T.body(c.muted))
        else ...[
          TextField(
            decoration: const InputDecoration(hintText: 'Search apps', prefixIcon: Icon(Icons.search_rounded)),
            onChanged: (v) => setState(() => _q = v),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.5,
            child: ListView(
              children: [
                if (top.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text('Watch and health', style: T.label(c.muted)),
                  ),
                  for (final a in top) row(a),
                ],
                if (rest.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text('All apps', style: T.label(c.muted)),
                  ),
                  for (final a in rest) row(a),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}
