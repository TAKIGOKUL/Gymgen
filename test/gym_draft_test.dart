import 'package:flutter_test/flutter_test.dart';
import 'package:gymgen/data/onboarding_fields.dart';
import 'package:gymgen/state/gym_draft.dart';

void main() {
  test('open days start with every day picked', () {
    expect(GymDraft().picked(F.openDays), weekdays);
  });

  test('a fully typed plan is kept without pressing plus', () {
    final d = GymDraft()
      ..addPlan('Monthly', 1000, 'Locker')
      ..setPending('Yearly', 9000, 'Free PT\nTowel');
    expect(d.planMap, {'Monthly': 1000, 'Yearly': 9000});
    expect(d.perkMap['Yearly'], 'Free PT\nTowel');
    d.setPending('Half', 0, '');
    expect(d.planMap.keys, ['Monthly']);
  });
}
