import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// 화면 높이에 맞추는 상자(2026-12-12).
///
/// · 넘칠 때: 모든 상자·글자를 **같은 비율**로 줄여 한 화면에 다 들어오게 한다(작은 화면·큰 글씨·경고가
///   여러 개 뜬 경우에도 마지막 버튼이 광고 뒤로 숨지 않게). 폭은 그대로다 — 배율 s면 내용을 `폭 / s`로
///   넓게 배치한 뒤 s배로 그린다(넓어진 만큼 덜 줄바꿈돼 높이도 준다). 탭 위치도 같은 변환으로 되돌린다.
/// · 남을 때: 확대하지 않는다(확대하면 좁게 배치돼 긴 언어가 잘린다). 대신 자식에게 화면 높이를 그대로
///   넘겨, 자식이 [FitColumn]이면 [FitGrow] 상자들이 남는 높이를 나눠 갖는다.
class FitToHeight extends SingleChildRenderObjectWidget {
  const FitToHeight({super.key, super.child, this.minScale = 0.6, this.maxScale = 1.0});

  /// 이보다 작게는 줄이지 않는다(글자가 읽히지 않을 만큼 작아지는 것 방지) — 그래도 넘치면 잘린다.
  final double minScale;

  /// 이보다 크게는 키우지 않는다(큰 화면에서 버튼·글자가 지나치게 커지는 것 방지).
  final double maxScale;

  @override
  RenderObject createRenderObject(BuildContext context) => RenderFitToHeight(minScale, maxScale);

  @override
  void updateRenderObject(BuildContext context, RenderFitToHeight renderObject) {
    renderObject
      ..minScale = minScale
      ..maxScale = maxScale;
  }
}

/// [FitToHeight]의 렌더 객체.
class RenderFitToHeight extends RenderProxyBox {
  RenderFitToHeight(this._minScale, this._maxScale);

  double _minScale;
  set minScale(double v) {
    if (v == _minScale) return;
    _minScale = v;
    markNeedsLayout();
  }

  double _maxScale;
  set maxScale(double v) {
    if (v == _maxScale) return;
    _maxScale = v;
    markNeedsLayout();
  }

  double _scale = 1;
  double _dx = 0;

  /// 현재 배율(1 = 원래 크기, 1 미만 = 줄임) — 테스트에서 언어별로 얼마나 줄었는지 본다.
  double get scale => _scale;

  Matrix4 get _transform =>
      Matrix4.translationValues(_dx, 0, 0)..multiply(Matrix4.diagonal3Values(_scale, _scale, 1));

  double _layoutAt(double width) {
    child!.layout(BoxConstraints.tightFor(width: width), parentUsesSize: true);
    return child!.size.height;
  }

  @override
  void performLayout() {
    final w = constraints.maxWidth;
    final h = constraints.maxHeight;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    var s = 1.0;
    var natural = _layoutAt(w);
    if (h.isFinite && natural <= h) {
      // 남는 높이 — 화면 높이를 그대로 넘겨 자식이 채우게 한다.
      child!.layout(BoxConstraints.tightFor(width: w, height: h), parentUsesSize: true);
      _scale = 1;
      _dx = 0;
      size = constraints.constrain(Size(w, h));
      return;
    }
    if (h.isFinite && natural > 0 && (natural - h).abs() > 0.5) {
      // s·H(w/s) = h 가 되는 s를 몇 번 고쳐 가며 찾는다(배치 폭 w/s에 따라 높이 H가 달라진다).
      for (var i = 0; i < 4; i++) {
        s = (h / natural * s).clamp(_minScale, _maxScale);
        natural = _layoutAt(w / s);
      }
      // 마지막 배치에서 넘치면 폭을 다시 바꾸지 않고 배율만 낮춘다(그려진 폭이 약간 좁아질 수 있다).
      if (natural * s > h) s = math.max(_minScale, h / natural);
    }
    _scale = s;
    _dx = (w - child!.size.width * s) / 2;
    size = constraints.constrain(Size(w, child!.size.height * s));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) return;
    if (_scale == 1 && _dx == 0) {
      context.paintChild(child!, offset);
      return;
    }
    layer = context.pushTransform(
      needsCompositing,
      offset,
      _transform,
      (ctx, o) => ctx.paintChild(child!, o),
      oldLayer: layer as TransformLayer?,
    );
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    if (child == null) return false;
    return result.addWithPaintTransform(
      transform: _transform,
      position: position,
      hitTest: (r, p) => child!.hitTest(r, position: p),
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    transform.multiply(_transform);
  }
}


