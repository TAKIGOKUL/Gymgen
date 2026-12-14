import 'package:flutter_test/flutter_test.dart';
import 'package:gymgen/data/onboarding_fields.dart';
import 'package:gymgen/state/app_state.dart';
import 'package:gymgen/state/gym_draft.dart';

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
}
