# Anbu (안부) — 안부 확인 앱

독거노인·1인 가구의 안녕을 자동으로 확인하는 Android/iOS 앱.
하나의 앱에서 **대상자 모드** (heartbeat 전송, Teal 테마)와 **보호자 모드** (Push 수신, Indigo 테마)를 선택.
보호자가 **G+S(Guardian+Subject) 모드**로 대상자 역할을 겸할 수 있음.

## 플랫폼별 모드 제한

- **모드 선택 화면 없음(2026-12-18)**: 두 플랫폼 모두 새 사용자는 보호자로 가입하고, 내 안부는 설정 [내 안전 코드 생성]으로 켠다(G+S, 자동 발급 금지). 첫 실행 분기는 `FirstRunEntry`(기존 대상자·G+S만 이어 줌). Android 순수 대상자 모드는 기존 사용자만 남는다
- **iOS**: 보호자 모드 전용 (Splash → 바로 권한 화면으로 이동)
  - iOS BGTaskScheduler의 불안정성(앱 스와이프 종료 시 미실행) 때문에 대상자 heartbeat 전송 신뢰성을 보장할 수 없음
  - App Store 심사 시 "보호자 모니터링 앱"으로 포지셔닝
  - 심사 메모에 Android 언급 금지 — "대상자 기기에서 자동 전송되는 안부 신호를 보호자가 모니터링하는 앱"
  - 분기 코드: `splash_controller.dart` → `FirstRunEntry.start()` → `AppRoutes.permission`(새 사용자는 guardian)

## 기술 스택

- **Flutter** 3.47.7 / Dart 3.13.5 (SDK: `/Users/macmini/dev/flutter-3.47`, 단일 SDK — 기본 `flutter` 명령·VS Code 모두 이 경로)
- **iOS 빌드**: **Xcode 27.1(iOS 27.1 SDK)로 빌드한다**(시험·심사·배포 공통, 1.3.7(65)부터). 기본 `xcode-select`가 26.x를 가리키면 `DEVELOPER_DIR=/Applications/Xcode-27.1.app/Contents/Developer`를 붙이거나 `sudo xcode-select -s`로 바꾼다. ⚠️ 26.x SDK로 빌드하면 iPhone Duo에서 앱이 호환 창(작은 창, 검은 여백)으로 뜬다 — 코드 문제가 아니다
- **상태관리**: GetX / Clean Architecture (Presentation → Domain ← Data)
- **HTTP**: GetConnect / Dio (ApiClientFactory 패턴)
- **코드생성**: Freezed + json_serializable / flutter_screenutil (375×812 기준)
- **패키지명**: `kr.co.anbucheck.live` / pubspec name: `anbucheck`

## 핵심 원칙

이 앱의 핵심은 "사용자 조작 없이 매일 heartbeat가 **확실히** 전송되는 것"이고, 그다음이 "**예약시각 근처에** 전송되는 것"이다.
전송 계층(0차 알람 → 1차 WorkManager → 2차 앱 열기 → 3차 서버 푸시, iOS는 서버 푸시 + 확장)의 파일별 역할과 상세 근거는 **`.claude/docs/heartbeat_layers.md`**에 있다 — heartbeat·알람·워커·FCM·확장 코드를 고치기 전에 반드시 읽는다.

## 되돌리지 말 것 (요약 — 상세는 괄호 안 문서)

