import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:anbucheck/app/core/utils/time_utils.dart';
import 'package:anbucheck/app/core/widgets/guardian_bottom_nav.dart';
import 'package:anbucheck/app/modules/onboarding/controllers/onboarding_controller.dart';
import 'package:anbucheck/app/modules/onboarding/views/onboarding_mockups.dart';
import 'package:anbucheck/app/modules/onboarding/views/onboarding_screens.dart';
import 'package:anbucheck/app/modules/onboarding/views/onboarding_stage.dart';

/// 온보딩 소개의 장면들. 규칙:
/// · 왼쪽 청록 폰이 안부를 보내는 사람, 오른쪽 남색 폰이 받는 사람이다.
/// · 손가락은 사람이 눌러야 할 때만 나온다 — 없으면 앱이 알아서 하는 일이다.
/// · 한 번에 위젯 하나만 크게 띄운다.
/// · 마지막 순간의 그림만 봐도 뜻을 알 수 있어야 한다(다 본 뒤와 '동작 줄이기'에서 그 그림이 남는다).
class OnboardingScene {
  OnboardingScene(this.visual, this.memo);

  final OnboardingVisual visual;

  /// 한 번 만든 위젯을 다시 쓴다 — 프레임마다 새로 만들면 폰 화면 전체가 다시 그려진다.
  final Widget Function(String name, Widget Function() make) memo;

  static double lengthOf(OnboardingVisual visual) => switch (visual) {
        OnboardingVisual.daily => 9.2,
        OnboardingVisual.install => 9.4,
        OnboardingVisual.connect => 10,
        OnboardingVisual.missed => 11,
        OnboardingVisual.sos || OnboardingVisual.sosMine => 10,
        OnboardingVisual.mine => 8.8,
        OnboardingVisual.shareCode => 5.6,
        OnboardingVisual.familyToo => 6.4,
      };

  double get length => lengthOf(visual);

  List<Widget> at(double t) => switch (visual) {
        OnboardingVisual.daily => _daily(t),
        OnboardingVisual.install => _install(t),
        OnboardingVisual.connect => _connect(t),
        OnboardingVisual.missed => _missed(t),
        OnboardingVisual.sos || OnboardingVisual.sosMine => _sos(t),
        OnboardingVisual.mine => _mine(t),
        OnboardingVisual.shareCode => _shareCode(t),
        OnboardingVisual.familyToo => _familyToo(t),
      };

  // ── 구도 ──

  /// 두 폰이 나란히
  static const _left = Pose(-80, 6, scale: .92, rx: -.06, ry: .42);
  static const _right = Pose(80, 6, scale: .92, rx: -.06, ry: -.42);

  /// 한 대가 앞으로, 다른 한 대는 뒤로
  static const _leftNear = Pose(-52, 10, scale: 1.04, rx: -.05, ry: .3);
  static const _rightFar = Pose(116, -4, scale: .7, rx: -.06, ry: -.5);
  static const _rightNear = Pose(52, 10, scale: 1.04, rx: -.05, ry: -.3);
  static const _leftFar = Pose(-116, -4, scale: .7, rx: -.06, ry: .5);

  /// [focus] -1이면 왼쪽 폰이, 1이면 오른쪽 폰이 앞으로 나온 구도
  (Pose, Pose) _camera(double t, double focus) {
    final sway = math.sin(t * .9) * .035;
    final p = focus.abs();
    final (l, r) = focus < 0
        ? (Pose.lerp(_left, _leftNear, p), Pose.lerp(_right, _rightFar, p))
        : (Pose.lerp(_left, _leftFar, p), Pose.lerp(_right, _rightNear, p));
    Pose turn(Pose a) => Pose(a.x, a.y, scale: a.scale, rx: a.rx, ry: a.ry + sway, rz: a.rz);
    return (turn(l), turn(r));
  }

  /// 보내는 사람이 "나"인 장면(기존 대상자용)에서는 이름표가 바뀐다.
  bool get _senderIsMe => switch (visual) {
        OnboardingVisual.shareCode || OnboardingVisual.sosMine || OnboardingVisual.familyToo => true,
        _ => false,
      };

