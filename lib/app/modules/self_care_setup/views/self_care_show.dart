import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:video_player/video_player.dart';
import 'package:anbucheck/app/core/theme/app_colors.dart';
import 'package:anbucheck/app/core/theme/app_spacing.dart';
import 'package:anbucheck/app/core/theme/app_text_theme.dart';
import 'package:anbucheck/app/core/widgets/marked_text.dart';
import 'package:anbucheck/app/core/widgets/self_care_widgets.dart';
import 'package:anbucheck/app/modules/self_care_setup/views/self_care_show_film.dart';
import 'package:anbucheck/app/modules/self_care_setup/views/self_care_show_painter.dart';

/// 움직이는 소개 — "나를 위한 안부"가 어떻게 동작하는지 짧은 3D 영상으로 보여 준다.
///
/// 글자는 영상에 없고 앱이 그 위에 쓴다([SelfCareShowFilm]). 영상을 열지 못하는 기기에서는 앱이 직접 그리는
/// 그림([SelfCareShowPainter])이 같은 시간표로 대신 나온다.
///
/// 저절로 재생되고, 그림을 누르면 멈추거나 이어진다. 위쪽 막대를 누르면 그 장면으로 간다.
/// [다음]은 다 보지 않아도 누를 수 있다. 다른 앱으로 나가면 멈춘다.
class SelfCareShow extends StatefulWidget {
  const SelfCareShow({super.key, required this.onBack, required this.onLeave, required this.onNext});

  final VoidCallback onBack;
  final VoidCallback onLeave;
  final VoidCallback onNext;

  @override
  State<SelfCareShow> createState() => _SelfCareShowState();
}

class _SelfCareShowState extends State<SelfCareShow> with TickerProviderStateMixin {
  static final _total = SelfCareShowPainter.total;

  final _time = ValueNotifier<double>(0);
  late final Ticker _ticker = createTicker(_onTick);
  late final _flash = AnimationController(vsync: this, duration: const Duration(milliseconds: 650), value: 1);
  late final AppLifecycleListener _lifecycle;

  bool _playing = false;
  Duration _last = Duration.zero;
  bool _started = false;

  SelfCareShowFilm? _film;

  /// 영상을 여는 중 — 그동안은 바탕만 보이고 시간도 가지 않는다.
  bool _opening = true;

  /// 영상의 현재 위치를 다시 묻는 때
  Duration _nextSync = Duration.zero;

  /// 자리를 옮긴 횟수와, 지금 옮기는 중인지
  int _seeks = 0;
  bool _seeking = false;

  /// 재생을 시켰지만 영상이 아직 움직이지 않았다 — 그동안 시계를 붙잡아 글자가 먼저 가지 않게 한다.
  bool _starting = false;

