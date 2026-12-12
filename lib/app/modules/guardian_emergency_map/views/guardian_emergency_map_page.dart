import 'package:anbucheck/app/core/utils/app_nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import 'package:anbucheck/app/core/theme/app_colors.dart';
import 'package:anbucheck/app/core/theme/app_text_theme.dart';
import 'package:anbucheck/app/modules/guardian_emergency_map/controllers/guardian_emergency_map_controller.dart';

class GuardianEmergencyMapPage
    extends GetWidget<GuardianEmergencyMapController> {
  const GuardianEmergencyMapPage({super.key});

  @override
  Widget build(BuildContext context) {
    // 종이 디자인(2026-12-12): 다른 보호자 화면과 같은 종이 바탕 + 투명 앱바(채운 색 띠 없음).
    return Scaffold(
      backgroundColor: GuardianPalette.surface,
      appBar: AppBar(
        title: Text(
          controller.isSaved.value
              ? 'saved_location_map_title'.tr
              : controller.isShare.value
              ? 'location_share_map_title'.tr
              : 'emergency_map_title'.tr,
        ),
        titleTextStyle: AppTextTheme.headlineSmall(),
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        foregroundColor: AppColors.onSurface,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_rounded, size: 20.w),
          onPressed: () => AppNav.back(),
        ),
      ),
      body: SafeArea(
        child: Obx(() {
          if (!controller.hasLocation) {
            return Center(
              child: Text(
                'emergency_map_no_location'.tr,
                style: AppTextTheme.bodyLarge(color: AppColors.textSecondary),
              ),
            );
          }
          final position = controller.latLng!;
          // 지도도 종이 위에 놓인 둥근 카드처럼 — 바탕 여백 + 모서리 둥글게 + 테두리.
          final line = _lineColor(controller);
          return Column(
            children: [
              Expanded(
                child: Container(
                  margin: EdgeInsets.fromLTRB(20.w, 4.h, 20.w, 0),
                  decoration: PaperStyle.box(
                    line: line,
                    // 긴급 위치만 굵은 선(안부 홈 「도움이 필요해요」와 같은 1.2).
                    width: controller.isShare.value || controller.isSaved.value
                        ? PaperStyle.line
                        : PaperStyle.lineStrong,
                    radius: 20.r,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20.r),
                    child: _ResumeSafeMap(
                  controller: controller,
                  position: position,
                  title: controller.displayName.isEmpty
                      ? 'emergency_map_subject_label'.tr
                      : controller.displayName,
                  snippet: _formatCapturedAt(controller.capturedAt.value),
                    ),
                  ),
                ),
              ),
              _BottomInfoCard(controller: controller, line: line),
            ],
          );
        }),
      ),
    );
  }

  /// 테두리 색 — 긴급 위치는 빨강(안부 홈 「도움이 필요해요」와 같은 색), 공유·저장 위치는 보호자 강조색.
  static Color _lineColor(GuardianEmergencyMapController c) {
    if (c.isShare.value || c.isSaved.value) return GuardianPalette.accent;
    return AppColors.isDark ? const Color(0xFFFF7A8F) : const Color(0xFFB0213A);
  }

  static String _formatCapturedAt(DateTime? dt) {
    if (dt == null) return '';
    final local = dt.toLocal();
    final h = local.hour.toString().padLeft(2, '0');
    final m = local.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}

class _BottomInfoCard extends StatelessWidget {
  final GuardianEmergencyMapController controller;
  final Color line;
  const _BottomInfoCard({required this.controller, required this.line});

