import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymgen/data/onboarding_fields.dart';
import 'package:gymgen/features/auth/gym_setup.dart';
import 'package:gymgen/state/app_state.dart';
import 'package:gymgen/state/gym_draft.dart';
import 'package:gymgen/theme/app_theme.dart';
import 'package:gymgen/widgets/form_fields.dart';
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

  Future<void> pumpSetup(WidgetTester t, AppState s, {double keyboard = 0}) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    t.view.viewInsets = FakeViewPadding(bottom: keyboard);
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ChangeNotifierProvider.value(
        value: s,
        child: MaterialApp(
          theme: buildTheme(Brightness.light),
          home: const GymSetupScreen(),
        ),
      ),
    );
    await t.pump();
  }

  testWidgets('mandatory fields use asterisk, no optional tag, next stays visible above keyboard', (t) async {
    final s = AppState(demo: true);
    await pumpSetup(t, s, keyboard: 320);

    expect(find.text('Gym name *'), findsOneWidget);
    expect(find.text('Area / town *'), findsOneWidget);
    expect(find.text('Profile photo'), findsOneWidget);
    expect(find.textContaining('(optional)'), findsNothing);

    final nextRect = t.getRect(find.text('Next'));
    expect(nextRect.bottom, lessThanOrEqualTo(844 - 320), reason: 'Next button stays above keyboard');
  });

  testWidgets('dotted curve navigation jumps between cleared steps and blocks locked ones', (t) async {
    final s = AppState(demo: true);
    await pumpSetup(t, s);

    // Locked step 2 cannot be jumped to before step 1 is valid.
    await t.tap(find.bySemanticsLabel('Step 2: Owner & partners'));
    await t.pump();
    expect(find.text('Your gym'), findsWidgets);

    // Fill required fields on step 1.
    await t.enterText(find.widgetWithText(TextField, 'Gym name *'), 'Iron Den');
    await t.enterText(find.widgetWithText(TextField, 'Area / town *'), 'Kakkanad');
    await t.tap(find.text('Next'));
    await t.pumpAndSettle();
    expect(find.text('Owner name *'), findsOneWidget);

    // Jump back to step 1 via the dotted curve node and verify edits remain.
    await t.tap(find.bySemanticsLabel('Step 1: Your gym'));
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

    // Jump to Timings (step 5) via dotted curve.
    await t.tap(find.bySemanticsLabel('Step 5: Timings'));
    await t.pumpAndSettle();
    expect(find.text('Open'), findsNWidgets(7));
    await t.tap(find.text('Mon–Sat'));
    await t.pump();
    expect(find.text('Open'), findsNWidgets(6));
    expect(find.text('Closed'), findsOneWidget);

    // Next -> Combined Gym profile (Machines + Facilities collapsed accordions).
    await t.tap(find.text('Next'));
    await t.pumpAndSettle();
    expect(find.text('Cardio'), findsOneWidget);
    expect(find.text('Free weights'), findsOneWidget);
    await t.scrollUntilVisible(find.text('Training & classes'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Training & classes'), findsOneWidget);

    // Next -> Membership plans: explicit Save plan button (no silent auto-commit).
    await t.tap(find.text('Next'));
    await t.pumpAndSettle();
    expect(find.text('Join fee'), findsOneWidget);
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

    // Step 8 is GymGen subscription.
    expect(find.text('GymGen subscription'), findsWidgets);
    expect(d.plans, [('Quarterly', 3600, 'Locker\nSteam')]);

    // Jump back to Membership plans and confirm the saved plan + features stayed visible.
    await t.tap(find.bySemanticsLabel('Step 7: Membership plans'));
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

  testWidgets('Save draft & exit button and collapsible optional fields on Owner & partners', (t) async {
    final s = AppState(demo: true);
    await pumpSetup(t, s);
    expect(find.text('Save draft & exit'), findsOneWidget);

    await t.enterText(find.widgetWithText(TextField, 'Gym name *'), 'Apex Barbell');
    await t.enterText(find.widgetWithText(TextField, 'Area / town *'), 'Edappally');
    await t.tap(find.text('Next'));
    await t.pumpAndSettle();

    // Optional Partner fields start collapsed under "Add more details".
    expect(find.text('Owner name *'), findsOneWidget);
    expect(find.text('Add more details'), findsOneWidget);
    expect(find.text('Partner name'), findsNothing);

    await t.tap(find.text('Add more details'));
    await t.pumpAndSettle();
    expect(find.text('Partner name'), findsOneWidget);
  });

  testWidgets("GymSetupScreen Steps 5-9: split-shift/overnight, bundle presets, explicit Save plan, and You're live hand-off", (t) async {
    final pre = GymDraft()
      ..setText(F.gymName, 'Iron Core')
      ..setText(F.area, 'Kakkanad')
      ..setText(F.ownerName, 'Meera')
      ..setText(F.ownerPhone, '9876501234')
      ..setText(F.email, 'meera@ironcore.in')
      ..toggle(F.proofKind, 'Property tax bill')
      ..setText(F.proof, 'bill.jpg')
      ..setText(F.opens, '5:30 AM')
      ..setText(F.closes, '10:00 PM');
    SharedPreferences.setMockInitialValues({'gym_setup_draft_v1': pre.toJson()});
    final s = AppState(demo: true, prefs: await SharedPreferences.getInstance());
    await pumpSetup(t, s);

    // Jump directly to Step 5: Timings (steps 1-4 are cleared via prefilled draft).
    await t.ensureVisible(find.bySemanticsLabel('Step 5: Timings'));
    await t.pumpAndSettle();
    await t.tap(find.bySemanticsLabel('Step 5: Timings'));
    await t.pumpAndSettle();
    expect(find.text('+ Add second slot (split shift)'), findsOneWidget);
    expect(find.text('Different hours for weekends / holidays'), findsOneWidget);
    await t.tap(find.text('Next'));
    await t.pumpAndSettle();

    // Step 6: Gym profile (starter bundles + collapsed accordions + optional Next)
    expect(find.text('Basic Strength'), findsOneWidget);
    await t.tap(find.text('Basic Strength'));
    await t.pumpAndSettle();
    await t.tap(find.text('Next'));
    await t.pumpAndSettle();

    // Step 7: Membership plans (explicit Save plan + UPI)
    await t.enterText(find.widgetWithText(TextField, 'Plan name *'), 'Monthly');
    await t.enterText(find.widgetWithText(TextField, 'Fee ₹ *'), '1500');
    await t.pump();
    await t.ensureVisible(find.text('Save plan'));
    await t.tap(find.text('Save plan'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.widgetWithText(TextField, 'UPI ID for fees'));
    await t.enterText(find.widgetWithText(TextField, 'UPI ID for fees'), 'ironcore@okaxis');
    await t.pump();
    await t.tap(find.text('Next'));
    await t.pumpAndSettle();

    // Step 8: GymGen subscription (Starter Trial ₹0 default -> Create my gym -> You're live!)
    expect(find.text('Starter Trial'), findsOneWidget);
    await t.tap(find.text('Create my gym'));
    await t.pumpAndSettle();

    expect(find.text("You're live!"), findsOneWidget);
    expect(find.text('Member join QR'), findsOneWidget);
    expect(find.text('Go to Owner Dashboard'), findsOneWidget);
  });
}
