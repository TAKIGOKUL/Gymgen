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

/// Every build keeps its data in the cloud. There is no demo or offline-only
/// build: without API_URL the app stops at a notice instead of saving locally.
const cloudUrl = String.fromEnvironment('API_URL');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (cloudUrl.isEmpty) {
    runApp(const _NoCloud());
    return;
  }
  final prefs = await SharedPreferences.getInstance();
  final state = AppState(demo: false, prefs: prefs);
  Grain.warm();
  runApp(GymGenApp(state));
  Taps.record = state.used;
  Push.start(state);
  state.refreshCloud();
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
            child: OrientationGate(child: AppZoom(zoom: zoom, child: child!)),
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

class _NoCloud extends StatelessWidget {
  const _NoCloud();

  @override
  Widget build(BuildContext context) => const MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Scaffold(
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Text('This build has no cloud server, so it cannot save anything.\nRebuild with --dart-define=API_URL=…', textAlign: TextAlign.center),
        ),
      ),
    ),
  );
}


/// Phones stay portrait; tablets and unfolded foldables may rotate.
/// Re-checked whenever the screen changes size, e.g. folding or unfolding.
class OrientationGate extends StatefulWidget {
  final Widget child;
  const OrientationGate({super.key, required this.child});
  @override
  State<OrientationGate> createState() => _OrientationGateState();
}

class _OrientationGateState extends State<OrientationGate> {
  bool? _large;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 600dp on the shorter side is the usual tablet line; folded phones fall below it.
    final large = MediaQuery.sizeOf(context).shortestSide >= 600;
    if (large == _large) return;
    _large = large;
    SystemChrome.setPreferredOrientations(large ? const [] : const [DeviceOrientation.portraitUp]);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
