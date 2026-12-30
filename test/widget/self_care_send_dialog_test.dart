import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anbucheck/app/core/services/self_care_service.dart';
import 'package:anbucheck/app/core/services/theme_service.dart';
import 'package:anbucheck/app/core/theme/app_theme.dart';
import 'package:anbucheck/app/core/translations/app_translations.dart';
import 'package:anbucheck/app/data/datasources/local/self_care_local_datasource.dart';
import 'package:anbucheck/app/domain/entities/self_care_entity.dart';
import 'package:anbucheck/app/domain/repositories/self_care_repository.dart';

import '../helpers/test_helper.dart';

const _saved = '며칠째 소식이 없으면 전화해 줘.';
const _edited = '나 지금 병원이야.';

class _FakeRepository implements SelfCareRepository {
  SelfCareEntity current = const SelfCareEntity(
    status: SelfCareStatus.active,
    contactAfterDays: 5,
    myEmail: 'me@a.com',
    nickname: '길동',
    message: _saved,
    includeLocation: false,
    contacts: [SelfCareContact(method: SelfCareMethod.email, value: 'a@a.com')],
  );
  bool fail = false;
  final sent = <String?>[];
  final inputs = <SelfCareInput>[];

  @override
  Future<SelfCareEntity> get() async => current;

  @override
  Future<void> sendMessage({String? message}) async {
    if (fail) throw const SelfCareException(SelfCareError.failed);
    sent.add(message);
  }

  @override
  Future<SelfCareEntity> save(SelfCareInput input) async {
    inputs.add(input);
    return current;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// [저장된 메시지 보내기] — 고쳐 보내도 묻지 않고 저장하지 않으며, 실패하면 고친 글이 남는다.
void main() {
  setupTestBinding();

  late _FakeRepository repo;
  late SelfCareService service;

  setUpAll(() async {
    final bytes = File('/System/Library/Fonts/Supplemental/Arial Unicode.ttf').readAsBytesSync();
    await (FontLoader('Roboto')..addFont(Future.value(ByteData.view(bytes.buffer)))).load();
  });

  Future<void> settle(WidgetTester tester, [int ms = 800]) async {
    for (var i = 0; i < ms ~/ 100; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> open(WidgetTester tester, {Size size = const Size(375, 812), double scale = 1}) async {
    SharedPreferences.setMockInitialValues({});
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('flutter.baseflow.com/permissions/methods'),
      (_) async => 1, // 알림 허용됨
    );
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
    repo = _FakeRepository();
    service = SelfCareService(repo, SelfCareLocalDatasource());
    service.askAndSendMessage(); // 글이 비어 있으므로 서버에서 받아 온 뒤 연다
    await settle(tester);
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.tap(find.text(text));
    await settle(tester);
  }

  testWidgets('고치지 않고 보내면 저장된 글 그대로 보내고 저장을 묻지 않는다', (tester) async {
    await open(tester);
    expect(find.text(_saved), findsOneWidget);
    await tapText(tester, '보내기');
    expect(repo.sent, [null]);
    expect(find.textContaining('고친 글을 저장할까요?'), findsNothing);
    await settle(tester, 6000);
    expect(repo.inputs, isEmpty);
  });

  testWidgets('고쳐 보내고 [저장]을 누르면 글만 바꿔 저장한다', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(EditableText), _edited);
    await tapText(tester, '보내기');
    expect(repo.sent, [_edited]);
    expect(repo.inputs, isEmpty);
    await tapText(tester, '저장');
    await settle(tester, 6000);
    final input = repo.inputs.single;
    expect(input.message, _edited);
    expect((input.contactAfterDays, input.myEmail, input.nickname, input.includeLocation), (5, 'me@a.com', '길동', false));
    expect(input.contacts.single.value, 'a@a.com');
  });

  testWidgets('고쳐 보내고 저장하지 않거나 답하지 않으면 저장된 글은 그대로다', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(EditableText), _edited);
    await tapText(tester, '보내기');
    await settle(tester, 12000);
    expect(repo.sent, [_edited]);
    expect(repo.inputs, isEmpty);
  });

  testWidgets('보내지 못하면 창과 고친 글이 남고 다시 보낼 수 있다', (tester) async {
    await open(tester);
    repo.fail = true;
    await tester.enterText(find.byType(EditableText), _edited);
    await tapText(tester, '보내기');
    expect(find.text('연락받을 분께 보내지 못했습니다'), findsOneWidget);
    expect(find.text(_edited), findsOneWidget);
    repo.fail = false;
    await tapText(tester, '보내기');
    expect(repo.sent, [_edited]);
    await settle(tester, 12000);
  });

  testWidgets('비어 있거나 인터넷 주소가 있으면 보낼 수 없다', (tester) async {
    await open(tester);
    for (final text in ['  ', 'www.a.com 봐 줘']) {
      await tester.enterText(find.byType(EditableText), text);
      await settle(tester);
      await tester.ensureVisible(find.text('보내기'));
      await tester.tap(find.text('보내기'), warnIfMissed: false);
      await settle(tester);
    }
    expect(repo.sent, isEmpty);
    await tapText(tester, '취소');
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('작은 화면·글자 $scale배·500자에서 넘치지 않는다', (tester) async {
      await open(tester, size: const Size(320, 568), scale: scale);
      await tester.enterText(find.byType(EditableText), '가' * 510);
      await settle(tester);
      expect(find.text('500 / 500'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tapText(tester, '취소');
    });
  }
}
