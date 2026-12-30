import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:anbucheck/app/domain/entities/self_care_entity.dart';
import 'package:anbucheck/app/domain/usecases/self_care_usecases.dart';

/// 등록 4단계와 수정 화면이 함께 쓰는 입력칸의 상태와 규칙.

/// 연락할 때(며칠 동안 소식이 없으면)
class SelfCareDaysForm {
  static const presets = [5, 10, 15, 20, 25, 30];

  final customController = TextEditingController();

  /// 지금 고른 값. 직접 입력이 범위를 벗어났거나 비어 있으면 null.
  final days = RxnInt(5);

  /// 직접 입력 중인가 — 입력하면 버튼 선택이 풀린다
  final isCustom = false.obs;
  final outOfRange = false.obs;

  bool get isValid => days.value != null;

  void set(int value) {
    if (presets.contains(value)) {
      pick(value);
    } else {
      customController.text = '$value';
      onCustomChanged('$value');
    }
  }

  void pick(int value) {
    customController.clear();
    isCustom.value = false;
    outOfRange.value = false;
    days.value = value;
  }

  void onCustomChanged(String text) {
    final value = int.tryParse(text);
    if (value == null) {
      // 지우면 다시 버튼에서 고르게 한다
      isCustom.value = false;
      outOfRange.value = false;
      days.value = null;
      return;
    }
    isCustom.value = true;
    final ok = value >= SelfCareEntity.minDays && value <= SelfCareEntity.maxDays;
    // "1"은 10~19를 치는 중일 수 있지만, 멈추면 틀린 값이므로 바로 알려 준다
    outOfRange.value = !ok;
    days.value = ok ? value : null;
  }

  void dispose() => customController.dispose();
}

/// 이메일 규칙(모양만 본다 — 내 이메일은 인증번호로, 연락받을 분은 @ 뒤쪽만 서버가 확인한다)
class SelfCareEmailRule {
  SelfCareEmailRule._();

  // 영문·숫자·기호만 받는다 — 한글 자판인 채로 친 주소("햐ㅣ애ㅜㅎ@…")로 인증번호를 보내지 않게 한다.
  static final _pattern = RegExp(r'^[!-?A-~]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}$');

  static bool isValid(String email) => _pattern.hasMatch(email.trim());

  static bool isSame(String a, String b) => a.trim().toLowerCase() == b.trim().toLowerCase();
}

/// 내 이메일 + 인증번호 6자리
class SelfCareEmailForm {
  SelfCareEmailForm(this._sendCode, this._confirmCode, {this.onChanged});

  final SendEmailCodeUseCase _sendCode;
  final ConfirmEmailCodeUseCase _confirmCode;

  /// 값이 바뀔 때마다(임시 저장용)
  final VoidCallback? onChanged;

  final emailController = TextEditingController();
  final codeController = TextEditingController();
  final codeFocus = FocusNode();

  final email = ''.obs;
  final codeSent = false.obs;
  final sending = false.obs;
  final checking = false.obs;

  /// 다시 받을 수 있을 때까지 남은 초
  final cooldown = 0.obs;

  /// 인증을 마친 주소(서버 확인표 [token]과 짝)
  final verifiedEmail = RxnString();
  String? token;

  /// 칸 아래에 보여 줄 오류(번역 키)
  final errorKey = RxnString();

  /// 인증번호를 보낸 시각과 다시 받기 대기(초) — 임시 저장에 남겨, 메일 앱에 다녀오는 사이 앱이 정리돼도
  /// 다시 열면 번호 칸이 켜진 채로 이어진다([restoreSentCode]).
  DateTime? codeSentAt;
  int codeCooldown = 0;

  Timer? _timer;
  int _request = 0;

  bool get isVerified =>
      verifiedEmail.value != null && SelfCareEmailRule.isSame(verifiedEmail.value!, email.value);

  bool get canSend => SelfCareEmailRule.isValid(email.value) && !sending.value && cooldown.value == 0 && !isVerified;

  /// 저장돼 있던 값으로 채운다. 이미 인증한 주소면 다시 묻지 않는다.
  void fill(String value, {String? verified, String? verifiedToken}) {
    emailController.text = value;
    email.value = value;
    verifiedEmail.value = verified;
    token = verifiedToken;
  }

  /// 앱이 정리됐다 다시 켜졌을 때 — 보낸 번호가 아직 살아 있으면 번호 칸을 켜고 남은 대기 시간을 이어서 센다.
  void restoreSentCode(DateTime? sentAt, int cooldownSeconds) {
    if (sentAt == null || isVerified) return;
    final elapsed = DateTime.now().difference(sentAt);
    if (elapsed.isNegative || elapsed >= SelfCareDraft.codeValidFor) return;
    codeSentAt = sentAt;
    codeCooldown = cooldownSeconds;
    codeSent.value = true;
    final left = cooldownSeconds - elapsed.inSeconds;
    if (left > 0) _startCooldown(left);
  }

  /// 인증한 지 오래되어 서버가 확인표를 받지 않는다(쓰다 만 등록을 며칠 뒤에 이어 할 때) — 다시 인증하게 한다.
  void expire() {
    verifiedEmail.value = null;
    token = null;
    errorKey.value = 'self_care_code_expired';
    onChanged?.call();
  }