**전송 계층 (heartbeat_layers.md / PRD-FrontEnd §2.2)**
- 0차 알람은 1~3차를 **대체하지 않는다** — 알람만으로는 같은 날 재시도가 없다. "알람이 정확하니 워커 불필요"로 가지 말 것
- `RUN_ANY_IN_BACKGROUND: ignore` 기기는 0차·1차가 한 게이트에 막혀 **서버 푸시가 유일한 트리거**다. 이걸 "앱을 열어 달라"·"배터리 최적화를 꺼 달라"·"폴링을 손보자"의 근거로 쓰지 말 것(PRD §2.2.2, 필드노트 §8)
- periodic 15분 폴링 약화(주기 상향·활성 창·제거) 금지. `flexInterval: 15분` 유지
- 전송 **성공**만 풀 `schedule()`(periodic까지 내일로), **실패**는 `rescheduleOneOffOnly()`(periodic 유지) — 두 분기를 합치지 말 것(Defect 1)
- 워커는 **재무장을 네트워크보다 먼저** 한다. self-cancel 금지(one-off 이름에 날짜, periodic은 자기 자신이면 재등록 생략)
- 보류 큐는 **전송 전에 저장**, 삭제는 `clearPendingIfMatches`로만. 지난 날짜 payload로 오늘 마커를 찍지 말 것(날짜만 비교 — `heartbeatPayloadIsFromToday`)
- 회복 전송(`recovery_<날짜>`)은 **정시 슬롯을 소비하지 않는다** — 포그라운드·워커·iOS 확장 모두 같은 규칙
- `connectivity_plus` 사전 네트워크 체크를 다시 넣지 말 것(Doze 오판). 망 제약(`NetworkType.connected`)도 넣지 말 것
- `HeartbeatService.execute()`는 서버 도달 여부를 `bool`로 반환한다 — 새 호출부가 실패를 성공으로 안내하지 않는지 확인
- 예약시각 변경 시 비우는 것은 `lastScheduledKey`뿐 — `lastHeartbeatDate`를 비우면 "첫 설치"로 오인돼 예약시각 전에 전송된다
- 기기 시간대는 **전송 직전에만** 싣는다(`HeartbeatRemoteDatasource.send()`). `HeartbeatRequest.toJson()`에 넣지 말 것, `tzlib.local.name` 쓰지 말 것(PRD §2.2.3)
- [내 걸음수](`POST /devices/me/steps`)와 지난 걸음수 채우기(`steps-backfill`, PRD §2.2.4)는 **안부 보고가 아니다** — `last_seen`·경고·Push를 건드리지 않고, 채우기를 Android 안부 전송 경로(워커·v2)에 넣지 말 것(iOS 확장만 예외 — 정시 전송 성공·`markSent` **뒤에**, 예산 안에서만). `steps_` 키는 안부 판정에서 제외돼야 한다
- 앱을 열 때마다 부르는 `AppOpenService`(`POST /devices/me/app-opened`)도 **안부 보고가 아니다** — 보호자 경고만 푼다. "오늘 보냄"·하루 1회로 거르지 말고, 긴급 도움 요청이 떠 있을 때 푸는 쪽으로 바꾸지 말 것(PRD §2.2.5)

**iOS 확장 (ios_nse_field_notes.md / PRD §2.2.1)**
- 확장은 **허용목록** type에만 개입한다(부정목록 금지). 긴급·경고·구독 계열은 넣지 않는다 — 단 `alert_caution/warning/urgent`는 `sent_at` 대비 30분 이상 늦게 온 것만 피기백. `alert_emergency`는 늦게 와도 제외(의도된 구멍)
- 피기백은 `hb_is_subject` 가드 필수(없으면 순수 보호자 기기가 자기 heartbeat를 보낸다). 피기백 성공 시 알림 본문은 원본 그대로(예외 하나: `self_care_check`에는 성공·실패와 무관하게 [👌 괜찮아요] 버튼과 안내 문장을 **뒤에 덧붙인다** — 필드노트 §26)
- 확장의 `suspicious`는 세 신호 구제 판정 — `false` 고정으로 되돌리지 말 것
- 오프라인 폴백 알림(`anbu_offline_<날짜>`)은 없앨 수 없다(APNs 슬롯 1칸 덮어쓰기의 유일한 안전망). 문구는 원인을 단정하지 않는다. 예외는 하나 — 확장이 오늘 정시 트리거로 보내다 **실패해 원본이 뜨는 날**만 오늘치·지난 표시분을 지운다(미전송 알림 하나만, PRD §2.2.1 규칙 4)

