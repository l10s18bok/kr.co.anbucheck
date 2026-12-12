import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:anbucheck/app/core/services/theme_service.dart';

/// Anbu 디자인 시스템 컬러
/// 대상자 모드(Teal) / 보호자 모드(Indigo) 듀얼 모드 지원
/// Surface·텍스트·아웃라인은 다크모드 자동 전환
abstract class AppColors {
  // ──────────────────────────────────────────
  // 다크모드 판별 — ThemeService.isDarkMode 즉시 반영
  // ──────────────────────────────────────────
  static bool get _isDark => Get.find<ThemeService>().isDarkMode.value;
  static bool get isDark => _isDark;

  // ──────────────────────────────────────────
  // 대상자 모드 (Senior Mode - Teal)
  // ──────────────────────────────────────────
  static const Color seniorPrimary = Color(0xFF00685E);
  static const Color seniorPrimaryContainer = Color(0xFF008377);
  static const Color seniorOnPrimary = Color(0xFFFFFFFF);
  static const Color seniorPrimaryFixed = Color(0xFF70F5E2);

  // ──────────────────────────────────────────
  // 보호자 모드 (Guardian Mode - Indigo)
  // ──────────────────────────────────────────
  static const Color guardianPrimary = Color(0xFF4355B9);
  static const Color guardianPrimaryContainer = Color(0xFF5B6DC7);
  static const Color guardianOnPrimary = Color(0xFFFFFFFF);
  static const Color guardianPrimaryFixed = Color(0xFFDDE1FF);

  // ──────────────────────────────────────────
  // Surface 계층 (Tonal Layering) — 다크모드 자동 전환
  // ──────────────────────────────────────────
  static Color get surface =>
      _isDark ? const Color(0xFF121212) : const Color(0xFFF9F9F9);
  static Color get surfaceContainerLow =>
      _isDark ? const Color(0xFF1A1A1A) : const Color(0xFFF3F3F3);
  static Color get surfaceContainerLowest =>
      _isDark ? const Color(0xFF0E0E0E) : const Color(0xFFFFFFFF);
  static Color get surfaceContainer =>
      _isDark ? const Color(0xFF222222) : const Color(0xFFEDEDED);
  static Color get surfaceContainerHigh =>
      _isDark ? const Color(0xFF2C2C2C) : const Color(0xFFE6E6E6);
  static Color get surfaceContainerHighest =>
      _isDark ? const Color(0xFF363636) : const Color(0xFFE0E0E0);

  // ──────────────────────────────────────────
  // 텍스트 (순수 검정 #000000 금지) — 다크모드 자동 전환
  // ──────────────────────────────────────────
  static Color get onSurface =>
      _isDark ? const Color(0xFFE6E6E6) : const Color(0xFF1A1C1C);
  static Color get onSurfaceVariant =>
      _isDark ? const Color(0xFFB0B0B0) : const Color(0xFF3F4948);
  static Color get textPrimary =>
      _isDark ? const Color(0xFFE6E6E6) : const Color(0xFF1A1C1C);
  static Color get textSecondary =>
      _isDark ? const Color(0xFFB0B0B0) : const Color(0xFF3F4948);
  static Color get textTertiary =>
      _isDark ? const Color(0xFF8A8A8A) : const Color(0xFF757575);

  // ──────────────────────────────────────────
  // 상태 컬러
  // ──────────────────────────────────────────
  static const Color error = Color(0xFFBA1A1A);
  static const Color errorContainer = Color(0xFFFFDAD6);
  static const Color onErrorContainer = Color(0xFF410002);
  static const Color success = Color(0xFF4CAF50);
  static const Color successContainer = Color(0xFFC8E6C9);
  static const Color warning = Color(0xFFFFC107);
  static const Color warningContainer = Color(0xFFFFF8E1);

  // 알림 레벨별 컬러
  static const Color alertInfo = Color(0xFF2196F3);
  static const Color alertCaution = Color(0xFFFFC107);
  static const Color alertWarning = Color(0xFFFF9800);
  static const Color alertUrgent = Color(0xFFF44336);

  // ──────────────────────────────────────────
  // 아웃라인 / 구분선 — 다크모드 자동 전환
  // ──────────────────────────────────────────
  static Color get outline =>
      _isDark ? const Color(0xFF5A5A5A) : const Color(0xFF6F7978);
  static Color get outlineVariant =>
      _isDark ? const Color(0xFF3A3A3A) : const Color(0xFFBEC9C7);

  // Glassmorphism용
  static Color get glassSurface =>
      _isDark ? const Color(0xCC121212) : const Color(0xCCF9F9F9);
}

