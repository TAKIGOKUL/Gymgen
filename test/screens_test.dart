import 'support/seed.dart';

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:gymgen/main.dart';
import 'package:gymgen/models/models.dart';
import 'package:gymgen/state/app_state.dart';
import 'package:gymgen/features/auth/auth.dart';
import 'package:gymgen/features/launch.dart';
import 'package:gymgen/features/member/instants.dart';
import 'package:gymgen/features/member/shop.dart';
import 'package:gymgen/features/member/today.dart';
import 'package:gymgen/features/trainer/trainer.dart';
import 'package:gymgen/features/member/you.dart';
import 'package:gymgen/features/member/crew.dart';
import 'package:gymgen/features/member/notifications.dart';
import 'package:gymgen/features/member/train.dart';
import 'package:gymgen/features/member/music.dart';
import 'package:gymgen/features/owner/desk.dart';
import 'package:gymgen/data/catalog.dart';
import 'package:gymgen/theme/app_theme.dart';
import 'package:gymgen/widgets/common.dart';
import 'package:gymgen/widgets/face.dart';
import 'package:gymgen/widgets/deck.dart';

/// Opens every tab for every role, at normal and large text, so a layout
/// overflow or a crash fails the run. `--update-goldens` writes pictures to
/// test/shots for review; they are not compared otherwise.
final _shots = autoUpdateGoldenFiles;