/// 세로로 쌓되, 받은 높이가 내용보다 크면 남는 높이를 [FitGrow] 자식들에게 **각자 원래 높이 비율대로**
/// 나눠 주는 열(2026-12-12). 글자 크기·폭은 그대로이고 상자만 높아진다(각 상자는 늘어난 높이 안에서
/// 내용을 가운데에 둔다). 높이 제한이 없으면 최소 높이(`minHeight`)를 채울 높이로 쓴다 — 스크롤 뷰 안에서
/// `ConstrainedBox(minHeight: 화면 높이)`로 감싸면 남을 때는 늘리고, 넘칠 때는 내용 높이 그대로 스크롤된다
/// (대시보드, 2026-12-12). 둘 다 없으면 내용 높이 그대로 쌓는다.
class FitColumn extends MultiChildRenderObjectWidget {
  const FitColumn({super.key, super.children, this.maxGrow = 1.8, this.minShrink});

  /// 상자 하나가 원래 높이의 몇 배까지 커질 수 있는지 — 다 커져도 남으면 아래가 빈다.
  final double maxGrow;

  /// 주어지면 모자랄 때 [FitGrow] 상자들을 원래 높이의 이 비율까지 **줄인다**(대시보드 — 카드는 그대로 두고
  /// 추가 박스·여백만 줄임). 다 줄여도 모자라면 내용 높이 그대로(스크롤). 없으면 줄이지 않는다(안부 홈은
  /// [FitToHeight]가 전체를 같은 비율로 줄인다). ⚠️ 줄어드는 상자는 원래보다 낮은 높이를 받아도 넘치지 않아야 한다.
  final double? minShrink;

  @override
  RenderObject createRenderObject(BuildContext context) => RenderFitColumn(maxGrow, minShrink);

  @override
  void updateRenderObject(BuildContext context, RenderFitColumn renderObject) {
    renderObject
      ..maxGrow = maxGrow
      ..minShrink = minShrink;
  }
}

/// [FitColumn] 안에서 남는 높이를 나눠 받을 상자 표시.
class FitGrow extends ParentDataWidget<FitColumnParentData> {
  const FitGrow({super.key, required super.child, this.shrink = true, this.reserve = 0});

  /// [FitColumn.minShrink]로 줄일 때 이 상자도 줄이는가 — 글자가 든 상자는 false로 두면 원래 높이 아래로
  /// 내려가지 않는다(대시보드 추가 박스: 줄이면 글자까지 작아졌다, 2026-12-12 폴드 분할 화면).
  final bool shrink;

  /// 원래 높이 중 남는 높이를 나눌 때 **세지 않는** 몫 — 이 상자는 그 몫을 자기가 늘어난 높이 안에 넣는다.
  /// 상자에 덧붙은 줄(안전 코드 카드의 [안전 코드 삭제], 2026-12-18) 때문에 상자가 커 보이지 않게 쓴다.
  /// 늘어난 높이가 그 몫보다 작으면(빠듯한 화면) 원래 높이까지만 커진다 — 내용이 잘리지 않는다.
  final double reserve;

  @override
  void applyParentData(RenderObject renderObject) {
    final data = renderObject.parentData! as FitColumnParentData;
    if (!data.grow || data.shrink != shrink || data.reserve != reserve) {
      data.grow = true;
      data.shrink = shrink;
      data.reserve = reserve;
      renderObject.parent?.markNeedsLayout();
    }
  }

  @override
  Type get debugTypicalAncestorWidgetClass => FitColumn;
}

