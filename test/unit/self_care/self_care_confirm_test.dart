import 'package:anbucheck/app/core/services/self_care_service.dart';
import 'package:anbucheck/app/data/datasources/local/self_care_local_datasource.dart';
import 'package:anbucheck/app/domain/entities/self_care_entity.dart';
import 'package:anbucheck/app/domain/repositories/self_care_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeRepository implements SelfCareRepository {
  SelfCareEntity current = const SelfCareEntity(status: SelfCareStatus.active);
  SelfCareError? getError;
  SelfCareError? confirmError;
  int confirms = 0;

  @override
  Future<SelfCareEntity> get() async {
    if (getError != null) throw SelfCareException(getError!);
    return current;
  }

  @override
  Future<SelfCareConfirmResult> confirm() async {
    confirms++;
    if (confirmError != null) throw SelfCareException(confirmError!);
    return const SelfCareConfirmResult();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// 앱을 열었을 때의 확인 규칙 — 하루 한 번만 보내고, 실패를 성공으로 남기지 않는다.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeRepository repo;
  late SelfCareService service;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    repo = _FakeRepository();
    service = SelfCareService(repo, SelfCareLocalDatasource());
  });

  test('앱을 처음 열면 확인을 보내고, 같은 날 다시 열면 보내지 않는다', () async {
    await service.confirmIfNeeded();
    expect(repo.confirms, 1);
    await service.confirmIfNeeded();
    expect(repo.confirms, 1);
  });

  test('소식이 끊긴 날을 세는 중이면 오늘 이미 확인했어도 다시 보낸다', () async {
    await service.confirmIfNeeded();
    repo.current = const SelfCareEntity(status: SelfCareStatus.active, missedDays: 2);
    await service.confirmIfNeeded();
    expect(repo.confirms, 2);
  });

  test('본인이 멈췄거나 만료됐거나 등록하지 않았으면 보내지 않는다', () async {
    for (final status in [SelfCareStatus.paused, SelfCareStatus.stopped, SelfCareStatus.none]) {
      repo.current = SelfCareEntity(status: status, missedDays: 3);
      await service.confirmIfNeeded();
    }
    expect(repo.confirms, 0);
  });

  test('전송에 실패하면 확인한 날로 남기지 않고, 무소식 일수도 그대로 둔다', () async {
    repo.current = const SelfCareEntity(status: SelfCareStatus.active, missedDays: 2, level: 'caution');
    repo.confirmError = SelfCareError.network;
    await service.confirmIfNeeded();
    expect(await SelfCareLocalDatasource().getConfirmedDate(), isNull);
    expect(service.entity.value!.missedDays, 2);
    expect(service.entity.value!.isNormal, isFalse);
    // 다음에 열면 다시 보낸다
    repo.confirmError = null;
    await service.confirmIfNeeded();
    expect(repo.confirms, 2);
    expect(await SelfCareLocalDatasource().getConfirmedDate(), isNotNull);
    await service.reset();
  });

  test('전하지 못한 확인이 남아 있어도 그만두면 안부 홈의 표시가 사라진다', () async {
    await service.load();
    repo.confirmError = SelfCareError.network;
    await service.confirm(fromTap: true);
    expect(service.confirmFailed.value, isTrue);
    await service.apply(SelfCareEntity.empty);
    expect(service.confirmFailed.value, isFalse);
    expect(service.isInUse, isFalse);
  });

  test('서버가 지원하지 않으면 들어가는 곳을 숨기고, 통신 실패면 마지막 값을 지킨다', () async {
    await service.load();
    expect(service.isSupported, isTrue);
    repo.getError = SelfCareError.network;
    await service.load();
    expect(service.isActive, isTrue);
    repo.getError = SelfCareError.unsupported;
    await service.load();
    expect(service.isSupported, isFalse);
  });
}