void main() {
  final now = DateTime(2026, 12, 3, 18);

  setUpAll(() async {
    Future<ByteData> read(String p) async => ByteData.view(File(p).readAsBytesSync().buffer);
    await (FontLoader('Archivo')..addFont(read('assets/fonts/Archivo.ttf'))).load();
    await (FontLoader('Yellowtail')..addFont(read('assets/fonts/Yellowtail.ttf'))).load();
    final root = Platform.environment['FLUTTER_ROOT'] ?? '${Platform.environment['HOME']}/development/flutter';
    await (FontLoader('MaterialIcons')..addFont(read('$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'))).load();
  });

  Future<AppState> open(
    WidgetTester t, {
    Role? role,
    double text = 1,
    ThemeMode mode = ThemeMode.light,
    String gym = 'iron',
    Size size = const Size(360, 800),
  }) async {
    t.view.physicalSize = size * 2;
    t.view.devicePixelRatio = 2;
    t.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    final s = AppState(demo: true, fixture: demoFixture, clock: () => now)..themeMode = mode;
    if (role != null) s.enter(role, gym: gym);
    s.splashDone = true;
    await t.pumpWidget(GymGenApp(s));
    await t.pump(const Duration(seconds: 1));
    return s;
  }

  Future<void> shot(WidgetTester t, String name) async {
    if (_shots) await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/$name.png'));
  }

  Finder lists() => find.byWidgetPredicate((w) => w is ListView && w.scrollDirection == Axis.vertical);
  Finder page() => lists().last;

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.pump(const Duration(milliseconds: 500));
    if (f.evaluate().isEmpty && lists().evaluate().isNotEmpty) {
      for (var k = 0; k < 20 && f.evaluate().isEmpty; k++) {
        await t.drag(page(), const Offset(0, -250));
        await t.pump(const Duration(milliseconds: 300));
      }
    }
    final r = t.getRect(f.first), hh = t.view.physicalSize.height / t.view.devicePixelRatio;
    if (r.top < 0 || r.bottom > hh) {
      await t.ensureVisible(f.first);
      await t.pump(const Duration(milliseconds: 500));
    }
    final y = t.getCenter(f.first).dy, h = t.view.physicalSize.height / t.view.devicePixelRatio;
    if (y > h - 130 && lists().evaluate().isNotEmpty) {
      await t.drag(page(), const Offset(0, -160));
      await t.pump(const Duration(milliseconds: 500));
    }
    await t.tap(f.first);
    await t.pump();
    await t.pump(const Duration(milliseconds: 800));
  }

  testWidgets('welcome and join', (t) async {
    final s = await open(t);
    await shot(t, 'welcome');
    await tap(t, find.text('Create a new account'));
    expect(find.text('Gym member'), findsOneWidget);
    expect(find.text('Gym owner'), findsOneWidget);
    await tap(t, find.text('Gym member'));
    expect(find.text('Scan your gym\u2019s QR code'), findsOneWidget, reason: 'joining starts with the gym QR');
    await shot(t, 'join_scan');
    await t.tap(find.text('Type the code instead'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.enterText(find.byType(TextField, skipOffstage: false).last, 'NOPE99');
    await t.pump();
    expect(find.text('No gym uses this code'), findsOneWidget);
    await t.enterText(find.byType(TextField, skipOffstage: false).last, 'iron24');
    await t.pump();
    await t.tap(find.text('Continue'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Ironyard Fitness'), findsOneWidget);
    expect(find.text('Step 1 of 10 · Your gym'), findsOneWidget);
    await tap(t, find.text('Next'));
    expect(find.text('Step 2 of 10 · Your name'), findsOneWidget);
    await tap(t, find.text('Next'));
    expect(find.text('Enter your name'), findsWidgets);
    Future<void> fill(String label, String text) async {
      final f = find.widgetWithText(TextFormField, label);
      await t.scrollUntilVisible(f, 200, scrollable: find.byType(Scrollable).first);
      await t.pump(const Duration(milliseconds: 300));
      await t.enterText(f, text);
      await t.pump(const Duration(milliseconds: 400));
    }

    await fill('Your name', 'Asha K');
    await tap(t, find.text('Next'));
    await fill('Phone number', '9000012345');
    await tap(t, find.text('Next'));
    expect(find.text('Step 4 of 10 · Pick a plan'), findsOneWidget);
    await tap(t, find.text('Next'));
    await tap(t, find.text('Next'));

    expect(find.text('Step 6 of 10 · About you'), findsOneWidget);
    await fill('Age', '31');
    await fill('Height', '165');
    await fill('Weight', '620');
    expect(find.text('30 to 250'), findsOneWidget, reason: 'weight is checked as you type');
    await fill('Weight', '25');
    await t.pump();
    await fill('Weight', '62');
    await t.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('BMI 22.8'), findsOneWidget);
    await tap(t, find.text('Next'));
    await tap(t, find.text('Lose fat'));
    await shot(t, 'join');
    s.setTheme(ThemeMode.dark);
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 'join_dark');
    s.setTheme(ThemeMode.light);
    await t.pump(const Duration(milliseconds: 400));
    await tap(t, find.text('Next'));
    await tap(t, find.text('Advanced'));
    await tap(t, find.text('Next'));
    await tap(t, find.text('Diabetes'));
    await tap(t, find.text('Next'));

    expect(find.text('Step 10 of 10 · Photo & consent'), findsOneWidget);
    await tap(t, find.text('Send join request'));
    expect(find.text('A photo of your face is needed to join'), findsOneWidget);
    FaceCheck.fake = () async => '/nowhere/face.jpg';
    addTearDown(() => FaceCheck.fake = null);
    await t.tap(find.text('Your face photo'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Face photo checked'), findsOneWidget);
    await tap(t, find.text('Send join request'));
    expect(find.text('Why are you starting?'), findsOneWidget, reason: 'the promise comes while the gym decides');
    expect(s.askPermission, isFalse, reason: 'no permission box before a reason to say yes');
    await tap(t, find.text('Lose weight'));
    await shot(t, 'commit_why');
    await tap(t, find.text('Continue'));
    expect(find.text('3 days a week'), findsOneWidget);
    await shot(t, 'commit_promise');
    await tap(t, find.text('I\'m committed'));
    expect(find.text('I\'ll remind you on your gym days'), findsOneWidget);
    await tap(t, find.text('Remind me'));
    expect(s.remind, 'yes');
    expect(s.askPermission, isTrue, reason: 'now Android may ask');
    expect(s.me.why, {'Lose weight'});
    expect(find.text('Waiting for acceptance'), findsOneWidget);
    expect(find.text('You promised 3 days a week to lose weight.'), findsOneWidget);
    expect(s.me.photo, '/nowhere/face.jpg');
    // The owner signs in on their phone and accepts; then Asha signs back in.
    final me = s.me;
    s
      ..signOut()
      ..enter(Role.owner, gym: me.gymId)
      ..approve(me, true)
      ..signOut()
      ..signInDemo(me.phone);
    await t.pump();
    expect(find.byType(LaunchOverlay), findsOneWidget, reason: 'the opening screen comes first');
    await t.pump(const Duration(seconds: 6));
    expect(find.text('Asha'), findsWidgets);
    final asha = s.byPhone('9000012345')!;
    expect((asha.age, asha.aim), (31, 'Lean'));
    expect(asha.health, {'Diabetes'});
    await shot(t, 'newcomer');
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('streak headline never breaks inside a word on small screens', (t) async {
    await open(t, role: Role.member, text: 1.5, size: const Size(320, 640));
    final box = t.renderObject<RenderBox>(find.text('week\nstreak'));
    expect(box.size.height, lessThan(20 * 1.5 * 2), reason: 'two lines, not four');
    await t.pump(const Duration(seconds: 3));
  });

  for (final role in Role.values) {
    for (final (text, mode, size) in [(1.0, ThemeMode.light, const Size(360, 800)), (1.5, ThemeMode.dark, const Size(320, 640))]) {
      testWidgets('${role.name} tabs, text x$text', (t) async {
        final s = await open(t, role: role, text: text, mode: mode, size: size);
        for (var i = 0; i < (role == Role.owner ? 5 : 4); i++) {
          s.go(i);
          await t.pump();
          await t.pump(const Duration(seconds: 1));
          await shot(t, '${role.name}_${i}_${mode.name}');
          await t.drag(find.byType(ListView).first, const Offset(0, -600));
          await t.pump(const Duration(seconds: 1));
          await shot(t, '${role.name}_${i}_${mode.name}_b');
          await t.drag(find.byType(ListView).first, const Offset(0, -3000));
          await t.pump(const Duration(seconds: 1));
        }
      });
    }
  }

  testWidgets('opening screen: app and gym name over growing rings, home already underneath', (t) async {
    final s = await open(t, role: Role.member);
    s.splashDone = false;
    s.say('');
    await t.pump();
    await t.pump(const Duration(milliseconds: 1200));
    expect(find.text('GymGen'), findsOneWidget);
    expect(find.descendant(of: find.byType(LaunchOverlay), matching: find.text(s.gym.name)), findsOneWidget);
    expect(find.text('Gym buddies'), findsOneWidget, reason: 'home is built under the rings, so it fades straight through');
    await shot(t, 'splash_a');
    await t.pump(const Duration(milliseconds: 2400));
    await shot(t, 'splash_b');
    await t.pump(const Duration(seconds: 2));
    expect(s.splashDone, isTrue);
    expect(find.text('GymGen'), findsNothing);
  });

  testWidgets('home: rsvp icon, notifications swipe, friends, instants', (t) async {
    final s = await open(t, role: Role.member);
    await shot(t, 'home_streak');
    await t.drag(find.descendant(of: find.byType(Deck), matching: find.byType(PageView)), const Offset(-320, 0));
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 2));
    await shot(t, 'home_workout');
    await tap(t, find.bySemanticsLabel("I'm coming today"));
    expect(s.intentOf(s.me, now).$1, Going.coming);
    await t.drag(find.byType(ListView).first, const Offset(0, -500));
    await t.pump(const Duration(seconds: 1));
    await shot(t, 'home_people');
    await t.drag(find.byType(ListView).first, const Offset(0, 3000));
    await t.pump(const Duration(seconds: 1));
    await tap(t, find.byTooltip(RegExp('^Notifications')));
    await shot(t, 'notifications');
    final pinned = s.inbox.firstWhere((n) => n.pinned);
    await t.drag(find.text(pinned.title), const Offset(500, 0));
    await t.pump(const Duration(seconds: 1));
    expect(pinned.readBy, contains('me'), reason: 'swipe right marks read');
    await t.pump(const Duration(seconds: 1));
    await t.fling(find.text(pinned.title), const Offset(-400, 0), 1500);
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(pinned.archivedBy, contains('me'), reason: 'swipe left archives');
    await tap(t, find.byTooltip('Accept Leela'));
    expect(s.unread, 0, reason: 'all notifications handled');
    await tap(t, find.byType(BackButton));
    await tap(t, find.byTooltip('Find and manage buddies'));
    await t.enterText(find.byType(TextField), 'rohit');
    await t.pump(const Duration(milliseconds: 400));
    await tap(t, find.byTooltip('Add Rohit as a friend'));
    expect(s.askedThem(s.person('a7')), isTrue);
    await shot(t, 'mates');
    await tap(t, find.byType(BackButton));
    t.state<ScrollableState>(find.descendant(of: lists().first, matching: find.byType(Scrollable)).first).position.jumpTo(0);
    await t.pump(const Duration(seconds: 1));
    if (find.byType(StoryRow).evaluate().isEmpty) {
      await t.drag(lists().first, const Offset(0, 150));
      await t.pump();
      await t.pump(const Duration(seconds: 2));
    }
    expect(find.byType(StoryRow), findsOneWidget, reason: 'pulling past the threshold shows instants');
    expect(find.bySemanticsLabel(RegExp('^Pinned, from')), findsOneWidget, reason: "the gym's own post is pinned first");
    if (find.byType(InstantsScreen, skipOffstage: false).evaluate().isNotEmpty) {
      // Pulling again while they show opens the first group: the gym's pinned post.
      await t.pump(const Duration(milliseconds: 800));
      expect(find.text('New squat racks are in. Book a slot at the desk'), findsOneWidget);
      await tap(t, find.byTooltip('Close'));
      await t.pump(const Duration(seconds: 1));
    }
    await t.tap(find.bySemanticsLabel(RegExp('^Photos from')).first);
    await t.pump();
    await t.pump(const Duration(milliseconds: 800));
    await shot(t, 'instants');
    expect(find.text('Leg day survived'), findsOneWidget);
    await tap(t, find.byTooltip('Close'));
    await t.pump(const Duration(seconds: 1));
    expect(find.bySemanticsLabel(RegExp('^Photos from')), findsWidgets, reason: 'pulled-down stories stay while in view');
    await t.drag(find.byType(ListView).first, const Offset(0, -400));
    await t.pump(const Duration(seconds: 1));
    expect(find.bySemanticsLabel(RegExp('^Photos from')), findsNothing, reason: 'scrolling past the stories hides them');
    expect(find.byType(StoryStack), findsOneWidget);
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('pull for instants, pull again to open, swipe down to leave', (t) async {
    await open(t, role: Role.member);
    final list = find.byType(ListView).first;
    await t.drag(list, const Offset(0, 40));
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(StoryRow), findsNothing, reason: 'a short pull springs back');
    await t.drag(list, const Offset(0, 400));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(StoryRow), findsOneWidget);
    await t.drag(find.byType(ListView).first, const Offset(0, 500));
    await t.pump();
    await t.pump(const Duration(milliseconds: 100));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(InstantsScreen), findsOneWidget, reason: 'the second pull opens instants');
    await t.drag(find.byType(InstantsScreen), const Offset(0, 60));
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(InstantsScreen), findsOneWidget, reason: 'a small swipe springs back');
    await t.drag(find.byType(InstantsScreen), const Offset(0, 500));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(InstantsScreen), findsNothing);
  });

  testWidgets('app size scales the whole app and every tab still fits', (t) async {
    final s = await open(t, role: Role.member, size: const Size(360, 740));
    for (final z in AppState.zooms.values) {
      s.setZoom(z);
      for (var i = 0; i < 4; i++) {
        s.go(i);
        await t.pump();
        await t.pump(const Duration(seconds: 1));
      }
    }
    s.setZoom(1.12);
    await t.pump();
    expect(t.getSize(find.byType(Scaffold).first).width, closeTo(360 / 1.12, 0.5), reason: 'large lays out on a narrower logical screen');
    s.setGrain(false);
    await t.pump();
    expect(s.grain, isFalse);
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('you: plan, goal, settings', (t) async {
    final s = await open(t, role: Role.member);
    s.go(3);
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.bySemanticsLabel(RegExp('^Yearly')), findsNothing, reason: 'plans stay hidden until asked');
    // Old summary stats section below hero is removed; Badges sit directly below the carousel.
    // Badges moved into Settings > Linked apps.
    expect(find.text('Badges'), findsNothing);

    await t.ensureVisible(find.byType(ActivityCard));
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Heat map'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 'you_heat');
    expect(s.preferHeatmap, isTrue, reason: 'heatmap preference is remembered locally');
    await t.tap(find.text('Calendar'));
    await t.pump(const Duration(milliseconds: 400));
    expect(s.preferHeatmap, isFalse);

    await t.ensureVisible(find.textContaining('/week'));
    await t.pump();
    await tap(t, find.textContaining('/week'));
    await shot(t, 'goal');
    await tap(t, find.byTooltip('More days'));
    await t.tapAt(const Offset(10, 10));
    await t.pump(const Duration(seconds: 1));

    // Settings tree: profile name header, Membership -> Change plan, Theme, Privacy.
    await t.pump(const Duration(milliseconds: 300));
    await tap(t, find.byTooltip('Settings').first);
    await shot(t, 'settings');
    expect(find.text(s.me.name), findsOneWidget);
    expect(find.text('Profile photo'), findsNothing);
    expect(find.text('Delete account'), findsNothing, reason: 'moved inside Account');
    await tap(t, find.text('Membership'));
    expect(find.text('Pay'), findsOneWidget);
    expect(find.text('Payments and invoices'), findsOneWidget);
    await tap(t, find.text('Change plan'));
    await tap(t, find.bySemanticsLabel(RegExp('^Yearly')));
    expect(s.me.plan, 'Monthly', reason: 'picking a plan does not switch until confirmed');
    await t.ensureVisible(find.textContaining('Switch to Yearly'));
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Switch to Yearly'));
    await t.pumpAndSettle();
    expect(s.me.plan, 'Yearly');
    await shot(t, 'plans');
    await tap(t, find.byType(BackButton));

    await tap(t, find.bySemanticsLabel('Dark'));
    expect(s.themeMode, ThemeMode.dark);
    await tap(t, find.text('Privacy'));
    expect(find.text('Your gym sees'), findsOneWidget);
    await tap(t, find.byType(BackButton));
    await tap(t, find.byType(BackButton));
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('sign in with a phone number', (t) async {
    await open(t);
    await tap(t, find.text('Sign in with your phone'));
    await t.enterText(find.byType(TextFormField), '90000 10000');
    await t.pump();
    await shot(t, 'signin');
    // Real sign-in restores from the cloud; no server in tests, so it just must not crash.
    await tap(t, find.text('Sign in').last);
    await t.pump(const Duration(seconds: 6));
  });

  testWidgets('check in once, with celebration', (t) async {
    final s = await open(t, role: Role.member);
    await tap(t, find.text('Check in'));
    await shot(t, 'scan');
    await tap(t, find.text('Type the 6-digit code instead'));
    final code = s.deskShort();
    final boxes = find.byType(TextField);
    expect(boxes, findsNWidgets(6));
    for (var i = 0; i < 6; i++) {
      await t.enterText(boxes.at(i), code[i]);
    }
    await t.pump();
    await tap(t, find.text('Check in').last);
    expect(find.text('You turned up,'), findsOneWidget);
    await shot(t, 'checked');
    await tap(t, find.text('Done'));
    expect(find.text('Checked in today'), findsOneWidget);
    expect(s.visitedOn(s.me, now), isTrue);
  });

  testWidgets('a new badge is shared from You and cheered in the crew', (t) async {
    final s = await open(t, role: Role.member);
    s.me.visits
      ..clear()
      ..addAll([for (var i = 0; i < 9; i++) DateTime(2026, 11, 9 + i, 18)])
      ..add(DateTime(2026, 12, 3, 17));
    s.go(3);
    await t.pump(const Duration(seconds: 1));
    await t.scrollUntilVisible(find.text('New badge this week'), 300, scrollable: find.byType(Scrollable).first);
    await t.drag(find.byType(Scrollable).first, const Offset(0, 160));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('New badge this week'), findsOneWidget);
    await shot(t, 'milestone');
    await tap(t, find.text('Share with circles'));
    expect(find.text('New badge this week'), findsNothing, reason: 'offered once');
    s.go(0);
    await t.pump(const Duration(seconds: 1));
    await t.scrollUntilVisible(find.text('Evening crew'), 250, scrollable: find.byType(Scrollable).first);
    await tap(t, find.text('Evening crew'));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('You earned Turned up ×2'), findsOneWidget);
    await shot(t, 'crew_milestone');
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('crew chat from home: join a buddy, mention, chat', (t) async {
    final s = await open(t, role: Role.member);
    await t.scrollUntilVisible(find.text('Evening crew'), 250, scrollable: find.byType(Scrollable).first);
    await tap(t, find.text('Evening crew'));
    await shot(t, 'crew');
    expect(find.text('Tomorrow'), findsNothing);
    await tap(t, find.text('Evening crew').last);
    await shot(t, 'crew_members');
    await tap(t, find.text('Join'));
    expect(s.intentOf(s.me, now), (Going.coming, '6:30 PM'));
    await t.tapAt(const Offset(10, 10));
    await t.pump(const Duration(seconds: 1));
    await t.enterText(find.byType(TextField), 'See you @ne');
    await t.pump();
    await tap(t, find.text('@Neha'));
    await tap(t, find.byTooltip('Send'));
    expect(s.crews.first.chat.last.text, 'See you @Neha');
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('coming time is picked on scroll wheels, no keyboard', (t) async {
    final s = await open(t, role: Role.member);
    s.setIntent(s.today, Going.coming, '8:30 PM');
    await t.pump();
    await tap(t, find.text('8:30 PM'));
    expect(find.text('What time?'), findsOneWidget);
    expect(find.byType(ListWheelScrollView), findsNWidgets(3));
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Coming at 8:30 PM'), findsOneWidget);
    await shot(t, 'time_wheel');
    await t.drag(find.byType(ListWheelScrollView).first, const Offset(0, -48));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Coming at 9:30 PM'), findsOneWidget);
    await t.tap(find.text('Coming at 9:30 PM'));
    await t.pump(const Duration(seconds: 1));
    expect(s.intentOf(s.me, s.today), (Going.coming, '9:30 PM'));
    expect(s.lastTime, '9:30 PM');
    await t.pump(const Duration(seconds: 31));
  });

  testWidgets('workout player saves each set', (t) async {
    final s = await open(t, role: Role.member);
    final before = s.logs.length;
    s.go(1);
    await t.pump();
    await tap(t, find.textContaining('First week'));
    await shot(t, 'workout');
    await tap(t, find.text('Start workout'));
    await shot(t, 'player');
    await tap(t, find.text('Set done'));
    expect(s.logs.length, before + 1);
    await shot(t, 'rest');
    await tap(t, find.text('Skip rest'));
    expect(find.text('Set 2 of 4'), findsOneWidget);
  });

  testWidgets('shop to order', (t) async {
    final s = await open(t, role: Role.member);
    s.go(2);
    await t.pump();
    await tap(t, find.text('Training tee'));
    await shot(t, 'product');
    expect(find.byType(BagButton).hitTestable(), findsNothing, reason: 'no bag button while the bag is empty');
    await tap(t, find.text('Reserve at Front Desk'));
    await tap(t, find.byType(BackButton));
    await t.pump(const Duration(milliseconds: 400));
    await shot(t, 'shop_bag');
    await tap(t, find.byType(BagButton));
    await tap(t, find.textContaining('Place order'));
    expect(find.text('Ordered'), findsOneWidget);
    expect(s.myOrders.single.total, 799);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('shop: categories, deals, wishlist and search', (t) async {
    final s = await open(t, role: Role.member);
    s.go(2);
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await shot(t, 'shop_top');
    await tap(t, find.bySemanticsLabel('Gym wear'));
    expect(find.text('Crew socks, 3 pairs'), findsOneWidget, reason: 'a category opens all of its products');
    await tap(t, find.byTooltip('Save to wishlist').first);
    expect(s.wish, isNotEmpty);
    await shot(t, 'shop_open');
    await tap(t, find.byType(BackButton));
    expect(find.text('Super deals'), findsOneWidget);
    await tap(t, find.byTooltip('Wishlist'));
    expect(find.text('Nothing saved yet'), findsNothing);
    await tap(t, find.byType(BackButton));
    await t.enterText(find.byType(TextField), 'plateworks');
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Kettlebell 12 kg'), findsOneWidget);
    expect(find.text('Training tee'), findsNothing);
    await shot(t, 'shop_search');
    await tap(t, find.byTooltip('Clear search'));
    expect(find.text('Training tee'), findsOneWidget);
  });

  testWidgets('owner: person page, payment, broadcast, desk code', (t) async {
    final s = await open(t, role: Role.owner);
    s.go(1);
    await t.pump();
    await tap(t, find.text('Arun Das'));
    await shot(t, 'person');
    await tap(t, find.text('Record payment'));
    await tap(t, find.text('Got Cash'));
    expect(s.gymPayments.first.personId, 'a1');
    await tap(t, find.byType(BackButton));
    s.go(3);
    await t.pump();
    await t.enterText(find.byType(TextField).at(1), 'Holiday\nClosed on Friday');
    await t.pump();
    await tap(t, find.byIcon(Icons.arrow_upward_rounded));
    await tap(t, find.text('Send').last);
    expect(s.gymNews.any((n) => n.title == 'Holiday'), isTrue);
    s.go(0);
    await t.pump();
    expect(find.byType(StoryRow), findsNothing, reason: 'instants stay tucked until pulled');
    await tap(t, find.byTooltip('Front desk code'));
    await shot(t, 'desk_code');
    await tap(t, find.byTooltip('Close'));
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('trainer home: check in, clients today, message, notifications', (t) async {
    final s = await open(t, role: Role.trainer);
    expect(find.byType(StreakPanel), findsOneWidget, reason: 'their own check-in card is on top');
    expect(find.text('Arun Das'), findsOneWidget, reason: 'clients are on the home page');
    expect(find.byType(StoryRow), findsNothing, reason: 'instants stay tucked until pulled');
    await shot(t, 'trainer_home');
    s.go(1); await t.pump();
    await tap(t, find.byTooltip('Message all clients'));
    await tap(t, find.text('See you at the gym today'));
    await tap(t, find.text('Send'));
    final sent = s.news.last;
    expect(sent.audience, 'tr:${s.meId}', reason: 'by id, not by name');
    expect(s.reaches(sent.audience, s.person('a1')), isTrue);
    expect(s.reaches(sent.audience, s.person('a3')), isFalse, reason: 'not their client');
    await t.pump(const Duration(seconds: 3));
    await tap(t, find.byTooltip('Chat with Arun'));
    await t.enterText(find.byType(TextField, skipOffstage: false).last, 'Light day today');
    await t.pump();
    await t.tap(find.byTooltip('Send'));
    await t.pump(const Duration(milliseconds: 500));
    expect(s.crews.firstWhere((c) => c.id == 'dm:t1:a1').chat.last.text, 'Light day today');
    await t.tap(find.byType(BackButton));
    await t.pump(const Duration(seconds: 1));
    s.go(0); await t.pump();
    await tap(t, find.byType(BellButton));
    expect(find.text('Gym league'), findsNothing, reason: 'the league is on You, not in notifications');
    expect(find.text('Closed this Sunday'), findsOneWidget);
    await shot(t, 'trainer_notifications');
  });

  testWidgets('trainer sees what a client told them at sign-up', (t) async {
    final s = await open(t, role: Role.trainer);
    await tap(t, find.text('Arun Das'));
    expect(find.text('High cholesterol'), findsOneWidget);
    expect(find.text('Diabetes'), findsOneWidget);
    expect(find.text('170 cm'), findsOneWidget);
    expect(find.text('86 kg'), findsOneWidget);
    await shot(t, 'client_profile');
    expect(find.text('Intermediate'), findsNothing, reason: 'levels change through a dropdown, not one tap');
    final level = find.byType(DropdownButton<String>);
    await t.scrollUntilVisible(
      level,
      200,
      scrollable: find.descendant(of: find.byType(ClientPage), matching: find.byType(Scrollable)).first,
    );
    await t.tap(level);
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('Intermediate').last);
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(s.person('a1').level, 'Intermediate');
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('watch button asks once, then opens that app', (t) async {
    final calls = <MethodCall>[];
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('gymgen/apps'), (call) async {
      calls.add(call);
      return switch (call.method) {
        'list' => [
          {'label': 'Calculator', 'package': 'com.calc', 'icon': null},
          {'label': 'Band Health', 'package': 'com.band.health', 'icon': null},
        ],
        _ => true,
      };
    });
    final s = await open(t, role: Role.member);
    s.go(3);
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.byTooltip('Choose your watch app'));
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Watch and health'), findsOneWidget, reason: 'health apps are listed first');
    await shot(t, 'watch_pick');
    await t.tap(find.text('Band Health'));
    await t.pump(const Duration(seconds: 1));
    expect(s.watchApp, 'com.band.health');
    await t.tap(find.byTooltip('Open Band Health. Long press to change'));
    await t.pump(const Duration(milliseconds: 500));
    expect(calls.last.method, 'open');
    expect(calls.last.arguments, 'com.band.health');
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('owner: attendance by day, gym switch, people and money chips', (t) async {
    final s = await open(t, role: Role.owner);
    expect(find.text('Today'), findsOneWidget);
    expect(find.byType(StoryRow), findsNothing, reason: 'instants stay tucked until pulled');
    expect(find.byType(RushChart), findsOneWidget);
    expect(find.text('Say hello'), findsNothing, reason: 'only join requests on the desk');
    expect(find.text('Wants to join, 1'), findsOneWidget);
    expect(find.byType(BellButton), findsOneWidget, reason: 'owners get the same bell');
    await t.tap(find.byTooltip('Day before'));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Yesterday'), findsOneWidget);
    expect(find.textContaining('check-in'), findsWidgets);
    expect(find.byType(RushChart), findsOneWidget, reason: 'yesterday keeps full status card details');
    await shot(t, 'owner_yesterday');
    await t.tap(find.byTooltip('Day after'));
    await t.pump(const Duration(milliseconds: 300));
    // Swiping up tucks instants into StoryStack; tapping StoryStack restores them.
    await t.drag(find.byType(ListView).first, const Offset(0, -400));
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(StoryRow), findsNothing);
    expect(find.byType(StoryStack), findsOneWidget);
    await t.tap(find.byType(StoryStack));
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byType(StoryStack), findsNothing);
    expect(find.byType(StoryRow), findsOneWidget);
    await t.tap(find.text('Ironyard Fitness'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Your gyms'), findsOneWidget);
    await t.tap(find.text('Pulse House'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(s.gymId, 'pulse');
    s.enter(Role.owner, gym: 'iron');
    await t.pump(const Duration(seconds: 6));
    s.go(1);
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.textContaining('Trainers '));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Anita Rao'), findsOneWidget);
    expect(find.text('Arun Das'), findsNothing);
    expect(find.textContaining('Fee overdue '), findsNothing);
    await t.ensureVisible(find.textContaining('Present '));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.textContaining('Present '));
    await t.pump(const Duration(milliseconds: 300));
    for (final p in s.roster.where((p) => !s.inNow(p))) {
      expect(find.text(p.name), findsNothing);
    }
    s.go(2);
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.ensureVisible(find.text('Received').first);
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.text('Received').first);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('UPI'), findsWidgets);
    expect(find.byTooltip('Share invoice'), findsWidgets);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('owner adds a trainer from More, not from a person', (t) async {
    final s = await open(t, role: Role.owner);
    s.go(4);
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await tap(t, find.text('Trainers'));
    await t.tap(find.byTooltip('Add a trainer'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await shot(t, 'add_trainer');
    final maya = find.ancestor(of: find.text('Maya George'), matching: find.byType(Line));
    await t.scrollUntilVisible(maya, 200, scrollable: find.byType(Scrollable).last);
    await t.tap(find.descendant(of: maya, matching: find.text('Make trainer')));
    await t.pump(const Duration(seconds: 1));
    expect(s.person('a8').isTrainer, isTrue);
    await tap(t, find.text('Maya George'));
    expect(find.text('Trainer tag'), findsNothing, reason: 'no trainer switch on a person');
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('trainer and client chat; messages disappear after the chosen time', (t) async {
    final s = await open(t, role: Role.trainer);
    await tap(t, find.byTooltip('Chat with Dev'));
    expect(find.text('Messages disappear after 1 year'), findsOneWidget);
    await t.enterText(find.byType(TextField, skipOffstage: false).last, 'Slow down the lowering');
    await t.pump();
    await t.tap(find.byTooltip('Send'));
    await t.pump(const Duration(milliseconds: 500));
    final chat = s.crews.firstWhere((c) => c.id == 'dm:t1:me');
    expect(chat.chat.last.text, 'Slow down the lowering');
    await shot(t, 'trainer_chat');
    await t.tap(find.text('1 year'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('30 days'));
    await t.pump(const Duration(seconds: 1));
    expect(chat.keepDays, 30);
    expect(s.myCrews.any((c) => c.direct), isFalse, reason: 'private chats are not crews');
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('a tapped notification opens the page it is about', (t) async {
    final s = await open(t, role: Role.member);
    Future<void> tap(String payload) async {
      s.openNotification(payload);
      await t.pump();
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
    }

    await tap('tab:You|gd.small');
    expect(s.tab, 3);
    expect(s.nudgeStats['gd.small']!.opened, 1);
    await tap('chat:c2|');
    expect(find.byType(CrewPage), findsOneWidget);
    await tap('news|');
    expect(find.byType(CrewPage), findsNothing);
    expect(find.byType(NewsPage), findsOneWidget);
    expect(s.tab, 0);
    await tap('workout:${workouts.first.id}|');
    expect(find.byType(NewsPage), findsNothing);
    expect(find.byType(WorkoutPage), findsOneWidget);
    final o = await open(t, role: Role.owner);
    o.openNotification('tab:Desk|');
    o.go(2);
    o.openNotification('tab:Desk|');
    await t.pump();
    expect(o.tab, 0);
  });

  testWidgets('sign-in goes straight into the one opening screen, for every role', (t) async {
    WelcomeScreen.animate = true;
    addTearDown(() => WelcomeScreen.animate = false);
    final s = AppState(demo: true, fixture: demoFixture, clock: () => DateTime(2026, 12, 3, 18));
    await t.pumpWidget(GymGenApp(s));
    await t.pump(const Duration(seconds: 2));
    s.enter(Role.owner);
    await t.pump();
    expect(s.signedIn, isTrue, reason: 'no wait before the opening screen');
    await t.pump(const Duration(milliseconds: 1500));
    expect(find.text('GymGen'), findsOneWidget);
    expect(find.descendant(of: find.byType(LaunchOverlay), matching: find.text(s.gym.name)), findsOneWidget);
    await t.pump(const Duration(seconds: 4));
    expect(s.splashDone, isTrue);
    expect(find.text('GymGen'), findsNothing);
  });

  testWidgets('tapping during the opening screen skips ahead and never leaves it stuck', (t) async {
    final s = await open(t, role: Role.trainer);
    s.splashDone = false;
    s.say('');
    await t.pump();
    await t.pump(const Duration(milliseconds: 1500));
    for (var i = 0; i < 3; i++) {
      await t.tap(find.byType(LaunchOverlay));
      await t.pump(const Duration(milliseconds: 120));
    }
    await t.pump(const Duration(milliseconds: 900));
    expect(s.splashDone, isTrue, reason: 'a tap hurries the end, it does not freeze it');
    expect(find.byType(LaunchOverlay), findsNothing);
    await t.pump(const Duration(seconds: 2));
  });

  testWidgets('join gender conditions, custom condition, aim validation, trainer autocaps & hidden sections', (t) async {
    await open(t);
    await tap(t, find.text('Create a new account'));
    await tap(t, find.text('Gym member'));
    await tap(t, find.text('Type the code instead'));
    await t.enterText(find.widgetWithText(TextField, 'Gym code'), 'iron24');
    await t.pump();
    await tap(t, find.text('Continue'));

    Future<void> next() => tap(t, find.text('Next'));
    await next();
    await t.enterText(find.widgetWithText(TextFormField, 'Your name'), 'Riya M');
    await t.pump();
    await next();
    await t.enterText(find.widgetWithText(TextFormField, 'Phone number'), '9000088877');
    await t.pump();
    await next();
    await next();
    await next();
    expect(find.text('Step 6 of 10 · About you'), findsOneWidget);

    // Male removes Pregnancy; Female shows Pregnancy (health screen).
    await t.scrollUntilVisible(find.text('Male'), 200, scrollable: find.byType(Scrollable).first);
    await tap(t, find.text('Male'));
    await t.enterText(find.widgetWithText(TextFormField, 'Age'), '28');
    await t.enterText(find.widgetWithText(TextFormField, 'Height'), '160');
    await t.enterText(find.widgetWithText(TextFormField, 'Weight'), '55');
    await t.pump();
    await next();

    // Missing aim blocks advancing with explicit error.
    expect(find.text('Step 7 of 10 · Your aim'), findsOneWidget);
    await next();
    expect(find.text('Pick your aim to continue'), findsWidgets);
    await tap(t, find.text('Lose fat'));
    await next();
    await next();
    expect(find.text('Step 9 of 10 · Health'), findsOneWidget);
    expect(find.text('Pregnancy'), findsNothing);
    await tap(t, find.byType(BackButton));
    await tap(t, find.byType(BackButton));
    await tap(t, find.byType(BackButton));
    await tap(t, find.text('Female'));
    await next();
    await next();
    await next();
    expect(find.text('Pregnancy'), findsOneWidget);

    // Custom condition button.
    await t.scrollUntilVisible(find.text('+ Add custom'), 200, scrollable: find.byType(Scrollable).first);
    await tap(t, find.text('+ Add custom'));
    await t.enterText(find.widgetWithText(TextField, 'Condition'), 'Sciatica');
    await t.pump();
    await t.ensureVisible(find.text('Add'));
    await t.tap(find.text('Add'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 800));
    expect(find.widgetWithText(Choice, 'Sciatica'), findsOneWidget);

    // Back to the first screen keeps inputs; trainer mode drops aim, level and plan screens.
    for (var i = 0; i < 8; i++) {
      await tap(t, find.byType(BackButton));
    }
    expect(find.text('Step 1 of 10 · Your gym'), findsOneWidget);
    await tap(t, find.text('Joining as a trainer?'));
    await t.enterText(find.widgetWithText(TextFormField, 'Trainer code'), 'abc123');
    await t.pump();
    expect(find.text('ABC123'), findsOneWidget);
    expect(find.text('Step 1 of 7 · Your gym'), findsOneWidget);
  });

  testWidgets('owner more: trainer code copy/QR, custom referral, logout; settings delink & delete', (t) async {
    final s = await open(t, role: Role.owner);
    s.setWatchApp('com.band.health', 'Band Health');
    s.setMusicApp('com.spotify.music', 'Spotify');
    s.go(4);
    await t.pump();
    await t.pump(const Duration(seconds: 1));

    await t.scrollUntilVisible(find.text('Trainers'), 200, scrollable: find.byType(Scrollable).first);
    await tap(t, find.text('Trainers'));
    await t.pump(const Duration(seconds: 1));
    expect(find.byTooltip('Make trainer code'), findsOneWidget);
    s.resetTrainerCode();
    await t.pump();
    expect(find.byTooltip('Copy trainer code'), findsOneWidget);
    expect(find.byTooltip('Share trainer QR'), findsOneWidget);
    expect(find.byTooltip('Refresh trainer code'), findsOneWidget);
    await t.pageBack();
    await t.pump(const Duration(seconds: 1));

    await t.scrollUntilVisible(find.text('Payments and fees'), 200, scrollable: find.byType(Scrollable).first);
    await tap(t, find.text('Payments and fees'));
    await t.pump(const Duration(seconds: 1));
    await t.scrollUntilVisible(find.text('Custom'), 200, scrollable: find.byType(Scrollable).last);
    await tap(t, find.text('Custom'));
    await t.enterText(find.widgetWithText(TextField, 'Friend discount (%)'), '25');
    await t.pump();
    await t.ensureVisible(find.text('Save'));
    await t.tap(find.text('Save'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    expect(s.gym.referPct, 25);
    await t.pageBack();
    await t.pump(const Duration(seconds: 1));

    await t.scrollUntilVisible(find.text('Log out'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('Log out'), findsOneWidget);
    await tap(t, find.text('Log out'));
    expect(s.signedIn, isFalse);

    // Settings delink + delete account on member (folded inside Linked apps & Account).
    s.enter(Role.member, gym: 'iron');
    s.splashDone = true;
    await t.pump(const Duration(seconds: 1));
    s.go(3);
    await t.pump(const Duration(seconds: 1));
    await tap(t, find.byTooltip('Settings').first);
    await tap(t, find.text('Linked apps'));
    expect(find.text('Band Health'), findsOneWidget);
    await tap(t, find.text('Delink').first);
    expect(s.watchApp, isEmpty);
    await tap(t, find.byType(BackButton));
    await tap(t, find.text('Account'));
    expect(find.text('Delete account'), findsOneWidget);
    expect(find.text('Switch role'), findsNothing);
    expect(find.text('Reset demo'), findsNothing);

    // Tapping Delete account opens a confirmation dialog; Cancel preserves account, confirm deletes it.
    await tap(t, find.text('Delete account'));
    expect(find.text('Delete your account?'), findsOneWidget);
    await tap(t, find.text('Cancel'));
    expect(find.text('Delete your account?'), findsNothing);
    expect(s.signedIn, isTrue);

    await tap(t, find.text('Delete account').first);
    expect(find.text('Delete your account?'), findsOneWidget);
    await tap(t, find.text('Delete account').last);
    expect(s.signedIn, isFalse);
  });

  testWidgets('narrow 320x640 1.5x zoom check-in, custom plan per-month, and broadcast gym-switch safety', (t) async {
    // 1. CheckInScreen fits without overflow on 320x640 at 1.5x text scale when lapsed.
    final m = await open(t, role: Role.member, text: 1.5, size: const Size(320, 640));
    m.me.due = m.today.subtract(const Duration(days: 20));
    await tap(t, find.text('Check in').first);
    expect(find.text('Type the 6-digit code instead'), findsOneWidget);
    await tap(t, find.text('Type the 6-digit code instead'));
    final code = m.deskShort();
    final boxes = find.byType(TextField);
    for (var i = 0; i < 6; i++) {
      await t.enterText(boxes.at(i), code[i]);
    }
    await t.pump();
    await t.ensureVisible(find.text('Check in').last);
    await t.tap(find.text('Check in').last);
    await t.pump(const Duration(milliseconds: 500));
    expect(find.text('Pay now'), findsOneWidget);

    // 2. PlanPicker shows custom multi-month per-month rate (₹1,000/month).
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: Scaffold(
          body: PlanPicker(
            plans: const {'Monthly': 1500, 'Half-yearly': 6000},
            months: const {'Half-yearly': 6},
            value: 'Half-yearly',
            onChanged: (_) {},
          ),
        ),
      ),
    );
    await t.pump();
    expect(find.text('₹1,000/month'), findsOneWidget);

    // 3. BroadcastTab handles trainer selection followed by switching gyms without DropdownButton assertion.
    final o = await open(t, role: Role.owner);
    o.go(3);
    await t.pump(const Duration(seconds: 1));
    o.switchGym(o.gyms.last.id);
    await t.pump();
    o.go(3);
    await t.pump(const Duration(seconds: 1));
    expect(find.byIcon(Icons.arrow_upward_rounded), findsOneWidget);
  });

  testWidgets('trainer Clients tab replaces Crew and redesigns trainer home & client views', (t) async {
    final s = await open(t, role: Role.trainer);
    // Nav bar shows Clients instead of Crew for trainers.
    expect(find.text('Clients'), findsWidgets);
    expect(find.text('Crew'), findsNothing);

    // Home has redesigned ClientsToday card and trainer crew section; tapping card opens Clients tab.
    s.go(1);
    await t.pump();

    // Clients tab renders coaching hero card, filter chips, and roster cards.
    expect(find.text('THIS WEEK\u2019S COACHING'), findsOneWidget);
    expect(find.textContaining('Needs you '), findsOneWidget);
    expect(find.textContaining('In today '), findsOneWidget);
    expect(find.textContaining('On track '), findsOneWidget);

    await tap(t, find.textContaining('In today '));
    expect(find.textContaining('In today ·'), findsOneWidget);
    await tap(t, find.textContaining('All '));
    expect(find.textContaining('All clients ·'), findsOneWidget);

    // Single-client singular wording on ClientsToday ("client in today").
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.dark),
        home: ChangeNotifierProvider<AppState>.value(
          value: s,
          child: Scaffold(body: ClientsToday([s.clientsOf(s.meId!).first])),
        ),
      ),
    );
    await t.pump();
    expect(find.text('client in today'), findsOneWidget);
  });

  testWidgets('member home redesign: workout card, gym buddies & circles approval across light, dark, and zoom', (t) async {
    final s = await open(t, role: Role.member);
    // Swipe carousel to workout card and check structured stats + CTA + no old See all text.
    await t.drag(find.descendant(of: find.byType(Deck), matching: find.byType(PageView)), const Offset(-320, 0));
    await t.pump(const Duration(seconds: 1));
    expect(find.text("TODAY'S WORKOUT"), findsOneWidget);
    expect(find.text('Start workout'), findsOneWidget);
    expect(find.textContaining(' min'), findsWidgets);
    expect(find.textContaining(' moves'), findsWidgets);
    expect(find.text('Gym buddies'), findsOneWidget);
    expect(find.byTooltip('Find and manage buddies'), findsOneWidget);
    expect(find.textContaining('See all'), findsNothing);

    // Non-friend strangers are NOT selectable in New circle until accepted on Gym buddies page;
    // accepted friend Maya Rao (a8 in seed) IS selectable. Verify via both flow and picker.
    await t.scrollUntilVisible(find.text('Gym circles'), 250, scrollable: find.byType(Scrollable).first);
    expect(find.text('Gym circles'), findsOneWidget);
    await tap(t, find.text('New circle'));
    expect(find.text('Require approval to join'), findsOneWidget);
    // Arun Das has not accepted a buddy request yet, so cannot be selected.
    expect(find.text('Arun Das'), findsNothing);
    // Cancel sheet, accept incoming request from Leela on Gym buddies page, check messaging unlocks & picker shows her!
    await t.tapAt(const Offset(10, 10));
    await t.pump(const Duration(seconds: 1));
    await tap(t, find.byTooltip('Find and manage buddies'));
    // Unaccepted stranger Rohit cannot be messaged directly.
    await tap(t, find.text('Rohit').first);
    expect(find.text('Message Rohit'), findsNothing);
    await t.tapAt(const Offset(10, 10));
    await t.pump(const Duration(seconds: 1));
    // Accept Leela's friend request on People page -> unlocks messaging and buddies list selection!
    await tap(t, find.byTooltip('Accept Leela'));
    await tap(t, find.text('Leela'));
    expect(find.text('Message Leela'), findsOneWidget);
    await tap(t, find.text('Message Leela'));
    expect(find.text('Gym buddy'), findsOneWidget);
    await tap(t, find.byType(BackButton));
    await tap(t, find.byType(BackButton));

    // Now create circle inviting accepted friend Leela (a6).
    await t.scrollUntilVisible(find.text('Gym circles'), 250, scrollable: find.byType(Scrollable).first);
    await tap(t, find.text('New circle'));
    await t.enterText(find.widgetWithText(TextField, 'Circle name'), 'Peak circle');
    await tap(t, find.text('Leela Iyer'));
    await tap(t, find.text('Create & send invites'));

    final created = s.crews.firstWhere((c) => c.name == 'Peak circle');
    expect(created.members, ['me']);
    expect(created.invited, ['a6']);

    // Switch to invited buddy a6: pending request card shows on home until approved.
    s.meId = 'a6';
    s.say('');
    await t.pump(const Duration(seconds: 1));
    await t.scrollUntilVisible(find.text('Accept & join'), 250, scrollable: find.byType(Scrollable).first);
    expect(find.text('Request'), findsOneWidget);
    await tap(t, find.text('Accept & join'));
    expect(created.members, contains('a6'));
    expect(created.invited, isEmpty);

    // Check dark theme + narrow 320x640 at 1.5x zoom renders without overflow.
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: s,
        child: MaterialApp(
          theme: buildTheme(Brightness.dark),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.5)),
            child: child!,
          ),
          home: const Scaffold(body: TodayTab()),
        ),
      ),
    );
    await t.pump(const Duration(seconds: 1));
    expect(t.takeException(), isNull);
    await t.scrollUntilVisible(find.text('Gym circles'), 250, scrollable: find.byType(Scrollable).first);
    expect(t.takeException(), isNull);
  });

  testWidgets('music button: 75% disc spins clockwise with NCS visualizer while playing and taps to pause/resume', (t) async {
    var playing = false;
    Music.testState = () async => (playing: playing, volume: 0.8);
    addTearDown(() => Music.testState = null);

    final s = await open(t, role: Role.member);
    s.setMusicApp('com.spotify.music', 'Spotify');
    s.go(1);
    await t.pump();
    await t.pump();

    // No disappearing 3s hold hint; clear play/pause badge & >=48dp touch target.
    expect(find.text('Hold to play or pause'), findsNothing);
    final btnSize = t.getSize(find.byType(MusicButton));
    expect(btnSize.width, greaterThanOrEqualTo(48));
    expect(btnSize.height, greaterThanOrEqualTo(48));

    // 34.5dp disc stationary while paused.
    final disc = t.getSize(find.descendant(of: find.byType(MusicButton), matching: find.byType(RotationTransition)));
    expect(disc.width, closeTo(34.5, 0.1));
    expect(disc.height, closeTo(34.5, 0.1));
    expect(find.bySemanticsLabel(RegExp('Play or pause music.*Paused')), findsOneWidget);
    final rot0 = t.widget<RotationTransition>(find.descendant(of: find.byType(MusicButton), matching: find.byType(RotationTransition))).turns.value;
    expect(rot0, 0.0);

    // Start playing -> polling picks it up, spins clockwise, and mounts NCS radial visualizer.
    playing = true;
    await t.pump(const Duration(milliseconds: 700));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.bySemanticsLabel(RegExp('Play or pause music.*Playing')), findsOneWidget);
    final rot1 = t.widget<RotationTransition>(find.descendant(of: find.byType(MusicButton), matching: find.byType(RotationTransition))).turns.value;
    expect(rot1, greaterThan(0.0));

    // Single tap toggles pause/resume and announces state.
    playing = false;
    await t.tap(find.byType(MusicButton));
    await t.pump(const Duration(milliseconds: 450));
    expect(find.text('Music paused'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Play or pause music.*Paused')), findsOneWidget);
    // Clear snackbar/poll timers cleanly.
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('Deck handles zero-width initial constraints without negative BoxConstraints error', (t) async {
    final c = PageController(viewportFraction: 1, initialPage: Deck.start);
    addTearDown(c.dispose);
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(Brightness.light),
        home: Scaffold(
          body: SizedBox(
            width: 0,
            child: Deck(controller: c, children: const [Text('One'), Text('Two')]),
          ),
        ),
      ),
    );
    await t.pump();
    expect(t.takeException(), isNull);
  });

  testWidgets('Back navigation uses fast slide route transitions and ToastHost ignores unrelated AppState changes', (t) async {
    final lightTheme = buildTheme(Brightness.light);
    final darkTheme = buildTheme(Brightness.dark);
    expect(lightTheme.pageTransitionsTheme.builders[TargetPlatform.android], isNot(isA<ZoomPageTransitionsBuilder>()));
    expect(darkTheme.pageTransitionsTheme.builders[TargetPlatform.android], isNot(isA<ZoomPageTransitionsBuilder>()));

    final s = AppState(demo: true, fixture: demoFixture, clock: () => now)..enter(Role.member, gym: 'iron');
    late BuildContext rootCtx;

    await t.pumpWidget(
      ChangeNotifierProvider.value(
        value: s,
        child: MaterialApp(
          theme: lightTheme,
          home: ToastHost(
            child: Builder(
              builder: (ctx) {
                rootCtx = ctx;
                return const Scaffold(body: Center(child: Text('Home')));
              },
            ),
          ),
        ),
      ),
    );
    await t.pump();

    // Unrelated AppState updates must not mark ToastHost dirty.
    s.go(1);
    expect(t.element(find.byType(ToastHost)).dirty, isFalse);
    await t.pump();

    // Push a SubPage via push() -> FastPageRoute duration and BackButton pop within 200ms.
    final pushed = push(rootCtx, const SubPage(title: 'Inner', children: [Text('Inner body')]));
    expect(pushed, isA<Future<dynamic>>());
    await t.pump();
    await t.pump(const Duration(milliseconds: 220));
    expect(find.text('Inner'), findsOneWidget);

    await t.tap(find.byType(BackButton));
    await t.pump();
    await t.pump(const Duration(milliseconds: 200));
    expect(find.text('Inner'), findsNothing);
    expect(find.text('Home'), findsOneWidget);

    s.say('Saved');
    await t.pump();
    await t.pump(const Duration(milliseconds: 250));
    expect(find.text('Saved'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
    expect(t.takeException(), isNull);
  });

  testWidgets('Back navigation from Settings to You does not leak MusicButton hold hint or trigger TabPager build exceptions', (t) async {
    final s = await open(t, role: Role.member);
    s.setMusicApp('com.spotify.music', 'Spotify');
    s.go(3);
    await t.pump(const Duration(milliseconds: 350));

    expect(find.text('Hold to play or pause'), findsNothing);
    await tap(t, find.byTooltip('Settings').first);
    await t.pump(const Duration(milliseconds: 250));
    expect(find.text('Settings'), findsOneWidget);

    await tap(t, find.byType(BackButton));
    await t.pump();
    await t.pump(const Duration(milliseconds: 250));
    expect(find.text('Hold to play or pause'), findsNothing);
    expect(t.takeException(), isNull);

    // Tab switch while returning to Today produces zero build-phase exceptions.
    s.go(0);
    await t.pump(const Duration(milliseconds: 350));
    expect(t.takeException(), isNull);
  });

  testWidgets('Welcome hides trainer shortcut, JoinScan torch works', (t) async {
    await open(t);
    expect(find.text('Have a trainer code?'), findsNothing);
    await tap(t, find.text('Create a new account'));
    await tap(t, find.text('Gym member'));
    expect(find.byTooltip('Toggle flashlight'), findsOneWidget);
    await tap(t, find.text('Type the code instead'));
    await t.enterText(find.widgetWithText(TextField, 'Gym code'), 'iron24');
    await t.pump();
    await tap(t, find.text('Continue'));
    expect(find.byType(JoinScreen), findsOneWidget);
    Navigator.of(t.element(find.byType(JoinScreen))).popUntil((r) => r.isFirst);
    await t.pump(const Duration(milliseconds: 400));
  });

  testWidgets('PendingScreen Skip, Cancel request confirmation, and Trainer health flags', (t) async {
    // PendingScreen Skip + Cancel request confirmation.
    final sp = AppState(demo: true, fixture: demoFixture, clock: () => now)..enter(Role.member, gym: 'iron');
    sp.me.approved = false;
    sp.me.committed = null;
    sp.splashDone = true;
    await t.pumpWidget(GymGenApp(sp));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('Why are you starting?'), findsOneWidget);
    await tap(t, find.text('Skip'));
    expect(find.text("I'll remind you on your gym days"), findsOneWidget);
    await tap(t, find.text('Not now'));
    expect(find.text('Waiting for acceptance'), findsOneWidget);
    await tap(t, find.text('Cancel request'));
    expect(find.text('Cancel join request?'), findsOneWidget);
    await tap(t, find.text('Cancel request').last);
    expect(sp.signedIn, isFalse);

    // Health flags stay off the trainer home client cards.
    final st = await open(t, role: Role.trainer);
    expect(st.canSeeHealth(st.person('a2')), isTrue);
    expect(find.textContaining('Asthma'), findsNothing);
  });

  testWidgets('member role ux: notifications filter, buddy request cancel, workout detail & player leave guard', (t) async {
    final s = await open(t, role: Role.member);

    // Notifications: filter chips All / Invites / Activity.
    await tap(t, find.byTooltip(RegExp('Notifications')));
    expect(find.text('All'), findsOneWidget);
    expect(find.text('Activity'), findsOneWidget);
    await tap(t, find.text('Activity'));
    await tap(t, find.byType(BackButton));

    // Train -> WorkoutPage shows BodyFocus + equipment tags; PlayerPage guards Leave workout.
    s.go(1);
    await t.pump();
    await tap(t, find.text(workouts.first.title));
    expect(find.byType(BodyFocus), findsOneWidget);
    await tap(t, find.text('Start workout'));
    await tap(t, find.text('Set done'));
    expect(find.text('-15s'), findsOneWidget);
    expect(find.text('+15s'), findsOneWidget);
    await tap(t, find.byTooltip('Leave workout'));
    expect(find.text('Leave workout?'), findsOneWidget);
    expect(find.text('Save partial progress'), findsOneWidget);
    await tap(t, find.text('Discard'));
    await t.pump(const Duration(milliseconds: 400));
  });
}
