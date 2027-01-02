# 번역 용어집 — 서버·앱·홈페이지·쇼츠 공통 기준

2026-10-05 전면 재검수 때 확정, 2026-10-07 일본어 호칭·코드 조합 규칙 보강. 원문은 ko_KR.
이 파일은 `.claude/docs/` 밖이라 매 세션 자동 로드되지 않는다 — **아래 작업을 하기 전에 먼저 읽을 것.**
(이전 진단 기록은 `.claude/i18n_audit.md`, 2026-08-14 — 대체됨)

## 이 용어집을 읽어야 하는 작업

| 작업 | 위치 | 비고 |
|---|---|---|
| 앱 UI·알림 문구 | 앱 `lib/app/core/translations/*.dart` 20개 | CLAUDE.md 규칙 8 |
| 서버 푸시·알림 문구 | 서버 `i18n/messages.py` | §6 서버↔앱 대응 — 푸시와 목록 문구는 글자까지 같게 |
| 홈페이지·FAQ·약관 | averic-lab `i18n/translations.json`, `_faq-build/copy/*.json` | averic-lab/CLAUDE.md |
| 쇼츠 영상 | averic-lab `_shorts-build`(`shorts.json`, `3d/manual.json`, `3d/upload_desc.json`), 공유 드라이브 `upload.json` 설명 | `shorts` 스킬 |
| 스토어 출시 노트 | `store-update` 스킬 | |
| 스토어 이름·부제·간단한 설명 | `store-aso` 스킬 | §1의 11·14·15번, §11(피할 말) |

새 문구를 쓰거나 고칠 때: ① §1 검토 기준 ② §2 언어별 용어 ③ 숫자·복수형은 §3·§5. 용어를 바꾸면 **이 파일을 먼저 고치고** 위 위치들을 맞춘다 — 같은 용어를 여러 곳에서 따로 정하지 않는다.

## 1. 검토 기준

1. **사실 일치** — 문장이 주장하는 내용이 실제 동작과 같아야 한다. 한국어 원문이 주장하지 않은 것을 더하지 않는다.
   예: "매일 @time에 전달" ✗(정시 보장 안 됨) → "@time 무렵", "실시간 건강 상태" ✗ → "매일 안부와 걸음수".
   한국어 원문이 사실과 다르면 **원문도 고친다**(2026-10-05: 탈퇴 알림이 G+S 해제 경로에선 거짓이었다).
2. **역할 명확** — 누가 보내고 누가 받는지. 보호자에게 가는 제목이 "계정 삭제됨"처럼 본인 일로 읽히면 안 된다.
3. **비유·오독 금지** — 안부를 "신호(signal/sygnał/segnale)"로 부르지 않는다(통신 신호로 읽힘). "깊은 잠" 같은 비유 금지.
4. **법률 용어 금지** — 후견인·피후견인 뜻이 강한 단어(Betreuer, opekun, vårdnadshavare, personne protégée, 监护人, अभिभावक, الأوصياء, voogd, tutore, wali, giám hộ).
5. **건강 검진 어감 금지** — 안부를 health check로 옮기지 않는다(tr sağlık kontrolü, vi kiểm tra sức khỏe 등).
6. **"활동 기록이 감지되지 않음"을 "폰을 안 썼다"로 바꾸지 않는다** (PRD 의도적 표현).
7. **문장 조각을 이어 붙이지 않는다** — 이름·라벨은 `@name`/`@label` 자리표시자로 문장 안에 둔다.
8. **이름(@name·@alias)은 주격이고 성·격 일치가 없는 자리에만** — "@name: …" 형태. 자유 입력이라 성별·격을 알 수 없다.
9. **OS 설정 메뉴 이름**은 각 OS의 실제 현지화 표기여야 한다(PRD §9.7). 확인 근거 없이 바꾸지 않는다.
   — **2026-10-05 사용자 결정**: 안내문 속 OS 설정 메뉴 이름(권한·위치·배터리 '제한 없음'·모션 등)은 재작성 전 표기가 사용자가 과거에 직접 확인한 것이므로 **현행 유지**한다. 그 표기가 해당 언어에서 어색하지 않은 한 다시 대조하거나 바꾸지 않는다.
10. **화면 폭** — 버튼·칩·탭·배지는 짧게. `guardian_confirm_safety`는 동작형 짧은 라벨(maxLines 1).
11. 성별이 드러나는 1인칭·2인칭 표현은 피한다 — 동사(pl dałeś·mógł, hi चाहता/चाहती)뿐 아니라 **"혼자 산다"는 말도 같다**(ru `живу один`, pl `Mieszkasz sam?`, es `si vives solo`, fr `si vous vivez seul` — 모두 남성형). 3인칭 일반형과 동사원형은 괜찮다(ru `кто живёт один`, pl `mieszkających samotnie`, es `quien vive solo`·`vivir solo`, fr `vivre seul`).
12. 터키어처럼 **자리표시자 뒤에 붙는 접미사가 값에 따라 바뀌는 언어**는 "라벨: @time" 형태로.
13. **한국어 "안부"는 앱 이름과 낱말을 겸한다 — 옮길 때 뜻으로 가른다.** 앱을 가리키면 `Anbu`, 안부라는 행위·내용이면 §2 표의 그 언어 안부 표현, 제목·검색 노출 문구는 둘을 나란히(`… | Anbu daily check-in`). 브랜드명만 단독으로 안부의 뜻을 대신하게 두지 않는다. 상세·예시는 `.claude/skills/aside-publish/copy-rules.md` 4절.

