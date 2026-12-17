import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymgen/data/onboarding_fields.dart';
import 'package:gymgen/features/auth/gym_setup.dart';
import 'package:gymgen/state/app_state.dart';
import 'package:gymgen/state/gym_draft.dart';
import 'package:gymgen/theme/app_theme.dart';
import 'package:gymgen/widgets/form_fields.dart';
import 'package:gymgen/widgets/photo.dart';
import 'package:gymgen/widgets/walkthrough.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('draft validates steps and creates a gym with no seeded people', () {
    final d = GymDraft();
    expect(d.stepValid(onboardingSteps.first), isFalse);
    d
      ..setText(F.gymName, 'Iron Den')
      ..setText(F.ownerName, 'Asha')
      ..setText(F.ownerPhone, '9876543210')
      ..addPlan('Monthly', 1200);
    final s = AppState(demo: true);
    expect(s.gyms, isEmpty);
    final g = s.createGym(d.toProfile(DateTime(2026)), d.planMap);
    expect(g, isNotNull);
    expect(s.gyms.single.name, 'Iron Den');
    expect(s.createGym(d.toProfile(DateTime(2026)), d.planMap), isNull, reason: 'phone already used');
  });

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

  testWidgets('mandatory fields use asterisk, no optional tag, next stays visible above keyboard', (t) async {
    final s = AppState(demo: true);
    await pumpSetup(t, s, keyboard: 320);

    expect(find.text('Step 1 of 8'), findsOneWidget);
    expect(find.text('Gym name *'), findsOneWidget);
    expect(find.text('Area / town *'), findsOneWidget);
    expect(find.textContaining('(optional)'), findsNothing);

    final nextRect = t.getRect(find.text('Next'));
    expect(nextRect.bottom, lessThanOrEqualTo(844 - 320), reason: 'Next button stays above keyboard');
  });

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

  testWidgets('dotted curve navigation jumps between cleared steps and blocks locked ones', (t) async {
    final s = AppState(demo: true);
    await pumpSetup(t, s);

    // Locked step 2 cannot be jumped to before step 1 is valid.
    await t.tap(find.bySemanticsLabel('Step 2: Owner contact'));
    await t.pump();
    expect(find.text('Gym name & area'), findsWidgets);

    // Fill required fields on step 1.
    await t.enterText(find.widgetWithText(TextField, 'Gym name *'), 'Iron Den');
    await t.enterText(find.widgetWithText(TextField, 'Area / town *'), 'Kakkanad');
    await t.tap(find.text('Next'));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextField, 'Owner name *'), 'Asha');
    await t.enterText(find.widgetWithText(TextField, 'Owner phone *'), '9876543210');
    await t.enterText(find.widgetWithText(TextField, 'Email *'), 'asha@iron.in');
    await t.tap(find.text('Next'));
    await t.pumpAndSettle();
    expect(find.text('Partner & links'), findsWidgets);

    // Jump back to step 1 via the dotted curve node and verify edits remain.
    await t.tap(find.bySemanticsLabel('Step 1: Gym name & area'));
    await t.pumpAndSettle();
    expect(find.text('Iron Den'), findsOneWidget);
  });

  testWidgets('weekdays show open/closed, equipment & facilities categorized, plan & features auto-saved, merged subscription', (t) async {
    final d = GymDraft()
      ..setText(F.gymName, 'Iron Den')
      ..setText(F.area, 'Kakkanad')
      ..setText(F.ownerName, 'Asha')
      ..setText(F.ownerPhone, '9876543210')
      ..setText(F.email, 'asha@iron.in')
      ..setPicks(F.proofKind, ['Electricity bill (last month)'])
      ..setText(F.proof, '/tmp/bill.jpg')
      ..setText(F.opens, '6:00 AM')
      ..setText(F.closes, '10:00 PM');

    // Render Walkthrough directly with shared draft to test later steps.
    var finished = false;
    var paid = false;
    await t.pumpWidget(
      ChangeNotifierProvider.value(
        value: AppState(demo: true),
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          home: StatefulBuilder(
            builder: (ctx, setState) => Walkthrough(
              listen: d,
              onLeaveStep: (_) => d.commitPendingPlan(),
              onDone: () async => finished = true,
              steps: [
                for (final st in onboardingSteps)
                  WalkStep(
                    st.title,
                    st.blurb,
                    (c) => Column(children: [for (final f in st.fields) FieldInput(f, d, showErrors: walkTried(c))]),
                    valid: () => d.stepValid(st),
                  ),
                WalkStep(
                  'GymGen subscription',
                  'Pick your plan.',
                  (c) => Column(
                    children: [
                      Text('Starter ₹499/mo'),
                      ElevatedButton(onPressed: () => setState(() => paid = true), child: const Text('Pay ₹499')),
                    ],
                  ),
                  valid: () => paid,
                  next: 'Create my gym',
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await t.pump();

    // Jump to Schedule & profile (step 2) via dotted curve.
    await t.tap(find.bySemanticsLabel('Step 4: Timings'));
    await t.pumpAndSettle();
    expect(find.text('Open'), findsNWidgets(7));
    await t.tap(find.text('Mon–Sat'));
    await t.pump();
    expect(find.text('Open'), findsNWidgets(6));
    expect(find.text('Closed'), findsOneWidget);

    // Categorized Machines & Facilities on the next step.
    await t.tap(find.text('Next'));
    await t.pumpAndSettle();
    expect(find.text('Cardio'), findsOneWidget);
    expect(find.text('Free weights'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Training & classes'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Training & classes'), findsOneWidget);

    // Next -> Membership plans (step 6).
    await t.tap(find.text('Next'));
    await t.pumpAndSettle();
    expect(find.textContaining('(optional)'), findsNothing);

    await t.enterText(find.widgetWithText(TextField, 'Plan name *'), 'Quarterly');
    await t.enterText(find.widgetWithText(TextField, 'Fee ₹ *'), '3600');
    await t.enterText(find.widgetWithText(TextField, "What's included (one per line)"), 'Locker\nSteam');
    await t.pump();
    await t.ensureVisible(find.text('Save plan'));
    await t.tap(find.text('Save plan'));
    await t.pump();
    await t.tap(find.text('Next'));
    await t.pumpAndSettle();
    expect(find.text('Join fee'), findsOneWidget);
    await t.tap(find.text('Next'));
    await t.pumpAndSettle();

    // Step 8 is GymGen subscription.
    expect(find.text('GymGen subscription'), findsWidgets);
    expect(d.plans, [('Quarterly', 3600, 'Locker\nSteam')]);

    // Jump back to Plans, join fee & UPI and confirm the saved plan + features stayed visible.
    await t.tap(find.bySemanticsLabel('Step 6: Membership plans'));
    await t.pumpAndSettle();
    expect(find.text('Quarterly'), findsWidgets);
    expect(find.text('• Locker'), findsOneWidget);
    expect(find.text('• Steam'), findsOneWidget);

    // Jump back to GymGen subscription and finish.
    await t.tap(find.bySemanticsLabel('Step 8: GymGen subscription'));
    await t.pumpAndSettle();
    await t.tap(find.text('Pay ₹499'));
    await t.pump();
    await t.tap(find.text('Create my gym'));
    await t.pumpAndSettle();
    expect(finished, isTrue);
  });

  testWidgets('Save draft & exit button; one topic per screen on Step 1', (t) async {
    final s = AppState(demo: true);
    await pumpSetup(t, s);
    expect(find.text('Save draft & exit'), findsOneWidget);
    expect(find.text('Owner name *'), findsNothing);
    expect(find.text('Partner name'), findsNothing);
  });

  testWidgets("8-step GymSetupScreen: split-shift, presets, Save plan, Verify later & You're live hand-off", (t) async {
    final pre = GymDraft()
      ..setText(F.gymName, 'Iron Core')
      ..setText(F.area, 'Kakkanad')
      ..setText(F.ownerName, 'Meera')
      ..setText(F.ownerPhone, '9876501234')
      ..setText(F.email, 'meera@ironcore.in')
      ..setText(F.opens, '5:30 AM')
      ..setText(F.closes, '10:00 PM');
    SharedPreferences.setMockInitialValues({'gym_setup_draft_v1': pre.toJson()});
    final s = AppState(demo: true, prefs: await SharedPreferences.getInstance());
    await pumpSetup(t, s);

    expect(find.text('Step 1 of 8'), findsOneWidget);

    // Steps 1-3 prefilled/optional -> Step 4 (Timings)
    await t.tap(find.text('Next'));
    await t.pumpAndSettle();
    await t.tap(find.text('Next'));
    await t.pumpAndSettle();
    await t.tap(find.text('Next'));
    await t.pumpAndSettle();
    expect(find.text('Step 4 of 8'), findsOneWidget);
    expect(find.text('+ Add second slot (split shift)'), findsOneWidget);
    expect(find.text('Different hours for weekends / holidays'), findsOneWidget);
    await t.tap(find.text('Next'));
    await t.pumpAndSettle();
    expect(find.text('Step 5 of 8'), findsOneWidget);
    expect(find.text('Basic Strength'), findsOneWidget);
    await t.ensureVisible(find.text('Basic Strength'));
    await t.tap(find.text('Basic Strength'));
    await t.pumpAndSettle();
    await t.tap(find.text('Next'));
    await t.pumpAndSettle();

    // Step 6: Membership plans
    expect(find.text('Step 6 of 8'), findsOneWidget);
    await t.enterText(find.widgetWithText(TextField, 'Plan name *'), 'Monthly');
    await t.enterText(find.widgetWithText(TextField, 'Fee ₹ *'), '1500');
    await t.pump();
    await t.ensureVisible(find.text('Save plan'));
    await t.tap(find.text('Save plan'));
    await t.pumpAndSettle();
    await t.tap(find.text('Next'));
    await t.pumpAndSettle();
    expect(find.text('Step 7 of 8'), findsOneWidget);
    await t.ensureVisible(find.widgetWithText(TextField, 'UPI ID for fees'));
    await t.enterText(find.widgetWithText(TextField, 'UPI ID for fees'), 'ironcore@okaxis');
    await t.pump();
    await t.tap(find.text('Next'));
    await t.pumpAndSettle();

    // Step 4: Review, verify & launch (Verify later allowed without blocking!)
    expect(find.text('Step 8 of 8'), findsOneWidget);
    expect(find.text('Verify later'), findsOneWidget);
    expect(find.textContaining('24–48 hours'), findsOneWidget);
    expect(find.textContaining('solely for verification'), findsOneWidget);
    expect(find.text('Starter Trial'), findsOneWidget);
    await t.tap(find.text('Create my gym'));
    await t.pumpAndSettle();

    expect(find.text("You're live!"), findsOneWidget);
    expect(find.text('Pending verification'), findsOneWidget);
    expect(find.text('Member join QR'), findsOneWidget);
    expect(find.text('Go to Owner Dashboard'), findsOneWidget);
    expect(s.gym.verified, isFalse);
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
