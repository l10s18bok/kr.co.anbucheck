import 'package:anbucheck/app/data/models/self_care_model.dart';
import 'package:anbucheck/app/domain/entities/self_care_entity.dart';
import 'package:anbucheck/app/modules/self_care_setup/controllers/self_care_contact_form.dart';
import 'package:anbucheck/app/modules/self_care_setup/controllers/self_care_forms.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('이메일 규칙', () {
    test('보통 주소는 통과한다', () {
      for (final e in ['a@b.co', 'gil.dong+anbu@mail.example.co.kr', ' gildong@example.com ']) {
        expect(SelfCareEmailRule.isValid(e), isTrue, reason: e);
      }
    });

    test('모양이 틀리거나 한글 자판으로 친 주소는 막는다', () {
      for (final e in ['', 'gildong', 'a@b', 'a@b.c', 'a b@c.com', '햐ㅣ애ㅜㅎ@example.com', 'a@예시.com', 'a@@b.com']) {
        expect(SelfCareEmailRule.isValid(e), isFalse, reason: e);
      }
    });

    test('대소문자와 앞뒤 공백만 다르면 같은 주소다', () {
      expect(SelfCareEmailRule.isSame('A@b.com ', 'a@B.com'), isTrue);
      expect(SelfCareEmailRule.isSame('a@b.com', 'c@b.com'), isFalse);
    });
  });

  group('전할 글의 인터넷 주소', () {
    test('주소를 찾아낸다', () {
      for (final t in ['https://x.y', 'www.example', '여기 example.com 봐', 'bit.ly/abc', 'Abc.Co.Kr']) {
        expect(SelfCareMessageForm.containsLink(t), isTrue, reason: t);
      }
    });

    test('이메일·전화번호·보통 문장은 막지 않는다', () {
      for (final t in ['메일은 gildong@example.com', '010.1234.5678', '영희야. 전화해 줘.', 'e.g. call me', '101동 5.5층', 'Bitte anrufen.Danke']) {
        expect(SelfCareMessageForm.containsLink(t), isFalse, reason: t);
      }
    });
  });

  group('연락할 날짜', () {
    test('2~90만 받고, 버튼 값을 고르면 직접 입력이 지워진다', () {
      final form = SelfCareDaysForm();
      for (final (text, value) in [('2', 2), ('90', 90), ('1', null), ('91', null), ('0', null)]) {
        form.onCustomChanged(text);
        expect(form.days.value, value, reason: text);
        expect(form.outOfRange.value, value == null, reason: text);
      }
      form.pick(10);
      expect(form.days.value, 10);
      expect(form.isCustom.value, isFalse);
      expect(form.outOfRange.value, isFalse);
      form.onCustomChanged('');
      expect(form.isValid, isFalse);
      form.dispose();
    });
  });

  group('전화번호', () {
    const countries = [
      SelfCareCountry(id: 'KR', name: '', code: '+82', example: '010-1234-5678', trunk: '0', mobilePattern: r'10\d{8}'),
      SelfCareCountry(id: 'JP', name: '', code: '+81', example: '090-1234-5678', trunk: '0', mobilePattern: r'[6-9]0\d{8}'),
      SelfCareCountry(id: 'US', name: '', code: '+1', example: '(201) 555-0123', trunk: '1', mobilePattern: r'[2-9]\d{9}'),
      SelfCareCountry(id: 'CN', name: '', code: '+86', example: '138 0013 8000', trunk: '0', mobilePattern: r'1[3-9]\d{9}'),
      SelfCareCountry(id: 'TW', name: '', code: '+886', example: '0912 345 678', trunk: '0', mobilePattern: r'9\d{8}'),
      SelfCareCountry(id: 'DE', name: '', code: '+49', example: '01512 3456789', trunk: '0', mobilePattern: r'1[5-7]\d{8,9}'),
      SelfCareCountry(id: 'FR', name: '', code: '+33', example: '06 12 34 56 78', trunk: '0', mobilePattern: r'[67]\d{8}'),
      SelfCareCountry(id: 'ES', name: '', code: '+34', example: '612 34 56 78', trunk: '', mobilePattern: r'[67]\d{8}'),
      SelfCareCountry(id: 'IT', name: '', code: '+39', example: '333 123 4567', trunk: '', mobilePattern: r'3\d{8,9}'),
      SelfCareCountry(id: 'NL', name: '', code: '+31', example: '06 12345678', trunk: '0', mobilePattern: r'6\d{8}'),
      SelfCareCountry(id: 'BR', name: '', code: '+55', example: '(11) 96123-4567', trunk: '0', mobilePattern: r'[1-9]\d9\d{8}'),
      SelfCareCountry(id: 'RU', name: '', code: '+7', example: '8 (912) 345-67-89', trunk: '8', mobilePattern: r'9\d{9}'),
      SelfCareCountry(id: 'SA', name: '', code: '+966', example: '050 123 4567', trunk: '0', mobilePattern: r'5\d{8}'),
      SelfCareCountry(id: 'TR', name: '', code: '+90', example: '0532 123 45 67', trunk: '0', mobilePattern: r'5\d{9}'),
      SelfCareCountry(id: 'PL', name: '', code: '+48', example: '512 345 678', trunk: '', mobilePattern: r'[4-8]\d{8}'),
      SelfCareCountry(id: 'VN', name: '', code: '+84', example: '091 234 56 78', trunk: '0', mobilePattern: r'[35789]\d{8}'),
      SelfCareCountry(id: 'TH', name: '', code: '+66', example: '081 234 5678', trunk: '0', mobilePattern: r'[689]\d{8}'),
      SelfCareCountry(id: 'SE', name: '', code: '+46', example: '070-123 45 67', trunk: '0', mobilePattern: r'7\d{8}'),
      SelfCareCountry(id: 'IN', name: '', code: '+91', example: '98765 43210', trunk: '0', mobilePattern: r'[6-9]\d{9}'),
      SelfCareCountry(id: 'ID', name: '', code: '+62', example: '0812-3456-789', trunk: '0', mobilePattern: r'8\d{8,11}'),
    ];
    SelfCareCountry of(String id) => countries.firstWhere((c) => c.id == id);

    test('한 자리 빠지거나 남는 010 번호, 없어진 011 번호는 문자로 받지 않는다', () {
      for (final n in ['010-876-5432', '0108765432', '010-1234-56789', '011-234-5678']) {
        expect(SelfCarePhoneRule.isValid(of('KR'), n, mobileOnly: true), isFalse, reason: n);
      }
    });

    test('20개 나라의 예시 번호가 통과하고, 저장했다가 고쳐도 같은 번호다', () {
      for (final c in countries) {
        expect(SelfCarePhoneRule.isValid(c, c.example, mobileOnly: true), isTrue, reason: c.id);
        expect(SelfCarePhoneRule.looksComplete(c, c.example), isTrue, reason: c.id);
        final value = SelfCarePhoneRule.toValue(c, c.example);
        expect(value, startsWith('${c.code} '), reason: c.id);
        expect(SelfCarePhoneRule.toInput(c, value), c.example, reason: c.id);
        // 저장된 모양을 그대로 붙여 넣어도 같다
        expect(SelfCarePhoneRule.toValue(c, value), value, reason: c.id);
      }
      expect(SelfCarePhoneRule.toValue(of('KR'), '010-1234-5678'), '+82 10-1234-5678');
      // 숫자만 이어 쳐도 예시 모양으로 끊고, 자릿수가 다르면 그대로 둔다
      expect(SelfCarePhoneRule.toValue(of('KR'), '01098765432'), '+82 10-9876-5432');
      expect(SelfCarePhoneRule.toValue(of('US'), '2015550123'), '+1 (201) 555-0123');
      expect(SelfCarePhoneRule.toValue(of('KR'), '029876543'), '+82 29876543');
      expect(SelfCarePhoneRule.toValue(of('RU'), '8 (912) 345-67-89'), '+7 (912) 345-67-89');
    });

    test('다 치기 전에는 틀렸다고 하지 않고, 다른 나라 번호는 막는다', () {
      expect(SelfCarePhoneRule.looksComplete(of('KR'), '010-1234'), isFalse);
      expect(SelfCarePhoneRule.looksComplete(of('BR'), '1196123456'), isFalse);
      expect(SelfCarePhoneRule.isValid(of('FR'), '010-1234-5678', mobileOnly: true), isFalse);
    });

    test('문자는 휴대폰만, 전화는 집 전화도 받는다', () {
      expect(SelfCarePhoneRule.isValid(of('KR'), '02-987-6543', mobileOnly: true), isFalse);
      expect(SelfCarePhoneRule.isValid(of('KR'), '02-987-6543', mobileOnly: false), isTrue);
      expect(SelfCarePhoneRule.isValid(of('KR'), '12', mobileOnly: false), isFalse);
    });

    test('서버가 준 규칙이 깨져 있으면 길이만 본다', () {
      const broken = SelfCareCountry(id: 'XX', name: '', code: '+99', mobilePattern: '[');
      expect(SelfCarePhoneRule.isValid(broken, '12345678', mobileOnly: true), isTrue);
    });
  });

  group('연락받을 분 목록', () {
    SelfCareContact mail(String v, {SelfCareContactStatus? status}) =>
        SelfCareContact(method: SelfCareMethod.email, value: v, status: status);

    test('5개까지만 들어가고, 같은 곳은 모양이 달라도 같다고 본다', () {
      final form = SelfCareContactsForm();
      for (var i = 0; i < 7; i++) {
        form.put(mail('a$i@b.com'));
      }
      expect(form.contacts.length, 5);
      expect(form.canAdd, isFalse);
      expect(mail('A@B.com').key, mail(' a@b.com').key);
      SelfCareContact sms(String v) => SelfCareContact(method: SelfCareMethod.sms, value: v);
      expect(sms('+82 10-1234-5678').key, sms('+82 1012345678').key);
      expect(form.hasEmail('A0@b.com'), isTrue);
      expect(form.hasEmail(''), isFalse);
    });

    test('고치지 않고 저장하면 전달되지 않은 기록이 남고, 고치면 사라진다', () {
      final form = SelfCareContactsForm()..fill([mail('a@b.com', status: SelfCareContactStatus.bounced)]);
      form.put(mail('a@b.com'), at: 0);
      expect(form.contacts.single.hasProblem, isTrue);
      form.put(mail('c@b.com'), at: 0);
      expect(form.contacts.single.hasProblem, isFalse);
    });
  });

  group('서버 응답', () {
    test('빠진 필드는 모름으로 두고 깨지지 않는다', () {
      final e = SelfCareModel.fromJson({'status': 'active'}).toEntity();
      expect(e.isActive, isTrue);
      expect(e.missedDays, isNull);
      expect(e.contacts, isEmpty);
      expect(e.options, isNull);
      expect(e.lastLocation, isNull);
      expect(e.includeLocation, isTrue);
      expect(e.isSolo, isTrue);
      expect(e.canSendMessage, isFalse);
    });

    test('모르는 상태값은 등록하지 않은 것으로 본다', () {
      expect(SelfCareModel.fromJson({'status': 'something_new'}).toEntity().isRegistered, isFalse);
    });

    SelfCareEntity withContacts(List<String?> statuses, {String status = 'active'}) => SelfCareModel.fromJson({
          'status': status,
          'stopped_reason': 'trial',
          'contacts': [
            for (final (i, s) in statuses.indexed) {'method': 'email', 'value': 'a$i@b.com', 'status': s},
          ],
        }).toEntity();

    test('일부만 닿지 않으면 그대로 보낼 수 있고, 모두 닿지 않거나 만료되면 보낼 수 없다', () {
      final some = withContacts(['ok', 'bounced']);
      expect((some.hasContactIssue, some.isContactBlocked, some.canSendMessage), (true, false, true));
      final all = withContacts(['refused', 'bounced']);
      expect((all.hasContactIssue, all.isContactBlocked, all.canSendMessage), (true, true, false));
      final fine = withContacts(['pending', null]);
      expect((fine.hasContactIssue, fine.canSendMessage), (false, true));
      final stopped = withContacts(['ok'], status: 'stopped');
      expect(stopped.canSendMessage, isFalse);
      expect(stopped.stopReason, SelfCareStopReason.trial);
    });

    test('이 앱이 모르는 방법은 건너뛰고, 나라 목록이 없으면 문자·전화를 보이지 않는다', () {
      SelfCareOptions options(Map<String, dynamic> json) =>
          SelfCareModel.fromJson({'status': 'none', 'options': json}).toEntity().options!;
      expect(options({'methods': ['email', 'sms', 'telepathy']}).methods, [SelfCareMethod.email]);
      expect(options({'methods': <String>[]}).methods, [SelfCareMethod.email]);
      expect(
        options({
          'methods': ['email', 'sms'],
          'countries': [
            {'id': 'KR', 'name': '대한민국', 'code': '+82'},
          ],
        }).methods,
        [SelfCareMethod.email, SelfCareMethod.sms],
      );
      final e = SelfCareModel.fromJson({
        'status': 'active',
        'contacts': [
          {'method': 'telepathy', 'value': 'x'},
          {'method': 'sms', 'value': '+82 10-1234-5678', 'country': 'KR'},
        ],
      }).toEntity();
      expect(e.contacts.single.method, SelfCareMethod.sms);
    });

    test('하루치 걸음수가 없으면 0이 아니라 null로 남는다', () {
      final e = SelfCareModel.fromJson({'status': 'active', 'weekly_steps': [1, null, 3]}).toEntity();
      expect(e.weeklySteps, [1, null, 3]);
    });
  });
}