14. **현지 검색어가 무조건 우선이다**(2027-01-02 사용자 결정). 스토어 제목·부제·키워드·간단한 설명·소개와 홍보 제목은 §2의 "검색·스토어 표현"을 먼저 쓴다. 한국어를 직역한 말과 현지에서 실제로 쓰는 말이 다르면 현지 말을 고른다. 단 3~5번 금지어와 다른 앱 이름은 그대로 금지.
    — **눈에 보이는 자리(이름·부제·설명)에서 빼고 앱스토어 키워드 칸에만 넣는 경우는 둘뿐이다**: ① 일부 사용자에게 문법이 틀린 말(11번 성별), ② 앱 기능을 잘못 알리는 말(신문·간병·건강 검진·감시로 읽히는 말). **어감이 무겁다는 것은 이유가 아니다** — `생존신고`·`生存確認`·`signe de vie`·`Lebenszeichen`은 눈에 보이는 자리에 그대로 쓴다. 언어별 목록은 §11.
15. **"버튼 없이"는 "누를 필요가 없다"로 옮긴다.** "버튼이 없다"로 옮기면 버튼이 없는 화면으로 읽힌다. 언어별 표현은 §11.

## 2. 언어별 용어

"안부" 칸은 **현재 앱 화면·서버 푸시에 실제로 들어 있는 말**이고, "검색·스토어 표현"은 2027-01-02에 20개 언어 스토어를 실측해 고른 말이다. 둘이 다른 언어는 **앱·서버·홈페이지 문구를 아직 바꾸지 않았다** — 바꿀 때는 푸시와 목록 문구가 글자까지 같아야 하므로(§6) 앱과 서버를 함께 고친다.

| 로케일 | 경어 | 대상자(문장 / 라벨) | 보호자 | 안부 | 헤더(app_guardian_title) | 검색·스토어 표현(우선) |
|---|---|---|---|---|---|---|
| en | — | your loved one / Loved one | guardian | wellness check | Anbu Guardian | daily check-in, living alone, safety |
| ja | です・ます | 見守られる方 (본인 역할명: 見守られる側) | 見守る方 (본인 역할명: 見守る側) | 安否確認 | Anbu 見守り | 安否確認・見守り・一人暮らし・生存確認 |
| zh_CN | 您 | 被守护者 | 守护者 | 报平安 / 平安信息 | Anbu 守护者 | 每日报平安, 自动报平安, 独居安全, 打卡 |
| zh_TW | 您 | 被守護者 | 守護者 | 報平安 / 平安訊息 (대만 어휘: 帳號·設定·偵測·推播·連線/連結 구분) | Anbu 守護者 | 每日報平安, 獨居安全, 獨居長者 · 키워드 칸만: 打卡 |
| de | Sie | (서버 문장은 명사 생략) / Verbundene Person | Kontaktperson | Lebenszeichen (경보엔 "über Anbu") | Anbu Guardian | tägliches Lebenszeichen, Check-in, allein leben, alleinlebend |
| fr | vous | votre proche / Proche | aidant | nouvelles | Anbu Aidant | signe de vie (quotidien), veiller sur ses proches, vivre seul · 키워드 칸만: check-in |
| es | usted | su ser querido / Ser querido | cuidador | aviso | Anbu Cuidador | estoy bien, aviso diario, check-in, vivir solo |
| it | Lei | la persona cara / Persona cara | caregiver | check-in | Anbu Caregiver | sto bene, check-in giornaliero, vive da solo |
| pt_BR | você | seu ente querido / Ente querido | cuidador | check-in | Anbu Cuidador | estou bem, check-in diário, morar sozinho |
| nl | u | uw naaste / Naaste | contactpersoon | check-in | Anbu Guardian | dagelijkse check-in, alleen wonen, alles goed, mantelzorg |
| ru | вы | подопечный | доверенное лицо | отметка | Anbu Guardian | ежедневная отметка, я в порядке, кто живёт один · 키워드 칸만: живу |
| pl | ty | podopieczny | opiekun | znak życia (경보엔 "aplikacja Anbu") | Anbu Opiekun | codzienny znak życia, check-in, mieszkający samotnie · 키워드 칸만: sam, sama |
| sv | du | din närstående / Närstående | kontaktperson | incheckning | Anbu Guardian | daglig incheckning, bor ensam, trygghet |
| tr | siz | yakınınız / Yakın | koruyucu | haber (haber almak/vermek) | Anbu Koruyucu | iyiyim, günlük “iyiyim”, yalnız yaşayan |
| ar | 2인칭 단수 | الشخص المحمي | المرافق | رسالة الاطمئنان | مرافق Anbu | اطمئنان يومي, يعيش وحده, كبار السن · 키워드 칸만: أنا بخير |
| hi | आप | आपके प्रियजन / प्रियजन | देखभाल करने वाले | खैरियत (की सूचना) | Anbu Guardian | खैरियत, Daily Check-In(영어 그대로), अकेले रहने वाले, माता-पिता |
| vi | bạn | người thân của bạn / Người thân | người chăm sóc | tin bình an / báo bình an | Anbu Guardian | báo bình an mỗi ngày, sống một mình, điểm danh |
| th | คุณ | ผู้ได้รับการดูแล | ผู้ดูแล | การแจ้งว่าสบายดี (마침표 없음) | ผู้ดูแล Anbu | เช็คอินรายวัน, สบายดีไหม, อยู่คนเดียว |
| id | Anda | orang tersayang Anda / Orang tersayang | pendamping | kabar | Anbu Pendamping | kabar keluarga, tiap hari, cek kabar, tinggal sendiri |

