import 'package:anbucheck/app/modules/safety_home/controllers/safety_home_actions.dart';
import 'package:flutter_test/flutter_test.dart';

/// "내 안전 코드" 화면 버튼 판정표(.ref/나를-위한-안부-화면설계.html 3장).
void main() {
  SafetyHomeActions of(int? guardians, int? reachable, bool selfCare, {bool contacts = true}) =>
      SafetyHomeActions.of(
        guardianCount: guardians,
        reachableCount: reachable,
        selfCareInUse: selfCare,
        selfCareHasContacts: selfCare && contacts,
      );

  test('받을 수 있는 보호자가 한 명이라도 있으면 둘 다 켜지고 긴급 버튼이 나온다', () {
    for (final selfCare in [true, false]) {
      final a = of(2, 1, selfCare);
      expect(a.canReport, isTrue);
      expect(a.help, SafetyHelpButton.emergency);
      expect(a.canHelp, isTrue);
      expect(a.selfOnly, isFalse);
    }
  });

  test('받을 보호자가 없고 나를 위한 안부를 쓰면 보고는 켜지고 메시지 버튼이 나온다', () {
    for (final guardians in [0, 2]) {
      final a = of(guardians, 0, true);
      expect(a.canReport, isTrue);
      expect(a.help, SafetyHelpButton.message);
      expect(a.canHelp, isTrue);
      expect(a.selfOnly, isTrue);
    }
  });

  test('연락받을 분 없이 쓰면 보고는 켜지고 긴급 버튼은 끈 모습으로 둔다', () {
    final alone = of(0, 0, true, contacts: false);
    expect(alone.canReport, isTrue);
    expect(alone.help, SafetyHelpButton.emergency);
    expect(alone.canHelp, isFalse);
    expect(alone.selfOnly, isTrue);
    // 연결된 보호자가 모두 만료여도 같다
    final expired = of(2, 0, true, contacts: false);
    expect(expired.canReport, isTrue);
    expect(expired.help, SafetyHelpButton.emergency);
    expect(expired.canHelp, isFalse);
    // 받을 수 있는 보호자가 있으면 지금과 같다
    expect(of(1, 1, true, contacts: false).canHelp, isTrue);
  });

  test('보호자가 모두 만료되고 나를 위한 안부도 없으면 두 버튼을 모두 끈다', () {
    final a = of(2, 0, false);
    expect(a.canReport, isFalse);
    expect(a.help, SafetyHelpButton.emergency);
    expect(a.canHelp, isFalse);
  });

  test('보호자도 나를 위한 안부도 없으면 두 버튼을 끈 모습으로 둔다(원래 화면과 같다)', () {
    final a = of(0, 0, false);
    expect(a.canReport, isFalse);
    expect(a.help, SafetyHelpButton.emergency);
    expect(a.canHelp, isFalse);
  });

  test('서버가 받을 수 있는 수를 알려 주지 않으면 연결된 수로 판단해 막지 않는다', () {
    expect(of(1, null, false).canReport, isTrue);
    expect(of(1, null, false).canHelp, isTrue);
    expect(of(0, null, false).canHelp, isFalse);
  });
}
