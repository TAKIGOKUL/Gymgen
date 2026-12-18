import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymgen/data/onboarding_fields.dart';
import 'package:gymgen/features/auth/gym_setup.dart';
import 'package:gymgen/state/app_state.dart';
import 'package:gymgen/state/gym_draft.dart';
import 'package:gymgen/theme/app_theme.dart';
import 'package:gymgen/widgets/photo.dart';
import 'package:provider/provider.dart';

void main() {
  test('a gym registered on this phone signs its owner in before it syncs', () async {
    final d = GymDraft()
      ..setText(F.gymName, 'Iron Den')
      ..setText(F.ownerName, 'Asha')
      ..setText(F.ownerPhone, '9876543210')
      ..addPlan('Monthly', 1200);
    final s = AppState(demo: true);
    s.createGym(d.toProfile(DateTime(2026)), d.planMap);
    s.signOut();
    expect(await s.signInCloud('98765 43210'), isNull);
    expect(await s.signInCloud('9123456789'), isNotNull);
  });

  Future<void> pumpSetup(WidgetTester t, AppState s, {double keyboard = 0, Size size = const Size(390, 844)}) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    t.view.viewInsets = FakeViewPadding(bottom: keyboard);
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ChangeNotifierProvider.value(
        value: s,
        child: MaterialApp(theme: buildTheme(Brightness.light), home: const GymSetupScreen()),
      ),
    );
    await t.pump();
  }

  testWidgets('landscape phone has no overflow, with and without keyboard', (t) async {
    final s = AppState(demo: true);
    await pumpSetup(t, s, size: const Size(844, 390));
    expect(t.takeException(), isNull);
    expect(find.text('Next'), findsOneWidget);
    for (final kb in [0.0, 150.0, 220.0, 260.0]) {
      for (final h in [300.0, 340.0, 380.0, 420.0]) {
        await pumpSetup(t, AppState(demo: true), size: Size(1002, h), keyboard: kb);
        expect(t.takeException(), isNull, reason: 'h=$h keyboard=$kb');
      }
    }
  });

  testWidgets('Save draft & exit button; one topic per screen on Step 1', (t) async {
    final s = AppState(demo: true);
    await pumpSetup(t, s);
    expect(find.text('Save draft & exit'), findsOneWidget);
    expect(find.text('Owner name *'), findsNothing);
    expect(find.text('Partner name'), findsNothing);
  });

  testWidgets('ProofUploadCard supports camera/file picker, filename preview, remove, and inline retry', (t) async {
    var kind = '';
    var path = '';
    var shouldFail = true;
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (ctx, set) => SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: ProofUploadCard(
                proofKind: kind,
                proofPath: path,
                onKindChanged: (k) => set(() => kind = k),
                onPathChanged: (p) => set(() => path = p),
                onPick: (src) async {
                  if (shouldFail) return (path: null, error: 'Picker failed');
                  return (path: '/tmp/gst_license.pdf', error: null);
                },
              ),
            ),
          ),
        ),
      ),
    );

    await t.tap(find.text('GST / Shop license'));
    await t.pump();
    await t.tap(find.text('Choose image / PDF'));
    await t.pumpAndSettle();

    expect(find.text('Picker failed'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    shouldFail = false;
    await t.tap(find.text('Retry'));
    await t.pumpAndSettle();

    expect(find.text('gst_license.pdf'), findsOneWidget);
    expect(find.text('GST / Shop license · Ready'), findsOneWidget);

    await t.tap(find.byTooltip('Remove'));
    await t.pumpAndSettle();
    expect(find.text('Take photo'), findsOneWidget);
  });
}