한국어(원문)의 검색·스토어 표현: `자동 안부 확인`(2027-01-02 앱스토어 1위·플레이 2위), `1인 가구`, `부모님`, `생존신고`·`생존 확인`. 이름에서 `자동`과 `1인 가구`를 빼지 않는다 — 부모님만 앞세우면 노인 전용 앱으로 읽힌다.

ko의 `app_guardian_title`이 영문 "Anbu Guardian"인 것은 CLAUDE.md의 의도된 예외다.

### 일본어 호칭 규칙 (2026-10-07)
- **다른 사람을 가리킬 때**(보내는 사람이 보호자를 말하는 화면, 보호자끼리의 푸시 등): `見守る方` / `見守られる方`. 예: `見守る方に安否を伝えました`
- **사용자 본인의 역할명**(모드 배지·역할 선택·역할 전환 대화상자·약관의 정의어): `見守る側` / `見守られる側`. `私は見守る方`은 높임말이라 부적절하다
- G+S 라벨: `見守る側・見守られる側`. 앱 제목: `Anbu 見守り`
- 금지: `見守り人`(지자체 자원봉사자 용례), `見守り対象者`(행정 문서체). 근거는 웹 용례 + GPT 의견이며 **일본어 원어민 확인은 받지 못했다**

## 3. 코드로 조합하는 문장 규칙 (2026-10-07)

번역 값이 아니라 **코드가 조합하는 곳**의 언어별 처리다. 새로 조합 코드를 넣을 때 같은 곳을 쓴다.

| 대상 | 위치 | 규칙 |
|---|---|---|
| 천 단위 숫자 | `NumberText.format` | de·es·it·nl·pt·tr·id·vi `.` / fr·ru·pl·sv 공백 / 그 외 `,`. 서버 `i18n/messages.py` `format_number`와 같은 표. 차트 눈금도 이걸 쓴다 |
| 단수형 | `NumberText.tr(key, param, n)` | `n==1`이면 `<key>_one`. **`_one` 키가 없는 키로 부르면 키 이름이 화면에 나온다** — 키가 있는 곳에만 쓴다 |
| 아랍어 복수형 | `NumberText.trAr` | 1 `_one` / 2 `_two` / 3~10 기본 / 11~99 `_many` / 100+ `_other`. 아랍어 파일에만 키가 있다(**CLAUDE.md 규칙 8의 의도된 예외**). 컨트롤러 `_formatLastSeen`이 아랍어일 때만 이 경로를 탄다 |
| `라벨: 값` 구분자 | `labelSeparator({koSpaced})` (`core/utils/label_separator.dart`) | fr `\u00a0: `, ja·zh 전각 `：`, 그 외 `: `. 한국어는 활동량·마지막 안부 확인이 ` : `(영상 확정본), 등급 카운터는 `: ` |

확인된 사실: 폴란드어 `dn.`·`godz.`, 러시아어 `дн.`·`ч`, 이탈리아어 `h`는 표준 약어라 숫자와 무관하게 맞고, 힌디어 `1 घंटे पहले`는 후치사 때문에 oblique 형태가 맞다 — 고치지 말 것.
앱은 아랍어에서 이미 좌우 반전된다(`DefaultWidgetsLocalizations`가 RTL 처리). 빠진 것은 `flutter_localizations`(시각 선택기 등 Material 위젯 문구가 영어로 나옴)뿐이다.

## 4. 등급 라벨 (서버 푸시 제목 = 앱 notifications_level_*)

ja/zh 注意·警告·緊急, de Achtung·Warnung·Dringend, fr Attention·Alerte·Urgent, es Precaución·Alerta·Urgente,
it Attenzione·Allerta·Urgente, nl Let op·Waarschuwing·Dringend, pt Atenção·Alerta·Urgente, ru Внимание·Предупреждение·Срочно,
pl Uwaga·Ostrzeżenie·Pilne, sv Observera·Varning·Brådskande, tr Dikkat·Uyarı·Acil, ar تنبيه·تحذير·عاجل,
hi सावधानी·चेतावनी·अत्यावश्यक, vi Chú ý·Cảnh báo·Khẩn cấp, th ข้อควรระวัง·คำเตือน·เร่งด่วน, id Perhatian·Peringatan·Mendesak

