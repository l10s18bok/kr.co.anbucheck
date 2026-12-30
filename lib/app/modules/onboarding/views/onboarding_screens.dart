import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:anbucheck/app/core/theme/app_colors.dart';
import 'package:anbucheck/app/core/theme/app_text_theme.dart';
import 'package:anbucheck/app/core/utils/label_separator.dart';
import 'package:anbucheck/app/core/utils/number_text.dart';
import 'package:anbucheck/app/core/utils/time_utils.dart';
import 'package:anbucheck/app/core/widgets/add_subject_button.dart';
import 'package:anbucheck/app/core/widgets/glow_widgets.dart';
import 'package:anbucheck/app/core/widgets/guardian_bottom_nav.dart';
import 'package:anbucheck/app/modules/guardian_dashboard/controllers/guardian_dashboard_controller.dart';
import 'package:anbucheck/app/modules/guardian_dashboard/views/guardian_dashboard_page.dart';
import 'package:anbucheck/app/modules/onboarding/views/onboarding_mockups.dart';
import 'package:anbucheck/app/modules/onboarding/views/onboarding_stage.dart';
import 'package:anbucheck/app/modules/safety_home/widgets/day_orbit_widgets.dart';
import 'package:anbucheck/app/modules/safety_home/widgets/invite_code_share_card.dart';

/// 온보딩 무대의 폰 화면과 떠오르는 위젯 — 실제 앱 위젯을 그대로 쓴다.
/// 모두 [IgnorePointer] 안에 놓이므로 눌러도 아무 일이 없다.

void _noop() {}

/// 예시 안전 코드 — 가족 것과 내 것
const familyCode = 'EF4-PVGJ';
const myCode = 'K7M-3RTB';

// ── 앞으로 떠오르는 위젯 ──────────────────────────────────────────────

/// 안부 홈의 시계 카드
Widget orbitPiece({required bool turned, required bool sent}) {
  final time = formatTimeOfDay(18, 0);
  return DayOrbitCard(
    key: const ValueKey('orbit'),
    state: sent ? 'reported' : 'pending',
    title: (sent ? 'subject_home_check_title_last' : 'subject_home_check_title_scheduled').tr,
    body: (sent ? 'subject_home_check_body_reported' : 'subject_home_check_body_scheduled').trParams({'time': time}),
    hour: turned ? 18 : 14,
    minute: 0,
    heartbeatTime: time,
    onScheduleTap: _noop,
  );
}

Widget codePiece(String code) =>
    InviteCodeShareCard(inviteCode: code, isDark: AppColors.isDark, onCopy: _noop, onShare: _noop);

/// 대상자 카드 — 색은 대시보드의 등급 색과 같다.
Widget subjectPiece(String level, {int days = 0, bool fresh = false}) {
  final dark = AppColors.isDark;
  final color = switch (level) {
    'caution' => const Color(0xFFF59E0B),
    'warning' => const Color(0xFFE65100),
    'urgent' => const Color(0xFFE53935),
    _ => const Color(0xFF00685E),
  };
  final background = switch (level) {
    'caution' => dark ? const Color(0xFF2E2E00) : const Color(0xFFFFF9C4),
    'warning' => dark ? const Color(0xFF4E2000) : const Color(0xFFFFE0B2),
    'urgent' => dark ? const Color(0xFF4E0000) : const Color(0xFFFFEBEE),
    _ => dark ? const Color(0xFF0A3A2A) : const Color(0xFFE8F5E9),
  };
  final normal = level == 'normal';
  final tier = fresh ? 'guardian_activity_collecting' : 'guardian_activity_active';
  return SubjectCard(
    inviteCode: familyCode,
    name: 'onboarding_sample_name'.tr,
    status: (normal ? 'guardian_status_confirmed' : 'guardian_status_$level').tr,
    statusColor: color,
    borderColor: color,
    backgroundColor: background.withValues(alpha: .6),
    activityLabel: normal
        ? '${'guardian_activity_prefix_7d'.tr}${labelSeparator(koSpaced: true)}${tier.tr}'
        : 'guardian_safety_needed'.tr,
    lastCheck: normal
        ? 'guardian_last_check_now'.tr
        : NumberText.isArabic
            ? NumberText.trAr('guardian_last_check_days', 'days', days)
            : NumberText.tr('guardian_last_check_days', 'days', days),
    showChart: normal,
    showActionButtons: !normal,
    batteryLevel: normal ? 86 : null,
    shareSteps: false,
    activityTier: fresh ? ActivityTier.collecting : ActivityTier.active,
  );
}

/// 대상자 카드의 실제 높이 — 대시보드와 같은 식(넓은 화면 쪽)이라 어느 화면에서도 내용이 넘치지 않는다.
double get subjectPieceHeight {
  final u = ScreenUtil();
  final tall = u.scaleHeight > 1 ? u.scaleHeight : 1.0;
  final wide = u.scaleWidth > 1.2 ? u.scaleWidth - 1.2 : 0.0;
  return 200 * tall + 160 * wide;
}