  List<Widget> _phones(
    Pose left,
    Pose right, {
    required Widget leftScreen,
    required Widget rightScreen,
    double leftDim = 0,
    double rightDim = 0,
  }) {
    final one = [
      StageShadow(key: const ValueKey('shadowL'), pose: left),
      StagePhone(key: const ValueKey('phoneL'), role: PhoneRole.sender, pose: left, screen: leftScreen, dim: leftDim),
    ];
    final two = [
      StageShadow(key: const ValueKey('shadowR'), pose: right),
      StagePhone(key: const ValueKey('phoneR'), role: PhoneRole.receiver, pose: right, screen: rightScreen, dim: rightDim),
    ];
    return left.scale < right.scale ? [...one, ...two] : [...two, ...one];
  }

  /// 이름표는 떠오른 위젯보다 앞에 둔다 — 누구 폰인지 늘 보이게.
  List<Widget> _tags(Pose left, Pose right) {
    final (sender, receiver) = _senderIsMe
        ? ('onboarding_phone_mine', 'onboarding_phone_family')
        : ('onboarding_phone_family', 'onboarding_phone_mine');
    // 뒤로 물러난 폰의 이름표는 흐리게 — 지금 누구 폰 이야기인지 드러난다.
    double shade(Pose a) => ((a.scale - .7) / .22).clamp(0.0, 1.0) * .3 + .7;
    return [
      StageTag(key: const ValueKey('tagL'), role: PhoneRole.sender, pose: left, text: sender.tr, opacity: shade(left)),
      StageTag(key: const ValueKey('tagR'), role: PhoneRole.receiver, pose: right, text: receiver.tr, opacity: shade(right)),
    ];
  }

  // ── 부품 다루기 ──

  Widget _screen(String name, Widget Function() make) => memo(name, () => RepaintBoundary(child: make()));

  Widget _piece(String name, Widget Function() make, {double width = 268, double? height}) =>
      memo('piece_$name', () => RepaintBoundary(child: AppPiece(width: width, height: height, child: make())));

  /// 떠올랐다가([up]) 제자리로 돌아가는([down]) 정도
  double _rise(double t, double up, [double? down]) =>
      k(t, up, .8, Curves.easeOutBack).clamp(0.0, 1.08) * (1 - (down == null ? 0 : k(t, down, .6)));

  /// 떠 있는 동안의 느린 흔들림
  double _float(double t) => math.sin(t * 1.5) * .07;

  /// [when]에 누르는 손가락의 눌림 정도
  double _press(double t, double when) => k(t, when - .16, .16) * (1 - k(t, when + .1, .2));

  Widget _finger(double t, {required double from, required double tap, required Offset at, double? until, String key = 'finger'}) =>
      StageFinger(
        key: ValueKey(key),
        at: at,
        show: k(t, from, .45, Curves.easeOutCubic) * (1 - (until == null ? 0 : k(t, until, .3))),
        press: _press(t, tap),
        ripple: k(t, tap, .7, Curves.easeOut),
      );

  /// [when]에 [first]가 뒤집히며 [second]로 바뀐다.
  List<Widget> _flip(double t, double when, Widget Function(double flip) first, Widget Function(double flip) second) {
    final p = k(t, when, .7);
    return [if (p < .5) first(p * math.pi) else second((p - 1) * math.pi)];
  }

  static const _heartRise = 74.0;

  /// 위젯 안의 자리 — 아랍어에서는 위젯 안쪽이 좌우로 뒤집히므로 손가락도 따라간다.
  static Offset _inside(double x, double y) => Offset(contentDirection == TextDirection.rtl ? -x : x, y);

  // ── 1. 매일 오는 안부 ──

