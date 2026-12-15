import 'package:get/get.dart';
import 'package:anbucheck/app/core/utils/time_utils.dart';

/// 언어별 "달·일" 표기 — "12월 19일" / "Dec 19" / "19. Dez."처럼 순서와 달 이름이 언어마다 다르다.
///
/// 앱에는 Flutter의 언어별 날짜 자료(flutter_localizations)가 들어 있지 않아 쓰는 만큼만 여기에 둔다.
/// 달 이름은 CLDR(유니코드 언어 자료)의 줄임 표기다.
class LocalDateText {
  LocalDateText._();

  static const _months = <String, String>{
    'en': 'Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec',
    'de': 'Jan. Feb. März Apr. Mai Juni Juli Aug. Sept. Okt. Nov. Dez.',
    'fr': 'janv. févr. mars avr. mai juin juil. août sept. oct. nov. déc.',
    'es': 'ene feb mar abr may jun jul ago sept oct nov dic',
    'it': 'gen feb mar apr mag giu lug ago set ott nov dic',
    'nl': 'jan feb mrt apr mei jun jul aug sep okt nov dec',
    'pt': 'jan. fev. mar. abr. mai. jun. jul. ago. set. out. nov. dez.',
    'ru': 'янв. февр. мар. апр. мая июн. июл. авг. сент. окт. нояб. дек.',
    'ar': 'يناير فبراير مارس أبريل مايو يونيو يوليو أغسطس سبتمبر أكتوبر نوفمبر ديسمبر',
    'tr': 'Oca Şub Mar Nis May Haz Tem Ağu Eyl Eki Kas Ara',
    'pl': 'sty lut mar kwi maj cze lip sie wrz paź lis gru',
    'th': 'ม.ค. ก.พ. มี.ค. เม.ย. พ.ค. มิ.ย. ก.ค. ส.ค. ก.ย. ต.ค. พ.ย. ธ.ค.',
    'sv': 'jan. feb. mars apr. maj juni juli aug. sep. okt. nov. dec.',
    'hi': 'जन॰ फ़र॰ मार्च अप्रैल मई जून जुल॰ अग॰ सित॰ अक्टू॰ नव॰ दिस॰',
    'id': 'Jan Feb Mar Apr Mei Jun Jul Agu Sep Okt Nov Des',
  };

  /// "12월 19일"
  static String monthDay(DateTime date, {String? lang}) {
    final local = date.toLocal();
    final (m, d) = (local.month, local.day);
    final code = lang ?? Get.locale?.languageCode ?? 'en';
    if (code == 'ko') return '$m월 $d일';
    if (code == 'ja' || code == 'zh') return '$m月$d日';
    if (code == 'vi') return '$d thg $m';
    final name = (_months[code] ?? _months['en']!).split(' ')[m - 1];
    return switch (code) {
      'de' => '$d. $name',
      'pt' => '$d de $name',
      _ => _months.containsKey(code) && code != 'en' ? '$d $name' : '$name $d',
    };
  }

  /// "12월 19일 오후 2:10"
  static String monthDayTime(DateTime date) {
    final local = date.toLocal();
    return '${monthDay(local)} ${formatTimeOfDay(local.hour, local.minute)}';
  }
}
