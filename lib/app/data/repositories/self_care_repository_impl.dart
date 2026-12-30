import 'package:anbucheck/app/core/network/api_endpoints.dart';
import 'package:anbucheck/app/data/datasources/local/self_care_local_datasource.dart';
import 'package:anbucheck/app/data/datasources/remote/self_care_remote_datasource.dart';
import 'package:anbucheck/app/data/models/self_care_model.dart';
import 'package:anbucheck/app/domain/entities/self_care_entity.dart';
import 'package:anbucheck/app/domain/repositories/self_care_repository.dart';

class SelfCareRepositoryImpl implements SelfCareRepository {
  final SelfCareRemoteDatasource _remoteDs;
  final SelfCareLocalDatasource _localDs;

  SelfCareRepositoryImpl(this._remoteDs, this._localDs);

  /// 동의 문구의 판 번호 — 문구의 뜻이 바뀌면 올린다(서버가 무엇에 동의했는지 남긴다).
  static const int _consentVersion = 1;

  @override
  Future<SelfCareEntity> get() async => _toEntity(await _remoteDs.get());

  @override
  Future<SelfCareEntity> save(SelfCareInput input) async => _toEntity(await _remoteDs.save({
        ..._inputBody(input),
        if (input.emailToken != null) 'email_token': input.emailToken,
        // 다른 사람에게 연락하지 않으면 저장할 연락처도 글도 없어 동의를 받지 않는다.
        if (!input.isSolo) 'consent_version': _consentVersion,
      }));

  @override
  Future<void> stop() => _remoteDs.stop();

  @override
  Future<SelfCareCodeSent> sendEmailCode(String email) async {
    final body = await _remoteDs.post(
      ApiEndpoints.selfCareVerifyEmail,
      body: {'email': email, 'locale': SelfCareRemoteDatasource.locale},
    );
    return SelfCareCodeSent(
      cooldownSeconds: (body['cooldown'] as num?)?.toInt() ?? 60,
      expiresSeconds: (body['expires'] as num?)?.toInt() ?? 600,
    );
  }

  @override
  Future<String> confirmEmailCode(String email, String code) async {
    final body = await _remoteDs.post(
      ApiEndpoints.selfCareVerifyEmailConfirm,
      body: {'email': email, 'code': code},
      badRequest: SelfCareError.codeWrong,
    );
    final token = body['token'] as String?;
    if (token == null) throw const SelfCareException(SelfCareError.failed);
    return token;
  }

  @override
  Future<bool> canReceiveEmail(String email) async {
    try {
      final body = await _remoteDs
          .post(ApiEndpoints.selfCareCheckEmail, body: {'email': email})
          .timeout(const Duration(seconds: 5));
      return body['deliverable'] as bool? ?? true;
    } catch (_) {
      return true; // 조회하지 못했다고 등록을 막지 않는다
    }
  }

  @override
  Future<void> pause() => _remoteDs.post(ApiEndpoints.selfCarePause);

  @override
  Future<void> resume() => _remoteDs.post(ApiEndpoints.selfCareResume);

  @override
  Future<SelfCareConfirmResult> confirm() async {
    final body = await _remoteDs.post(
      ApiEndpoints.selfCareConfirm,
      body: {'locale': SelfCareRemoteDatasource.locale},
    );
    final message = (body['message'] as String?)?.trim();
    return SelfCareConfirmResult(
      missedDays: (body['missed_days'] as num?)?.toInt() ?? 0,
      message: message == null || message.isEmpty ? null : message,
      contactSentAt: SelfCareModel.parseServerTime(body['contact_sent_at'] as String?),
    );
  }

  @override
  Future<void> sendMessage({String? message}) =>
      _remoteDs.post(ApiEndpoints.selfCareMessage, body: {'message': ?message});

  @override
  Future<void> sendTestEmail() => _remoteDs.post(ApiEndpoints.selfCareTestEmail);

  @override
  Future<SelfCarePreview> preview(SelfCareInput input) async {
    final body = await _remoteDs.post(ApiEndpoints.selfCarePreview, body: _inputBody(input));
    return SelfCarePreview(
      subject: body['subject'] as String? ?? '',
      body: body['body'] as String? ?? '',
    );
  }

  Map<String, dynamic> _inputBody(SelfCareInput input) => {
        'contacts': [
          for (final c in input.contacts)
            {'method': c.method.name, 'value': c.value, if (c.country != null) 'country': c.country},
        ],
        if (!input.isSolo) ...{
          'my_email': input.myEmail,
          'nickname': input.nickname,
          'message': input.message,
          'contact_after_days': input.contactAfterDays,
          'include_location': input.includeLocation,
        },
        'locale': SelfCareRemoteDatasource.locale,
      };

  SelfCareEntity _toEntity(Map<String, dynamic> body) {
    return SelfCareModel.fromJson(body).toEntity();
  }

  @override
  Future<SelfCareDraft> loadDraft() async {
    final d = await _localDs.getDraft();
    if (d == null) return const SelfCareDraft();
    return SelfCareDraft(
      days: d['days'] as int? ?? 5,
      myEmail: d['my_email'] as String? ?? '',
      verifiedEmail: d['verified_email'] as String?,
      emailToken: d['email_token'] as String?,
      contacts: [
        for (final c in d['contacts'] as List? ?? const [])
          ?SelfCareContactModel.fromJson(Map<String, dynamic>.from(c as Map)).toEntity(),
      ],
      nickname: d['nickname'] as String? ?? '',
      message: d['message'] as String? ?? '',
      solo: d['solo'] as bool? ?? false,
      codeSentAt: switch (d['code_sent_at']) {
        final int ms => DateTime.fromMillisecondsSinceEpoch(ms),
        _ => null,
      },
      codeCooldown: d['code_cooldown'] as int? ?? 0,
    );
  }

  @override
  Future<void> saveDraft(SelfCareDraft draft) => _localDs.saveDraft({
        'days': draft.days,
        'my_email': draft.myEmail,
        'verified_email': draft.verifiedEmail,
        'email_token': draft.emailToken,
        'contacts': [for (final c in draft.contacts) SelfCareContactModel.fromEntity(c).toJson()],
        'nickname': draft.nickname,
        'message': draft.message,
        'solo': draft.solo,
        'code_sent_at': draft.codeSentAt?.millisecondsSinceEpoch,
        'code_cooldown': draft.codeCooldown,
      });

  @override
  Future<void> clearDraft() => _localDs.clearDraft();
}