## 5. 숫자

- 천 단위: `,` en ja zh ko th hi ar / `.` de es it nl pt tr id vi / U+00A0 fr ru pl sv
  — 서버 `i18n/messages.py`의 `format_number`, 앱 `lib/app/core/utils/number_text.dart` **두 곳이 같은 표**.
- `%` 앞 공백(U+00A0): de fr es ru sv. tr은 `%20`.
- 1일 때 단수형: 서버 `noti_steps_body_one`(해당 언어만), 앱 `<키>_one`(**20개 언어 모두 필수** — 없으면 GetX가 영어를 꺼냄).
  앱 대상 키: `noti_steps_body`, `guardian_last_check_days`, `guardian_checking_subjects`.
- ru·pl은 숫자에 따라 격이 3가지 이상 → "라벨: 숫자" 문장. 분·시간·일은 표준 약어(мин/ч/дн., min/godz./dn.)라 숫자와 무관하게 맞다.
- ar는 약어가 아니라 복수형 키(`_one/_two/_many/_other`)를 쓴다 — §3의 `NumberText.trAr`.
- 앱·서버 코드에서 이 숫자들을 조합하는 방법은 §3.
- 서버 `days`(긴급 일수)는 항상 ≥3.

## 6. 서버 ↔ 앱 대응 (같은 알림을 푸시와 목록에서 두 번 보여준다 — 글자까지 같게)

`push_*_body` ↔ `noti_*_body`(caution_suspicious·caution_missing·warning·warning_suspicious·urgent·urgent_suspicious·
manual_report·auto_report·battery_low·emergency), `push_alert_cleared_body` ↔ `noti_cleared_by_guardian_body`,
`noti_steps_body` ↔ `noti_steps_body`, `push_caution/warning/urgent_title` ↔ `notifications_level_*`.
`{x}`↔`@x`. 검사 스크립트는 재검수 세션 scratchpad의 `check_lang.py` 방식(쌍 비교 + 폐기 용어 grep).

## 7. 다른 곳에 있는 번역

- iOS 권한 팝업: `ios/Runner/{lang}.lproj/InfoPlist.strings` (2026-10-05 함께 재검수)
- 번역 캐시 부재 시 영어 대체 문구: `local_alarm_service.dart`, `HeartbeatStore.swift`, `NotificationService.swift`
- 홈페이지: averic-lab `_faq-build`(앱 키 104개 + `copy/*.json` 원고), `i18n/translations.json`
- 쇼츠: averic-lab `_shorts-build/gen.py` — 서버 `push_auto_report_title`·`push_emergency_title`, 앱 `APP_KEYS`

## 8. 검색 근거 (2026-10-05, 2027-01-02 보강)

**2027-01-02 스토어 실측**(20개 언어 앱스토어·플레이 검색 결과의 상위 앱 이름) — 아래 2026-10-05 판단보다 우선한다:
en 상위 앱 이름은 `Daily Check-In`·`Living Alone Safety` / fr `Signe de vie`(nouvelles는 없음) / es `Estoy bien`·`Aviso diario` / it `Sto bene` / pt-BR `Estou bem` / ru `Я в порядке` / ar `اطمئنان يومي`·`أنا بخير` / th `สบายดีไหม` / id `Kabar Keluarga` / hi는 힌디어 이름보다 `Daily Check In` 같은 영어 이름이 대부분. (눈에 보이는 자리에 쓸 수 있는지는 §2·§11을 따른다 — 여기는 검색 결과 기록이다.) 이 말들은 여러 앱이 함께 쓰는 일반 표현이라 쓰되, **특정 앱 이름과 사실상 같아지는 조합은 피한다**(es `Estoy bien: Aviso diario`, hi·en `I am OK`, ja `生きてる?`, zh `活着`).

**우리 앱이 앱스토어 10위 안에 있던 검색어**(2027-01-02, 이름·부제를 바꾸기 **전** 문구로 잰 순위) — 문구를 고칠 때 이 낱말이 이름·부제·키워드 가운데 한 곳에는 남아 있는지 확인한다:
ko `자동 안부 확인`·`자동 안부`·`해외 유학 안부` 1, `안부` 4, `고독사 예방` 5, `생존확인` 8, `안부 확인` 9 / ja `孤独死 予防` 1 / de `einsam sterben` 2, `tägliches lebenszeichen` 4 / fr `veiller sur ses proches` 1, `personnes âgées seules` 5 / es `morir solo` 1, `cuidar a mis padres` 5 / it `morire soli` 9 / pt-BR `check-in familia` 5 / nl `dagelijkse check` 8 / ru `ежедневная отметка` 1, `родители одни` 7 / pl `znak życia`·`codzienny znak życia` 1 / sv `daglig incheckning` 5, `incheckning` 6 / ar `اطمئنان` 1, `اطمئنان يومي` 2, `العيش وحيدا` 4 / th `เช็คอินทุกวัน` 10 / id `kabar keluarga` 8, `kabar orang tua` 9. 순위가 높다고 찾는 사람이 많다는 뜻은 아니다(검색량은 공개되지 않는다).

