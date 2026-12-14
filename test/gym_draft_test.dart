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

  test('a fully typed plan is kept and committed with its features', () {
    final d = GymDraft()
      ..addPlan('Monthly', 1000, 'Locker')
      ..setPending('Yearly', 9000, 'Free PT\nTowel');
    expect(d.planMap, {'Monthly': 1000, 'Yearly': 9000});
    expect(d.perkMap['Yearly'], 'Free PT\nTowel');
    expect(d.commitPendingPlan(), isTrue);
    expect(d.plans.length, 2);
    expect(d.pending, ('', 0, ''));
    d.editPlan(1);
    expect(d.plans.length, 1);
    expect(d.pending, ('Yearly', 9000, 'Free PT\nTowel'));
    d.setPending('Half', 0, '');
    expect(d.planMap.keys, ['Monthly']);
  });

  test('join fee renamed, gym color removed, machines and facilities categorized', () {
    final fields = onboardingSteps.expand((s) => s.fields).toList();
    expect(fields.any((f) => f.id == F.entryFee && f.label == 'Join fee'), isTrue);
    expect(onboardingSteps.any((s) => s.title == 'Customize'), isFalse);
    expect(machineCategories.length, greaterThanOrEqualTo(5));
    expect(facilityCategories.length, greaterThanOrEqualTo(3));
  });
}