  List<Widget> _daily(double t) {
    const sentAt = 3.5;
    final focus = -k(t, .3, .9) * (1 - k(t, 3.6, .9)) + k(t, 6.4, .9) * .55;
    final (l, r) = _camera(t, focus);
    final turned = t >= 1.5, sent = t >= sentAt;
    final knock = math.sin((t - 5) * 40) * .03 * (1 - k(t, 5, .6)) * (t >= 5 ? 1 : 0);
    final pushed = _rise(t, 5, 6.7);
    return [
      StageBackdrop(hour: mix(14, 18.4, k(t, 1.5, 1.8, Curves.easeInOut))),
      ..._phones(
        l,
        r.shifted(dz: knock),
        leftScreen: _screen('senderHome', () => senderHome(title: 'gs_safety_code_title'.tr, code: familyCode)),
        rightScreen: t < 6.6
            ? _screen('lock18', () => lockScreen(formatTimeOfDay(18, 0)))
            : _screen('homeOk', () => guardianHome(subjectPiece('normal'))),
      ),
      StagePop(
        key: const ValueKey('orbit'),
        p: _rise(t, .7, 4.1),
        phone: l,
        spot: Spot.orbit,
        to: const Offset(0, -28),
        tilt: _float(t),
        // 시곗바늘은 위젯이 스스로 돌린다 — 시각이 바뀌는 순간에만 다시 만든다.
        child: AppPiece(width: 268, child: orbitPiece(turned: turned, sent: sent)),
      ),
      StageFlight(
        key: const ValueKey('heart'),
        from: Offset.lerp(const Offset(-84, -52), l.point(Offset.zero), k(t, 4.1, .5))!,
        to: r.point(const Offset(0, -20)),
        p: k(t, sentAt, 1.6, Curves.easeInOut),
        rise: _heartRise,
        size: 52,
      ),
      StagePop(
        key: const ValueKey('push'),
        p: pushed,
        phone: r,
        spot: Spot.push,
        to: const Offset(0, -34),
        tilt: _float(t),
        plate: false,
        child: _piece('pushOk', okPush, width: 296),
      ),
      StagePop(
        key: const ValueKey('card'),
        p: _rise(t, 7.1),
        phone: r,
        spot: Spot.card,
        to: const Offset(0, -34),
        tilt: _float(t),
        child: _piece('cardOk', () => subjectPiece('normal'), height: subjectPieceHeight),
      ),
      StageHeart(
        key: const ValueKey('heartEnd'),
        at: Offset(-124, -142 + math.sin(t * 2) * 3),
        size: 46 * k(t, 7.9, .6, Curves.easeOutBack),
        turn: math.sin(t * 1.6) * .45,
      ),
      ..._tags(l, r),
    ];
  }

  // ── 2. 가족 폰에 설치하고 코드 만들기 ──

  List<Widget> _install(double t) {
    final focus = -k(t, .2, .7) * (1 - k(t, 6.9, .9));
    final (l, r) = _camera(t, focus);
    final icon = k(t, .4, .8, Curves.bounceOut);
    final opened = t >= 1.55;
    final settings = t >= 2.75;
    final button = _rise(t, 3.1);
    final bubble = k(t, 6.7, .9);
    const at = Offset(0, -28);
    final share = _inside(108, -60);
    return [
      const StageBackdrop(hour: 11),
      ..._phones(
        l,
        r,
        leftScreen: !opened
            ? _screen('launcher', launcherScreen)
            : !settings
                ? _screen('emptyHome', emptyHome)
                : t < 4.85
                    ? _screen('settings', settingsScreen)
                    : _screen('senderHome', () => senderHome(title: 'gs_safety_code_title'.tr, code: familyCode)),
        rightScreen: _screen('lock11', () => lockScreen(formatTimeOfDay(11, 0))),
      ),
      if (t < 1.75)
        StagePop(
          key: const ValueKey('icon'),
          p: 1,
          phone: l,
          spot: Spot.middle,
          to: Offset.lerp(const Offset(-52, -190), const Offset(-52, -8), icon)!,
          tilt: math.sin(t * 5) * .4 * (1 - icon),
          scale: 1 + 1.1 * k(t, 1.4, .35),
          plate: false,
          child: Opacity(opacity: 1 - k(t, 1.5, .25), child: memo('icon', () => appIcon(84))),
        ),
      // 아래 탭 막대가 떠올라 [설정]을 누른다.
      StagePop(
        key: const ValueKey('tabs'),
        p: t < 1.6 ? 0 : _rise(t, 1.6, 2.75),
        phone: l,
        spot: Spot.tabs,
        to: const Offset(0, 40),
        tilt: _float(t),
        child: _piece('tabs${settings ? 3 : 0}', () => GuardianBottomNav(currentIndex: settings ? 3 : 0)),
      ),
      _finger(t, from: 1.9, tap: 2.6, at: _inside(100, 40), until: 2.8, key: 'fingerTab'),
      ..._flip(
        t,
        4.5,
        (flip) => StagePop(
          key: const ValueKey('button'),
          p: button,
          phone: l,
          spot: Spot.settingsButton,
          to: at,
          tilt: _float(t),
          flip: flip,
          bump: _press(t, 4.3),
          child: _piece('gsEnable', GsEnableButton.new),
        ),
        (flip) => StagePop(
          key: const ValueKey('code'),
          p: 1 - k(t, 6.6, .6),
          phone: l,
          spot: Spot.code,
          to: at,
          tilt: _float(t),
          flip: flip,
          child: _piece('code', () => codePiece(familyCode)),
        ),
      ),
      _finger(t, from: 3.6, tap: 4.3, at: _inside(84, -18), until: 4.5, key: 'fingerMake'),
      _finger(t, from: 5.4, tap: 6.2, at: share, until: 6.4, key: 'fingerShare'),
      ..._handOver(t, 6.6, bubble, l, r, familyCode, toRight: true),
      ..._tags(l, r),
    ];
  }