/// 보호자 화면(대시보드·연결·알림·설정과 그 하위 화면) 전용 색 — 2026-12-11.
///
/// 배치는 그대로 두고 색만 새 다이얼로그 결(라이트 남보라 / 다크 깊은 남색 + 민트)에 맞춘다.
/// [AppColors]의 surface 계열은 대상자 화면·온보딩과 공유하므로 건드리지 않고 여기서 따로 정한다.
/// 상태색(주의·경고·긴급·정상)·알림 등급색·오늘 막대색은 뜻을 가진 색이라 여기 없다.
abstract class GuardianPalette {
  static bool get _dark => AppColors.isDark;

  /// 화면 바탕 — 앱 공통 종이 바탕([PaperStyle.background], 2026-12-12).
  static Color get surface => PaperStyle.background;

  /// 카드 면
  static Color get card => _dark ? const Color(0xFF1A1F33) : const Color(0xFFFFFFFF);

  /// 카드 안 한 단계 위 면(아바타 바탕·아이콘 원)
  static Color get cardRaised => _dark ? const Color(0xFF262C45) : const Color(0xFFE9EBF8);

  /// 사용자 요청으로 남겨 둔 카드 테두리(연결 카드)
  static Color get cardBorder => _dark ? const Color(0xFF2E3552) : const Color(0xFFD9DCF0);

  /// 강조색 — 라이트 인디고, 다크는 어두운 바탕에서 또렷한 연보라
  static Color get accent => _dark ? const Color(0xFF9AA5FF) : const Color(0xFF4355B9);

  /// 하단 탭
  // 라이트만 종이 바탕과 같게(2026-12-12) — 다크는 기존 색 그대로(사용자 결정: 다크는 색을 바꾸지 않는다)
  static Color get navBar => _dark ? const Color(0xFF161A2C) : PaperStyle.background;
  static Color get navSelected => _dark ? const Color(0xFF70F5E2) : const Color(0xFF4355B9);
  static Color get navUnselected => _dark ? const Color(0xFF555C7E) : const Color(0xFFA9AECB);

  /// 움직이는 빛(하단 탭 윗선) 그라데이션 — 아주 엷지만 밝게(2026-12-12, 이전: 진한 민트·남색).
  static List<Color> get glow =>
      _dark ? const [Color(0xFFD9FFF8), Color(0xFFE3E7FF)] : const [Color(0xFFA9B8FF), Color(0xFFC9BEFF)];

  /// 점선 기본색
  static Color get dash => _dark ? const Color(0xFF4A5275) : const Color(0xFFB8BEDF);
}

/// 앱 공통 "종이" 디자인(2026-12-12, 안부 홈에서 정해 스플래시를 뺀 모든 페이지에 적용)
///
/// · 바탕: 라이트 밝은 노랑 / 다크 공통 바탕
/// · 박스: **채움 없음(투명)** + 얇은 색 테두리 — 테두리 색이 박스의 역할을 말한다
/// · 버튼: 채움 없이 테두리에만 버튼 색, 아이콘 원만 그 색 10% 옅은 채움
/// · 글자: 검정 계열(경고·상태 글자만 색)
/// · 테두리 두께: 기본 [line] 0.4, 긴급·되돌릴 수 없는 동작만 [lineStrong] 1.2
/// 다이얼로그·스낵바(glow_widgets)는 이 디자인을 쓰지 않는다(2026-12-12 사용자 결정).
/// ⚠️ 다크 모드는 **기존 색 그대로** 두고 모양(채움 없음·테두리)만 바꾼다(2026-12-12 사용자 결정) —
/// 다크 바탕·강조색·상태색을 새 값으로 바꾸지 말 것.
abstract class PaperStyle {
  static bool get _dark => AppColors.isDark;

  /// 페이지 바탕
  static Color get background => _dark ? AppColors.surface : const Color(0xFFFFFAE8);

  /// 기본 테두리 두께
  static const double line = 0.4;

  /// 긴급·삭제처럼 눈에 띄어야 하는 테두리 두께
  static const double lineStrong = 1.2;

  /// 중립 박스 테두리 색(정보 카드·입력칸) — 노란 바탕 위에서 보이는 차분한 회갈색
  static Color get neutralLine => _dark ? const Color(0xFF4A4A4A) : const Color(0xFFB9B29A);

  /// 아이콘 원 채움 — 그 아이콘 색의 10%
  static Color iconTint(Color c) => c.withValues(alpha: 0.10);

  /// 채움 없는 박스 장식
  static BoxDecoration box({Color? line, double width = PaperStyle.line, double? radius}) => BoxDecoration(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(radius ?? 16),
        border: Border.all(color: line ?? neutralLine, width: width),
      );

  /// 채움 없는 버튼 모양(테두리만)
  static OutlinedBorder buttonShape(Color line, {double width = PaperStyle.line, double radius = 16}) =>
      RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: BorderSide(color: line, width: width),
      );
}