**알림·구독·화면**
- Android 미전송 알림(알람·워커 실패, v2 실패, 서버 +60분·+2h 푸시)은 **한 칸**(태그 `anbu_safety_net` + ID 0)에 띄운다 — 칸을 나누면 같은 뜻의 알림이 2개 쌓인다
- 나를 위한 안부의 매일 묻는 알림(`self_care_check`)도 같은 칸에 띄운다. 서버는 문구만 보내고 **버튼과 안내는 앱이 붙인다**. 버튼은 앱을 열지 않고 `POST /self-care/confirm` → 이어서 오늘 안부(미전송일 때만)를 보내며, **서버가 받았을 때만** "확인되었습니다"로 바꾼다(`SelfCareOkReceiver`·`SelfCareOkButton.swift`)
- 트레이 정리는 **알림 목록 페이지에서 볼 수 있는 보호자 알림만**, **그 알림을 탭해 들어갈 때만** 지운다(2026-12-11) — 앱 아이콘·전달 완료 알림·[📍 위치 전달하기]로 열 때는 아무것도 지우지 않고, 전달 영수증·**내 안부 미전송 알림**·구독 알림은 언제나 남긴다. "전부 지우기"로 되돌리지 말 것. `cancelAll()`·`removeAllPendingNotificationRequests` 금지(예약된 폴백·`trial_ended`가 사라진다)(PRD §2.5.2)
- [📍 위치 전달하기] 버튼은 **화면을 옮기지 않고 위치만** 보낸다. 전달 완료 알림 **본문** 탭은 안부 홈(safety_home)으로 간다(PRD §2.5.3)
- 구독 만료는 **표시 마스킹**이다(`/subjects`는 정상 호출, `_mapSubjects`에서 치환). 만료 보호자에게 **SOS 포함 Push를 보내지 않는 것은 의도**(2026-11-07) — SOS만 예외로 "수정"하지 말 것. `safety_home` 화면에는 구독 read-gate 없음. 안부 보내기는 **구독과 무관하게 계속된다**(본인 구독은 나를 위한 안부에만). **받을 사람이 없으면**(구독 중인 보호자 없음 + 나를 위한 안부 미이용) 서버가 `no_receiver: true`로 정상 응답하고 +60분·+2h 미전송 푸시만 보내지 않는다 — iOS 정시 트리거·Android v2는 계속 보낸다(기록이 끊기면 보호자가 결제한 날 거짓 긴급). 앱은 성공으로 다루고 알림만 바꾼다: Android는 아무것도 띄우지 않고(v2도 `suppress()`), iOS는 "✅ 오늘의 안부를 기록했습니다"(PRD §9.8.1). 이 경우 예약·워커·알람을 멈추는 쪽으로 되돌리지 말 것(2026-12-18 폐기)
- `safety_home` 보고/긴급은 **받을 사람이 있는가**로만 게이팅(`SafetyHomeActions` — 만료되지 않은 보호자 수 + 나를 위한 안부). 보호자가 없거나 모두 만료면 둘 다 **끈 모습으로 남긴다**(숨기지 않는다). 나를 위한 안부 이용 중이면 보고는 켜 두고 긴급 자리에는 [저장된 메시지 보내기](연락받을 분이 없으면 끈 [도움이 필요해요]). **시각 변경 버튼은 항상 활성**
- 별칭은 Push 본문 **앞에** ` · `로만 붙인다(문장 안 삽입·제목 부착 금지). 동기화는 스냅샷 비교 하나(`syncAliasesIfChanged`)(PRD §9.6.1·§12.3)
- 걸음수 공개(`share_steps`)는 **표시만** 바꾼다 — 스위치가 예약 재설정·heartbeat·걸음수 수집을 건드리지 말 것. 서버 DB 기본값은 `true` 유지(신규 비공개는 새 앱이 `false`를 실어서). 활동량 등급 **기준값**은 앱 `activityTierFromSteps`·서버 `activity_level.py`를 함께 바꾼다 — 입력은 다르다: 카드는 7일 평균, 보호자 Push는 그날 걸음수(`오늘 활동량 : 활동적`, 2026-12-11)(PRD-FrontEnd 「걸음수 공개 설정」)
- 정기 heartbeat에 위치를 싣지 않는다. 위치는 대상자가 직접 한 동작에서만 포그라운드로 1회 — 긴급 버튼, 안부 알림 탭 위치 공유(`LocationShareService`·`POST /location-share`, PRD-FrontEnd §2.5.3). 위치 공유는 **안부 경로와 섞지 않는다**(`HeartbeatService`·보류 큐·`last_seen` 무관). 백그라운드 위치 권한·`Always`·`Background Modes: location` 금지

G+S 진입·컨트롤러 역할, 구독 게이팅·무료체험 종료 알림, 트레이 정리 구현의 원문은 **`.claude/docs/app_behavior_notes.md`**.

## 참조 문서 — 자동으로 읽히지 않는다, 필요할 때 연다

| 문서 | 경로 | 언제 읽나 |
| --- | --- | --- |
| Heartbeat 계층 상세 | `.claude/docs/heartbeat_layers.md` | heartbeat·알람·워커·FCM·확장 코드 수정 전 |
| 프론트엔드 PRD | `.claude/docs/PRD-FrontEnd.md` | UI·화면 설계·로컬 저장소 정책, 위 요약의 § 근거 |
| 앱 동작 상세 | `.claude/docs/app_behavior_notes.md` | G+S·구독·알림 트레이 작업 |
| Heartbeat 플로우 | `.claude/docs/heartbeat_flowchart.md` | heartbeat 수집·전송·서버 판정·경고 흐름 |
| Android 실행 실측 | `.claude/docs/android_scheduling_field_notes.md` | worker·알람 미발화 진단, Doze·쿼터·앱옵 실측, adb 절차 |
| iOS 확장 실측 | `.claude/docs/ios_nse_field_notes.md` | NSE·APNs 트리거·피기백·폴백 진단 |
| 백엔드 PRD | `../anbucheck-server/.ref/PRD-BackEnd.md` (외부 repo) | API 명세, 요청/응답, DB 스키마 |
| 스토어 문구 | `.claude/docs/store_copy_policy.md` | 스토어 문구·ASO·해시태그·영상 제목 — 등록 정보 폴더(`/Users/macmini/Documents/스토어 앱 등록 정보/`)와 노출 우선 문구 정책 |
| 번역 용어집 | `.claude/translation_glossary.md` | 번역을 쓰거나 고칠 때(규칙 8) |