  /// 코드 말풍선이 한 폰에서 다른 폰으로 건너가 크게 멈춘다.
  List<Widget> _handOver(double t, double from, double p, Pose l, Pose r, String code, {required bool toRight}) {
    if (t < from) return const [];
    final a = (toRight ? l : r).point(const Offset(0, -40));
    final b = Offset(toRight ? 20 : -20, -52);
    final at = StageFlight.along(a, b, p, 60);
    return [
      StageLink(key: const ValueKey('link'), from: a, to: (toRight ? r : l).point(const Offset(0, -40)), p: p, rise: _heartRise),
      StagePop(
        key: const ValueKey('bubble'),
        p: 1,
        phone: l,
        spot: Spot.middle,
        to: at,
        scale: mix(.35, 1.12, k(t, from, .9, Curves.easeOutBack)),
        tilt: (toRight ? 1 : -1) * .5 * (1 - p) + _float(t),
        child: memo('bubble', () => codeBubble(code)),
      ),
    ];
  }

  // ── 3. 내 폰에 코드 입력 ──

  List<Widget> _connect(double t) {
    final focus = k(t, .2, .7) * (1 - k(t, 6.2, .8) * (1 - .55 * k(t, 7.8, .8)));
    final (l, r) = _camera(t, focus);
    const at = Offset(0, -28);
    final alias = 'onboarding_sample_name'.tr;
    String typed(String text, double from, double len) {
      final chars = text.characters;
      return chars.take((chars.length * k(t, from, len, Curves.linear)).round()).toString();
    }

    final code = typed(familyCode, 2.9, 1.1), name = typed(alias, 4.3, .5);
    final done = t >= 6.3;
    return [
      const StageBackdrop(hour: 11.5),
      ..._phones(
        l,
        r,
        leftScreen: _screen('senderHome', () => senderHome(title: 'gs_safety_code_title'.tr, code: familyCode)),
        rightScreen: done
            ? _screen('homeNew', () => guardianHome(subjectPiece('normal', fresh: true)))
            : t < 2.1
                ? _screen('emptyHome', emptyHome)
                : _screen('connect', connectScreen),
      ),
      ..._flip(
        t,
        2,
        (flip) => StagePop(
          key: const ValueKey('add'),
          p: _rise(t, .5),
          phone: r,
          spot: Spot.add,
          to: at,
          tilt: _float(t),
          flip: flip,
          bump: _press(t, 1.8),
          child: _piece('add', () => const AddSubjectButtonPiece()),
        ),
        (flip) => StagePop(
          key: const ValueKey('form'),
          p: 1 - k(t, 6, .6),
          phone: r,
          spot: Spot.middle,
          to: at,
          tilt: _float(t) * .6,
          flip: flip,
          child: memo('form|$code|$name', () => AppPiece(width: 244, child: AddSubjectMockup(code: code, alias: name))),
        ),
      ),
      _finger(t, from: 1.1, tap: 1.8, at: _inside(72, -22), until: 2, key: 'fingerAdd'),
      _finger(t, from: 5, tap: 5.7, at: _inside(66, 68), until: 5.9, key: 'fingerConnect'),
      StageLink(
        key: const ValueKey('link'),
        from: l.point(const Offset(0, -60)),
        to: r.point(const Offset(0, -60)),
        p: k(t, 6.5, .8),
        rise: _heartRise,
        opacity: 1 - k(t, 7.9, .5),
      ),
      StageFlight(
        key: const ValueKey('heart'),
        from: l.point(const Offset(0, -60)),
        to: r.point(const Offset(0, -60)),
        p: k(t, 6.9, 1.2, Curves.easeInOut),
        rise: _heartRise,
        size: 46,
      ),
      StagePop(
        key: const ValueKey('card'),
        p: _rise(t, 8),
        phone: r,
        spot: Spot.card,
        to: const Offset(0, -34),
        tilt: _float(t),
        child: _piece('cardNew', () => subjectPiece('normal', fresh: true), height: subjectPieceHeight),
      ),
      ..._tags(l, r),
    ];
  }

