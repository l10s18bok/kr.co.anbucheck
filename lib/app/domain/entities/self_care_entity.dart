/// "나를 위한 안부"(셀프케어) 엔티티 — 순수 Dart
///
/// 소식이 끊기면 본인에게 먼저 묻고, 본인이 정한 날까지 소식이 없으면 미리 정한 분께 연락하는 기능.
/// 연락받을 분 없이 쓸 수도 있다([SelfCareEntity.isSolo]) — 이때는 내 휴대폰으로만 묻는다.
/// 서버 값이 빠진 필드는 **null = 모름**이다. 0이나 "없음"으로 바꿔 읽지 않는다.
enum SelfCareStatus {
  /// 등록하지 않음
  none,

  /// 매일 확인하는 중
  active,

  /// 본인이 잠시 멈춤(직접 다시 시작할 때까지)
  paused,

  /// 무료 체험·구독이 끝나 멈춤([SelfCareEntity.stopReason])
  stopped,
}

enum SelfCareStopReason { trial, subscription }

/// 연락하는 방법 — 발송은 서버가 한다. 화면에 무엇을 보여 줄지는 [SelfCareOptions.methods]가 정한다.
enum SelfCareMethod { email, sms, phone }

/// 연락받을 분 한 곳의 상태
enum SelfCareContactStatus {
  /// 연락할 수 있음. 등록할 때는 상대에게 아무것도 보내지 않으므로 주소가 실제로 있는지는 모른다.
  ok,

  /// 연락을 받은 분이 메일에서 [더 이상 받지 않기]를 누름 — 더 보내지 않는다
  refused,
}

/// 연락받을 분 한 곳. 한 분을 이메일과 문자로 각각 넣을 수도 있다.
class SelfCareContact {
  final SelfCareMethod method;

  /// 이메일 주소, 또는 나라 번호를 붙인 전화번호("+82 10-1234-5678")
  final String value;

  /// 전화번호의 나라(ISO 두 글자, 예: KR). 이메일이면 null — 미국·캐나다처럼 번호가 같은 나라를 가린다.
  final String? country;

  final SelfCareContactStatus? status;
  final DateTime? statusAt;

  const SelfCareContact({
    required this.method,
    required this.value,
    this.country,
    this.status,
    this.statusAt,
  });

  /// 받지 않겠다고 해서 더 보내지 않는 곳
  bool get isRefused => status == SelfCareContactStatus.refused;

  /// 같은 곳인지 비교하는 값 — 이메일은 대소문자, 전화번호는 띄어쓰기와 기호를 무시한다.
  String get key => method == SelfCareMethod.email
      ? 'email:${value.trim().toLowerCase()}'
      : '${method.name}:${value.replaceAll(RegExp(r'\D'), '')}';
}

/// 전화번호를 넣을 수 있는 나라 — 서버가 내려준다(앱 업데이트 없이 늘린다).
class SelfCareCountry {
  /// ISO 두 글자
  final String id;

  /// 앱 언어로 된 나라 이름
  final String name;

  /// "+82"
  final String code;

  /// 나라 안에서 걸 때 앞에 붙이는 숫자(한국 0, 러시아 8). 없는 나라는 빈 문자열.
  final String trunk;

  /// 그 나라에서 쓰는 모양의 예시 번호
  final String example;

  /// 휴대폰 번호 규칙(앞자리 [trunk]를 뺀 숫자에 맞추는 정규식)
  final String mobilePattern;

  const SelfCareCountry({
    required this.id,
    required this.name,
    required this.code,
    this.trunk = '',
    this.example = '',
    this.mobilePattern = '',
  });
}

/// 서버가 켜 둔 연락 방법과 나라 목록. 서버가 알려 주지 않으면 이메일만 쓴다.
class SelfCareOptions {
  final List<SelfCareMethod> methods;
  final List<SelfCareCountry> countries;

  const SelfCareOptions({this.methods = const [SelfCareMethod.email], this.countries = const []});
}

/// 서버가 보관하는 마지막 위치 1건 — 정한 날까지 소식이 없을 때 연락에 함께 넣는다.
class SelfCareLocation {
  final double lat;
  final double lng;
  final double? accuracy;
  final DateTime? capturedAt;

  const SelfCareLocation({required this.lat, required this.lng, this.accuracy, this.capturedAt});
}

