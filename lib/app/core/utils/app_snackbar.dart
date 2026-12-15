import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:anbucheck/app/core/theme/app_colors.dart';
import 'package:anbucheck/app/core/widgets/glass_dialog.dart';
import 'package:anbucheck/app/core/widgets/glow_widgets.dart';

/// 스낵바 의미 톤 — 배지 색·아이콘·남은 시간 막대 색을 정한다.
enum SnackType {
  /// 기본 톤 — 단순 안내·중립 메시지.
  neutral,

  /// 정보 톤 — 성공·정상 결과 안내 (예: "구독이 복원되었습니다").
  info,

  /// 에러 톤 — 실패·문제 발생 안내 (예: "결제에 실패했습니다"). 배지가 한 번 흔들린다.
  error,
}

class AppSnackbar {
  // 2026-12-11 새 디자인(사용자 결정): 다이얼로그와 같은 결 — 라이트/다크를 구분한 그라데이션 카드,
  // 1px 테두리 없이 톤 색 둘레 빛, 왼쪽에 톤 배지(튀어나오며 등장), 아래에 남은 시간 막대,
  // 살짝 튀어 오르며 들어온다. 뒤에는 오로라 배경(확인 스낵바·scrim=false는 제외).
  static const _duration = Duration(seconds: 3);

  static GlowTone _toneFor(SnackType type) => switch (type) {
        SnackType.neutral => GlowTone.neutral,
        SnackType.info => GlowTone.success,
        SnackType.error => GlowTone.danger,
      };

  static IconData _iconFor(SnackType type) => switch (type) {
        SnackType.neutral => Icons.notifications_rounded,
        SnackType.info => Icons.check_rounded,
        SnackType.error => Icons.priority_high_rounded,
      };

  static Widget _badge(SnackType type) => Padding(
        padding: const EdgeInsetsDirectional.only(start: 12),
        child: ToneBadge(
          tone: _toneFor(type),
          icon: _iconFor(type),
          size: 38,
          shake: type == SnackType.error,
        ),
      );

  /// GetX 스낵바는 아이콘이 있으면 본문 왼쪽 여백을 4로 고정한다. 오른쪽에서 왼쪽으로 쓰는 언어(아랍어)는
  /// 줄이 뒤집혀 그 4가 카드 가장자리가 되므로, 모자란 만큼([end] - 4)을 왼쪽에 채운다.
  static Widget _edge(Widget child, {double end = 16}) => Builder(
        builder: (context) => Padding(
          padding: EdgeInsets.only(
              left: Directionality.of(context) == TextDirection.rtl ? end - 4 : 0),
          child: child,
        ),
      );