  // ── 4. 안부가 오지 않을 때 ──

  List<Widget> _missed(double t) {
    final focus = k(t, 2.2, .8) * .6;
    final (l, r) = _camera(t, focus);
    // 하루가 지날 때마다 해와 달이 한 바퀴 돈다.
    final days = k(t, 5.9, 1.1, Curves.easeInOut) + k(t, 7.6, 1.1, Curves.easeInOut);
    final hour = mix(16.5, 20.6, k(t, .3, 2, Curves.easeInOut)) + days * 24;
    final level = t < 6.45 ? ('caution', 1) : t < 8.15 ? ('warning', 2) : ('urgent', 3);
    // 등급이 오를 때 카드가 한 번 튄다.
    double jolt(double when) => t < when ? 0 : math.sin((t - when) * 22) * .16 * (1 - k(t, when, .6));
    final knock = t < 2.5 ? 0.0 : math.sin((t - 2.5) * 40) * .03 * (1 - k(t, 2.5, .6));
    final stray = k(t, .8, 1.5, Curves.easeOut);
    return [
      StageBackdrop(hour: hour, alarm: k(t, 8.15, .4) * .5),
      ..._phones(
        l,
        r.shifted(dz: knock),
        leftScreen: _screen('senderHome', () => senderHome(title: 'gs_safety_code_title'.tr, code: familyCode)),
        leftDim: k(t, .3, 1) * .72,
        rightScreen: t < 1.5
            ? _screen('lock18', () => lockScreen(formatTimeOfDay(18, 0)))
            : t < 4.6
                ? _screen('lock20', () => lockScreen(formatTimeOfDay(20, 0)))
                : _screen('home${level.$1}', () => guardianHome(subjectPiece(level.$1, days: level.$2))),
      ),
      // 떠나지 못하고 사라지는 잿빛 하트
      StageHeart(
        key: const ValueKey('stray'),
        at: l.point(Offset(20 * stray, -60 - 46 * stray + 60 * k(t, 1.7, .8, Curves.easeIn))),
        size: 44 * k(t, .8, .4),
        turn: math.sin(t * 2) * .4,
        opacity: 1 - k(t, 1.9, .6),
        color: StageHeart.grey,
      ),
      StagePop(
        key: const ValueKey('push'),
        p: _rise(t, 2.5, 4.5),
        phone: r,
        spot: Spot.push,
        to: const Offset(0, -34),
        tilt: _float(t),
        plate: false,
        child: _piece('pushCaution', cautionPush, width: 296),
      ),
      StagePop(
        key: const ValueKey('card'),
        p: _rise(t, 4.8),
        phone: r,
        spot: Spot.card,
        to: const Offset(0, -34),
        tilt: _float(t) + jolt(6.45) + jolt(8.15),
        scale: 1 + (jolt(6.45) + jolt(8.15)).abs() * .4,
        child: _piece('card${level.$1}', () => subjectPiece(level.$1, days: level.$2), height: subjectPieceHeight),
      ),
      _finger(t, from: 9, tap: 9.8, at: _inside(74, -42)),
      ..._tags(l, r),
    ];
  }

  // ── 5. 급할 때 ──

