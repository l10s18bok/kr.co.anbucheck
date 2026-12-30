import 'package:anbucheck/app/domain/entities/self_care_entity.dart';
import 'package:anbucheck/app/domain/repositories/self_care_repository.dart';
import 'package:anbucheck/app/domain/usecases/self_care_usecases.dart';
import 'package:anbucheck/app/modules/self_care_setup/controllers/self_care_forms.dart';
import 'package:flutter_test/flutter_test.dart';

class _Repo implements SelfCareRepository {
  int sent = 0;

  @override
  Future<SelfCareCodeSent> sendEmailCode(String email) async {
    sent++;
    return const SelfCareCodeSent(cooldownSeconds: 60, expiresSeconds: 600);
  }

  @override
  Future<String> confirmEmailCode(String email, String code) async => 'new-token';

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

/// 쓰다 만 등록을 며칠 뒤에 이어 하면 인증 확인표가 만료돼 있을 수 있다.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('확인표가 만료되면 같은 주소로 다시 인증할 수 있다', () async {
    final repo = _Repo();
    final form = SelfCareEmailForm(SendEmailCodeUseCase(repo), ConfirmEmailCodeUseCase(repo));
    form.fill('me@example.com', verified: 'me@example.com', verifiedToken: 'old-token');
    expect(form.isVerified, isTrue);
    expect(form.canSend, isFalse);

    form.expire();
    expect(form.isVerified, isFalse);
    expect(form.token, isNull);
    expect(form.errorKey.value, 'self_care_code_expired');
    expect(form.canSend, isTrue);

    await form.sendCode();
    expect(repo.sent, 1);
    expect(form.errorKey.value, isNull);
    await form.onCodeChanged('123456');
    expect(form.isVerified, isTrue);
    expect(form.token, 'new-token');
    form.dispose();
  });

  // 메일 앱에 다녀오는 사이 안드로이드가 앱을 정리하면 처음부터 다시 켜진다(2026-12-18 갤럭시 A32·네이버 앱).
  group('보낸 인증번호 이어 쓰기', () {
    test('보내면 보낸 시각과 대기 시간을 남기고 임시 저장을 부른다', () async {
      final repo = _Repo();
      var saved = 0;
      final form = SelfCareEmailForm(SendEmailCodeUseCase(repo), ConfirmEmailCodeUseCase(repo), onChanged: () => saved++);
      form.onEmailChanged('me@example.com');
      saved = 0;
      await form.sendCode();
      expect(form.codeSentAt, isNotNull);
      expect(form.codeCooldown, 60);
      expect(saved, greaterThan(0));
      await form.onCodeChanged('123456');
      expect(form.codeSentAt, isNull, reason: '인증을 마치면 이어 쓸 번호가 없다');
      form.dispose();
    });

    test('10분 안이면 번호 칸을 켜고 남은 대기 시간을 이어서 센다', () {
      final repo = _Repo();
      final form = SelfCareEmailForm(SendEmailCodeUseCase(repo), ConfirmEmailCodeUseCase(repo));
      form.fill('me@example.com');
      form.restoreSentCode(DateTime.now().subtract(const Duration(seconds: 20)), 60);
      expect(form.codeSent.value, isTrue);
      expect(form.cooldown.value, inInclusiveRange(39, 40));
      form.dispose();
    });

    test('10분이 지났으면 번호 칸을 켜지 않는다', () {
      final repo = _Repo();
      final form = SelfCareEmailForm(SendEmailCodeUseCase(repo), ConfirmEmailCodeUseCase(repo));
      form.fill('me@example.com');
      form.restoreSentCode(DateTime.now().subtract(const Duration(minutes: 10)), 60);
      expect(form.codeSent.value, isFalse);
      form.dispose();
    });

    test('주소를 바꾸면 보낸 번호를 잊는다', () async {
      final repo = _Repo();
      final form = SelfCareEmailForm(SendEmailCodeUseCase(repo), ConfirmEmailCodeUseCase(repo));
      form.onEmailChanged('me@example.com');
      await form.sendCode();
      form.onEmailChanged('other@example.com');
      expect(form.codeSentAt, isNull);
      expect(form.codeSent.value, isFalse);
      form.dispose();
    });

    test('임시 저장의 hasLiveCode — 10분 안·인증 전일 때만', () {
      final now = DateTime.now();
      expect(SelfCareDraft(myEmail: 'a@b.co', codeSentAt: now.subtract(const Duration(minutes: 3))).hasLiveCode, isTrue);
      expect(SelfCareDraft(myEmail: 'a@b.co', codeSentAt: now.subtract(const Duration(minutes: 11))).hasLiveCode, isFalse);
      expect(
        SelfCareDraft(myEmail: 'a@b.co', verifiedEmail: 'A@b.co', codeSentAt: now.subtract(const Duration(minutes: 3))).hasLiveCode,
        isFalse,
      );
      expect(const SelfCareDraft(myEmail: 'a@b.co').hasLiveCode, isFalse);
    });
  });
}