class SelfCareEntity {
  /// 며칠 동안 소식이 없으면 연락하는가 — 입력 범위(화면·서버 공통)
  static const int minDays = 2;
  static const int maxDays = 90;

  /// 이 일수 이상이면 연락 7일 전부터 매일, 미만이면 전날 한 번 내 이메일로 묻는다.
  static const int dailyEmailFromDays = 7;

  /// 연락받을 분은 방법을 합쳐 이만큼까지
  static const int maxContacts = 5;

  static const int nicknameMax = 20;
  static const int messageMax = 500;

  final SelfCareStatus status;
  final SelfCareStopReason? stopReason;

  final int? contactAfterDays;

  /// 이어진 무소식 일수
  final int? missedDays;

  /// 연락이 나간 시각(나가지 않았으면 null)
  final DateTime? contactSentAt;

  final String nickname;
  final String myEmail;
  final List<SelfCareContact> contacts;
  final String message;

  /// 화면에 보일 연락 방법과 나라 목록. null = 이번 응답에는 없음(전에 받은 값을 쓴다).
  final SelfCareOptions? options;

  final bool includeLocation;
  final SelfCareLocation? lastLocation;

  /// 내 카드용 — 다른 대상자 카드와 같은 의미
  final String level;
  final DateTime? lastSeen;
  final int? batteryLevel;
  final List<int?> weeklySteps;
  final int heartbeatHour;
  final int heartbeatMinute;

  const SelfCareEntity({
    required this.status,
    this.stopReason,
    this.contactAfterDays,
    this.missedDays,
    this.contactSentAt,
    this.nickname = '',
    this.myEmail = '',
    this.contacts = const [],
    this.message = '',
    this.options,
    this.includeLocation = true,
    this.lastLocation,
    this.level = 'normal',
    this.lastSeen,
    this.batteryLevel,
    this.weeklySteps = const [],
    this.heartbeatHour = 18,
    this.heartbeatMinute = 0,
  });

  static const SelfCareEntity empty = SelfCareEntity(status: SelfCareStatus.none);

  bool get isRegistered => status != SelfCareStatus.none;

  /// 지금 실제로 챙기는 중인가(멈춤·만료가 아님)
  bool get isActive => status == SelfCareStatus.active;

  /// 다른 사람에게 연락하지 않고 내 휴대폰으로만 묻는 중
  bool get isSolo => isRegistered && contacts.isEmpty;

  /// 받지 않겠다고 한 곳이 하나라도 있는가 — 나머지에는 그대로 보낸다
  bool get hasContactIssue => contacts.any((c) => c.isRefused);

  /// 등록한 곳이 모두 받지 않겠다고 해서 연락할 수 없는 상태 — 본인이 고쳐야 한다
  bool get isContactBlocked => contacts.isNotEmpty && contacts.every((c) => c.isRefused);

  /// 저장된 메시지를 지금 보낼 수 있는가 — 만료되면 연락까지 모두 멈추고, 닿는 곳이 없으면 보낼 수 없다.
  bool get canSendMessage =>
      (status == SelfCareStatus.active || status == SelfCareStatus.paused) &&
      contacts.isNotEmpty &&
      !isContactBlocked;

  bool get isNormal => level == 'normal';

  /// 서버가 확인을 받은 직후의 값 — 다음 조회가 끝나기 전에도 카드가 바로 "안전"으로 바뀌게 한다.
  SelfCareEntity confirmedAt(DateTime now) => SelfCareEntity(
        status: status,
        stopReason: stopReason,
        contactAfterDays: contactAfterDays,
        missedDays: 0,
        nickname: nickname,
        myEmail: myEmail,
        contacts: contacts,
        message: message,
        options: options,
        includeLocation: includeLocation,
        lastLocation: lastLocation,
        lastSeen: now,
        batteryLevel: batteryLevel,
        weeklySteps: weeklySteps,
        heartbeatHour: heartbeatHour,
        heartbeatMinute: heartbeatMinute,
      );
}

/// 등록 화면에서 쓰던 내용 — 휴대폰에만 남기고 등록이 끝나면 지운다.
class SelfCareDraft {
  final int days;
  final String myEmail;

  /// 인증을 마친 주소와 그때 받은 확인표. 주소를 바꾸면 다시 인증해야 한다.
  final String? verifiedEmail;
  final String? emailToken;