- en: Snug·AssureOkay·CheckIn More — check-in / loved one. AssureOkay가 "daily wellness check"도 씀 → wellness check 유지
- de: Still OK·leb — Lebenszeichen, Kontaktperson/Vertrauensperson. Betreuer는 BGB 법정 보호 용어
- fr: Dooinwell — check-in quotidien, proches / es: Estoy bien — aviso diario / pt-BR: Tô Bem·Guardião Sênior — check-in
- it: Dooinwell IT — check-in quotidiano / nl: Stiltemelder — dagelijkse check-in, Leefsignaal — naaste
- sv: Caretaker SV — incheckning, anhöriga / ru: Я_ОК — отметка «я в порядке», доверенное лицо
- pl: Żyję — znak życia / zh: 在么在么·好着呢 — 签到·报平安 / ja: 見守りアプリ 기사 — 見守る側·安否確認
- tr: "hal hatır"는 관용구(sormak)뿐, 앱 명사 사례 없음 → haber / ar: 기사·앱 설명 "الاطمئنان", "طمّنا عليك"는 구어·주체 모호
- th: "สบายดี" 상태 기록, ผู้ดูแล / vi: người thân, xác nhận an toàn / hi: 매체 "खैर खबर/हालचाल"(खैरियत 계열)
- ja(2026-10-07 교체): 見守る方/見守る側 — 웹 용례 + GPT 의견. 일본어 원어민 확인은 받지 못했다(§2 일본어 호칭 규칙).

## 9. 독거·고독사 표현 (2026-10-13, iOS 설명 둘째 문단)

한국어 iOS 설명에 있는 "독거노인·1인 가구의 생존 확인과 고독사 예방이 걱정되는 분께…" 문단을 19개 언어로 옮길 때 쓴 현지어다.
**위치**: `스토어 앱 등록 정보/ios/<언어>.txt`의 [설명], "걱정과 시간을 아껴 드립니다" 문단 바로 뒤. iOS는 2.0.0으로 심사를 통과했다(2026-12-31). 안드로이드는 2027-01-02에 한국어·중국어 간체·번체에 같은 문단을, 나머지 언어에는 검색어를 넣은 짧은 소개 문장을 둘째 문단 자리에 넣었다.

### 규칙

- **"걱정되는 분께"의 서술형만 쓴다.** "고독사를 막아 줍니다"류 약속은 쓰지 않는다(`.claude/docs/store_copy_policy.md` 「노출 우선 문구 정책」의 금지 항목 — 사실과 다른 약속).
- **다른 앱 이름·바이럴 사례를 쓰지 않는다**: 死了么·Are You Dead·Demumu·Snug 등. 검색하면 결과가 이 사례로 도배되므로 현지어 용어 조사 때 주의한다.
- 안부·보호자 명사는 §2 표를 그대로 쓴다(문단 안에서 새 용어를 만들지 않는다).
- 생존 확인(`생존확인`)은 현지에서 실제로 쓰는 언어에서만 옮긴다 — 일본어 `生存確認`, 독일어 `Lebenszeichen`, 프랑스어 `signe de vie`, 폴란드어 `znak życia`. 영어 survival check 같은 직역은 쓰지 않는다.
- App Store는 설명을 검색 색인에 쓰지 않는다(제목·부제·키워드가 색인). 이 문단은 읽는 사람을 위한 것이므로 **키워드 나열로 바꾸지 말고** 자연스러운 문장을 유지한다.

### 언어별 표현

