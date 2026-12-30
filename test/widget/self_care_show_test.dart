import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anbucheck/app/core/services/theme_service.dart';
import 'package:anbucheck/app/core/theme/app_theme.dart';
import 'package:anbucheck/app/core/translations/app_translations.dart';
import 'package:anbucheck/app/modules/self_care_setup/views/self_care_show.dart';
import 'package:anbucheck/app/modules/self_care_setup/views/self_care_show_painter.dart';

import '../helpers/test_helper.dart';

/// 움직이는 소개 — 작은 화면·큰 글자에서 넘치지 않는지, 재생·멈춤·장면 이동·다시 보기가 되는지.
void main() {
  setupTestBinding();

  // SHOW_SHOTS=폴더 를 주면 장면마다 화면을 그림 파일로 남긴다(눈으로 확인할 때).
  final shots = Platform.environment['SHOW_SHOTS'];
  final key = GlobalKey();
  var next = 0;

  setUpAll(() async {
    final font = File(Platform.environment['SHOW_FONT'] ?? '/System/Library/Fonts/Supplemental/Arial Unicode.ttf');
    final bytes = font.readAsBytesSync();
    await (FontLoader('Roboto')..addFont(Future.value(ByteData.view(bytes.buffer)))).load();
    final icons = File('${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (icons.existsSync()) {
      await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.view(icons.readAsBytesSync().buffer)))).load();
    }
  });

  Future<void> open(WidgetTester tester, {Size size = const Size(375, 812), double scale = 1, bool still = false}) async {
    SharedPreferences.setMockInitialValues({});
    Get.put(ThemeService());
    addTearDown(Get.reset);
    next = 0;
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    if (still) {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
    }
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    final locale = (Platform.environment['SHOW_LOCALE'] ?? 'ko_KR').split('_');
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      minTextAdapt: true,
      builder: (_, _) => GetMaterialApp(
        translations: AppTranslations(),
        locale: Locale(locale[0], locale[1]),
        theme: Platform.environment['SHOW_DARK'] == null ? AppTheme.lightTheme : AppTheme.darkTheme,
        home: RepaintBoundary(key: key, child: SelfCareShow(onBack: () {}, onLeave: () {}, onNext: () => next++)),
      ),
    ));
    await tester.pump();
  }

  Future<void> play(WidgetTester tester, double seconds) async {
    for (var i = 0; i < (seconds / .05).round(); i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> shoot(WidgetTester tester, String name) async {
    if (shots == null) return;
    await tester.runAsync(() async {
      final image = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 1);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$shots/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  for (final (size, scale) in const [
    (Size(375, 812), 1.0),
    (Size(320, 568), 1.0),
    (Size(320, 568), 2.0),
    (Size(430, 932), 1.3),
    (Size(700, 600), 1.0),
  ]) {
    testWidgets('처음부터 끝까지 넘치지 않는다 — ${size.width.toInt()}×${size.height.toInt()}, 글자 $scale배', (tester) async {
      await open(tester, size: size, scale: scale);
      for (var t = 0; t < SelfCareShowPainter.total.ceil() * 2; t++) {
        await play(tester, .5);
        await shoot(tester, '${size.width.toInt()}x${scale}_${'${t + 1}'.padLeft(2, '0')}');
      }
      await play(tester, 1);
      expect(tester.takeException(), isNull);
      expect(find.text('self_care_show_replay'.tr), findsOneWidget);
      expect(find.text('self_care_show_pause'.tr), findsNothing);
      expect(find.text('self_care_show_play'.tr), findsNothing);
    }, skip: Platform.environment['SHOW_LOCALE'] != null && size.width != 375);
  }

  if (Platform.environment['SHOW_LOCALE'] != null) return;

  testWidgets('그림을 누르면 멈추고, 다시 누르면 이어진다', (tester) async {
    await open(tester);
    await play(tester, 1);
    expect(find.text('멈추기'), findsOneWidget);
    await tester.tapAt(const Offset(187, 450));
    await play(tester, 10);
    expect(find.text('재생'), findsOneWidget);
    expect(find.textContaining('추천합니다', findRichText: true), findsOneWidget);
    await tester.tap(find.text('재생'));
    await play(tester, 7);
    expect(find.textContaining('아무 알림도', findRichText: true), findsOneWidget);
  });

  testWidgets('막대를 누르면 그 장면으로 가고, [다음]은 언제나 눌린다', (tester) async {
    await open(tester);
    await tester.tap(find.bySemanticsLabel('6 / 6'));
    await play(tester, 1);
    expect(find.textContaining('내가 고른 분께', findRichText: true), findsOneWidget);
    await play(tester, 9);
    expect(find.text('재생'), findsNothing);
    await tester.tap(find.text('다시 보기'));
    await play(tester, 1);
    expect(find.textContaining('추천합니다', findRichText: true), findsOneWidget);
    await tester.tap(find.text('다음'));
    await play(tester, 1);
    expect(next, 1);
  });

  testWidgets('다른 앱으로 나가면 멈춘다', (tester) async {
    await open(tester);
    await play(tester, 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await play(tester, 1);
    expect(find.text('재생'), findsOneWidget);
  });

  testWidgets('동작 줄이기를 켜면 저절로 움직이지 않고 다 그려진 장면을 보여 준다', (tester) async {
    await open(tester, still: true);
    await play(tester, 10);
    expect(find.text('재생'), findsOneWidget);
    expect(find.textContaining('추천합니다', findRichText: true), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('2 / 6'));
    await play(tester, 1);
    expect(find.text('재생'), findsOneWidget);
    expect(find.textContaining('아무 알림도', findRichText: true), findsOneWidget);
  });
}
