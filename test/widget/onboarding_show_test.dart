import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anbucheck/app/core/services/theme_service.dart';
import 'package:anbucheck/app/core/theme/app_theme.dart';
import 'package:anbucheck/app/core/translations/app_translations.dart';
import 'package:anbucheck/app/modules/onboarding/controllers/onboarding_controller.dart';
import 'package:anbucheck/app/modules/onboarding/views/onboarding_page.dart';
import 'package:anbucheck/app/modules/onboarding/views/onboarding_show.dart';

import '../helpers/test_helper.dart';

class _Steps extends OnboardingController {
  @override
  // ignore: must_call_super
  void onInit() {
    mode = 'guardian';
    steps = [...OnboardingController.guardianSteps, ...OnboardingController.subjectSteps];
  }
}

/// 온보딩의 움직이는 소개 — [다시 보기] 아이콘이 단계마다 있고, 누르면 처음부터 재생하는지.
void main() {
  setupTestBinding();

  // 글자 폭을 실제와 비슷하게 재도록 여러 언어가 든 글꼴을 쓴다(없는 환경에서는 기본 시험 글꼴).
  setUpAll(() async {
    final font = File('/System/Library/Fonts/Supplemental/Arial Unicode.ttf');
    if (!font.existsSync()) return;
    await (FontLoader('Roboto')..addFont(Future.value(ByteData.view(font.readAsBytesSync().buffer)))).load();
  });

  Future<void> open(WidgetTester tester, OnboardingVisual visual, {bool still = false}) async {
    SharedPreferences.setMockInitialValues({});
    Get.put(ThemeService());
    addTearDown(Get.reset);
    tester.view
      ..physicalSize = const Size(375, 812)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    if (still) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
    }
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      minTextAdapt: true,
      builder: (_, _) => GetMaterialApp(
        translations: AppTranslations(),
        locale: const Locale('ko', 'KR'),
        theme: AppTheme.lightTheme,
        home: Scaffold(body: OnboardingShow(visual: visual, active: true)),
      ),
    ));
    await tester.pump();
  }

  final replay = find.byIcon(Icons.replay_rounded);

  for (final visual in OnboardingVisual.values) {
    testWidgets('${visual.name} — 다 본 뒤 [다시 보기]를 누르면 처음부터 재생한다', (tester) async {
      await open(tester, visual);
      final show = tester.state<OnboardingShowState>(find.byType(OnboardingShow));
      await tester.pump(Duration(milliseconds: (show.length * 1000).round() + 100));
      expect(show.position, show.length);

      await tester.tap(replay);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(show.position, closeTo(.5, .1));
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('동작 줄이기에서는 마지막 그림만 보이고 [다시 보기]가 없다', (tester) async {
    await open(tester, OnboardingVisual.daily, still: true);
    final show = tester.state<OnboardingShowState>(find.byType(OnboardingShow));
    expect(show.position, show.length);
    expect(replay, findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  final translations = AppTranslations().keys;

  test('설명 속 [버튼]은 그 언어의 실제 버튼 글과 같고, 등급은 알림 등급 이름과 같다', () {
    const button = {
      'onboarding_install_desc': 'gs_enable_button',
      'onboarding_connect_desc': 'add_subject_button',
      'onboarding_sos_desc': 'subject_home_emergency_button',
      'onboarding_mine_desc': 'gs_enable_button',
    };
    for (final MapEntry(key: locale, value: t) in translations.entries) {
      for (final step in OnboardingController.guardianSteps) {
        expect(t[step.titleKey], isNotNull, reason: '$locale ${step.titleKey}');
        final names = RegExp(r'[\[［](.+?)[\]］]').allMatches(t[step.descKey]!).map((m) => m[1]).toList();
        final key = button[step.descKey];
        expect(names, key == null ? isEmpty : [t[key]], reason: '$locale ${step.descKey}');
      }
      for (final level in ['caution', 'warning', 'urgent']) {
        expect(t['onboarding_missed_desc']!.toLowerCase(), contains(t['notifications_level_$level']!.toLowerCase()),
            reason: '$locale $level');
      }
    }
  });

  // 일반 폰 · 작은 폰 · 접은 화면(아이폰 듀오 세로·가로, 안드로이드 폴더블 세로·가로). 뒤는 카메라·시계가 차지하는 여백 —
  // 듀오는 오른쪽이 84나 비어 글 자리가 폰보다 좁다(시뮬레이터 화면에서 잰 값).
  for (final (size, padding) in const [
    (Size(375, 812), FakeViewPadding(top: 47, bottom: 34)),
    (Size(360, 640), FakeViewPadding(top: 24)),
    (Size(466, 678), FakeViewPadding(right: 84, bottom: 21)),
    (Size(678, 466), FakeViewPadding(top: 28, right: 84, bottom: 21)),
    (Size(499, 789), FakeViewPadding(top: 61, bottom: 24)),
    (Size(344, 882), FakeViewPadding(top: 40, bottom: 24)),
    (Size(882, 344), FakeViewPadding(top: 24, bottom: 24)),
  ]) {
    testWidgets('20개 언어의 모든 단계가 넘치지 않는다 — ${size.width.toInt()}×${size.height.toInt()}', (tester) async {
      SharedPreferences.setMockInitialValues({});
      Get.put(ThemeService());
      final controller = Get.put<OnboardingController>(_Steps());
      addTearDown(Get.reset);
      tester.view
        ..physicalSize = size
        ..padding = padding
        ..viewPadding = padding
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      // app.dart와 같은 배율
      final width = size.width >= 600 ? (size.width < 750 ? size.width : 750.0) : 375.0;
      final scrolls = <String>[];
      for (final locale in translations.keys) {
        final [language, country] = locale.split('_');
        await tester.pumpWidget(ScreenUtilInit(
          key: ValueKey(locale),
          designSize: Size(width, 812),
          minTextAdapt: true,
          builder: (_, _) => GetMaterialApp(
            translations: AppTranslations(),
            locale: Locale(language, country),
            theme: AppTheme.lightTheme,
            home: const OnboardingPage(),
          ),
        ));
        await tester.pump();
        for (var page = 0; page < controller.totalPages; page++) {
          controller.pageController.jumpToPage(page);
          await tester.pump();
          for (var i = 0; i < 8; i++) {
            await tester.pump(const Duration(milliseconds: 1400));
            expect(tester.takeException(), isNull, reason: '$locale ${page + 1}단계');
          }
          expect(replay, findsOneWidget);
          final text = tester.state<ScrollableState>(find.descendant(
            of: find.byType(SingleChildScrollView),
            matching: find.byType(Scrollable),
          ));
          final hidden = text.position.maxScrollExtent;
          if (hidden > 0) scrolls.add('$locale ${page + 1}단계 ${hidden.round()}');
        }
        await tester.pumpWidget(const SizedBox());
      }
      // 작은 화면에서는 글을 밀어 볼 수 있지만, 일반 폰에서는 한눈에 보여야 한다.
      if (scrolls.isNotEmpty) debugPrint('밀어야 보이는 글: ${scrolls.join(' · ')}');
      if (size == const Size(375, 812)) expect(scrolls, isEmpty);
    });
  }
}
