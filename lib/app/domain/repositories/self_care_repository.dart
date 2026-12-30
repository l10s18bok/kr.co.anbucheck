import 'package:anbucheck/app/domain/entities/self_care_entity.dart';

/// 셀프케어 저장소 — 실패는 [SelfCareException]으로 알린다.
abstract class SelfCareRepository {
  Future<SelfCareEntity> get();
  Future<SelfCareEntity> save(SelfCareInput input);
  Future<void> stop();

  Future<SelfCareCodeSent> sendEmailCode(String email);

  /// 맞으면 등록할 때 함께 보낼 확인표를 돌려준다.
  Future<String> confirmEmailCode(String email, String code);

  /// @ 뒤쪽이 메일을 받는 곳인지 서버가 조회한다(메일은 보내지 않는다). 알 수 없으면 true.
  Future<bool> canReceiveEmail(String email);

  /// 기간 없이 멈춘다 — [resume]을 부를 때까지
  Future<void> pause();
  Future<void> resume();
  Future<SelfCareConfirmResult> confirm();

  /// 저장된 글을 지금 보낸다. [message]가 있으면 **이번에만** 그 글로 보내고 저장된 글은 그대로 둔다.
  Future<void> sendMessage({String? message});
  Future<void> sendTestEmail();
  Future<SelfCarePreview> preview(SelfCareInput input);

  Future<SelfCareDraft> loadDraft();
  Future<void> saveDraft(SelfCareDraft draft);
  Future<void> clearDraft();
}
