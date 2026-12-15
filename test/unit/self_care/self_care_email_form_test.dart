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
}