  bool get _ended => _time.value >= _total;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onHide: _pause);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _open();
  }

  Future<void> _open() async {
    final film = await SelfCareShowFilm.open();
    if (!mounted) return film?.dispose();
    setState(() {
      _film = film;
      _opening = false;
    });
    // 동작 줄이기를 켠 사람에게는 저절로 움직이지 않는다 — 장면마다 다 그려진 그림을 막대로 넘겨 본다.
    if (MediaQuery.disableAnimationsOf(context)) {
      _seek(_stillAt(0));
    } else if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.hidden &&
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.paused) {
      _play();
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _flash.dispose();
    _ticker.dispose();
    _time.dispose();
    _film?.dispose();
    super.dispose();
  }

  /// 장면이 거의 끝난 때 — 그림과 글이 모두 나와 있다.
  double _stillAt(int scene) => SelfCareShowPainter.starts[scene] + SelfCareShowPainter.scenes[scene].length - .4;

  void _onTick(Duration now) {
    // 화면이 잠깐 멈춰도 그림이 건너뛰지 않게 한 번에 0.1초까지만 나아간다.
    final step = ((now - _last).inMicroseconds / 1e6).clamp(0.0, .1);
    _last = now;
    if (!_starting) _time.value = (_time.value + step).clamp(0.0, _total);
    if (_ended) return _pause();
    if (_film != null && now >= _nextSync) {
      _nextSync = now + Duration(milliseconds: _starting ? 30 : 120);
      _follow();
    }
  }

  /// 시계를 영상에 맞춘다 — 영상이 늦게 시작하거나 잠깐 멈춰도 글자가 앞서 나가지 않게. 조금 어긋난 것은 나눠서 고친다.
  Future<void> _follow({bool exact = false}) async {
    final film = _film, seeks = _seeks;
    if (film == null || _seeking) return;
    final asked = _time.value;
    final position = await film.video.position;
    if (!mounted || position == null || seeks != _seeks) return;
    final at = position.inMicroseconds / 1e6;
    if (exact) {
      if (!_playing) _time.value = at.clamp(0.0, _total);
      return;
    }
    if (!_playing) return;
    if (_starting) {
      if (at <= asked + .005 && asked - at < .2) return;
      _starting = false;
    }
    // 묻고 답을 받는 사이에도 시계는 갔다 — 물었을 때와 비교한다.
    final gap = at - asked;
    _time.value = (_time.value + (gap.abs() > .12 ? gap : gap * .4)).clamp(0.0, _total);
  }

  Future<void> _seek(double at) async {
    _time.value = at;
    final film = _film;
    if (film == null) return;
    final mine = ++_seeks;
    _seeking = _starting = true;
    await film.video.seekTo(Duration(microseconds: (at * 1e6).round()));
    // 옮기는 동안의 옛 위치가 시계를 되돌리지 않게, 다 옮긴 뒤부터 다시 맞춘다.
    if (mine != _seeks) return;
    _seeking = false;
    _nextSync = Duration.zero;
  }

  void _play() {
    if (_ticker.isActive || _opening) return;
    _last = _nextSync = Duration.zero;
    _ticker.start();
    _starting = _film != null;
    _film?.video.play();
    setState(() => _playing = true);
  }

  void _pause() {
    if (!_ticker.isActive) return;
    _ticker.stop();
    setState(() => _playing = false);
    final film = _film;
    // 멈춘 화면과 글자가 꼭 맞게 한다. 다 본 뒤에는 끝난 시각을 그대로 둔다.
    if (film != null) film.video.pause().then((_) => _ended ? null : _follow(exact: true));
  }

  void _replay() {
    _seek(0);
    _play();
  }

  void _toggle() {
    if (_ended) return _replay();
    _playing ? _pause() : _play();
    _flash.forward(from: 0);
  }

  void _goTo(int scene) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _pause();
      setState(() {});
      _seek(_stillAt(scene));
    } else {
      _seek(SelfCareShowPainter.starts[scene] + .01);
      _play();
    }
  }

  @override
  Widget build(BuildContext context) => SelfCareScaffold.fixed(
        title: 'self_care_title'.tr,
        onBack: widget.onBack,
        onLeave: widget.onLeave,
        footer: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _controls(),
            SizedBox(height: 8.h),
            SelfCareStepButton(label: 'common_next'.tr, step: 1, enabled: true, onPressed: widget.onNext),
          ],
        ),
        child: Column(
          children: [
            _bars(),
            SizedBox(height: 6.h),
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: SelfCareShowPainter.width / SelfCareShowPainter.height,
                  child: _stage(),
                ),
              ),
            ),
            SizedBox(height: 8.h),
          ],
        ),
      );

  Widget _bars() => ValueListenableBuilder<double>(
        valueListenable: _time,
        builder: (_, t, _) => Row(
          children: [
            for (final (i, scene) in SelfCareShowPainter.scenes.indexed)
              Expanded(
                child: Semantics(
                  button: true,
                  label: '${i + 1} / ${SelfCareShowPainter.scenes.length}',
                  excludeSemantics: true,
                  onTap: () => _goTo(i),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _goTo(i),
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 3.w, vertical: 12.h),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: SizedBox(
                          height: 8,
                          child: LinearProgressIndicator(
                            value: ((t - SelfCareShowPainter.starts[i]) / scene.length).clamp(0.0, 1.0),
                            color: GuardianPalette.accent,
                            backgroundColor: AppColors.isDark ? const Color(0xFF3A3A3A) : const Color(0xFFDDD6BD),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );

  Widget _stage() => LayoutBuilder(builder: (context, box) {
        final scale = box.maxWidth / SelfCareShowPainter.width;
        return GestureDetector(
          onTap: _toggle,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(26 * scale),
            child: Stack(
              fit: StackFit.expand,
              children: [
                ExcludeSemantics(child: _picture(context)),
                if (!_opening) Positioned(
                  left: 14 * scale,
                  right: 14 * scale,
                  top: 26 * scale,
                  child: ValueListenableBuilder<double>(
                    valueListenable: _time,
                    builder: (_, t, _) => _caption(t, scale),
                  ),
                ),
                Center(child: _flashIcon(scale)),
              ],
            ),
          ),
        );
      });

  Widget _picture(BuildContext context) {
    final font = Theme.of(context).textTheme.bodyMedium?.fontFamily;
    final film = _film;
    // 영상 첫 장면의 하늘과 풀밭 색
    if (_opening) {
      return const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF9CD4EB), Color(0xFFE9E6CB), Color(0xFF94D18D)],
            stops: [0, .62, .8],
          ),
        ),
      );
    }
    if (film == null) return RepaintBoundary(child: CustomPaint(painter: SelfCareShowPainter(_time, fontFamily: font)));
    return Stack(
      fit: StackFit.expand,
      children: [
        VideoPlayer(film.video),
        RepaintBoundary(child: CustomPaint(painter: SelfCareShowTextPainter(_time, film.tracks, fontFamily: font))),
      ],
    );
  }

  /// 그림 위쪽의 글. 첫 부분을 먼저 읽게 하고 둘째 부분(뜻)은 잠시 뒤에 나온다.
  Widget _caption(double t, double scale) {
    final index = SelfCareShowPainter.sceneAt(t);
    final scene = SelfCareShowPainter.scenes[index];
    final at = t - SelfCareShowPainter.starts[index];
    final last = index == SelfCareShowPainter.scenes.length - 1;
    final leave = last ? 1.0 : 1 - ((at - scene.length + .18) / .18).clamp(0.0, 1.0);
    Widget part(String key, double from) {
      final q = Curves.easeOutCubic.transform(((at - from) / .35).clamp(0.0, 1.0));
      return Opacity(
        opacity: q * leave,
        child: Transform.translate(
          offset: Offset(0, 8 * (1 - q) * scale),
          child: MarkedText(
            key,
            textAlign: TextAlign.center,
            style: TextStyle(
              // 그림은 낮과 밤 화면에서 모두 같은 색이라 글도 늘 진한 색이다.
              color: const Color(0xFF1A1C1C),
              fontSize: 24 * scale,
              height: 1.38,
              fontWeight: FontWeight.w800,
              // 태국어는 글자 사이를 좁히면 폭이 잘못 재져 마지막 낱말이 다음 줄로 넘어간다.
              letterSpacing: Get.locale?.languageCode == 'th' ? 0 : -.4 * scale,
            ),
            boldStyle: const TextStyle(color: Color(0xFF00685E)),
          ),
        ),
      );
    }

    // 글자를 크게 쓰는 사람에게는 조금만 키우고, 그래도 넘치면 자리에 맞춰 줄인다(아래 그림을 가리지 않게).
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: (scene.second == null ? 46 : 118) * scale),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.topCenter,
          // 줄은 번역이 정한 자리(줄바꿈 표시)에서만 바뀐다 — 폭에 맞춰 바꾸면 낱말 중간에서 끊긴다.
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              part(scene.first, .05),
              if (scene.second != null) part(scene.second!, .6),
            ],
          ),
        ),
      ),
    );
  }

  /// 그림을 눌렀을 때 잠깐 번쩍이는 재생·멈춤 표시
  Widget _flashIcon(double scale) => IgnorePointer(
        child: AnimatedBuilder(
          animation: _flash,
          builder: (_, _) => Opacity(
            opacity: .9 * (1 - Curves.easeIn.transform(_flash.value)),
            child: Transform.scale(
              scale: .85 + .4 * _flash.value,
              child: Container(
                width: 84 * scale,
                height: 84 * scale,
                decoration: const BoxDecoration(color: Color(0xD9161F5C), shape: BoxShape.circle),
                child: Icon(
                  _playing ? Icons.play_arrow_rounded : Icons.pause_rounded,
                  color: Colors.white,
                  size: 46 * scale,
                ),
              ),
            ),
          ),
        ),
      );

  /// [다시 보기]·[멈추기/재생] — 다 보고 나면 [다시 보기]만 남는다.
  Widget _controls() => Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(child: _ControlButton(icon: Icons.replay_rounded, label: 'self_care_show_replay'.tr, onTap: _replay)),
          if (!_ended) ...[
            SizedBox(width: 10.w),
            Flexible(
              child: _ControlButton(
                icon: _playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                label: (_playing ? 'self_care_show_pause' : 'self_care_show_play').tr,
                onTap: _toggle,
              ),
            ),
          ],
        ],
      );
}

class _ControlButton extends StatelessWidget {
  const _ControlButton({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = GuardianPalette.accent;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: 162.w),
      child: SizedBox(
        width: double.infinity,
        height: 48,
        child: OutlinedButton(
          onPressed: onTap,
          style: OutlinedButton.styleFrom(
            foregroundColor: color,
            side: BorderSide(color: color, width: 1.3),
            shape: const StadiumBorder(),
            padding: EdgeInsets.symmetric(horizontal: AppSpacing.md),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 21),
                const SizedBox(width: 6),
                Text(label, style: AppTextTheme.bodyMedium(color: color, fw: FontWeight.w700)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
