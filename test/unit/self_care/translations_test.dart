import 'package:anbucheck/app/core/translations/app_translations.dart';
import 'package:anbucheck/app/core/utils/local_date_text.dart';
import 'package:flutter_test/flutter_test.dart';

/// 나를 위한 안부 문구 — 20개 언어가 같은 키·자리표시자·강조 짝을 갖는지, 날짜 표기가 빠진 언어가 없는지.
void main() {
  final all = AppTranslations().keys;
  final ko = {
    for (final e in all['ko_KR']!.entries)
      if (e.key.startsWith('self_care_')) e.key: e.value,
  };

  test('20개 언어 모두 같은 키를 갖는다', () {
    expect(all.length, 20);
    for (final MapEntry(key: locale, value: map) in all.entries) {
      final keys = map.keys.where((k) => k.startsWith('self_care_')).toSet();
      expect(ko.keys.toSet().difference(keys), isEmpty, reason: locale);
      // 아랍어만 복수형 키가 더 있다
      if (locale != 'ar_SA') expect(keys.difference(ko.keys.toSet()), isEmpty, reason: locale);
    }
  });

  test('자리표시자와 강조 표시(*)가 원문과 같다', () {
    final holder = RegExp('@[a-z]+');
    List<String> holders(String s) => [for (final m in holder.allMatches(s)) m[0]!]..sort();
    for (final MapEntry(key: locale, value: map) in all.entries) {
      for (final MapEntry(:key, :value) in ko.entries) {
        expect(holders(map[key]!), holders(value), reason: '$locale $key');
        expect('*'.allMatches(map[key]!).length, '*'.allMatches(value).length, reason: '$locale $key');
        expect(map[key], isNot(contains('{')), reason: '$locale $key');
      }
    }
  });

  test('달·일 표기', () {
    final d = DateTime(2026, 12, 19);
    expect(LocalDateText.monthDay(d, lang: 'ko'), '12월 19일');
    expect(LocalDateText.monthDay(d, lang: 'ja'), '12月19日');
    expect(LocalDateText.monthDay(d, lang: 'en'), 'Dec 19');
    expect(LocalDateText.monthDay(d, lang: 'de'), '19. Dez.');
    expect(LocalDateText.monthDay(d, lang: 'pt'), '19 de dez.');
    for (final locale in all.keys) {
      final lang = locale.split('_').first;
      for (var m = 1; m <= 12; m++) {
        final text = LocalDateText.monthDay(DateTime(2026, m, 3), lang: lang);
        expect(text, contains('3'), reason: '$lang $m');
        if (lang != 'en') expect(text, isNot(LocalDateText.monthDay(DateTime(2026, m, 3), lang: 'en')), reason: '$lang $m');
      }
    }
  });
}