  @override
  Widget build(BuildContext context) {
    // 종이 디자인: 채운 하단 판 대신 지도 카드와 같은 폭의 테두리 카드(채움 없음).
    return Container(
      width: double.infinity,
      margin: EdgeInsets.fromLTRB(20.w, 12.h, 20.w, 16.h),
      padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 16.h),
      decoration: PaperStyle.box(radius: 20.r),
      child: Obx(() {
        final name = controller.displayName;
        final acc = controller.accuracy.value;
        final captured = controller.capturedAt.value;
        final saved = controller.savedHere.value;
        // 이 위치 저장 — 마지막 정보 줄(정확도, 없으면 수집 시각)의 오른쪽 끝에 둔다.
        // 대상자별 마지막 1건, 연결관리 카드의 위치 아이콘에서 다시 본다.
        final Widget? saveButton = controller.canSave
            ? TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.guardianPrimary,
                  disabledForegroundColor: AppColors.textSecondary,
                  // 테마 기본 크기(가로 무한·높이 64)를 쓰면 줄 안에 못 들어간다.
                  minimumSize: Size(0, 36.h),
                  padding: EdgeInsets.symmetric(horizontal: 8.w),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.compact,
                ),
                onPressed: saved ? null : controller.saveLocation,
                icon: Icon(
                  saved
                      ? Icons.bookmark_added_rounded
                      : Icons.bookmark_add_outlined,
                  size: 18.w,
                ),
                label: Text(
                  saved
                      ? 'saved_location_saved_state'.tr
                      : 'saved_location_save_button'.tr,
                  style: AppTextTheme.bodyMedium(fw: FontWeight.w600),
                ),
              )
            : null;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _infoRow(
              label: 'emergency_map_subject_label'.tr,
              value: name.isEmpty ? '—' : name,
            ),
            SizedBox(height: 6.h),
            _infoRow(
              label: 'emergency_map_captured_at_label'.tr,
              value: _formatCaptured(captured),
              trailing: acc == null ? saveButton : null,
            ),
            if (acc != null) ...[
              SizedBox(height: 6.h),
              _infoRow(
                label: 'emergency_map_accuracy_label'.tr,
                value: '±${acc.toStringAsFixed(0)}m',
                trailing: saveButton,
              ),
            ],
            SizedBox(height: 16.h),
            SizedBox(
              width: double.infinity,
              // 주 동작 — 채움 없이 지도 카드와 같은 색의 굵은 테두리(안부 홈 주 버튼 문법).
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.onSurface,
                  padding: EdgeInsets.symmetric(vertical: 14.h),
                  shape: PaperStyle.buttonShape(line, width: PaperStyle.lineStrong, radius: 16.r),
                  side: BorderSide(color: line, width: PaperStyle.lineStrong),
                ),
                onPressed: controller.openExternalMap,
                icon: Icon(Icons.map_outlined, color: line),
                label: Text('emergency_map_open_external'.tr,
                    style: AppTextTheme.bodyMedium(fw: FontWeight.w700)),
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _infoRow({
    required String label,
    required String value,
    Widget? trailing,
  }) {
    return Row(
      crossAxisAlignment: trailing == null
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: 80.w,
          child: Text(
            label,
            style: AppTextTheme.bodyMedium(color: AppColors.textSecondary),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: AppTextTheme.bodyMedium(
              color: AppColors.textPrimary,
              fw: FontWeight.w600,
            ),
          ),
        ),
        if (trailing != null) trailing,
      ],
    );
  }

  String _formatCaptured(DateTime? dt) {
    if (dt == null) return '—';
    final local = dt.toLocal();
    final y = local.year.toString();
    final mo = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    final h = local.hour.toString().padLeft(2, '0');
    final mi = local.minute.toString().padLeft(2, '0');
    return '$y-$mo-$d $h:$mi';
  }
}

/// 외부 지도 앱 등으로 갔다 돌아오면(앱 resume) GoogleMap의 플랫폼 뷰가 타일을 그리지 못하고 빈 회색으로
/// 남는 경우가 있다(안드로이드 폴드 에뮬레이터 실측: 구글 로고만 보이고 지도·마커 없음).
/// resume 때마다 키를 바꿔 지도를 새로 만든다 — 위치·마커는 컨트롤러 값에서 다시 그려진다.
class _ResumeSafeMap extends StatefulWidget {
  const _ResumeSafeMap({
    required this.controller,
    required this.position,
    required this.title,
    required this.snippet,
  });

  final GuardianEmergencyMapController controller;
  final LatLng position;
  final String title;
  final String snippet;

  @override
  State<_ResumeSafeMap> createState() => _ResumeSafeMapState();
}

class _ResumeSafeMapState extends State<_ResumeSafeMap>
    with WidgetsBindingObserver {
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      setState(() => _generation++);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GoogleMap(
      key: ValueKey(_generation),
      initialCameraPosition: CameraPosition(target: widget.position, zoom: 16),
      markers: {
        Marker(
          markerId: const MarkerId('emergency_subject'),
          position: widget.position,
          infoWindow: InfoWindow(title: widget.title, snippet: widget.snippet),
        ),
      },
      onMapCreated: widget.controller.onMapCreated,
      myLocationButtonEnabled: false,
      zoomControlsEnabled: false,
    );
  }
}
