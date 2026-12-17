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
import 'package:anbucheck/app/core/widgets/self_care_letter_card.dart';

import '../helpers/test_helper.dart';

/// 홈의 편지봉투 카드와 설정의 엽서 버튼 — 20개 언어에서 글이 우표를 덮거나 넘치지 않는지.
void main() {
  setupTestBinding();

  setUpAll(() async {
    final bytes = File('/System/Library/Fonts/Supplemental/Arial Unicode.ttf').readAsBytesSync();
    await (FontLoader('Roboto')..addFont(Future.value(ByteData.view(bytes.buffer)))).load();
  });

  const statuses = ['common_start', 'self_care_menu_using', 'self_care_menu_paused', 'self_care_halted_badge'];

  for (final width in [320.0, 375.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('${width.toInt()}폭·글자 $scale배: 모든 언어에서 우표와 글이 겹치지 않는다', (tester) async {
        SharedPreferences.setMockInitialValues({});
        Get.put(ThemeService());
        addTearDown(Get.reset);
        tester.view
          ..physicalSize = Size(width, 800)
          ..devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearAllTestValues);

        for (final key in AppTranslations().keys.keys) {
          final [lang, country] = key.split('_');
          await tester.pumpWidget(ScreenUtilInit(
            key: ValueKey(key),
            designSize: const Size(375, 812),
            minTextAdapt: true,
            builder: (_, _) => GetMaterialApp(
              translations: AppTranslations(),
              locale: Locale(lang, country),
              theme: AppTheme.lightTheme,
              builder: (_, child) => Directionality(
                textDirection: lang == 'ar' ? TextDirection.rtl : TextDirection.ltr,
                child: child!,
              ),
              home: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Builder(
                    builder: (_) => Column(children: [
                      SelfCareLetterCard(onStart: () {}),
                      for (final status in statuses) SelfCareLetterRow(status: status.tr, onTap: () {}),
                    ]),
                  ),
                ),
              ),
            ),
          ));
          await tester.pump();
          Get.updateLocale(Locale(lang, country)); // 앞 언어가 남아 있지 않게
          await tester.pump();
          await tester.pump();
          expect(find.text('self_care_title'.tr), findsNWidgets(1 + statuses.length), reason: key);
          expect(tester.takeException(), isNull, reason: key);
          // 카드마다 우표 글자와 나머지 글자가 겹치지 않아야 한다
          // (설정의 엽서는 우표가 바탕 그림이라 겹쳐도 되므로 넘침만 본다)
          for (final card in find.byType(SelfCareLetterCard).evaluate()) {
            final inCard = find.descendant(of: find.byWidget(card.widget), matching: find.byType(Text));
            final stamp = tester.getRect(find.descendant(of: find.byWidget(card.widget), matching: find.text('Anbu')));
            for (final text in inCard.evaluate()) {
              if ((text.widget as Text).data == 'Anbu') continue;
              expect(tester.getRect(find.byWidget(text.widget)).overlaps(stamp), isFalse,
                  reason: '$key ${(text.widget as Text).data}');
            }
          }
        }
      });
    }
  }
}