| 로케일 | 독거 고령자 / 혼자 사는 사람 | 고독사(혼자 죽음) | 근거 |
|---|---|---|---|
| ko | 독거노인·1인 가구 | 고독사 | 원문 |
| en | older people / those who live alone | dying alone without anyone noticing | 기사·앱 설명 다수 ("die alone") |
| ja | 独居の高齢者・一人暮らし | 孤独死 | **현지 확인**: 孤独死·孤立死·独居老人·一人暮らし 高齢者 (自治体·ニュース) |
| zh_CN | 独居老人 | 孤独死 … 无人知晓 | 보도에 "孤独死事件"·独居老人. 空巢老人은 "자녀가 떠난 노인"이라 독거와 같지 않아 쓰지 않았다 |
| zh_TW | 獨居長者 | 孤獨死 | **현지 확인**: 台灣媒體(獨居長者·孤獨死) |
| de | alleinlebende Senioren / Menschen, die allein leben | einsam und unbemerkt sterben | **현지 확인**: "einsam sterben"(Wien zeigt Trend zum einsamen Sterben), "wochenlang unbemerkt tot" |
| fr | personne âgée vivant seule | mort solitaire passée inaperçue | **현지 확인**: Petits Frères des Pauvres "mort solitaire" 연례 보고 |
| es | personas mayores que viven solas | morir solo sin que nadie lo note | 기사: "morir solos en sus hogares", "Voy a morir solo" |
| it | anziani che vivono da soli | morire da solo senza che nessuno se ne accorga | 기사: "anziani che vivono da soli", "morire da soli" |
| pt_BR | idosos que moram sozinhos | morrer sozinho sem ninguém perceber | 기사: "mortes solitárias", "idosos que moram sozinhos" |
| nl | alleenwonende ouderen | alleen en onopgemerkt overlijden | "alleenwonende ouderen"는 확인. 죽음 쪽은 현지 기사에서 직접 확인하지 못함(**추정**) |
| ru | пожилые люди, которые живут одни | умереть в одиночестве | 기사: "Умру в одиночестве…", MSD "Одиноко проживающие пожилые люди" |
| pl | seniorzy mieszkający samotnie | umrzeć w samotności, a nikt się nie dowie | 기사 제목 "Śmierć w samotności"(1건), "samotni seniorzy" |
| sv | ensamboende äldre | dö ensam | 기사: "ingen skall behöva dö i ensamhet", "döda och bortglömda" |
| tr | yalnız yaşayan yaşlılar | kimse fark etmeden yalnız ölmek | "yalnız yaşayan yaşlı"는 확인. 죽음 표현은 **추정**(현지 기사는 kodokushi 설명 위주) |
| ar | كبار السن الذين يعيشون بمفردهم | أن يموت وحيدًا دون أن يعلم به أحد | MSD(كبار السن الذين يعيشون لوحدهم), 기사 "وفاة المسنين وحيدين" |
| hi | अकेले रहने वाले बुज़ुर्ग | किसी की अकेले मौत हो जाए और किसी को पता न चले | **추정** — 힌디어 현지 용례를 검색에서 확인하지 못했다. 원어민 확인 필요 |
| vi | người cao tuổi sống một mình | chết cô độc | **현지 확인**: "chết cô độc"·"chết trong cô đơn"(VOH·Viettimes) |
| th | ผู้สูงอายุที่อยู่ลำพัง | เสียชีวิตอย่างโดดเดี่ยว | **현지 확인**: Thai PBS "การตายอย่างโดดเดี่ยว"·"ผู้สูงอายุที่อยู่ลำพัง", Bangkok Biz |
| id | lansia yang tinggal sendiri | meninggal sendirian | 기사(detik): "meninggal sendirian", "mati dalam sepi" |

"현지 확인"은 해당 언어 매체·기관이 그 표현을 실제로 쓴 것을 검색으로 봤다는 뜻이고, **원어민 검수는 받지 않았다**. 표에서 **추정**이라 적은 칸(nl 죽음, tr 죽음, hi 전체)은 검색에서 직접 근거를 못 찾았으므로 다음 검수 때 우선 확인한다.

## 10. 나를 위한 안부(셀프케어) 용어 (2026-12-15)

앱 `self_care_*`, 서버의 매일 묻는 알림·본인 확인 메일·연락 메일이 **같은 말을 쓴다**. 값의 권위는 앱 번역 파일이고, 서버 문구를 만들 때 이 표를 그대로 옮긴다.

| 로케일 | 나를 위한 안부 | 연락받을 분 | 괜찮아요 버튼(이모지 포함) |
|---|---|---|---|
| ko | 나를 위한 안부 | 연락받을 분 | 👌 괜찮아요 |
| en | Wellness Check for Me | People to contact | 👌 I’m okay |
| ja | 自分のための安否確認 | 連絡を受ける方 | 👌 大丈夫です |
| zh_CN | 为自己报平安 | 联系人 | 👌 我没事 |
| zh_TW | 為自己報平安 | 聯絡人 | 👌 我沒事 |
| de | Mein Lebenszeichen | Zu kontaktierende Personen | 👍 Mir geht es gut |
| fr | Prendre de mes nouvelles | Personnes à prévenir | 👍 Je vais bien |
| es | Comprobar que estoy bien | Personas a las que avisar | 👍 Estoy bien |
| it | Check-in per me | Persone da avvisare | 👍 Sto bene |
| pt_BR | Check-in para mim | Pessoas a serem avisadas | 👍 Estou bem |
| nl | Check-in voor mij | Te benaderen personen | 👌 Het gaat goed |
| ru | Отметка «Я в порядке» | Кому сообщить | 👍 Всё хорошо |
| pl | Sprawdzanie, co u mnie | Osoby do powiadomienia | 👌 Wszystko dobrze |
| sv | Trygghetskoll för mig | Personer att kontakta | 👌 Allt är bra |
| tr | İyiyim haberi | Haber verilecek kişiler | 👍 İyiyim |
| ar | الاطمئنان عليّ | جهات التواصل | 😊 أنا بخير |
| hi | मेरी खैरियत | जिन्हें बताना है | 👌 मैं ठीक हूँ |
| vi | Tự báo bình an | Người sẽ được liên hệ | 👌 Tôi ổn |
| th | เช็กว่าฉันสบายดี | คนที่จะให้ติดต่อ | 👌 ฉันสบายดี |
| id | Cek kabar saya | Orang yang dihubungi | 👌 Saya baik-baik saja |

