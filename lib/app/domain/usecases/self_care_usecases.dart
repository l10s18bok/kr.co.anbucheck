import 'package:anbucheck/app/domain/entities/self_care_entity.dart';
import 'package:anbucheck/app/domain/repositories/self_care_repository.dart';

/// 셀프케어 UseCase 모음 — 하나가 한 동작만 맡는다.

class GetSelfCareUseCase {
  final SelfCareRepository _repository;
  GetSelfCareUseCase(this._repository);
  Future<SelfCareEntity> call() => _repository.get();
}

class SaveSelfCareUseCase {
  final SelfCareRepository _repository;
  SaveSelfCareUseCase(this._repository);
  Future<SelfCareEntity> call(SelfCareInput input) => _repository.save(input);
}

class StopSelfCareUseCase {
  final SelfCareRepository _repository;
  StopSelfCareUseCase(this._repository);
  Future<void> call() => _repository.stop();
}

class SendEmailCodeUseCase {
  final SelfCareRepository _repository;
  SendEmailCodeUseCase(this._repository);
  Future<SelfCareCodeSent> call(String email) => _repository.sendEmailCode(email);
}

class ConfirmEmailCodeUseCase {
  final SelfCareRepository _repository;
  ConfirmEmailCodeUseCase(this._repository);
  Future<String> call(String email, String code) => _repository.confirmEmailCode(email, code);
}

/// 연락받을 분의 주소를 넣을 때 한 번 — @ 앞쪽이 실제로 있는지는 확인하지 않는다(2026-12-16 사용자 결정)
class CheckEmailDomainUseCase {
  final SelfCareRepository _repository;
  CheckEmailDomainUseCase(this._repository);
  Future<bool> call(String email) => _repository.canReceiveEmail(email);
}

class PauseSelfCareUseCase {
  final SelfCareRepository _repository;
  PauseSelfCareUseCase(this._repository);
  Future<void> call() => _repository.pause();
}

class ResumeSelfCareUseCase {
  final SelfCareRepository _repository;
  ResumeSelfCareUseCase(this._repository);
  Future<void> call() => _repository.resume();
}

class ConfirmSelfCareUseCase {
  final SelfCareRepository _repository;
  ConfirmSelfCareUseCase(this._repository);
  Future<SelfCareConfirmResult> call() => _repository.confirm();
}

class SendSelfCareMessageUseCase {
  final SelfCareRepository _repository;
  SendSelfCareMessageUseCase(this._repository);
  Future<void> call({String? message}) => _repository.sendMessage(message: message);
}

class SendTestEmailUseCase {
  final SelfCareRepository _repository;
  SendTestEmailUseCase(this._repository);
  Future<void> call() => _repository.sendTestEmail();
}

class PreviewSelfCareUseCase {
  final SelfCareRepository _repository;
  PreviewSelfCareUseCase(this._repository);
  Future<SelfCarePreview> call(SelfCareInput input) => _repository.preview(input);
}

/// 쓰던 내용(휴대폰에만 저장) 읽기·쓰기·지우기
class SelfCareDraftUseCase {
  final SelfCareRepository _repository;
  SelfCareDraftUseCase(this._repository);
  Future<SelfCareDraft> load() => _repository.loadDraft();
  Future<void> save(SelfCareDraft draft) => _repository.saveDraft(draft);
  Future<void> clear() => _repository.clearDraft();
}
