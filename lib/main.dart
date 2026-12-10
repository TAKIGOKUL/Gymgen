import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'features/auth/auth.dart';
import 'features/launch.dart';
import 'features/shell.dart';
import 'models/models.dart';
import 'services/push.dart';
import 'state/app_state.dart';
import 'theme/app_theme.dart';
import 'widgets/common.dart';
import 'widgets/surface.dart';

/// Off by default. Turn on with --dart-define=DEMO=true.
const demoBuild = bool.fromEnvironment('DEMO');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  final state = AppState(demo: demoBuild, prefs: prefs);
  Grain.warm();
  runApp(GymGenApp(state));
  Taps.record = state.used;
  Push.start(state);
}

class GymGenApp extends StatelessWidget {
  final AppState state;
  const GymGenApp(this.state, {super.key});

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider.value(
    value: state,
    child: Builder(
      builder: (context) {
        final (mode, signedIn, splash) = context.select(
          (AppState s) => (s.themeMode, s.signedIn, !s.splashDone && s.signedIn && (s.role == Role.owner || s.me.approved)),
        );
        final zoom = context.select((AppState s) => s.zoom);
        return MaterialApp(
          title: 'GymGen',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: mode,
          builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: Theme.of(context).brightness == Brightness.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
            child: AppZoom(zoom: zoom, child: child!),
          ),
          // Home is built under the opening screen, so when the rings finish
          // it is already there and simply fades through.
          home: !signedIn
              ? const WelcomeScreen()
              : Stack(
                  children: [
                    const Shell(),
                    if (splash) Positioned.fill(child: LaunchOverlay(onDone: context.read<AppState>().finishSplash)),
                  ],
                ),
        );
      },
    ),
  );
}
