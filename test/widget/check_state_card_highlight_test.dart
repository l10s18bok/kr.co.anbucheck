import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:anbucheck/app/core/services/theme_service.dart';
import 'package:anbucheck/app/core/utils/safety_card_highlight.dart';
import 'package:anbucheck/app/modules/safety_home/widgets/check_state_card.dart';

import '../helpers/test_helper.dart';

/// 안부 홈 상태 카드 강조(알림 탭 진입) — 화면 이탈·앱 백그라운드에서 에러 없이 정리되는가.
/// 2026-12-01 사용자 요청: "애니메이션 시작 전·도중에 뒤로 가기·앱 종료·스와이프 킬" 대비.
void main() {
  setupTestBinding();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    Get.put(ThemeService());
    SafetyCardHighlight.request.value = null;
  });
  tearDown(tearDownGetX);

  Widget app({bool showCard = true}) => ScreenUtilInit(
        designSize: const Size(375, 812),
        builder: (context, child) => MaterialApp(
          home: Scaffold(
            body: showCard
                ? const CheckStateCard(
                    state: 'reported', title: 't', body: 'b', isDark: false)
                : const SizedBox(),
          ),
        ),
      );

  /// 강조 중이면 Transform.translate가 끼어든다(평소엔 카드만 그린다).
  bool highlighting(WidgetTester tester) => find
      .descendant(
          of: find.byType(CheckStateCard), matching: find.byType(DecoratedBox))
      .evaluate()
      .any((e) => (e.widget as DecoratedBox).position == DecorationPosition.foreground);

  testWidgets('요청이 없으면 강조하지 않는다', (tester) async {
    await tester.pumpWidget(app());
    await tester.pump(const Duration(milliseconds: 600));
    expect(highlighting(tester), isFalse);
  });

  testWidgets('요청 → 지연 뒤 강조 → 끝나면 원래 모습, 요청은 한 번만 소비', (tester) async {
    SafetyCardHighlight.post(ok: true);
    await tester.pumpWidget(app());
    await tester.pump(); // post-frame에서 요청을 가져간다
    expect(SafetyCardHighlight.request.value, isNull);
    await tester.pump(const Duration(milliseconds: 450)); // 시작 지연
    await tester.pump(const Duration(milliseconds: 300));
    expect(highlighting(tester), isTrue);
    await tester.pump(const Duration(seconds: 2));
    expect(highlighting(tester), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('강조 도중 화면이 사라져도(뒤로 가기) 에러 없음', (tester) async {
    SafetyCardHighlight.post(ok: false);
    await tester.pumpWidget(app());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump(const Duration(milliseconds: 300)); // 흔들리는 중
    expect(highlighting(tester), isTrue);
    await tester.pumpWidget(app(showCard: false)); // 카드 dispose
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('시작 전(지연 중) 화면이 사라져도 타이머가 남지 않는다', (tester) async {
    SafetyCardHighlight.post(ok: true);
    await tester.pumpWidget(app());
    await tester.pump(); // 요청 소비, 타이머 예약
    await tester.pumpWidget(app(showCard: false)); // 지연 중 dispose
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    // 남은 타이머가 있으면 flutter_test가 테스트 끝에서 실패시킨다.
  });

  testWidgets('강조 도중 앱이 백그라운드로 가면 즉시 원래 모습', (tester) async {
    SafetyCardHighlight.post(ok: true);
    await tester.pumpWidget(app());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump(const Duration(milliseconds: 300));
    expect(highlighting(tester), isTrue);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(highlighting(tester), isFalse);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 2));
    expect(highlighting(tester), isFalse); // 돌아와도 반쯤 남은 강조가 이어지지 않는다
    expect(tester.takeException(), isNull);
  });

  testWidgets('지연 중 백그라운드로 가면 시작하지 않는다', (tester) async {
    SafetyCardHighlight.post(ok: true);
    await tester.pumpWidget(app());
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump(const Duration(seconds: 1));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 1));
    expect(highlighting(tester), isFalse);
    expect(tester.takeException(), isNull);
  });

  Color? ringColor(WidgetTester tester) {
    for (final e in find
        .descendant(of: find.byType(CheckStateCard), matching: find.byType(DecoratedBox))
        .evaluate()) {
      final w = e.widget as DecoratedBox;
      if (w.position != DecorationPosition.foreground) continue;
      final border = (w.decoration as BoxDecoration).border as Border;
      return border.top.color.withValues(alpha: 1);
    }
    return null;
  }

  testWidgets('실패 요청은 빨강, 정상 요청은 Teal 테두리 — 카드가 먼저 떠 있어도', (tester) async {
    await tester.pumpWidget(app());
    await tester.pump(const Duration(seconds: 1)); // 정상 상태로 한 번 그려진 뒤
    SafetyCardHighlight.post(ok: false);
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump(const Duration(milliseconds: 300));
    expect(ringColor(tester), const Color(0xFFC62828));
    await tester.pump(const Duration(seconds: 2));
    SafetyCardHighlight.post(ok: true);
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump(const Duration(milliseconds: 300));
    expect(ringColor(tester), const Color(0xFF00685E));
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('카드가 이미 떠 있을 때 온 요청도 재생한다(S 모드: 전송 뒤 요청)', (tester) async {
    await tester.pumpWidget(app());
    await tester.pump();
    SafetyCardHighlight.post(ok: true);
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump(const Duration(milliseconds: 300));
    expect(highlighting(tester), isTrue);
    await tester.pump(const Duration(seconds: 2));
  });
}
