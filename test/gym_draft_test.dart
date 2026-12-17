import 'package:flutter_test/flutter_test.dart';
import 'package:gymgen/data/onboarding_fields.dart';
import 'package:gymgen/state/gym_draft.dart';

void main() {
  test('open days start with every day picked and require at least one day', () {
    final d = GymDraft();
    expect(d.picked(F.openDays), weekdays);
    final openField = onboardingSteps.expand((s) => s.fields).firstWhere((f) => f.id == F.openDays);
    expect(d.error(openField), isNull);
    d.setPicks(F.openDays, const []);
    expect(d.error(openField), isNotNull);
  });

  test('pending plan requires explicit Save plan commit and validates timings + UPI', () {
    final d = GymDraft()
      ..addPlan('Monthly', 1000, 'Locker')
      ..setPending('Yearly', 9000, 'Free PT\nTowel');
    // Unsaved pending edits are not silently committed into planMap.
    expect(d.hasUnsavedPlan, isTrue);
    expect(d.planMap, {'Monthly': 1000});
    expect(d.commitPendingPlan(), isTrue);
    expect(d.plans.length, 2);
    expect(d.planMap, {'Monthly': 1000, 'Yearly': 9000});
    expect(d.perkMap['Yearly'], 'Free PT\nTowel');
    expect(d.pending, ('', 0, ''));

    // Overnight timings (e.g. 6:00 PM -> 2:00 AM) are flagged as overnight, not blocked; equal times are rejected.
    d.setText(F.opens, '6:00 PM');
    d.setText(F.closes, '2:00 AM');
    expect(d.isOvernight, isTrue);
    final closesField = onboardingSteps.expand((s) => s.fields).firstWhere((f) => f.id == F.closes);
    expect(d.error(closesField), isNull);
    d.setText(F.closes, '6:00 PM');
    expect(d.error(closesField), isNotNull);

    // UPI regex validation.
    final upiField = onboardingSteps.expand((s) => s.fields).firstWhere((f) => f.id == F.upi);
    d.setText(F.upi, 'badupi');
    expect(d.error(upiField), isNotNull);
    d.setText(F.upi, 'iron@okaxis');
    expect(d.error(upiField), isNull);
  });

  test('join fee renamed, gym color removed, machines and facilities categorized', () {
    final fields = onboardingSteps.expand((s) => s.fields).toList();
    expect(fields.any((f) => f.id == F.entryFee && f.label == 'Join fee'), isTrue);
    expect(onboardingSteps.any((s) => s.title == 'Customize'), isFalse);
    expect(machineCategories.length, greaterThanOrEqualTo(5));
    expect(facilityCategories.length, greaterThanOrEqualTo(3));
  });
}