규칙
- **이름에 안부의 뜻을 넣는다**(2026-12-19 사용자 결정) — "Anbu for Me"처럼 앱 이름만 넣으면 무슨 기능인지 알 수 없어 16개 언어를 바꿨다. "나를 위한"을 직역하면 "나에게 온 소식"·"나를 위한 메모"로 읽히는 언어(fr·es·ru·pl·tr·vi·th·id)는 뜻으로 옮겼다. 영어는 "My …"로 줄이지 않는다(보호자에게 매일 보내는 your wellness check와 섞인다). sv Trygghetskoll은 쓰인 예를 검색에서 찾지 못했고, 전체가 원어민 검수 전이다.
- 문장 안에서는 따옴표로 감싼다(영어·러시아어 제외 — 러시아어는 `отметка «Я в порядке»`로 격변화한다).
- `self_care_title`의 `\u00a0`는 설정 버튼에서 두 줄로 나뉠 때 자를 자리를 정한 것이다 — 지우지 말 것.
- **버튼 라벨은 글자까지 같게** — 알림 버튼과 안내 문장 속 `[…]`은 이 표의 값 그대로다. 애니메이션 그림 속 버튼과 **본인 메일·확인 페이지의 버튼**(2026-12-17 확정)은 이모지만 뺀다.
- **서버 메일**(`mail_self_care_*`·`page_self_care_*`): 연락 메일 제목은 앱 `self_care_subject_preview`와 글자까지 같게(등록할 때 본 제목이다). 받는 분께 시키는 말투와 긴급 번호 안내는 넣지 않는다.
- **이모지는 언어마다 다르다** — 👌는 브라질에서 욕이고 독일·지중해·튀르키예·러시아 쪽에서도 무례하게 읽힌다는 자료가 있어 👍로, 아랍어는 👌·👍가 모두 일부 지역에서 무례해 😊로 바꿨다(웹 자료 근거, 원어민 확인은 받지 않음). 👌로 통일하지 말 것.
- **연락받을 분은 여러 명(최대 5)일 수 있다** — 한 사람으로 못 박는 단수 표현으로 옮기지 않는다. 보호자 용어와도 섞지 않는다. 독일어·네덜란드어·스웨덴어는 보호자 용어가 "연락하는 사람"이라 둘이 비슷해 보이므로, 나란히 놓이는 긴급 창(`self_care_sos_guardians`)에서는 보호자 쪽에 "앱의"를 붙인다.
- **숫자와 단위**(`@days 일`)는 줄이 갈라지지 않게 `\u00a0`로 잇는다(유럽어·튀르키예어·베트남어·인도네시아어의 `self_care_when_value`·`self_care_subject_preview`).
- **물음은 "괜찮으세요?" 하나** — 건강 상태를 묻는 말로 옮기지 않는다.
- 일본어 `〜しませんか？`는 권유로 읽힌다 — "연락하지 않을까요?"는 `連絡しないようにしますか？`.
- 태국어 애니메이션 자막은 글자 사이를 좁히지 않는다(폭이 잘못 재져 마지막 낱말이 밀린다 — `self_care_show.dart`).
- **문서·스토어·홈페이지에서는 "서비스"를 붙인 이름을 쓴다**(2026-12-18 사용자 결정, 한국어 "나를 위한 안부 서비스"). 앱 화면 라벨은 위 표 그대로. 처리방침·약관(averic-lab)에 쓴 형태:
  (2026-12-19 이름 교체) en Wellness Check for Me service · ja 自分のための安否確認サービス · zh_CN 为自己报平安服务 · zh_TW 為自己報平安服務 · de Dienst „Mein Lebenszeichen“ · fr service « Prendre de mes nouvelles » · es servicio «Comprobar que estoy bien» · it servizio «Check-in per me» · nl dienst ‘Check-in voor mij’ · pt_BR serviço “Check-in para mim” · ru сервис «Отметка „Я в порядке“» · ar خدمة «الاطمئنان عليّ» · tr “İyiyim haberi” hizmeti · pl usługa „Sprawdzanie, co u mnie” · vi dịch vụ “Tự báo bình an” · th บริการ “เช็กว่าฉันสบายดี” · sv tjänsten ”Trygghetskoll för mig” · hi “मेरी खैरियत” सेवा · id layanan “Cek kabar saya”
  - 처리방침·약관의 역할명은 **그 페이지가 이미 쓰는 말**을 따랐다(zh_TW 受關注者·關注者, pt_BR Protetor, es Persona Protegida·Cuidador) — 위 §2 표와 다른 곳이 있으니 페이지를 고칠 때 섞지 말 것

## 11. 스토어의 눈에 보이는 문구에서 피할 말 (2027-01-02)

이름·부제·간단한 설명에만 적용한다. 앱 화면·서버 푸시의 안부 용어(§2 "안부" 칸)와 나를 위한 안부 이름(§10)은 바꾸지 않는다.

