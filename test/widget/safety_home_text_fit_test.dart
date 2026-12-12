import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anbucheck/app/core/services/theme_service.dart';
import 'package:anbucheck/app/core/theme/app_spacing.dart';
import 'package:anbucheck/app/core/theme/app_text_theme.dart';
import 'package:anbucheck/app/core/theme/app_theme.dart';
import 'package:anbucheck/app/core/translations/app_translations.dart';
import 'package:anbucheck/app/core/utils/label_separator.dart';
import 'package:anbucheck/app/core/utils/time_utils.dart';
import 'package:anbucheck/app/modules/safety_home/widgets/activity_permission_warning.dart';
import 'package:anbucheck/app/modules/safety_home/widgets/battery_optimization_warning.dart';
import 'package:anbucheck/app/modules/safety_home/widgets/day_orbit_widgets.dart';
import 'package:anbucheck/app/modules/safety_home/widgets/fit_to_height.dart';
import 'package:anbucheck/app/modules/safety_home/widgets/invite_code_share_card.dart';
import 'package:anbucheck/app/modules/safety_home/widgets/location_permission_warning.dart';

import '../helpers/test_helper.dart';

/// 안부 홈(새 디자인) 다국어 표시 검증 — 20개 언어 × 화면 4종 × 상태 3종 × 전송 중 여부 × 경고 유무.
///
/// · 말줄임(…)으로 잘린 글자가 하나도 없어야 한다(RenderParagraph.didExceedMaxLines).
/// · 레이아웃 예외(오버플로)가 없어야 한다.
/// · 한 줄 맞춤 글자(OneLineText)가 얼마나 줄었는지, 화면 맞춤(FitToHeight)이 얼마나 줄였는지를
///   언어별 최솟값으로 출력한다 — 너무 작아지는 언어를 숫자로 찾기 위함.
void main() {
  setupTestBinding();

  const locales = [
    'ko_KR', 'en_US', 'ja_JP', 'zh_CN', 'zh_TW',
    'de_DE', 'fr_FR', 'es_ES', 'it_IT', 'nl_NL',
    'pt_BR', 'ru_RU', 'ar_SA', 'tr_TR', 'pl_PL',
    'vi_VN', 'th_TH', 'sv_SE', 'hi_IN', 'id_ID',
  ];
  const sizes = [Size(320, 568), Size(360, 640), Size(375, 812), Size(411, 731)];

  final minText = <String, double>{}; // 언어 → 글자 최소 배율
  final minTextWhere = <String, String>{};
  final minFit = <String, double>{}; // 언어 → 화면 맞춤 최소 배율
  final small = <String, Map<String, double>>{}; // 언어 → (글자@폭 → 배율), 0.85 미만만
  final smallPt = <String, double>{}; // 글자@폭 → 기준 화면 pt
  // 기준 화면(375×812)에서 이보다 작게 보이면 실패 — labelSmall(11pt)의 약 0.82배
  const minReadablePt = 9.0;

  // 테스트 기본 글꼴(FlutterTest)은 모든 글자를 정사각형으로 그려 라틴 문자 폭을 실제의 거의 2배로
  // 잰다. 실제 폭에 가깝게 재려고 모든 문자를 담은 Arial Unicode를 Roboto 이름으로 올린다
  // (Arial은 Roboto·SF보다 약간 넓어 굵은 글씨 폭 차이를 덮는 쪽으로 보수적이다).
  setUpAll(() async {
    final bytes = File('/System/Library/Fonts/Supplemental/Arial Unicode.ttf').readAsBytesSync();
    final loader = FontLoader('Roboto')..addFont(Future.value(ByteData.view(bytes.buffer)));
    await loader.load();
  });

  Widget body({required String state, required bool busy, required bool warnings}) {
    return Builder(builder: (context) {
      final time = formatTimeOfDay(18, 0);
      final title = switch (state) {
        'reported' => '${'subject_home_check_title_last'.tr}${labelSeparator(koSpaced: true)}2026-12-12',
        'waiting' => 'subject_home_check_title_checking'.tr,
        _ => 'subject_home_check_title_scheduled'.tr,
      };
      final bodyText = switch (state) {
        'reported' => 'subject_home_check_body_reported'.trParams({'time': time}),
        'waiting' => 'subject_home_check_body_waiting'.trParams({'time': time}),
        _ => 'subject_home_check_body_scheduled'.trParams({'time': time}),
      };
      return Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) => Padding(
                    padding: EdgeInsets.symmetric(horizontal: AppSpacing.horizontalMargin),
                    child: SizedBox(
                      height: box.maxHeight,
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: FitToHeight(
                          child: FitColumn(
                            children: [
                              SizedBox(height: AppSpacing.vxs),
                              OneLineText('subject_home_share_title'.tr,
                                  style: AppTextTheme.headlineSmall(fw: FontWeight.w800)),
                              SizedBox(height: AppSpacing.vsm),
                              BatteryOptimizationWarning(needsAction: warnings, onTap: () {}),
                              FitGrow(
                                child: InviteCodeShareCard(
                                    inviteCode: '4VN-BXV2', isDark: false, onCopy: () {}, onShare: () {}),
                              ),
                              ActivityPermissionWarning(denied: warnings, onTap: () {}),
                              SizedBox(height: AppSpacing.vmd),
                              FitGrow(
                                child: DayOrbitCard(
                                  state: state,
                                  title: title,
                                  body: bodyText,
                                  hour: 18,
                                  minute: 0,
                                  heartbeatTime: time,
                                  onScheduleTap: () {},
                                ),
                              ),
                              SizedBox(height: AppSpacing.vmd),
                              FitGrow(child: PulseActionButton(isReporting: busy, enabled: true, onPressed: () {})),
                              SizedBox(height: AppSpacing.vsm),
                              FitGrow(child: SosActionButton(isSending: busy, enabled: true, onPressed: () {})),
                              SizedBox(height: AppSpacing.vlg),
                              LocationPermissionWarning(denied: warnings, onTap: () {}),
                              SizedBox(height: AppSpacing.vsm),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 60), // 하단 고정 광고 자리
            ],
          ),
        ),
      );
    });
  }

  String describe(RenderObject r) {
    if (r is RenderParagraph) return r.text.toPlainText();
    String? found;
    r.visitChildren((c) => found ??= describe(c));
    return found ?? '';
  }

  for (final size in sizes) {
    for (final code in locales) {
      testWidgets('잘림·오버플로 없음 — $code @ ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        addTearDown(tearDownGetX);
        SharedPreferences.setMockInitialValues({});
        Get.put(ThemeService());
        final parts = code.split('_');

        for (final warnings in [true, false]) {
          for (final state in ['reported', 'pending', 'waiting']) {
            for (final busy in [false, true]) {
              await tester.pumpWidget(
                ScreenUtilInit(
                  designSize: const Size(375, 812),
                  minTextAdapt: true,
                  builder: (context, child) => GetMaterialApp(
                    debugShowCheckedModeBanner: false,
                    translations: AppTranslations(),
                    locale: Locale(parts[0], parts[1]),
                    fallbackLocale: const Locale('en', 'US'),
                    theme: AppTheme.lightTheme,
                    home: body(state: state, busy: busy, warnings: warnings),
                  ),
                ),
              );
              await tester.pump(const Duration(milliseconds: 1600));
              expect(tester.takeException(), isNull, reason: '$code $state busy=$busy warnings=$warnings');

              var minFitNow = 1.0;
              for (final r in tester.allRenderObjects) {
                if (r is RenderFitToHeight) minFitNow = math.min(minFitNow, r.scale);
              }
              for (final r in tester.allRenderObjects) {
                if (r is RenderParagraph) {
                  expect(r.didExceedMaxLines, isFalse,
                      reason: '잘림: "${r.text.toPlainText()}" ($code ${size.width.toInt()}x${size.height.toInt()} $state)');
                }
                if (r is RenderFittedBox && r.child != null && r.child!.size.width > 0) {
                  final k = math.min(1.0, r.size.width / r.child!.size.width);
                  final para = r.child;
                  // 실제 보이는 글자 크기를 기준 화면(375×812) pt로 환산 — 화면 크기 보정(ScreenUtil)은 빼고
                  // 한 줄 맞춤 축소와 화면 맞춤(FitToHeight) 축소만 반영한다.
                  final fit = minFitNow;
                  final pt = para is RenderParagraph && para.text.style?.fontSize != null
                      ? para.text.style!.fontSize! / ScreenUtil().scaleText * k * fit
                      : null;
                  final key = '${describe(r)} @${size.width.toInt()}';
                  if (k < (minText[code] ?? 1.0)) {
                    minText[code] = k;
                    minTextWhere[code] = key;
                  }
                  if (k < 0.85) {
                    final m = small.putIfAbsent(code, () => {});
                    m[key] = math.min(m[key] ?? 1.0, k);
                  }
                  if (pt != null) {
                    smallPt[key] = math.min(smallPt[key] ?? 99, pt);
                    expect(pt, greaterThanOrEqualTo(minReadablePt),
                        reason: '너무 작음: "$key" ${pt.toStringAsFixed(1)}pt ($code $state)');
                  }
                }
                if (r is RenderFitToHeight) {
                  minFit[code] = math.min(minFit[code] ?? 1.0, r.scale);
                }
              }
            }
          }
        }
        await tester.pumpWidget(const SizedBox());
      });
    }
  }

  tearDownAll(() {
    // ignore: avoid_print
    print('\n언어   글자최소배율  화면맞춤최소배율  가장 많이 줄어든 글자');
    for (final code in locales) {
      // ignore: avoid_print
      print('$code  ${(minText[code] ?? 1).toStringAsFixed(2)}         '
          '${(minFit[code] ?? 1).toStringAsFixed(2)}             ${minTextWhere[code] ?? '-'}');
    }
    // ignore: avoid_print
    print('\n가장 작게 보이는 글자 15개(기준 화면 pt)');
    final byPt = smallPt.entries.toList()..sort((a, b) => a.value.compareTo(b.value));
    for (final e in byPt.take(15)) {
      // ignore: avoid_print
      print('${e.value.toStringAsFixed(1)}pt  ${e.key}');
    }
    // ignore: avoid_print
    print('\n0.85 미만으로 줄어든 글자 전부');
    for (final code in locales) {
      for (final e in (small[code] ?? {}).entries) {
        // ignore: avoid_print
        print('$code  ${e.value.toStringAsFixed(2)}  ${e.key}');
      }
    }
  });
}