  void onEmailChanged(String value) {
    final changed = !SelfCareEmailRule.isSame(value, email.value);
    email.value = value.trim();
    if (changed) {
      // 다른 주소로 바꾸면 앞 주소로 받은 번호는 쓸 수 없다
      _request++;
      codeSent.value = false;
      codeSentAt = null;
      codeController.clear();
      errorKey.value = null;
      _timer?.cancel();
      cooldown.value = 0;
    }
    onChanged?.call();
  }

  Future<void> sendCode() async {
    if (!canSend) return;
    final target = email.value;
    final request = ++_request;
    sending.value = true;
    errorKey.value = null;
    try {
      final sent = await _sendCode(target);
      if (request != _request) return;
      codeSent.value = true;
      codeController.clear();
      _startCooldown(sent.cooldownSeconds);
      codeSentAt = DateTime.now();
      codeCooldown = sent.cooldownSeconds;
      onChanged?.call();
      // 번호 칸은 이 순간까지 꺼져 있다 — 켜진 화면이 그려진 뒤에 옮겨야 커서가 들어간다.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (request == _request) codeFocus.requestFocus();
      });
    } on SelfCareException catch (e) {
      if (request == _request) {
        errorKey.value = e.error == SelfCareError.tooMany ? 'self_care_email_too_many' : 'self_care_email_send_failed';
      }
    } catch (_) {
      if (request == _request) errorKey.value = 'self_care_email_send_failed';
    } finally {
      sending.value = false;
    }
  }

  void _startCooldown(int seconds) {
    _timer?.cancel();
    cooldown.value = seconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      cooldown.value--;
      if (cooldown.value <= 0) {
        cooldown.value = 0;
        timer.cancel();
      }
    });
  }

  /// 6자리를 다 치면 바로 확인한다
  Future<void> onCodeChanged(String code) async {
    errorKey.value = null;
    if (code.length != 6 || checking.value) return;
    final target = email.value;
    final request = _request;
    checking.value = true;
    try {
      final result = await _confirmCode(target, code);
      if (request != _request) return;
      token = result;
      verifiedEmail.value = target;
      codeSentAt = null;
      _timer?.cancel();
      cooldown.value = 0;
      codeFocus.unfocus();
      onChanged?.call();
    } on SelfCareException catch (e) {
      if (request != _request) return;
      switch (e.error) {
        case SelfCareError.codeWrong:
          errorKey.value = 'self_care_code_wrong';
        case SelfCareError.codeExpired || SelfCareError.tooMany:
          // 시간이 지났거나 5번 틀렸다 — 새 번호를 받아야 하므로 기다리지 않고 바로 다시 받게 한다
          errorKey.value =
              e.error == SelfCareError.codeExpired ? 'self_care_code_expired' : 'self_care_code_too_many';
          codeController.clear();
          _timer?.cancel();
          cooldown.value = 0;
          codeSentAt = null;
          onChanged?.call();
        default:
          errorKey.value = 'self_care_network_failed';
      }
    } catch (_) {
      if (request == _request) errorKey.value = 'self_care_network_failed';
    } finally {
      checking.value = false;
    }
  }

  void dispose() {
    _timer?.cancel();
    emailController.dispose();
    codeController.dispose();
    codeFocus.dispose();
  }
}

/// 닉네임과 전할 글
class SelfCareMessageForm {
  SelfCareMessageForm({this.onChanged});

  final VoidCallback? onChanged;

  final nicknameController = TextEditingController();
  final messageController = TextEditingController();

  final nickname = ''.obs;
  final message = ''.obs;

  /// 주소처럼 보이는 글 — 받는 분이 의심할 수 있고 스팸으로 걸러질 수 있어 넣지 못하게 한다.
  /// 이메일 주소(@ 뒤)는 연락할 방법일 수 있으므로 막지 않는다.
  static final _link = RegExp(
    r'https?://|www\.|(?<![@\w.-])[a-z0-9][a-z0-9-]*(\.[a-z0-9-]+)*\.(com|net|org|kr|jp|cn|tw|de|fr|es|it|nl|br|ru|sa|tr|pl|vn|th|se|in|io|co|me|ly|gl|gg|app|dev|xyz|info|biz|link|shop|site|online|top|live)(?![a-z0-9-])',
    caseSensitive: false,
  );

  static bool containsLink(String text) => _link.hasMatch(text);

  bool get hasLink => containsLink(message.value);
  bool get isValid => nickname.value.trim().isNotEmpty && message.value.trim().isNotEmpty && !hasLink;

  void fill({required String nicknameText, required String messageText}) {
    nicknameController.text = nicknameText;
    messageController.text = messageText;
    nickname.value = nicknameText;
    message.value = messageText;
  }

  void onNicknameChanged(String value) {
    nickname.value = value;
    onChanged?.call();
  }

  void onMessageChanged(String value) {
    message.value = value;
    onChanged?.call();
  }

  void dispose() {
    nicknameController.dispose();
    messageController.dispose();
  }
}