/// 받는 사람 폰에 뜨는 알림 — 실제 푸시와 같은 글(이름 · 본문)
Widget pushPiece(String title, String body) =>
    PushNotificationMockup(title: title, body: '${'onboarding_sample_name'.tr} · $body');

Widget okPush() => pushPiece(
      'onboarding_push_ok_title'.tr,
      '${'guardian_activity_prefix_today'.tr}${labelSeparator(koSpaced: true)}${'guardian_activity_active'.tr}',
    );

Widget cautionPush() => pushPiece('⚠ ${'notifications_level_caution'.tr}', 'noti_caution_missing_body'.tr);

Widget sosPush() => pushPiece('onboarding_push_sos_title'.tr, 'noti_emergency_body'.tr);

/// 긴급 요청 확인 창 — 실제 창과 같은 제목·버튼. 창 뒤 흐림 효과는 무대에서 무거워 쓰지 않는다.
Widget sosConfirmPiece() => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const ToneBadge(tone: GlowTone.danger, icon: Icons.sos_rounded, size: 46),
        Text(
          'subject_home_emergency_confirm_title'.tr,
          textAlign: TextAlign.center,
          style: AppTextTheme.headlineSmall(color: AppColors.onSurface, fw: FontWeight.w800),
        ),
        SizedBox(height: 14.w),
        GlowPillButton(
          label: 'subject_home_emergency_confirm_send'.tr,
          tone: GlowTone.danger,
          height: 60.w,
          onPressed: _noop,
        ),
      ],
    );

/// 건네는 코드 — 말풍선
Widget codeBubble(String code) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.shield_rounded, size: 24, color: GuardianPalette.accent),
        const SizedBox(width: 8),
        Text(
          code,
          textDirection: TextDirection.ltr,
          style: TextStyle(
            fontSize: 25,
            height: 1.2,
            letterSpacing: 1.5,
            fontWeight: FontWeight.w800,
            color: AppColors.onSurface,
          ),
        ),
      ],
    );

/// 위치가 표시된 지도. [drop]은 핀이 내려온 정도
class MapPiece extends StatelessWidget {
  const MapPiece({super.key, required this.name, required this.drop, required this.pulse});

  /// 핀에 적는 이름
  final String name;