  final List<SelfCareContact> contacts;
  final String nickname;
  final String message;

  /// [다른 사람에게 연락하지 않기]를 골랐는가 — 구독하고 돌아왔을 때 같은 단계로 되돌리는 데 쓴다.
  final bool solo;

  /// 인증번호를 보낸 시각과 다시 받기까지의 대기(초) — 메일 앱에 다녀오는 사이 앱이 정리돼도 번호 칸을 이어 쓰게 남긴다.
  final DateTime? codeSentAt;
  final int codeCooldown;

  /// 서버가 인증번호를 받아 주는 시간(self_care_verify.EXPIRES_SECONDS와 같게)
  static const codeValidFor = Duration(minutes: 10);

  /// 아직 쓸 수 있는 인증번호를 보내 두고 인증을 마치지 않았는가
  bool get hasLiveCode {
    final sentAt = codeSentAt;
    if (sentAt == null) return false;
    if (verifiedEmail != null && verifiedEmail!.trim().toLowerCase() == myEmail.trim().toLowerCase()) return false;
    final elapsed = DateTime.now().difference(sentAt);
    return !elapsed.isNegative && elapsed < codeValidFor;
  }

  const SelfCareDraft({
    this.days = 5,
    this.myEmail = '',
    this.verifiedEmail,
    this.emailToken,
    this.contacts = const [],
    this.nickname = '',
    this.message = '',
    this.solo = false,
    this.codeSentAt,
    this.codeCooldown = 0,
  });
}

/// 등록·수정할 값. 수정은 바뀌지 않은 값도 함께 보낸다.
///
/// [contacts]가 비어 있으면 다른 사람에게 연락하지 않는다는 뜻이다 — 서버는 이메일·글을 지운다.
class SelfCareInput {
  final int contactAfterDays;
  final String myEmail;

  /// 내 이메일을 새로 인증했을 때만
  final String? emailToken;
  final List<SelfCareContact> contacts;
  final String nickname;
  final String message;
  final bool includeLocation;

  const SelfCareInput({
    required this.contactAfterDays,
    required this.myEmail,
    this.emailToken,
    required this.contacts,
    required this.nickname,
    required this.message,
    this.includeLocation = true,
  });

  /// 다른 사람에게 연락하지 않기
  const SelfCareInput.solo()
      : contactAfterDays = 0,
        myEmail = '',
        emailToken = null,
        contacts = const [],
        nickname = '',
        message = '',
        includeLocation = false;

  bool get isSolo => contacts.isEmpty;
}

/// 인증번호를 보낸 결과(다시 받을 수 있을 때까지·유효 시간, 초)
class SelfCareCodeSent {
  final int cooldownSeconds;
  final int expiresSeconds;

  const SelfCareCodeSent({this.cooldownSeconds = 60, this.expiresSeconds = 600});
}

/// 괜찮다고 확인한 결과
class SelfCareConfirmResult {
  /// 확인 직전까지 이어진 무소식 일수
  final int missedDays;

  /// 서버가 내려준 문구(없으면 앱의 기본 문구)
  final String? message;

  /// 이미 연락이 나갔으면 그 시각
  final DateTime? contactSentAt;

  const SelfCareConfirmResult({
    this.missedDays = 0,
    this.message,
    this.contactSentAt,
  });
}

/// 연락받을 분께 갈 내용 미리 보기
class SelfCarePreview {
  final String subject;
  final String body;

  const SelfCarePreview({required this.subject, required this.body});
}

enum SelfCareError {
  /// 서버에 닿지 못함
  network,

  /// 서버가 이 기능을 아직 지원하지 않음(404)
  unsupported,

  /// 무료 체험·구독이 끝남(402)
  subscriptionRequired,

  /// 나를 포함한 등록 한도 초과(409)
  limit,

  /// 인증번호가 틀림(400)
  codeWrong,

  /// 인증번호 유효 시간이 지남(410)
  codeExpired,

  /// 너무 자주 시도함(429) — 새 인증번호가 필요하거나 잠시 기다려야 한다
  tooMany,

  /// 그 밖의 실패
  failed,
}

class SelfCareException implements Exception {
  final SelfCareError error;
  const SelfCareException(this.error);

  @override
  String toString() => 'SelfCareException(${error.name})';
}
