import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:anbucheck/app/core/theme/app_colors.dart';
import 'package:anbucheck/app/modules/onboarding/controllers/onboarding_controller.dart';
import 'package:anbucheck/app/modules/onboarding/views/onboarding_scenes.dart';
import 'package:anbucheck/app/modules/onboarding/views/onboarding_stage.dart';

/// 온보딩 한 단계의 움직이는 소개 — 두께 있는 폰 두 대와 실제 앱 위젯으로 앱이 직접 그린다.
///
/// 이 단계가 보이면([active]) 처음부터 한 번 재생하고 마지막 그림에서 멈춘다. [다시 보기] 아이콘이나 그림을 누르면 처음부터 다시 본다.
/// 동작 줄이기를 켠 사람에게는 마지막 그림만 보여 준다.
class OnboardingShow extends StatefulWidget {
  const OnboardingShow({super.key, required this.visual, required this.active});

  final OnboardingVisual visual;
  final bool active;

  @override
  State<OnboardingShow> createState() => OnboardingShowState();
}

class OnboardingShowState extends State<OnboardingShow> with SingleTickerProviderStateMixin {
  late final double length = OnboardingScene.lengthOf(widget.visual);
  late final _clock = AnimationController(vsync: this, duration: Duration(milliseconds: (length * 1000).round()));
  late final _scene = OnboardingScene(widget.visual, _memo);

  final _made = <String, Widget>{};
  Object? _madeFor;
  bool? _still;

  Widget _memo(String name, Widget Function() make) => _made.putIfAbsent(name, make);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    if (still == _still) return;
    _still = still;
    if (widget.active || still) _start();
  }

  @override
  void didUpdateWidget(OnboardingShow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active == oldWidget.active) return;
    widget.active ? _start() : _clock.stop();
  }

  void _start() => _still! ? _clock.value = 1 : _clock.forward(from: 0);

  /// [t]초의 그림에서 멈춘다(시험·화면 확인용).
  @visibleForTesting
  void showAt(double t) => _clock.value = t / length;

  /// 지금 보고 있는 시각(초).
  @visibleForTesting
  double get position => _clock.value * length;

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 언어·테마·창 크기가 바뀌면 만들어 둔 위젯을 버린다.
    final now = (Get.locale, AppColors.isDark, ScreenUtil().scaleWidth, ScreenUtil().scaleHeight);
    if (now != _madeFor) {
      _made.clear();
      _madeFor = now;
    }
    return Center(
      child: AspectRatio(
        aspectRatio: stageSize.aspectRatio,
        child: Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: _start,
              child: ExcludeSemantics(child: IgnorePointer(child: _stage())),
            ),
            // 동작 줄이기에서는 마지막 그림만 보이므로 다시 볼 것이 없다.
            if (!_still!)
              LayoutBuilder(
                builder: (_, box) => Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    // 원은 그림 크기를 따라 줄고 는다(폰에서 36).
                    child: _ReplayButton(size: (box.maxWidth * .105).clamp(28, 44), onTap: _start),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// 무대 — 정해진 크기로 그려 자리에 맞춰 통째로 줄고 는다.
  Widget _stage() => FittedBox(
        child: MediaQuery(
          // 무대는 통째로 줄고 늘므로 글자 크기 설정과 안전 영역을 따로 더하지 않는다.
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.noScaling,
            padding: EdgeInsets.zero,
            viewPadding: EdgeInsets.zero,
          ),
          child: Directionality(
            textDirection: contentDirection,
            child: Material(
              type: MaterialType.transparency,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: SizedBox.fromSize(
                  size: stageSize,
                  child: AnimatedBuilder(
                    animation: _clock,
                    builder: (_, _) => Stack(
                      clipBehavior: Clip.none,
                      children: _scene.at(_clock.value * length),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

/// 그림 오른쪽 위의 [다시 보기] 아이콘 — 보이는 원은 작아도 누르는 자리는 48×48이다.
/// 무대 색은 라이트·다크가 같으므로 아이콘 색도 고정한다.
class _ReplayButton extends StatelessWidget {
  const _ReplayButton({required this.size, required this.onTap});

  final double size;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'self_care_show_replay'.tr,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: SizedBox.square(
            dimension: 48,
            child: Center(
              child: Container(
                width: size,
                height: size,
                decoration: BoxDecoration(color: Colors.white.withValues(alpha: .85), shape: BoxShape.circle),
                child: Icon(Icons.replay_rounded, size: size * .6, color: const Color(0xFF1A1C1C)),
              ),
            ),
          ),
        ),
      );
}
