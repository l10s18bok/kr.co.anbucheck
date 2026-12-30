import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anbucheck/app/core/services/theme_service.dart';
import 'package:anbucheck/app/core/translations/app_translations.dart';
import 'package:anbucheck/app/core/widgets/groove_widgets.dart';
import 'package:anbucheck/app/core/widgets/guardian_bottom_nav.dart';
import 'package:anbucheck/app/routes/app_pages.dart';

import '../helpers/test_helper.dart';

/// 하단 메뉴의 알약과 라이트/다크 스위치
void main() {
  setupTestBinding();

  const routes = [
    AppRoutes.guardianDashboard,
    AppRoutes.guardianConnectionManagement,
    AppRoutes.guardianNotifications,
    AppRoutes.guardianSettings,
  ];

  Future<void> open(WidgetTester tester, {Size size = const Size(375, 812), Locale locale = const Locale('ko', 'KR')}) async {
    SharedPreferences.setMockInitialValues({});
    Get.put(ThemeService());
    addTearDown(Get.reset);
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: Size(size.width >= 600 ? size.width.clamp(0, 750) : 375, 812),
      minTextAdapt: true,
      builder: (_, _) => GetMaterialApp(
        translations: AppTranslations(),
        locale: locale,
        initialRoute: routes[0],
        getPages: [
          for (final (i, r) in routes.indexed)
            GetPage(
              name: r,
              page: () => Scaffold(bottomNavigationBar: GuardianBottomNav(currentIndex: i)),
              transition: Transition.noTransition,
              transitionDuration: Duration.zero,
            ),
        ],
      ),
    ));
    await tester.pumpAndSettle();
  }

  /// 칸 i의 아이콘이 알약에 얼마나 덮였는가(1.0 → 1.1배)
  double chosen(WidgetTester tester, IconData icon) =>
      (tester.widget<Transform>(find.ancestor(of: find.byIcon(icon), matching: find.byType(Transform)).first).transform.storage[0] - 1) * 10;

  testWidgets('탭을 누르면 새 화면의 알약이 이전 칸에서 출발해 누른 칸을 지나쳤다가 돌아온다', (tester) async {
    await open(tester);
    await tester.tap(find.byIcon(Icons.notifications_rounded));
    await tester.pump();
    await tester.pump();
    expect(Get.currentRoute, routes[2]);
    expect(chosen(tester, Icons.notifications_rounded), closeTo(0, .05));
    var passed = 0.0;
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      passed = passed < chosen(tester, Icons.settings_rounded) ? chosen(tester, Icons.settings_rounded) : passed;
    }
    expect(passed, inInclusiveRange(.1, .25)); // 지나친 거리
    await tester.pumpAndSettle();
    expect(chosen(tester, Icons.notifications_rounded), closeTo(1, .001));
  });

  testWidgets('동작 줄이기에서는 바로 옮겨 간다', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await open(tester);
    await tester.tap(find.byIcon(Icons.settings_rounded));
    await tester.pump();
    await tester.pump();
    expect(chosen(tester, Icons.settings_rounded), closeTo(1, .001));
  });

  testWidgets('화면 읽기 — 칸 이름과 고른 상태', (tester) async {
    final handle = tester.ensureSemantics();
    await open(tester);
    expect(find.semantics.byLabel(RegExp('^홈')), isSemantics(isButton: true, isSelected: true, hasTapAction: true));
    handle.dispose();
  });

  testWidgets('화면 읽기 — 스위치의 이름과 켜짐, 누르는 자리 48 이상', (tester) async {
    final handle = tester.ensureSemantics();
    SharedPreferences.setMockInitialValues({});
    Get.put(ThemeService());
    addTearDown(Get.reset);
    var tapped = 0;
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      builder: (_, _) => GetMaterialApp(
        translations: AppTranslations(),
        locale: const Locale('ko', 'KR'),
        home: Scaffold(body: Center(child: ThemeSwitch(isDark: true, onTap: () => tapped++))),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.semantics.byLabel('다크 모드'), isSemantics(isToggled: true, hasTapAction: true));
    expect(tester.getSize(find.byType(ThemeSwitch)).height, greaterThanOrEqualTo(48));
    await tester.tap(find.byType(ThemeSwitch));
    expect(tapped, 1);
    handle.dispose();
  });

  for (final size in const [Size(320, 568), Size(882, 344), Size(700, 760)]) {
    testWidgets('20개 언어의 메뉴 이름이 넘치지 않는다 — ${size.width.toInt()}×${size.height.toInt()}', (tester) async {
      for (final key in AppTranslations().keys.keys) {
        final [language, country] = key.split('_');
        await tester.pumpWidget(const SizedBox());
        Get.reset();
        await open(tester, size: size, locale: Locale(language, country));
        final home = AppTranslations().keys[key]!['nav_home']!;
        expect(find.text(home), findsOneWidget, reason: key);
        expect(tester.takeException(), isNull, reason: key);
        expect(tester.getSize(find.byType(GrooveTabs)).height, 48);
        expect(tester.getSize(find.byType(GuardianBottomNav)).height, kBottomNavigationBarHeight); // 기본 하단 탭과 같은 높이
      }
    });
  }

  testWidgets('20개 언어의 메뉴 라이트/다크 줄이 스위치 옆에 한 줄로 다 보인다 — 폭 303(메뉴의 실제 폭)', (tester) async {
    final font = File('/System/Library/Fonts/Supplemental/Arial Unicode.ttf').readAsBytesSync();
    await (FontLoader('Roboto')..addFont(Future.value(ByteData.view(font.buffer)))).load();
    tester.view
      ..physicalSize = const Size(320, 568)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(Get.reset);
    for (final key in AppTranslations().keys.keys) {
      final [language, country] = key.split('_');
      for (final dark in [false, true]) {
        await tester.pumpWidget(const SizedBox());
        Get.reset();
        SharedPreferences.setMockInitialValues({'isDarkMode': dark});
        Get.put(ThemeService());
        await tester.pump(); // 저장된 모드를 읽은 뒤에 연다
        await tester.pumpWidget(ScreenUtilInit(
          designSize: const Size(375, 812),
          minTextAdapt: true,
          builder: (_, _) => GetMaterialApp(
            translations: AppTranslations(),
            locale: Locale(language, country),
            home: Scaffold(body: Center(child: SizedBox(width: 303, child: ThemeModeTile(onClose: () {})))),
          ),
        ));
        await tester.pumpAndSettle();
        final label = AppTranslations().keys[key]![dark ? 'drawer_dark_mode' : 'drawer_light_mode']!;
        final text = tester.renderObject<RenderParagraph>(find.text(label));
        expect(text.size.width, greaterThanOrEqualTo(text.getMaxIntrinsicWidth(double.infinity) - .5), reason: '$key 두 줄');
        expect(tester.takeException(), isNull, reason: key);
      }
    }
  });
}