  final double drop, pulse;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 272,
        height: 176,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: CustomPaint(
            painter: _MapPainter(AppColors.isDark, pulse),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Transform.translate(
                  offset: Offset(0, -30 - 70 * (1 - drop)),
                  child: Opacity(
                    opacity: drop.clamp(0.0, 1.0),
                    child: const Icon(Icons.location_on_rounded, size: 62, color: Color(0xFFE53935)),
                  ),
                ),
                Positioned(
                  top: 106,
                  child: Opacity(
                    opacity: ((drop - .7) / .3).clamp(0.0, 1.0),
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                      decoration: BoxDecoration(color: const Color(0xFFE53935), borderRadius: BorderRadius.circular(16)),
                      child: Text(
                        name,
                        maxLines: 1,
                        style: const TextStyle(
                            fontSize: 16, height: 1.25, fontWeight: FontWeight.w800, color: Colors.white),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _MapPainter extends CustomPainter {
  const _MapPainter(this.dark, this.pulse);

  final bool dark;
  final double pulse;

  @override
  void paint(Canvas canvas, Size size) {
    final (land, park, water, road) = dark
        ? (const Color(0xFF2A3145), const Color(0xFF25453B), const Color(0xFF223F5E), const Color(0xFF4A536E))
        : (const Color(0xFFF1EDE1), const Color(0xFFCBE8C4), const Color(0xFFBFE0F5), Colors.white);
    canvas.drawRect(Offset.zero & size, Paint()..color = land);
    canvas.drawRRect(RRect.fromLTRBR(14, 16, 92, 70, const Radius.circular(12)), Paint()..color = park);
    canvas.drawPath(
      Path()
        ..moveTo(size.width, 96)
        ..quadraticBezierTo(206, 116, 190, size.height)
        ..lineTo(size.width, size.height)
        ..close(),
      Paint()..color = water,
    );
    void way(Offset a, Offset b, double w) => canvas.drawLine(
        a,
        b,
        Paint()
          ..color = road
          ..strokeWidth = w);
    way(const Offset(-10, 96), const Offset(290, 78), 13);
    way(const Offset(110, -10), const Offset(150, 190), 13);
    way(const Offset(-10, 146), const Offset(210, 132), 7);
    way(const Offset(206, -10), const Offset(196, 110), 7);
    way(const Offset(40, 70), const Offset(56, 190), 7);
    final c = size.center(Offset.zero);
    for (final lag in const [0.0, .5]) {
      final r = (pulse + lag) % 1;
      canvas.drawCircle(c, 10 + 48 * r, Paint()..color = const Color(0xFFE53935).withValues(alpha: .28 * (1 - r)));
    }
    canvas.drawCircle(c, 7, Paint()..color = const Color(0xFFE53935).withValues(alpha: .55));
  }

  @override
  bool shouldRepaint(_MapPainter old) => old.dark != dark || old.pulse != pulse;
}

/// 앱 아이콘 — 두께 있는 타일
Widget appIcon(double size) => ClipRRect(
      borderRadius: BorderRadius.circular(size * .23),
      child: Image.asset('assets/icon/app_icon_512.png', width: size, height: size, cacheWidth: 256),
    );

// ── 폰 화면(screenSize 좌표) ─────────────────────────────────────────

Widget _title(String text, {IconData? icon}) => Row(
      children: [
        if (icon != null) ...[Icon(icon, size: 24, color: AppColors.onSurface), const SizedBox(width: 8)],
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 20, height: 1.2, fontWeight: FontWeight.w800, color: AppColors.onSurface),
          ),
        ),
      ],
    );

Widget _page(List<(double, Widget)> items, {int? tab}) => Stack(
      children: [
        for (final (top, child) in items) Positioned(top: top, left: 12, right: 12, child: child),
        if (tab != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: AppPiece(width: 300, layout: 375, child: GuardianBottomNav(currentIndex: tab)),
          ),
      ],
    );

/// 화면 속 자리 — 떠오르는 위젯이 출발하는 곳
abstract class Spot {
  static const code = Offset(150, 128);
  static const orbit = Offset(150, 262);
  static const sos = Offset(150, 452);
  static const settingsButton = Offset(150, 136);
  static const add = Offset(150, 196);
  static const card = Offset(150, 252);
  static const push = Offset(150, 250);
  static const middle = Offset(150, 330);
  static const tabs = Offset(150, 632);
}

/// 안부 홈(보내는 사람)
Widget senderHome({required String title, required String code}) => _page([
      (40, _title(title)),
      (78, AppPiece(child: codePiece(code))),
      (196, AppPiece(child: orbitPiece(turned: true, sent: false))),
      (362, const AppPiece(child: PulseActionButton(isReporting: false, enabled: true, onPressed: _noop))),
      (428, const AppPiece(child: SosActionButton(isSending: false, enabled: true, onPressed: _noop))),
    ]);

/// 설정 — [내 안전 코드 생성]이 맨 위에 있다.
Widget settingsScreen() {
  Widget block(double height) => Container(height: height, decoration: PaperStyle.box(width: 1));
  Widget line(double width) => Align(
        alignment: AlignmentDirectional.centerStart,
        child: Container(
          width: width,
          height: 10,
          decoration: BoxDecoration(
              color: AppColors.textTertiary.withValues(alpha: .22), borderRadius: BorderRadius.circular(5)),
        ),
      );
  return _page([
    (40, _title('settings_title'.tr, icon: Icons.settings_rounded)),
    (100, const AppPiece(child: GsEnableButton())),
    (206, line(90)),
    (228, block(120)),
    (362, block(54)),
    (430, block(104)),
  ], tab: 3);
}

/// 대상자가 없는 홈
Widget emptyHome() => _page([
      (40, Center(child: _title('app_guardian_title'.tr))),
      (92, _title('guardian_no_subjects'.tr)),
      (150, const AppPiece(child: AddSubjectButton(onTap: _noop))),
    ], tab: 0);

/// 대상자가 있는 홈
Widget guardianHome(Widget card) => _page([
      (40, Center(child: _title('app_guardian_title'.tr))),
      (92, _title(NumberText.tr('guardian_checking_subjects', 'count', 1).replaceAll('\n', ' '))),
      (160, AppPiece(height: subjectPieceHeight, child: card)),
    ], tab: 0);

/// 대상자 연결 화면 바탕 — 입력칸은 앞으로 떠올라 있다.
Widget connectScreen() => _page([(40, _title('add_subject_title'.tr))]);

/// 잠금 화면
Widget lockScreen(String time) => DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF5B6DD6), Color(0xFF9A8AE0), Color(0xFFF2B8C6)],
        ),
      ),
      child: Align(
        alignment: const Alignment(0, -.72),
        child: FittedBox(
          child: Text(
            time,
            style: const TextStyle(fontSize: 46, height: 1, fontWeight: FontWeight.w700, color: Colors.white),
          ),
        ),
      ),
    );

/// 앱을 깔기 전의 바탕 화면
Widget launcherScreen() => DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF7FD1C4), Color(0xFFCFEFD9)],
        ),
      ),
      child: Stack(
        children: [
          for (var i = 0; i < 16; i++)
            if (i != 9 && i != 10)
              Positioned(
                left: 28 + (i % 4) * 66,
                top: 110 + (i ~/ 4) * 84,
                child: Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .55), borderRadius: BorderRadius.circular(12)),
                ),
              ),
        ],
      ),
    );

/// [새로운 보호 대상자 추가] 점선 상자
class AddSubjectButtonPiece extends StatelessWidget {
  const AddSubjectButtonPiece({super.key});

  @override
  Widget build(BuildContext context) => const AddSubjectButton(onTap: _noop);
}

/// [도움이 필요해요] 버튼
Widget sosButtonPiece() => const SosActionButton(isSending: false, enabled: true, onPressed: _noop);