## 웹사이트 (외부 repo: `../averic-lab` → averic.co.kr)

홈·FAQ·사용설명·비공개 테스트 안내 페이지는 **별도 저장소 `../averic-lab`**(GitHub Pages)에서 관리한다. 이 repo가 아니다 — 페이지 구조·빌드·배포는 전부 `averic-lab/CLAUDE.md`에 있다.

⚠️ **이 저장소에서 알아야 할 것은 번역 키 계약 하나뿐이다.** 그 페이지들이 `lib/app/core/translations/*.dart`를 읽어 만들어지므로, 현재 **105개 키**를 **이름 변경·삭제하면 페이지 빌드가 실패**한다(`extract_strings.py`가 exit 1). 문구만 바꾸는 것은 안전하며, averic-lab에서 `extract_strings.py`를 재실행하면 20개 언어에 반영된다.

- 어떤 키인지는 `averic-lab/_faq-build/extract_strings.py`의 `KEYS`가 **유일한 권위**다(용도별 주석 포함). 여기에 목록을 복사해 두지 않는다 — 두 곳이 조용히 어긋나고 매 세션 토큰만 먹는다.
- ⚠️ 이 키들의 값에 **`@`로 시작하는 자리표시자를 새로 넣지 말 것** — 페이지가 채우지 못해 사용자에게 `@days` 같은 문자열이 그대로 보인다. `extract_strings.py`가 이를 검사해 실패시킨다.

## 규칙
1. 모든 응답·주석·커밋 메시지 **한글** 작성
2. 불확실하면 추론 금지 — **코드를 직접 찾아보고** 답변
3. 새 페이지 모듈은 반드시 `.claude/skills/getx-module/SKILL.md` 절차 준수
4. Controller → UseCase만 의존 (DataSource/Repository 직접 참조 금지)
5. Domain 레이어는 순수 Dart만 사용 (Flutter/GetX import 금지)
6. Freezed 모델은 `abstract class`로 선언
7. 모듈 생성 후 `flutter analyze` 실행
8. **다국어 번역 필수** — UI에 새 문자열 추가·변경 시 반드시 20개 언어 번역 파일에 동시 반영
   - ⚠️ **번역을 새로 쓰거나 고칠 때(앱·서버 `i18n/messages.py`·홈페이지·쇼츠 공통) 먼저 `.claude/translation_glossary.md`를 읽는다** — 언어별 안부·대상자·보호자 용어, 금지어(신호·후견·건강검진 계열), 경어, 숫자·복수형 규칙의 유일한 기준이다. 용어를 바꾸면 그 파일을 먼저 고친다
   - 번역 파일: `lib/app/core/translations/` 아래 20개 파일
   - 대상 언어: ko_KR, en_US, ja_JP, zh_CN, zh_TW, de_DE, fr_FR, es_ES, it_IT, nl_NL, pt_BR, ru_RU, ar_SA, tr_TR, pl_PL, vi_VN, th_TH, sv_SE, hi_IN, id_ID
   - 앱 이름 브랜드 규칙: 한국어만 "안부", 나머지 19개 언어는 "Anbu"
     - ⚠️ **예외 1개**: `app_guardian_title`(보호자 대시보드 헤더)은 **한국어도 영문** `Anbu Guardian`이다. 브랜드 노출 목적의 의도된 예외이며 "번역 누락"으로 보고 되돌리지 말 것. 사용처는 그 헤더 한 곳뿐이고 averic-lab 추출 키 목록에도 없어 웹사이트 영향이 없다
   - 하드코딩 한글 텍스트 금지 — 반드시 `'key'.tr` 사용
   - 예외: 아랍어 복수형 변형 키(`guardian_last_check_*_one/_two/_many/_other`)는 `ar_sa.dart`에만 있다(`NumberText.trAr`). 코드로 `라벨: 값`을 조합할 때는 `labelSeparator()` 사용. 상세는 `.claude/translation_glossary.md` §3

## 디자인 시스템

- 1px 실선 경계 금지 (배경색 전환으로 구분)
- 그림자 대신 Tonal Layering, 플로팅 요소에 Glassmorphism (80% 투명도)
- 최소 버튼 높이 64px / 터치 영역 48×48dp
- 순수 검정 `#000000` 금지 → `#1a1c1c` 사용
- 수평 마진 `spacing.5` / 수직 그룹 간격 `spacing.8`

## 빌드

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter run
```
