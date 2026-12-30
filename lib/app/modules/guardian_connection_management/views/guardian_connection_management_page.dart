import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show FilteringTextInputFormatter, LengthLimitingTextInputFormatter;
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:anbucheck/app/core/widgets/resume_replay_mixin.dart';
import 'package:anbucheck/app/core/theme/app_colors.dart';
import 'package:anbucheck/app/core/theme/app_text_theme.dart';
import 'package:anbucheck/app/core/theme/app_spacing.dart';
import 'package:anbucheck/app/modules/guardian_connection_management/controllers/guardian_connection_management_controller.dart';
import 'package:anbucheck/app/core/utils/back_press_handler.dart';
import 'package:anbucheck/app/core/utils/time_utils.dart';
import 'package:anbucheck/app/core/widgets/self_care_widgets.dart' show SelfCareColors;
import 'package:anbucheck/app/core/widgets/guardian_bottom_nav.dart';
import 'package:anbucheck/app/core/widgets/glass_dialog.dart';
import 'package:anbucheck/app/core/widgets/mini_clock_face.dart';
import 'package:anbucheck/app/core/utils/duo_right_inset.dart';
import 'package:anbucheck/app/modules/safety_home/widgets/day_orbit_widgets.dart' show OneLineText;

/// 보호자 연결 관리 페이지 — 시안 _4 기준
class GuardianConnectionManagementPage
    extends GetWidget<GuardianConnectionManagementController> {
  const GuardianConnectionManagementPage({super.key});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) BackPressHandler.onBackPressed();
      },
      child: Scaffold(
        backgroundColor: GuardianPalette.surface,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          automaticallyImplyLeading: false,
          title: Row(
            children: [
              Icon(Icons.link_rounded, size: 22.w, color: AppColors.onSurface),
              SizedBox(width: 8.w),
              Flexible(
                child: Text(
                  'connection_title'.tr,
                  style: AppTextTheme.headlineSmall(),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
        body: Obx(
          () => Stack(
            children: [
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: AppSpacing.horizontalMargin,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: AppSpacing.lg),

                    // 연결된 대상자 섹션 — iPhone Duo에서는 오른쪽 [+]가 시스템 영역(시간·Wi‑Fi)에
                    // 가려지지 않게 오른쪽 여백을 더한다(알림 페이지의 [?]와 같은 값, 그 외 기기는 0).
                    Padding(
                      padding: EdgeInsets.only(right: duoRightInset(context)),
                      child: Row(
                        children: [
                          Expanded(
                            // 모든 언어가 한 줄에 제목 → "2 / 5" → [+] 순서 — 제목이 길면(러시아어·
                            // 인도네시아어) 줄을 바꾸지 않고 글자만 줄인다. 줄을 바꾸면 숫자만
                            // 아랫줄로 밀려 [+]가 숫자보다 앞에 온 것처럼 보인다.
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: AlignmentDirectional.centerStart,
                              child: RichText(
                                text: TextSpan(
                                  children: [
                                    TextSpan(
                                      text:
                                          '${'connection_connected_subjects'.tr} ',
                                      style: AppTextTheme.headlineSmall(
                                        fw: FontWeight.w600,
                                      ),
                                    ),
                                    TextSpan(
                                      text: 'connection_managed_count_value'
                                          .trParams({
                                            'current':
                                                '${controller.subjects.length}',
                                            'max': '${controller.maxSubjects}',
                                          }),
                                      // 강조색은 바로 옆 [+] 버튼에만 — 숫자도 같은 색이면
                                      // 버튼까지 한 덩어리 글자로 보인다(2026-12-13 사용자 의견).
                                      style: AppTextTheme.headlineSmall(
                                        color: AppColors.textTertiary,
                                        fw: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                                maxLines: 1,
                                softWrap: false,
                              ),
                            ),
                          ),
                          if (controller.canAddMore) ...[
                            SizedBox(width: 8.w),
                            GestureDetector(
                              onTap: controller.goToAddSubject,
                              // 제목 한 줄 높이(headlineSmall: 18.sp × height 1.44)만큼의 칸 안에서 가운데 —
                              // 첫 줄의 세로 가운데에 [+]가 놓인다.
                              child: SizedBox(
                                height: 18.sp * 1.44,
                                child: Center(
                                  child: Icon(
                                    Icons.add_circle_outline_rounded,
                                    size: 26.w,
                                    color: GuardianPalette.accent,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    // 안내 멘트는 2명 이상일 때만 표시 (1명 이하는 순서 변경 의미 없음)
                    if (controller.subjects.length >= 2) ...[
                      SizedBox(height: AppSpacing.sm),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '※',
                            style: AppTextTheme.bodySmall(
                              color: AppColors.textTertiary,
                            ),
                          ),
                          SizedBox(width: 6.w),
                          Expanded(
                            child: Text(
                              'connection_reorder_hint'.tr,
                              style: AppTextTheme.bodySmall(
                                color: AppColors.textTertiary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: AppSpacing.md),
                    ] else
                      SizedBox(height: AppSpacing.lg),

                    // 대상자 리스트 (남은 공간 채움, 내부 스크롤)
                    Expanded(
                      child: Container(
                        // 리스트 영역을 별도 패널로 띄우지 않고 바탕화면과 같은 색으로 둔다
                        // — 카드(surfaceContainerLowest = 흰색)만 떠 보이게 하려는 의도.
                        color: GuardianPalette.surface,
                        child: controller.subjects.isEmpty
                            ? Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.person_off_rounded,
                                      size: 80.w,
                                      color: AppColors.textTertiary.withValues(
                                        alpha: 0.4,
                                      ),
                                    ),
                                    SizedBox(height: AppSpacing.lg),
                                    Text(
                                      'connection_empty'.tr,
                                      style: AppTextTheme.bodyLarge(
                                        color: AppColors.textTertiary,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : _SubjectReorderableList(
                                // Obx가 주황 점 변화를 듣도록 여기서 읽는다
                                selfNeedsAttention: controller.selfNeedsAttention,
                                onEditSelf: controller.openSelfCareEdit,
                                subjects: controller.subjects,
                                onReorder: controller.reorderSubjects,
                                onSave: controller.saveSubjectEdits,
                                onDelete: controller.deleteSubject,
                                onShowLocation: controller.openSavedLocation,
                                onCopyCode: controller.copySubjectCode,
                              ),
                      ),
                    ),

                    SizedBox(height: AppSpacing.md),
                  ],
                ),
              ),
              if (controller.isLoading)
                Container(
                  color: GuardianPalette.surface,
                  child: const Center(
                    child: CircularProgressIndicator(color: Color(0xFF4355B9)),
                  ),
                ),
            ],
          ),
        ),
        bottomNavigationBar: const GuardianBottomNav(currentIndex: 1),
      ),
    );
  }
}

/// 대상자 리스트 스크롤 영역 — ScrollController를 State에 직접 소유한다.
/// (GetX 컨트롤러에 두면 컨트롤러 생명주기가 위젯과 1:1이 아니라서, 라우트
/// 전환 애니메이션 도중 같은 컨트롤러를 공유하는 위젯 인스턴스가 동시에 존재하는
/// 순간 하나의 ScrollController에 ScrollPosition이 2개 붙어 Scrollbar
/// thumbVisibility 어서션이 깨지는 크래시가 있었다. State 소유로 바꾸면 위젯
/// 인스턴스마다 자기 ScrollController를 가지므로 이 충돌이 구조적으로 불가능해진다.)
class _SubjectReorderableList extends StatefulWidget {
  final List<ConnectedSubject> subjects;
  final void Function(int oldIndex, int newIndex) onReorder;
  final Future<void> Function(int index, String newAlias, String newPhone)
  onSave;
  final void Function(int index) onDelete;
  final void Function(int index) onShowLocation;
  final void Function(String code) onCopyCode;
  final bool selfNeedsAttention;
  final VoidCallback onEditSelf;

  const _SubjectReorderableList({
    required this.selfNeedsAttention,
    required this.onEditSelf,
    required this.subjects,
    required this.onReorder,
    required this.onSave,
    required this.onDelete,
    required this.onShowLocation,
    required this.onCopyCode,
  });

  @override
  State<_SubjectReorderableList> createState() =>
      _SubjectReorderableListState();
}

class _SubjectReorderableListState extends State<_SubjectReorderableList> {
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  /// long-press drag 시작 시 카드를 살짝 들어올린 듯한 효과
  /// (스케일 + soft shadow 가 점진적으로 적용)
  Widget _buildDragProxy(Widget child, int index, Animation<double> animation) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final t = Curves.easeInOut.transform(animation.value);
        final scale = 1 + 0.03 * t;
        final elevation = 8 * t;
        return Transform.scale(
          scale: scale,
          child: Material(
            elevation: elevation,
            color: Colors.transparent,
            shadowColor: Colors.black.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(14.r),
            child: child,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // Scrollbar는 MediaQuery.padding(세이프 에리어)만큼 썸을 안쪽으로 민다 — Duo처럼 카메라 쪽에
    // 좌우 인셋이 큰 화면에서는 썸이 카드 한가운데에 세로줄로 떠 버린다. 좌우 인셋을 지워 썸을
    // 리스트 오른쪽 끝(이미 padding.right로 비워 둔 자리)에 붙인다. 폰은 좌우 인셋이 0이라 변화 없음.
    return MediaQuery.removePadding(
      context: context,
      removeLeft: true,
      removeRight: true,
      child: Scrollbar(
        controller: _scrollController,
        thumbVisibility: true,
        child: ReorderableListView.builder(
          scrollController: _scrollController,
          // 우측만 여백 — thumbVisibility 스크롤바가 카드 우측 끝에 겹쳐 그려지는 것을 피한다
          // (Material 스크롤바 두께 8 + 여유 4). 상하·좌측은 0이라 카드가 리스트 영역을
          // 꽉 채우고, 카드 사이 간격은 _SubjectListTile이 각자 bottom 여백으로 갖는다.
          padding: EdgeInsets.only(right: AppSpacing.md),
          itemCount: widget.subjects.length,
          buildDefaultDragHandles: false,
          onReorder: widget.onReorder,
          proxyDecorator: _buildDragProxy,
          autoScrollerVelocityScalar: 4.0,
          itemBuilder: (_, index) {
            final subject = widget.subjects[index];
            return _PopInEntrance(
              // ReorderableListView는 최상위 자식의 key로 항목을 식별한다.
              // code 기준 State라 순서를 바꿔도 연출이 다시 재생되지 않는다.
              key: ValueKey(subject.code),
              index: index,
              child: _SubjectListTile(
                key: ValueKey('tile_${subject.code}'),
                index: index,
                alias: subject.alias,
                phone: subject.phone,
                code: subject.code,
                heartbeatHour: subject.heartbeatHour,
                heartbeatMinute: subject.heartbeatMinute,
                hasDevice: subject.deviceId != null,
                onSave: (newAlias, newPhone) =>
                    widget.onSave(index, newAlias, newPhone),
                onDelete: () => widget.onDelete(index),
                onShowLocation: () => widget.onShowLocation(index),
                onCopyCode: () => widget.onCopyCode(subject.code),
                onEditSelf: subject.isSelf ? widget.onEditSelf : null,
                needsAttention: subject.isSelf && widget.selfNeedsAttention,
                pausedText: subject.pausedText,
              ),
            );
          },
        ),
      ),
    );
  }
}

/// 목록 진입 연출 — 카드가 아래에서 떠오르며 살짝 커지는(pop-in) 슬라이드+스케일+페이드.
/// 위에서부터 시차를 두고 재생한다(알림 목록의 좌·우 지그재그와 구분되는 연출).
/// 시차는 [_maxStaggerIndex]로 제한해 화면 밖 카드 때문에 길어지지 않게 한다.
class _PopInEntrance extends StatefulWidget {
  final int index;
  final Widget child;

  const _PopInEntrance({super.key, required this.index, required this.child});

  @override
  State<_PopInEntrance> createState() => _PopInEntranceState();
}

class _PopInEntranceState extends State<_PopInEntrance>
    with
        SingleTickerProviderStateMixin,
        WidgetsBindingObserver,
        ResumeReplayMixin {
  static const int _maxStaggerIndex = 6;
  static const Duration _stagger = Duration(milliseconds: 110);

  late final AnimationController _ctrl;
  late final Animation<double> _curve;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _curve = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutBack);
    _play();
  }

  Timer? _timer;

  /// 처음부터 재생 — 위에서부터 시차를 두고 시작한다.
  void _play() {
    _timer?.cancel();
    _ctrl.value = 0;
    final i = widget.index > _maxStaggerIndex ? _maxStaggerIndex : widget.index;
    _timer = Timer(_stagger * i, () {
      if (mounted) _ctrl.forward();
    });
  }

  @override
  void replayOnResume() => _play();

  @override
  void dispose() {
    _timer?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // easeOutBack은 1을 넘겨 튀므로 opacity는 0~1로 제한한 별도 곡선을 쓴다.
    final fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    return FadeTransition(
      opacity: fade,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.3),
          end: Offset.zero,
        ).animate(_curve),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.92, end: 1.0).animate(_curve),
          child: widget.child,
        ),
      ),
    );
  }
}

class _SubjectListTile extends StatelessWidget {
  final int index;
  final String alias;
  final String? phone;
  final String code;
  final int heartbeatHour;
  final int heartbeatMinute;
  final bool hasDevice;
  final Future<void> Function(String newAlias, String newPhone) onSave;
  final VoidCallback onDelete;
  final VoidCallback onShowLocation;
  final VoidCallback onCopyCode;

  /// 내 카드면 편집 버튼이 이름·연락처 창 대신 여는 화면
  final VoidCallback? onEditSelf;

  /// 편집 버튼에 주황 점 — 고칠 것이 있다는 표시(이유는 수정 화면에 나온다)
  final bool needsAttention;

  /// 나를 위한 안부를 멈춘 동안 보고 시각 대신 적는 글
  final String? pausedText;

  const _SubjectListTile({
    this.onEditSelf,
    this.needsAttention = false,
    this.pausedText,
    super.key,
    required this.index,
    required this.alias,
    this.phone,
    required this.code,
    required this.heartbeatHour,
    required this.heartbeatMinute,
    required this.hasDevice,
    required this.onSave,
    required this.onDelete,
    required this.onShowLocation,
    required this.onCopyCode,
  });

  String get _timeLabel {
    if (pausedText != null) return pausedText!;
    return 'connection_heartbeat_schedule'.trParams({
      'time': formatTimeOfDay(heartbeatHour, heartbeatMinute),
    });
  }

  void _openEditDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.transparent,
      useSafeArea: false,
      builder: (_) => GlassBackdrop(
        child: _EditSubjectDialog(
          alias: alias,
          phone: phone,
          hasDevice: hasDevice,
          onSave: onSave,
        ),
      ),
    );
  }

  /// 카드 아래 줄의 테두리 아이콘 버튼 — 편집·위치·삭제 순서.
  Widget _action({
    required IconData icon,
    required Color color,
    required VoidCallback onPressed,
  }) {
    return IconButton(
      onPressed: onPressed,
      icon: Icon(icon, size: 18.w, color: color),
      style: IconButton.styleFrom(
        fixedSize: Size(40.w, 40.w),
        minimumSize: Size(40.w, 40.w),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        side: BorderSide(color: color.withValues(alpha: 0.35)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10.r),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = GuardianPalette.accent;
    return Padding(
      padding: EdgeInsets.only(bottom: AppSpacing.md),
      // 카드 전체가 long-press drag 시작 영역 — 아이콘은 탭으로 그대로 동작한다.
      child: ReorderableDelayedDragStartListener(
        index: index,
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          // 종이 디자인(2026-12-12): 채움 없이 보호자 강조색 얇은 테두리만
          decoration: PaperStyle.box(line: accent, radius: 16.r),
          child: Row(
            // 사람 아이콘은 카드 높이의 가운데에.
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // 사람 아이콘 + 그 아래 안전코드 — 카드 높이의 가운데.
              // 폭을 고정해 코드 글자 폭이 달라도 카드마다 별칭 시작선이 같다.
              // 이 영역을 탭하면 안전코드를 복사한다(2026-12-12 사용자 요청). 빈틈도 눌리게 opaque,
              // 길게 눌러 순서를 바꾸는 동작은 그대로다.
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onCopyCode,
                child: SizedBox(
                  width: 76.w,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // 종이 디자인(2026-12-12): 기기가 연결된 대상자는 사람 아이콘 대신
                      // 그 사람의 안부 시각을 가리키는 작은 시계(안부 홈 시계와 같은 문법).
                      // 기기가 없으면 시각도 없으니 사람 아이콘 그대로.
                      if (hasDevice)
                        MiniClockFace(
                          hour: heartbeatHour,
                          minute: heartbeatMinute,
                          size: 48.r,
                          color: accent,
                        )
                      else
                      // 바깥 테두리 — 아이콘과 같은 강조색을 옅게.
                      Container(
                        padding: EdgeInsets.all(2.r),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: accent,
                            width: PaperStyle.line,
                          ),
                        ),
                        child: CircleAvatar(
                          radius: 22.r,
                          backgroundColor: PaperStyle.iconTint(accent),
                          // 사람 아이콘·안전코드는 눈에 띄게 보호자 강조색으로.
                          child: Icon(Icons.person, size: 24.w, color: accent),
                        ),
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        code,
                        // labelSmall(11) 보다 2 크게, 굵게.
                        style: AppTextTheme.labelSmall(
                          color: accent,
                          fw: FontWeight.w700,
                        ).copyWith(fontSize: 13.sp),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      alias,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      // bodyLarge(16) 보다 1 작게.
                      style: AppTextTheme.bodyLarge(
                        fw: FontWeight.w600,
                      ).copyWith(fontSize: 15.sp),
                    ),
                    if (hasDevice) ...[
                      SizedBox(height: 2.h),
                      // 모든 언어가 한 줄 — 칸보다 길면 글자만 줄인다(영어·독일어 등이 두 줄이 되던 것)
                      OneLineText(
                        _timeLabel,
                        // 보고시각 — 왼쪽 시계와 짝을 이루므로 읽히는 톤으로 한 단계 올린다.
                        style: AppTextTheme.bodySmall(
                          color: AppColors.onSurfaceVariant,
                          fw: FontWeight.w600,
                        ),
                      ),
                    ],
                    SizedBox(height: AppSpacing.sm),
                    Row(
                      // 아이콘 버튼은 카드 오른쪽 끝에 붙인다.
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            _action(
                              icon: Icons.edit_rounded,
                              color: accent,
                              onPressed: onEditSelf ?? () => _openEditDialog(context),
                            ),
                            if (needsAttention)
                              PositionedDirectional(
                                end: -4,
                                top: -4,
                                child: IgnorePointer(
                                  child: Container(
                                    width: 13,
                                    height: 13,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: SelfCareColors.orange,
                                      border: Border.all(color: GuardianPalette.surface, width: 2),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        SizedBox(width: AppSpacing.md),
                        _action(
                          icon: Icons.location_on_outlined,
                          color: accent,
                          onPressed: onShowLocation,
                        ),
                        SizedBox(width: AppSpacing.md),
                        _action(
                          icon: Icons.delete_outline_rounded,
                          color: AppColors.error,
                          onPressed: onDelete,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditSubjectDialog extends StatefulWidget {
  final String alias;
  final String? phone;
  final bool hasDevice;
  final Future<void> Function(String newAlias, String newPhone) onSave;

  const _EditSubjectDialog({
    required this.alias,
    this.phone,
    required this.hasDevice,
    required this.onSave,
  });

  @override
  State<_EditSubjectDialog> createState() => _EditSubjectDialogState();
}

class _EditSubjectDialogState extends State<_EditSubjectDialog> {
  late final TextEditingController _aliasController;
  late final TextEditingController _phoneController;

  @override
  void initState() {
    super.initState();
    _aliasController = TextEditingController(text: widget.alias);
    _phoneController = TextEditingController(text: widget.phone ?? '');
  }

  @override
  void dispose() {
    _aliasController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final newAlias = _aliasController.text.trim();
    if (newAlias.isEmpty) {
      if (mounted) Navigator.pop(context);
      return;
    }
    final newPhone = _phoneController.text.trim();
    if (newAlias != widget.alias || newPhone != (widget.phone ?? '')) {
      await widget.onSave(newAlias, newPhone);
    }
    if (mounted) Navigator.pop(context);
  }

  /// "안부 보고시간은 [보호 대상자] 앱에서만 변경 가능합니다" — 라벨만 굵게.
  /// 언어마다 어순이 달라 문장을 조각으로 이어 붙이지 않고, 번역문 안의
  /// `@label` 위치에 라벨을 끼워 넣는다.
  List<TextSpan> _timeChangeNoteSpans(Color color) {
    final parts = 'connection_time_change_note'.tr.split('@label');
    final label = TextSpan(
      text: 'connection_subject_label'.tr,
      style: AppTextTheme.bodySmall(color: color, fw: FontWeight.w700),
    );
    return [
      TextSpan(text: parts.first),
      if (parts.length > 1) ...[label, TextSpan(text: parts.sublist(1).join())],
    ];
  }

  /// 다이얼로그 하단 안내 한 줄 — (i) 아이콘 + 문장.
  Widget _infoRow(Color color, InlineSpan text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 1),
          child: Icon(Icons.info_outline_rounded, size: 14.w, color: color),
        ),
        SizedBox(width: 4.w),
        Expanded(
          child: Text.rich(text, style: AppTextTheme.bodySmall(color: color)),
        ),
      ],
    );
  }

  InputDecoration _fieldDecoration(String hint, bool dark) => InputDecoration(
    hintText: hint,
    hintStyle: AppTextTheme.bodyLarge(
      color: dark ? const Color(0xFF8E9096) : const Color(0xFF9A9CA3),
    ),
    filled: true,
    // 글래스 카드 위에서는 불투명 회색 대신 반투명 면으로 — 뒤 블러가 은은하게 비친다.
    fillColor: dark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.white.withValues(alpha: 0.7),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14.r),
      borderSide: BorderSide.none,
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14.r),
      borderSide: const BorderSide(
        color: AppColors.guardianPrimary,
        width: 1.5,
      ),
    ),
    isDense: true,
    contentPadding: EdgeInsets.symmetric(
      horizontal: AppSpacing.md,
      vertical: AppSpacing.md,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.isDark;
    final textColor = dark ? Colors.white : const Color(0xFF1A1C1C);
    final subColor = dark ? const Color(0xFFB0B3BA) : const Color(0xFF5F6168);
    return GlassDialogCard(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.md,
        ),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => FocusScope.of(context).unfocus(),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 카드의 [편집] 버튼과 같은 연필 아이콘을 제목 앞에(2026-12-12 사용자 요청)
                Row(
                  children: [
                    Icon(
                      Icons.edit_rounded,
                      size: 22.w,
                      color: GuardianPalette.accent,
                    ),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: Text(
                        'connection_edit_title'.tr,
                        style: AppTextTheme.headlineSmall(color: textColor),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: AppSpacing.lg),
                Text(
                  'connection_alias_label'.tr,
                  style: AppTextTheme.labelMedium(color: subColor),
                ),
                SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: _aliasController,
                  // 서버가 20자에서 절단하므로(Push 본문에 실리는 값) 입력도 맞춘다.
                  inputFormatters: [LengthLimitingTextInputFormatter(20)],
                  cursorColor: AppColors.guardianPrimary,
                  decoration: _fieldDecoration(widget.alias, dark),
                  style: AppTextTheme.bodyLarge(color: textColor),
                ),
                SizedBox(height: AppSpacing.md),
                Text(
                  'add_subject_phone_label'.tr,
                  style: AppTextTheme.labelMedium(color: subColor),
                ),
                SizedBox(height: AppSpacing.sm),
                TextField(
                  controller: _phoneController,
                  cursorColor: AppColors.guardianPrimary,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9+\-\s()]')),
                  ],
                  decoration: _fieldDecoration(
                    'add_subject_phone_hint'.tr,
                    dark,
                  ),
                  style: AppTextTheme.bodyLarge(color: textColor),
                ),
                SizedBox(height: AppSpacing.sm),
                // 보고시간 안내 — 연결관리 카드 하단 띠에서 옮겨 왔다(2026-12-08).
                // 기기가 연결된 대상자만(보고시간이 있을 때만) 보인다.
                if (widget.hasDevice) ...[
                  _infoRow(
                    subColor,
                    TextSpan(children: _timeChangeNoteSpans(subColor)),
                  ),
                  SizedBox(height: 4.h),
                ],
                _infoRow(subColor, TextSpan(text: 'add_subject_phone_info'.tr)),
                SizedBox(height: AppSpacing.lg),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      style: TextButton.styleFrom(
                        // 앱 테마가 버튼 최소 크기를 가로 무한대·높이 64로 잡아 두므로(Row 안에서
                        // 무한 폭 예외) 다이얼로그 버튼은 직접 지정한다.
                        minimumSize: Size(0, 48.h),
                        padding: EdgeInsets.symmetric(
                          horizontal: AppSpacing.lg,
                          vertical: AppSpacing.md,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14.r),
                        ),
                      ),
                      child: Text(
                        'common_cancel'.tr,
                        style: AppTextTheme.bodyMedium(color: subColor),
                      ),
                    ),
                    SizedBox(width: AppSpacing.sm),
                    FilledButton(
                      onPressed: _save,
                      style: FilledButton.styleFrom(
                        minimumSize: Size(0, 48.h),
                        backgroundColor: AppColors.guardianPrimary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: EdgeInsets.symmetric(
                          horizontal: AppSpacing.xl,
                          vertical: AppSpacing.md,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14.r),
                        ),
                      ),
                      child: Text(
                        'common_save'.tr,
                        style: AppTextTheme.bodyMedium(
                          color: Colors.white,
                          fw: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
