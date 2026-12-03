import 'package:flutter_test/flutter_test.dart';
import 'package:anbucheck/app/modules/guardian_dashboard/controllers/guardian_dashboard_controller.dart';

/// 활동량 등급 — 서버 `services/activity_level.py`(걸음수 비공개 대상자의 Push 라벨)와
/// **같은 표**여야 한다. 서버 tests/test_resolved_push_steps.py의 같은 이름 케이스와 짝이다.
void main() {
  final cases = <(List<int?>, ActivityTier)>[
    ([null, null, null, null, null, 9000, 9000], ActivityTier.collecting), // 유효 2일
    ([null, null, null, null, 0, 0, 0], ActivityTier.needsExercise), // 0은 유효값
    ([null, null, null, null, 6000, 6000, 6000], ActivityTier.veryActive), // 경계 6000 포함
    (List.filled(7, 5999), ActivityTier.active),
    (List.filled(7, 3000), ActivityTier.active), // 경계 3000 포함
    (List.filled(7, 2999), ActivityTier.needsExercise),
  ];
  for (final (steps, tier) in cases) {
    test('$steps → $tier', () => expect(activityTierFromSteps(steps), tier));
  }
}