  static Gradient get _cardGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: GlowPalette.card(dark: AppColors.isDark),
      );

  static List<BoxShadow> _glow(SnackType type) =>
      GlowPalette.cardGlow(dark: AppColors.isDark, tone: _toneFor(type));

  static TextStyle get _titleStyle =>
      TextStyle(color: GlassColors.title, fontSize: 16, fontWeight: FontWeight.w800, height: 1.3);
  static TextStyle get _bodyStyle => TextStyle(color: GlassColors.body, fontSize: 14.5, height: 1.45);

  /// 본문 + 남은 시간 막대.
  static Widget _body(String text, SnackType type, Duration duration, {TextStyle? style}) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(text, style: style ?? _bodyStyle),
          const SizedBox(height: 12),
          CountdownBar(duration: duration, tone: _toneFor(type)),
        ],
      );

  // ── 스낵바가 떠 있는 동안 화면 전체에 깔리는 글래스 배경(블러 + 깨진 유리) ──
  // 모달이 아니라 터치는 그대로 통과한다(IgnorePointer). 스낵바보다 먼저 삽입해야 스낵바가 위에 그려진다.
  static OverlayEntry? _scrim;
  static final ValueNotifier<bool> _scrimOn = ValueNotifier<bool>(false);
  static int _scrimToken = 0;

  static void _showScrim(Duration duration) {
    // 스낵바 자신이 들어가는 오버레이(GetX 내비게이터의 것)에 넣는다 — 같은 곳이라야 순서가 보장된다.
    final overlay = Get.key.currentState?.overlay;
    if (overlay == null) return;
    _scrimToken++;
    if (_scrim == null) {
      _scrim = OverlayEntry(
        builder: (_) => IgnorePointer(
          child: ValueListenableBuilder<bool>(
            valueListenable: _scrimOn,
            builder: (_, on, _) => AnimatedOpacity(
              opacity: on ? 1 : 0,
              duration: const Duration(milliseconds: 250),
              child: const GlassBackdrop(child: SizedBox.shrink()),
            ),
          ),
        ),
      );
      overlay.insert(_scrim!);
    }
    _scrimOn.value = true;
    // 스낵바가 큐에 밀리거나 취소돼 닫힘 신호가 안 와도 배경이 남지 않게 하는 안전장치.
    final token = _scrimToken;
    Future<void>.delayed(duration + const Duration(seconds: 2), () {
      if (token == _scrimToken) _hideScrim();
    });
  }

  static void _hideScrim() {
    _scrimOn.value = false;
    final token = ++_scrimToken;
    Future<void>.delayed(const Duration(milliseconds: 320), () {
      if (token == _scrimToken && !_scrimOn.value) {
        _scrim?.remove();
        _scrim = null;
      }
    });
  }

  static void _onStatus(SnackbarStatus? status) {
    if (status == SnackbarStatus.CLOSING || status == SnackbarStatus.CLOSED) {
      _hideScrim();
    }
  }

  static void show(
    String title,
    String message, {
    SnackPosition position = SnackPosition.BOTTOM,
    Duration duration = _duration,
    TextButton? mainButton,
    SnackType type = SnackType.neutral,
  }) {
    _showScrim(duration);
    Get.snackbar(
      title,
      message,
      // 제목이 비면(대부분의 호출) 빈 줄을 남기지 않고, 본문을 제목색·굵게 보여 준다.
      titleText: title.isEmpty ? const SizedBox.shrink() : _edge(Text(title, style: _titleStyle), end: 20),
      messageText: _edge(end: 20, Padding(
        padding: EdgeInsets.only(top: title.isEmpty ? 0 : 2),
        child: _body(message, type, duration,
            style: title.isEmpty
                ? _bodyStyle.copyWith(color: GlassColors.title, fontWeight: FontWeight.w600)
                : null),
      )),
      snackPosition: position,
      duration: duration,
      backgroundGradient: _cardGradient,
      backgroundColor: Colors.white, // 그라데이션의 불투명도 역할 — 투명이면 면이 사라진다
      barBlur: 20,
      boxShadows: _glow(type),
      borderRadius: 24,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      mainButton: mainButton,
      icon: _badge(type),
      shouldIconPulse: false,
      animationDuration: const Duration(milliseconds: 520),
      forwardAnimationCurve: Curves.easeOutBack,
      snackbarStatus: _onStatus,
    );
  }

  /// [scrim]=false면 화면 전체 글래스 배경을 깔지 않는다 — 뒤 화면이 그대로 보여야 할 때만 쓴다
  /// (예: 안부 알림 탭 위치 공유 — 안부 홈 상태 카드 강조가 같은 때 재생된다).
  static void message(
    String text, {
    SnackPosition position = SnackPosition.BOTTOM,
    Duration duration = _duration,
    SnackType type = SnackType.neutral,
    bool scrim = true,
  }) {
    if (scrim) _showScrim(duration);
    Get.rawSnackbar(
      message: text,
      snackPosition: position,
      duration: duration,
      backgroundGradient: _cardGradient,
      backgroundColor: Colors.white, // 그라데이션의 불투명도 역할 — 투명이면 면이 사라진다
      messageText: _edge(end: 20, _body(text, type, duration,
          style: _bodyStyle.copyWith(color: GlassColors.title, fontWeight: FontWeight.w600))),
      barBlur: 20,
      boxShadows: _glow(type),
      borderRadius: 24,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      icon: _badge(type),
      shouldIconPulse: false,
      animationDuration: const Duration(milliseconds: 520),
      forwardAnimationCurve: Curves.easeOutBack,
      snackbarStatus: _onStatus,
    );
  }

  /// 버튼 하나가 달린 안내 — 실패를 알리고 바로 다시 해 볼 수 있게 한다(예: 안부를 전하지 못함 → [다시 시도]).
  /// 뒤 화면의 상태 카드가 함께 보여야 하므로 글래스 배경을 깔지 않는다.
  static void action({
    required String title,
    required String text,
    required String actionLabel,
    required VoidCallback onAction,
    SnackType type = SnackType.error,
    Duration duration = const Duration(seconds: 10),
  }) {
    late final SnackbarController controller;
    controller = Get.rawSnackbar(
      snackPosition: SnackPosition.TOP,
      duration: duration,
      backgroundGradient: _cardGradient,
      backgroundColor: Colors.white, // 그라데이션의 불투명도 역할 — 투명이면 면이 사라진다
      titleText: _edge(Text(title, style: _titleStyle)),
      messageText: _edge(Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(text, style: _bodyStyle),
          const SizedBox(height: 12),
          GlowPillButton(
            label: actionLabel,
            onPressed: () {
              controller.close();
              onAction();
            },
            height: 48,
            fontSize: 15,
          ),
          const SizedBox(height: 12),
          CountdownBar(duration: duration, tone: _toneFor(type)),
        ],
      )),
      icon: _badge(type),
      shouldIconPulse: false,
      barBlur: 20,
      boxShadows: _glow(type),
      borderRadius: 24,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.fromLTRB(20, 16, 16, 16),
      animationDuration: const Duration(milliseconds: 520),
      forwardAnimationCurve: Curves.easeOutBack,
    );
  }

  /// 버튼 두 개(취소·확인)가 달린 스낵바 — 확인을 누르면 true, 취소·바깥 누르기·밀어서 닫기·시간 초과면 false.
  ///
  /// 다이얼로그 대신 쓴다: 다이얼로그는 라우트라 뒤 화면을 멈추게 하고 글래스 배경이 화면을 가린다.
  /// 이 스낵바는 **글래스 배경을 깔지 않는다** — 뒤 화면(안부 홈 상태 카드 강조)이 그대로 보여야 한다
  /// (2026-12-09 사용자 결정). 답하지 않으면 [duration] 뒤 닫히고 false — 묻지 않은 것으로 본다.
  static Future<bool> confirm(
    String text, {
    required String confirmLabel,
    required String cancelLabel,
    SnackPosition position = SnackPosition.BOTTOM,
    Duration duration = const Duration(seconds: 10),
  }) {
    final done = Completer<bool>();
    late final SnackbarController controller;

    // 스낵바 바깥 아무 곳이나 누르면 취소로 닫는다(2026-12-09 사용자 요청). 투명 막을 스낵바보다
    // **먼저** 같은 오버레이에 넣어 스낵바 아래·화면 위에 깐다. 막이 탭을 받아 가므로 뒤 화면의
    // 버튼(긴급 등)이 함께 눌리지 않는다. 흐림·색은 없다 — 뒤 카드 강조가 그대로 보여야 한다.
    OverlayEntry? barrier;
    void removeBarrier() {
      barrier?.remove();
      barrier = null;
    }

    void answer(bool value) {
      removeBarrier();
      if (done.isCompleted) return;
      done.complete(value);
      controller.close();
    }

    final overlay = Get.key.currentState?.overlay;
    if (overlay != null) {
      barrier = OverlayEntry(
        builder: (_) => Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => answer(false),
          ),
        ),
      );
      overlay.insert(barrier!);
    }

    controller = Get.rawSnackbar(
      snackPosition: position,
      duration: duration,
      backgroundGradient: _cardGradient,
      backgroundColor: Colors.white, // 그라데이션의 불투명도 역할 — 투명이면 면이 사라진다
      messageText: _edge(Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(text, style: _bodyStyle.copyWith(color: GlassColors.title, fontSize: 15, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: () => answer(false),
                style: TextButton.styleFrom(
                  minimumSize: const Size(64, 48),
                  foregroundColor: GlassColors.body,
                  shape: const StadiumBorder(),
                ),
                child: Text(cancelLabel,
                    style: TextStyle(color: GlassColors.body, fontWeight: FontWeight.w600)),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: GlowPillButton(
                  label: confirmLabel,
                  onPressed: () => answer(true),
                  height: 48,
                  fontSize: 15,
                  expand: false,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          CountdownBar(duration: duration),
        ],
      )),
      icon: _badge(SnackType.neutral),
      shouldIconPulse: false,
      barBlur: 20,
      boxShadows: _glow(SnackType.neutral),
      borderRadius: 24,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.fromLTRB(20, 16, 16, 16),
      animationDuration: const Duration(milliseconds: 520),
      forwardAnimationCurve: Curves.easeOutBack,
      snackbarStatus: (status) {
        // 시간 초과·밀어서 닫기·뒤로 가기로 닫힐 때도 막을 걷는다(닫히기 시작할 때 바로).
        if (status == SnackbarStatus.CLOSING || status == SnackbarStatus.CLOSED) {
          removeBarrier();
        }
        if (status == SnackbarStatus.CLOSED && !done.isCompleted) {
          done.complete(false);
        }
      },
    );
    return done.future;
  }
}
