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
import 'package:anbucheck/app/domain/entities/self_care_entity.dart';
import 'package:anbucheck/app/modules/self_care_setup/views/self_care_contact_dialog.dart';

import '../helpers/test_helper.dart';

/// 연락받을 분 추가 창 — 작은 화면·큰 글자에서 넘치지 않는지, 여러 번 여닫아도 오류가 없는지.
void main() {
  setupTestBinding();

  const options = SelfCareOptions(
    methods: SelfCareMethod.values,
    countries: [
      SelfCareCountry(id: 'KR', name: '대한민국', code: '+82', trunk: '0', example: '010-1234-5678', mobilePattern: r'10\d{8}'),
      SelfCareCountry(id: 'FR', name: '프랑스', code: '+33', trunk: '0', example: '06 12 34 56 78', mobilePattern: r'[67]\d{8}'),
    ],
  );

  setUpAll(() async {
    final bytes = File('/System/Library/Fonts/Supplemental/Arial Unicode.ttf').readAsBytesSync();
    await (FontLoader('Roboto')..addFont(Future.value(ByteData.view(bytes.buffer)))).load();
  });

  // 배경의 물결이 계속 움직여 pumpAndSettle을 쓸 수 없다
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> open(WidgetTester tester, Size size, double scale) async {
    SharedPreferences.setMockInitialValues({});
    Get.put(ThemeService());
    addTearDown(Get.reset);
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(ScreenUtilInit(
      designSize: const Size(375, 812),
      minTextAdapt: true,
      builder: (_, _) => GetMaterialApp(
        translations: AppTranslations(),
        locale: const Locale('ko', 'KR'),
        theme: AppTheme.lightTheme,
        home: const Scaffold(),
      ),
    ));
    await tester.pump();
  }

  for (final size in const [Size(320, 568), Size(375, 812)]) {
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('${size.width.toInt()}폭·글자 $scale배: 방법을 바꾸고 나라를 골라 추가한다', (tester) async {
        await open(tester, size, scale);
        for (var round = 0; round < 3; round++) {
          final result = SelfCareContactDialog.show(options: options, myEmail: 'me@a.com', others: const []);
          await settle(tester);
          for (final name in ['전화', '문자']) {
            await tester.ensureVisible(find.text(name));
            await tester.tap(find.text(name));
            await settle(tester);
          }
          await tester.ensureVisible(find.textContaining('▾'));
          await tester.tap(find.textContaining('▾'));
          await settle(tester);
          await tester.tap(find.text('프랑스'));
          await settle(tester);
          expect(find.text('+33 ▾'), findsOneWidget);
          await tester.enterText(find.byType(EditableText), '0612345678');
          await settle(tester);
          await tester.ensureVisible(find.text('추가'));
          await tester.tap(find.text('추가'));
          await settle(tester);
          final contact = await result;
          expect(contact?.country, 'FR');
          expect(contact?.method, SelfCareMethod.sms);
          expect(contact?.value, startsWith('+33 6'));
          expect(tester.takeException(), isNull);
        }
      });
    }
  }

  // 서버가 켠 방법만 보인다 — 문자·전화는 따로따로 켤 수 있다
  for (final (methods, shown, hidden) in const [
    ([SelfCareMethod.email], <String>[], ['문자', '전화']),
    ([SelfCareMethod.email, SelfCareMethod.sms], ['문자'], ['전화']),
    ([SelfCareMethod.email, SelfCareMethod.phone], ['전화'], ['문자']),
    (SelfCareMethod.values, ['문자', '전화'], <String>[]),
  ]) {
    testWidgets('${methods.map((m) => m.name).join('+')}만 켜지면 그 방법만 나온다', (tester) async {
      await open(tester, const Size(375, 812), 1);
      SelfCareContactDialog.show(
        options: SelfCareOptions(methods: methods, countries: options.countries),
        myEmail: 'me@a.com',
        others: const [],
      );
      await settle(tester);
      for (final name in shown) {
        expect(find.text(name), findsOneWidget);
      }
      for (final name in hidden) {
        expect(find.text(name), findsNothing);
      }
      // 이메일뿐이면 고르는 줄이 없고 입력칸 이름만, 여러 개면 고르는 줄까지 둘
      expect(find.text('이메일'), findsNWidgets(methods.length == 1 ? 1 : 2));
    });
  }

  testWidgets('메일을 받을 수 없는 주소면 알려 주고, 고치면 추가된다', (tester) async {
    await open(tester, const Size(375, 812), 1);
    final asked = <String>[];
    final result = SelfCareContactDialog.show(
      options: const SelfCareOptions(methods: [SelfCareMethod.email], countries: []),
      myEmail: 'me@a.com',
      others: const [],
      checkEmail: (email) async {
        asked.add(email);
        return !email.endsWith('.con');
      },
    );
    await settle(tester);
    await tester.enterText(find.byType(EditableText), 'a@naver.con');
    await settle(tester);
    await tester.tap(find.text('추가'));
    await settle(tester);
    expect(find.text('이메일 주소를 확인해 주세요'), findsOneWidget);

    await tester.enterText(find.byType(EditableText), 'a@naver.com');
    await settle(tester);
    expect(find.text('이메일 주소를 확인해 주세요'), findsNothing);
    await tester.tap(find.text('추가'));
    await settle(tester);
    expect((await result)?.value, 'a@naver.com');
    expect(asked, ['a@naver.con', 'a@naver.com']);
    expect(tester.takeException(), isNull);
  });
}