| 로케일 | 피할 말 | 이유 | 대신 쓸 말 |
|---|---|---|---|
| ko | `혼자 사는 1인가구` | 같은 뜻을 두 번 말함 | `1인 가구`(붙여 쓴 `1인가구`는 키워드 칸) |
| en | `no button`, 안부를 `wellness check`로 부르기 | 버튼이 없는 앱으로 읽힘 / 경찰의 안전 확인 방문이 떠오름 | `nothing to tap` / `check-in` |
| zh_CN | `独居老人`만 앞세우기, `自动每日` | 젊은 1인 가구가 자기 일이 아니라고 봄 / 어순이 어색함 | `独居者、独居老人` 함께 / `每日自动` |
| zh_TW | `免打卡`, `自動每日` | 출근 기록이 떠오름 / 어순이 어색함 | `不用按按鈕` / `每日自動` |
| de | `Eltern im Blick`, `ohne Knopf` | 감시로 읽힐 수 있음 / 단추·버튼이 없다는 뜻 | `Für Alleinlebende und Eltern` / `ohne Tippen` |
| fr | 이름의 `Check-in`, `proches seuls` | 호텔·공항 수속이 떠오름 / 외로운 가족으로 읽힘 | `Signe de vie quotidien` / `Veiller sur ses proches` |
| es | `Estoy bien a diario`, `cuidado de mayores`, `Sin botones`, `si vives solo` | 어색함 / 간병 서비스로 읽힘 / 버튼이 없다는 뜻 / 남성형 | `Estoy bien cada día` / `familia tranquila` / `Sin tocar nada` / `quien vive solo` |
| it | `Sto bene, ogni giorno`(쉼표) | 구호처럼 들림 | `Sto bene ogni giorno` |
| pt_BR | `todos os dias`, `Sem botão` | 이름으로는 딱딱함 / 버튼이 없다는 뜻 | `todo dia` / `Sem tocar em nada` |
| nl | `Alleen wonen? Alles goed.`, `Geen knop` | 기능이 드러나지 않음 / 버튼이 없다는 뜻 | `Alleen wonen, gerust gevoel` / `Gaat vanzelf` |
| ru | `живу один`, `без кнопок`, `сигнал`·`автосигнал` | 남성형 / 버튼이 없다는 뜻 / §1의 3번 금지어 | `кто живёт один` / `автоматическая` / `отметка` |
| pl | `Mieszkasz sam?`, `Rodzina wie.`, `Bez przycisku` | 남성형 / 감시로 읽힐 수 있음 / 버튼이 없다는 뜻 | `Dla mieszkających samotnie` / `Bez klikania` |
| tr | `kontrol`, 이름의 `“İyiyim” haberi` | 건강 검진으로 읽힘(§1의 5번) / 나를 위한 안부의 이름(§10)과 겹침 | `Günlük “İyiyim”` |
| ar | `يعيش وحيدًا`, 이름에 `، أنا بخير`를 쉼표로 붙이기 | "외롭게 산다"는 뜻으로 읽혀 "혼자 산다"와 달라짐 / 확인하는 쪽 말과 보내는 쪽 말이 섞임 | `يعيش وحده` / `اطمئنان يومي على الأحبة` |
| hi | `देखभाल`, `बिना बटन` | 방문 간병 서비스로 읽힘 / 버튼이 없다는 뜻 | `अकेले रहने वालों के लिए` / `बिना बटन दबाए` |
| vi | `Sống một mình, chăm sóc cha mẹ` | 한 사람이 혼자 살면서 부모를 돌본다는 뜻으로 읽힘 | `Người sống một mình và cha mẹ` |
| id | `Harian`, `cek orang tua` | 일간 신문 이름처럼 들림 / 부모님께 무례하게 들릴 수 있음 | `Tiap Hari` / `orang tua`만 |

ja·sv·th는 피할 말이 없다. 태국어는 표준 표기가 `เช็ก`이지만 스토어의 앱 이름들이 `เช็ค`를 쓰므로 스토어에서는 `เช็คอิน`을 유지한다.

**근거**: 외부 검토 답변 2편(작성자가 원어민인지 확인되지 않음)의 지적과 2027-01-02 스토어 검색 결과. 성별·"버튼 없이"·잘못 읽히는 말은 대체로 두 답변의 의견이 같았고, 어순·말투(zh `每日自动`, es `cada día`, pt `todo dia`, it 쉼표)는 한쪽만 지적한 것이다. **원어민 검수는 받지 않았다.**
- 두 답변의 의견이 갈린 zh_CN `免打卡`(출근 기록 오해인가)와 de `Lebenszeichen`(너무 무거운가)은 같은 종류의 앱들이 이름에 `打卡`·`Lebenszeichen`을 흔히 쓰고 있어 **계속 쓰기로** 했다.
- 두 답변이 모두 빼자고 한 ko `생존신고`와 ja `生存確認`은 노출 우선 결정(§1의 14번)에 따라 남긴다.
