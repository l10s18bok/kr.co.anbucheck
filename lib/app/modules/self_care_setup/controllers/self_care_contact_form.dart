import 'package:get/get.dart';
import 'package:anbucheck/app/domain/entities/self_care_entity.dart';
import 'package:anbucheck/app/modules/self_care_setup/controllers/self_care_forms.dart';

/// 전화번호 규칙 — 나라마다 다른 부분은 서버가 준 [SelfCareCountry]만 본다.
/// 여기서는 잘못 친 번호를 걸러 주기만 한다. 최종 확인과 모양 맞추기는 서버가 한다.
class SelfCarePhoneRule {
  SelfCarePhoneRule._();

  static final _notDigit = RegExp(r'\D');

  static String digits(String text) => text.replaceAll(_notDigit, '');

  /// 나라 번호와 나라 안에서만 쓰는 앞자리(한국 0, 러시아 8)를 뗀 글. 붙여 넣은 "+82 10-…"도 받는다.
  static String national(SelfCareCountry country, String text) {
    var v = text.trim();
    if (v.startsWith(country.code)) v = v.substring(country.code.length).trim();
    final trunk = country.trunk;
    if (trunk.isNotEmpty && digits(v).startsWith(trunk)) {
      v = v.replaceFirst(trunk, '').replaceFirst('()', '').replaceFirst(RegExp(r'^[\s-]+'), '').trim();
    }
    return v;
  }

  /// 저장할 모양 — "+82 10-1234-5678"
  static String toValue(SelfCareCountry country, String text) {
    final number = national(country, text);
    return '${country.code} ${_grouped(country, number) ?? number}';
  }

  /// 숫자만 이어 친 번호를 예시와 같은 모양으로 끊는다. 자릿수가 다르면 null(친 그대로 둔다).
  static String? _grouped(SelfCareCountry country, String number) {
    final shape = national(country, country.example);
    if (number.isEmpty || number.contains(_notDigit) || digits(shape).length != number.length) return null;
    var i = 0;
    return shape.replaceAllMapped(RegExp(r'\d'), (_) => number[i++]);
  }

  /// 저장된 번호를 고칠 때 칸에 다시 넣을 모양 — 그 나라 사람이 늘 쓰는 앞자리를 붙인다.
  static String toInput(SelfCareCountry country, String value) {
    final v = national(country, value);
    final trunk = country.trunk;
    if (trunk.isEmpty || !digits(country.example).startsWith(trunk)) return v;
    // 러시아처럼 앞자리를 띄어 쓰는 나라는 예시와 같은 모양으로
    final spaced = country.example.trim().startsWith('$trunk ');
    return '$trunk${spaced ? ' ' : ''}$v';
  }

  static bool isValid(SelfCareCountry country, String text, {required bool mobileOnly}) {
    final number = digits(national(country, text));
    if (mobileOnly && country.mobilePattern.isNotEmpty) {
      try {
        return RegExp('^(?:${country.mobilePattern})\$').hasMatch(number);
      } on FormatException {
        // 규칙을 읽을 수 없으면 길이만 본다
      }
    }
    return number.length >= 6 && number.length <= 13;
  }

  /// 다 친 것으로 볼 만큼 길어졌는가 — 치는 도중에는 틀렸다고 말하지 않는다.
  static bool looksComplete(SelfCareCountry country, String text) {
    final expected = digits(national(country, country.example)).length;
    return digits(national(country, text)).length >= (expected == 0 ? 7 : expected);
  }
}

/// 연락받을 분 목록(최대 [SelfCareEntity.maxContacts]개) — 등록 화면과 수정 화면이 함께 쓴다.
class SelfCareContactsForm {
  SelfCareContactsForm({this.onChanged, this.checkEmail});

  /// 메일을 받을 수 있는 주소인지 서버에 물어본다(추가·바꾸기 창에서 한 번)
  final Future<bool> Function(String email)? checkEmail;

  final void Function()? onChanged;

  final contacts = <SelfCareContact>[].obs;

  bool get isValid => contacts.isNotEmpty;
  bool get canAdd => contacts.length < SelfCareEntity.maxContacts;

  void fill(List<SelfCareContact> value) => contacts.assignAll(value);

  /// [at]이 있으면 그 줄을 바꾸고, 없으면 끝에 넣는다.
  void put(SelfCareContact contact, {int? at}) {
    if (at == null) {
      if (!canAdd) return;
      contacts.add(contact);
    } else {
      // 바뀐 것이 없으면 "받지 않겠다고 하셨습니다" 기록을 지우지 않는다
      if (contacts[at].key == contact.key) return;
      contacts[at] = contact;
    }
    onChanged?.call();
  }

  void removeAt(int index) {
    contacts.removeAt(index);
    onChanged?.call();
  }

  /// 내 이메일이 들어 있는가 — 추가한 뒤에 내 이메일을 바꾸면 생길 수 있다.
  bool hasEmail(String email) => email.trim().isNotEmpty && contacts.any((c) => isMine(c, email));

  static bool isMine(SelfCareContact contact, String myEmail) =>
      contact.method == SelfCareMethod.email && SelfCareEmailRule.isSame(contact.value, myEmail);

  /// 두 목록이 같은가(순서 포함)
  static bool isSame(List<SelfCareContact> a, List<SelfCareContact> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].key != b[i].key) return false;
    }
    return true;
  }
}
