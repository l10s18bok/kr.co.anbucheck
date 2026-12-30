/// 긴급 버튼 자리에 무엇을 둘지 — 자리를 비우는 경우는 없다(보낼 곳이 없으면 끈 모습으로 둔다)
enum SafetyHelpButton {
  /// [도움이 필요해요] — 보호자에게 긴급 알림
  emergency,

  /// [저장된 메시지 보내기] — 나를 위한 안부의 연락받을 분께 보낸다
  message,
}

/// "내 안전 코드" 화면의 안전 보고·긴급 버튼 판정 — 순수 Dart(단위 시험 대상).
///
/// ⚠️ 받을 사람이 없는 버튼을 누르게 두지 않는 것이 목적이다("도와 달라고 보냈다"는 거짓 안심 방지).
/// 시각 변경 버튼은 여기에 포함하지 않는다(언제나 켜져 있다).
class SafetyHomeActions {
  final bool canReport;
  final SafetyHelpButton help;
  final bool canHelp;

  /// 받을 보호자는 없고 나를 위한 안부만 쓰는 중 — 버튼 설명에서 "보호자"를 말하지 않는다.
  final bool selfOnly;

  const SafetyHomeActions({
    required this.canReport,
    required this.help,
    required this.canHelp,
    this.selfOnly = false,
  });

  /// [guardianCount] null = 아직 모름, [reachableCount] null = 서버가 알려 주지 않음(연결된 수로 판단한다).
  factory SafetyHomeActions.of({
    required int? guardianCount,
    required int? reachableCount,
    required bool selfCareInUse,
    required bool selfCareHasContacts,
  }) {
    final receivers = reachableCount ?? guardianCount ?? 0;
    if (receivers > 0) {
      return const SafetyHomeActions(canReport: true, help: SafetyHelpButton.emergency, canHelp: true);
    }
    if (selfCareInUse && !selfCareHasContacts) {
      // 다른 사람에게 연락하지 않는 사람 — 내 안부는 남길 수 있지만 도와 달라고 보낼 곳은 없다.
      return const SafetyHomeActions(
        canReport: true,
        help: SafetyHelpButton.emergency,
        canHelp: false,
        selfOnly: true,
      );
    }
    if (selfCareInUse) {
      return const SafetyHomeActions(
        canReport: true,
        help: SafetyHelpButton.message,
        canHelp: true,
        selfOnly: true,
      );
    }
    // 나를 위한 안부를 쓰지 않으면 원래 화면 그대로 — 연결된 보호자가 없어도 두 버튼을 끈 모습으로 둔다.
    return const SafetyHomeActions(canReport: false, help: SafetyHelpButton.emergency, canHelp: false);
  }
}
