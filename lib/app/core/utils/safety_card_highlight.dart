import 'package:flutter/foundation.dart';

/// 안부 홈 "안부 확인 상태 카드" 강조 요청 (2026-12-01 사용자 결정 — 안내 다이얼로그 대체).
///
/// 안부 홈으로 가는 알림(영수증·미전송 안내·실패 알림 등 8종)을 탭하면 예전엔 "안부 전달 완료"
/// 다이얼로그를 띄웠다. 카드가 이미 같은 정보를 보여 주므로 다이얼로그를 없애고, 홈에 도착하면
/// 카드를 한 번 강조한다 — 정상(보냄·이미 보냄·예약시각 대기)은 튀어오름, 실패는 좌우 흔들림.
///
/// **요청과 재생을 분리한 이유**: 요청을 내는 쪽(S `SubjectHomeController` / G+S
/// `GuardianDashboardController`)과 카드가 그려지는 시점이 엇갈린다. G+S는 대시보드 컨트롤러가
/// 전송을 끝낸 뒤 안부 홈이 그려질 수도, 그려진 뒤일 수도 있다. 그래서 요청을 여기 보관하고
/// 카드가 마운트될 때 또는 요청이 올 때 **한 번만** 가져간다([take]).
///
/// 메모리에만 둔다 — 앱이 종료(스와이프 킬)되면 요청도 함께 사라져 다음 실행에 남지 않는다.
class SafetyCardHighlight {
  SafetyCardHighlight._(this.ok, this.at);

  /// true = 정상 계열(튀어오름), false = 지금 보내려 했는데 실패(흔들림)
  final bool ok;
  final DateTime at;

  /// 이보다 오래된 요청은 버린다 — 탭했지만 안부 홈까지 가지 않은 경우(다른 화면에 머묾),
  /// 한참 뒤 안부 홈을 열었을 때 엉뚱하게 재생되지 않게.
  static const maxAge = Duration(seconds: 15);

  static final ValueNotifier<SafetyCardHighlight?> request = ValueNotifier(null);

  static void post({required bool ok}) {
    request.value = SafetyCardHighlight._(ok, DateTime.now());
  }

  /// 요청을 가져가고 비운다(한 번만 재생). 없거나 오래됐으면 null.
  static SafetyCardHighlight? take() {
    final r = request.value;
    if (r == null) return null;
    request.value = null;
    if (DateTime.now().difference(r.at) > maxAge) return null;
    return r;
  }
}