  List<Widget> _sos(double t) {
    final focus = -k(t, .2, .7) * (1 - k(t, 4.1, .8)) + k(t, 6.9, .8) * .55;
    final (l, r) = _camera(t, focus);
    const at = Offset(0, -30);
    final sent = t >= 4.1;
    final knock = t < 5 ? 0.0 : math.sin((t - 5) * 46) * .05 * (1 - k(t, 5, 1.2));
    return [
      StageBackdrop(hour: 15, alarm: k(t, 3.9, .4) * (1 - k(t, 6.8, .9) * .75)),
      ..._phones(
        l,
        r.shifted(dz: knock),
        leftScreen: _screen('senderHome', () => senderHome(title: 'gs_safety_code_title'.tr, code: familyCode)),
        rightScreen: _screen('lock15', () => lockScreen(formatTimeOfDay(15, 0))),
      ),
      if (sent)
        for (final lag in const [0.0, .28, .56])
          _ring(l.point(const Offset(0, 57)), k(t, 4.1 + lag, 1.3, Curves.easeOut), 'ring$lag'),
      ..._flip(
        t,
        2.1,
        (flip) => StagePop(
          key: const ValueKey('sos'),
          p: _rise(t, .5),
          phone: l,
          spot: Spot.sos,
          to: at,
          tilt: _float(t),
          flip: flip,
          bump: _press(t, 1.9),
          child: _piece('sos', sosButtonPiece),
        ),
        (flip) => StagePop(
          key: const ValueKey('confirm'),
          p: 1 - k(t, 4, .5),
          phone: l,
          spot: Spot.middle,
          to: at,
          tilt: _float(t),
          flip: flip,
          child: _piece('confirm', sosConfirmPiece),
        ),
      ),
      _finger(t, from: 1.2, tap: 1.9, at: _inside(84, -20), until: 2.1, key: 'fingerSos'),
      _finger(t, from: 3, tap: 3.8, at: _inside(78, 22), until: 4, key: 'fingerSend'),
      StageFlight(
        key: const ValueKey('heart'),
        from: l.point(const Offset(0, -40)),
        to: r.point(const Offset(0, -40)),
        p: k(t, 4.2, .9, Curves.easeInOut),
        rise: _heartRise,
        size: 50,
        color: const Color(0xFFE5262B),
      ),
      StagePop(
        key: const ValueKey('push'),
        p: _rise(t, 5, 7),
        phone: r,
        spot: Spot.push,
        to: const Offset(0, -34),
        tilt: _float(t) + knock,
        plate: false,
        child: _piece('pushSos', sosPush, width: 296),
      ),
      if (t >= 7.2)
        StagePop(
          key: const ValueKey('map'),
          p: _rise(t, 7.2),
          phone: r,
          spot: Spot.middle,
          to: const Offset(0, -34),
          tilt: _float(t),
          child: MapPiece(
            // 내가 보내는 긴급이면 지도에 뜨는 것도 내 폰이다.
            name: (_senderIsMe ? 'onboarding_phone_mine' : 'onboarding_sample_name').tr,
            drop: k(t, 7.9, .7, Curves.bounceOut),
            pulse: t * .55,
          ),
        ),
      ..._tags(l, r),
    ];
  }