class FitColumnParentData extends ContainerBoxParentData<RenderBox> {
  bool grow = false;
  bool shrink = true;
  double reserve = 0;
}

/// [FitColumn]의 렌더 객체.
class RenderFitColumn extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, FitColumnParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, FitColumnParentData> {
  RenderFitColumn(this._maxGrow, this._minShrink);

  double _maxGrow;
  set maxGrow(double v) {
    if (v == _maxGrow) return;
    _maxGrow = v;
    markNeedsLayout();
  }

  double? _minShrink;
  set minShrink(double? v) {
    if (v == _minShrink) return;
    _minShrink = v;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! FitColumnParentData) child.parentData = FitColumnParentData();
  }

  @override
  void performLayout() {
    final w = constraints.maxWidth;
    final loose = BoxConstraints(maxWidth: w);
    var total = 0.0;
    var growTotal = 0.0;
    var shrinkTotal = 0.0;
    for (var c = firstChild; c != null; c = childAfter(c)) {
      c.layout(loose, parentUsesSize: true);
      total += c.size.height;
      final d = c.parentData! as FitColumnParentData;
      if (d.grow) growTotal += c.size.height;
      if (d.grow && d.shrink) shrinkTotal += c.size.height;
    }
    final h = constraints.maxHeight.isFinite ? constraints.maxHeight : constraints.minHeight;
    final extra = h - total;
    if (extra > 0.5 && growTotal > 0) {
      for (final MapEntry(key: c, value: target) in _growTargets(growTotal + extra).entries) {
        c.layout(BoxConstraints(maxWidth: w, minHeight: target, maxHeight: target), parentUsesSize: true);
      }
    } else if (_minShrink != null && h > 0 && extra < -0.5 && shrinkTotal > 0) {
      for (var c = firstChild; c != null; c = childAfter(c)) {
        final d = c.parentData! as FitColumnParentData;
        if (!d.grow || !d.shrink) continue;
        final n = c.size.height;
        final target = math.max(n * _minShrink!, n + extra * n / shrinkTotal);
        c.layout(BoxConstraints(maxWidth: w, minHeight: target, maxHeight: target), parentUsesSize: true);
      }
    }
    var y = 0.0;
    for (var c = firstChild; c != null; c = childAfter(c)) {
      (c.parentData! as FitColumnParentData).offset = Offset(0, y);
      y += c.size.height;
    }
    size = constraints.constrain(Size(w, y));
  }

  /// [FitGrow] 상자들이 높이 [avail]을 나눠 가질 높이 — 각자 (원래 높이 − reserve)에 비례하고, 원래 높이의
  /// [maxGrow]배를 넘지 않으며, 원래 높이보다 낮아지지 않는다. reserve가 모두 0이면 원래 높이 비례와 같다.
  /// 원래 높이에 못 미치는 상자는 원래 높이로 고정하고 나머지끼리 다시 나눈다.
  Map<RenderBox, double> _growTargets(double avail) {
    final grows = <RenderBox>[
      for (var c = firstChild; c != null; c = childAfter(c))
        if ((c.parentData! as FitColumnParentData).grow) c,
    ];
    double basis(RenderBox c) =>
        math.max(0.0, c.size.height - (c.parentData! as FitColumnParentData).reserve);
    final fixed = <RenderBox>{};
    final targets = <RenderBox, double>{};
    for (var round = 0; round <= grows.length; round++) {
      final free = grows.where((c) => !fixed.contains(c)).toList();
      final basisTotal = free.fold(0.0, (s, c) => s + basis(c));
      if (basisTotal <= 0) break;
      final ratio = (avail - fixed.fold(0.0, (s, c) => s + c.size.height)) / basisTotal;
      var changed = false;
      for (final c in free) {
        final t = math.min(basis(c) * _maxGrow, basis(c) * ratio);
        if (t < c.size.height) {
          fixed.add(c);
          changed = true;
        } else {
          targets[c] = t;
        }
      }
      if (!changed) break;
    }
    return {for (final c in grows) c: fixed.contains(c) ? c.size.height : targets[c] ?? c.size.height};
  }

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