  Widget _ring(Offset at, double p, String name) => p <= 0 || p >= 1
      ? SizedBox.shrink(key: ValueKey(name))
      : Positioned(
          key: ValueKey(name),
          left: at.dx + stageSize.width / 2 - 150 * p,
          top: at.dy + stageSize.height / 2 - 150 * p,
          child: Container(
            width: 300 * p,
            height: 300 * p,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFE5262B).withValues(alpha: .6 * (1 - p)), width: 7 * (1 - p) + 1),
            ),
          ),
        );

  // ── 6. 내 안부도 보내기 ──

  List<Widget> _mine(double t) {
    final focus = k(t, .2, .7) * (1 - k(t, 3.7, .8));
    final (l, r) = _camera(t, focus);
    const at = Offset(0, -28);
    final p = k(t, 3.7, .9);
    return [
      StageBackdrop(hour: mix(13, 18, k(t, 4.8, 1, Curves.easeInOut))),
      ..._phones(
        l,
        r,
        leftScreen: t < 5.4
            ? _screen('lock13', () => lockScreen(formatTimeOfDay(13, 0)))
            : _screen('lock18', () => lockScreen(formatTimeOfDay(18, 0))),
        rightScreen: t < 2.35
            ? _screen('settings', settingsScreen)
            : _screen('myHome', () => senderHome(title: 'gs_safety_code_title'.tr, code: myCode)),
      ),
      ..._flip(
        t,
        2,
        (flip) => StagePop(
          key: const ValueKey('button'),
          p: _rise(t, .5),
          phone: r,
          spot: Spot.settingsButton,
          to: at,
          tilt: _float(t),
          flip: flip,
          bump: _press(t, 1.8),
          child: _piece('gsEnable', GsEnableButton.new),
        ),
        (flip) => StagePop(
          key: const ValueKey('code'),
          p: 1 - k(t, 3.6, .6),
          phone: r,
          spot: Spot.code,
          to: at,
          tilt: _float(t),
          flip: flip,
          child: _piece('myCode', () => codePiece(myCode)),
        ),
      ),
      _finger(t, from: 1.1, tap: 1.8, at: _inside(84, -18), until: 2, key: 'fingerMake'),
      if (t < 5.6) ..._shrinkInto(t, 5, _handOver(t, 3.6, p, l, r, myCode, toRight: false), l),
      ..._bothWays(t, 5.4, l, r),
      ..._tags(l, r),
    ];
  }

  /// 말풍선이 받은 폰 속으로 들어간다.
  List<Widget> _shrinkInto(double t, double from, List<Widget> bubble, Pose phone) {
    final p = k(t, from, .5);
    if (p <= 0) return bubble;
    return [
      Positioned.fill(
        child: Opacity(
          opacity: 1 - p,
          child: Transform.scale(
            scale: 1 - p * .8,
            origin: phone.point(const Offset(0, -40)),
            child: Stack(clipBehavior: Clip.none, children: bubble),
          ),
        ),
      ),
    ];
  }

  /// 두 폰이 하트를 주고받는다. 두 하트가 가운데서 위아래로 만난 그림으로 멈춘다.
  List<Widget> _bothWays(double t, double from, Pose l, Pose r) {
    final a = l.point(const Offset(0, -84)), b = r.point(const Offset(0, -84));
    final c = l.point(const Offset(0, 40)), d = r.point(const Offset(0, 40));
    // 한 번 건너간 뒤, 두 번째는 가운데에서 멈춘다.
    final once = k(t, from + .4, 1.4, Curves.easeInOut);
    final again = k(t, from + 1.9, 1.2, Curves.easeOut) * .5;
    final p = again > 0 ? again : once;
    final size = 50 + 14 * (again * 2);
    return [
      StageLink(key: const ValueKey('linkTop'), from: a, to: b, p: k(t, from, .7), rise: 50),
      StageLink(key: const ValueKey('linkLow'), from: d, to: c, p: k(t, from + .2, .7), rise: 50),
      StageFlight(key: const ValueKey('there'), from: a, to: b, p: p, rise: 50, size: size),
      StageFlight(key: const ValueKey('back'), from: d, to: c, p: p, rise: 50, size: size, color: const Color(0xFFFF8A3D)),
    ];
  }

  // ── 기존 대상자(Android)가 다시 설치했을 때 ──

  List<Widget> _shareCode(double t) {
    final focus = -k(t, .2, .7) * (1 - k(t, 2.9, .9));
    final (l, r) = _camera(t, focus);
    final share = _inside(108, -60);
    return [
      const StageBackdrop(hour: 11),
      ..._phones(
        l,
        r,
        leftScreen: _screen('subjectHome', () => senderHome(title: 'app_name'.tr, code: familyCode)),
        rightScreen: _screen('lock11', () => lockScreen(formatTimeOfDay(11, 0))),
      ),
      StagePop(
        key: const ValueKey('code'),
        p: _rise(t, .5, 2.8),
        phone: l,
        spot: Spot.code,
        to: const Offset(0, -28),
        tilt: _float(t),
        child: _piece('code', () => codePiece(familyCode)),
      ),
      _finger(t, from: 1.6, tap: 2.4, at: share, until: 2.6),
      ..._handOver(t, 2.8, k(t, 2.9, .9), l, r, familyCode, toRight: true),
      ..._tags(l, r),
    ];
  }

  List<Widget> _familyToo(double t) {
    final focus = -k(t, .2, .7) * (1 - k(t, 2.2, .8));
    final (l, r) = _camera(t, focus);
    return [
      const StageBackdrop(hour: 13),
      ..._phones(
        l,
        r,
        leftScreen: _screen('subjectHome', () => senderHome(title: 'app_name'.tr, code: familyCode)),
        rightScreen: _screen('lock13', () => lockScreen(formatTimeOfDay(13, 0))),
      ),
      StagePop(
        key: const ValueKey('menu'),
        p: _rise(t, .5, 2.1),
        phone: l,
        spot: Spot.middle,
        to: const Offset(0, -28),
        tilt: _float(t),
        bump: _press(t, 1.8),
        child: _piece('menu', GsSwitchButton.new),
      ),
      _finger(t, from: 1.1, tap: 1.8, at: _inside(84, -18), until: 2),
      ..._bothWays(t, 2.8, l, r),
      ..._tags(l, r),
    ];
  }
}
