import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 온보딩 한 단계의 제목과 설명. 폰보다 글 자리가 좁은 화면(접힌 폴더블 등)과 긴 번역에서도
/// 낱말이 갈라지거나 아래가 가려지지 않게 맞춘다.
///
/// - 번역에서 나눠 둔 줄이 조금 넘치면 글자를 그만큼만 줄여([_minShrink]까지) 줄 모양을 지키고,
///   많이 넘치면 나눈 자리를 풀어 낱말 단위로 고르게 다시 나눈다.
/// - 제목과 설명을 합친 높이가 자리에 넘치면 둘을 함께 줄인다([_smallest]까지). 그래도 넘치거나
///   큰 글자 설정이면 밀어서 본다.
class OnboardingText extends StatelessWidget {
  const OnboardingText({
    super.key,
    required this.title,
    required this.description,
    required this.titleStyle,
    required this.descriptionStyle,
    required this.gap,
    this.top = 0,
  });

  final String title;
  final String description;
  final TextStyle titleStyle;
  final TextStyle descriptionStyle;

  /// 제목과 설명 사이
  final double gap;

  /// 제목 위
  final double top;

  static const _smallest = .84;

  /// 글이 아래 단계 표시에 붙어 보이지 않게 남기는 자리
  static const _bottom = 8;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final large = MediaQuery.textScalerOf(context).scale(100) > 100;
        var scale = 1.0;
        late _Lines first, second;
        while (true) {
          first = _Lines.fit(context, title, titleStyle, scale, box.maxWidth);
          second = _Lines.fit(context, description, descriptionStyle, scale, box.maxWidth);
          final fits = (top + gap) * scale + first.height + second.height + _bottom <= box.maxHeight;
          if (fits || large || scale - .04 < _smallest) break;
          scale -= .04;
        }
        return SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [SizedBox(height: top * scale), first, SizedBox(height: gap * scale), second],
          ),
        );
      });
}

/// 폭에 맞춰 줄을 정한 글
class _Lines extends StatelessWidget {
  const _Lines(this.text, this.style, this.width, this.height);

  final String text;
  final TextStyle style;
  final double width;
  final double height;

  factory _Lines.fit(BuildContext context, String text, TextStyle base, double scale, double maxWidth) {
    // Text는 화면의 기본 글꼴을 이어받는다 — 잴 때도 같은 글꼴로 잰다.
    final inherited = DefaultTextStyle.of(context).style;
    TextStyle sized(double shrink) => base.copyWith(fontSize: base.fontSize! * scale * shrink);
    TextPainter measure(String text, double width, TextStyle style) => TextPainter(
          text: TextSpan(text: text, style: inherited.merge(style)),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          locale: Localizations.maybeLocaleOf(context),
        )..layout(maxWidth: width);

    // 줄을 나눠 두지 않은 글은 줄이지 않고 다시 나눈다 — 단계마다 제목 크기가 달라지지 않게.
    // 띄어쓰기로 고르게 나눌 수 있는 글은 조금만, 낱말 중간에서 갈라지기 쉬운 글은 더 줄인다.
    final least = !text.contains('\n') ? 1 : (text.contains(_dense) ? .85 : .94);
    // 글자 폭은 크기에 꼭 비례하지 않는다 — 조금씩 줄이며 실제로 들어가는지 잰다.
    for (var shrink = 1.0; shrink >= least; shrink -= .01) {
      final painter = measure(text, double.infinity, sized(shrink));
      if (painter.width <= maxWidth) return _Lines(text, sized(shrink), maxWidth, painter.height);
    }

    // 줄 수가 늘지 않는 가장 좁은 폭으로 써서 줄 길이를 고르게 한다(마지막 줄에 한 낱말만 남지 않게).
    final flowing = _flow(text), style = sized(1);
    final widest = measure(flowing, maxWidth, style);
    final lines = widest.computeLineMetrics().length;
    // 가장 긴 낱말보다 좁히면 낱말 중간에서 갈라진다.
    var low = math.min(maxWidth, math.max(maxWidth / 2, widest.minIntrinsicWidth)), high = maxWidth;
    while (high - low > 2) {
      final middle = (low + high) / 2;
      final painter = measure(flowing, middle, style);
      final same = painter.computeLineMetrics().length <= lines && painter.width <= middle;
      same ? high = middle : low = middle;
    }
    final width = high.ceilToDouble();
    return _Lines(flowing, style, width, measure(flowing, width, style).height);
  }

  /// 나눈 자리를 푼 글. 일본어·중국어는 붙여 쓰고, 한글·일본어는 낱말 중간에서, 짧은 [버튼] 이름은 이름 중간에서 갈라지지 않게 잇는다.
  static String _flow(String text) => (text.contains(_cjk) ? text.replaceAll('\n', '') : text.replaceAll('\n', ' '))
      .replaceAllMapped(_shortButton, (m) => m[0]!.replaceAll(' ', '\u00a0'))
      .replaceAll(_hangul, '\u2060')
      .replaceAll(_hyphen, '\u2060')
      .replaceAll(_kana.hasMatch(text) ? _japanese : _never, '\u2060');

  static final _dense = RegExp(r'[가-힣\u3040-\u30ff\u4e00-\u9fff\u0e00-\u0e7f]');
  static final _hangul = RegExp(r'(?<=[가-힣\]\[])(?=[가-힣\]\[.,])');
  static final _cjk = RegExp(r'[\u3040-\u30ff\u4e00-\u9fff，。、]\n');
  /// 일본어는 쉼표·마침표·조사 뒤에 한자·가타카나·［가 올 때만 줄을 바꾼다 — 그 밖의 글자 사이는 잇는다.
  static final _japanese = RegExp(
    r'(?<=[\u3040-\u30ff\u4e00-\u9fff［］、。・0-9])'
    r'(?<![、。・をはがにでとも](?=[\u30a0-\u30ff\u4e00-\u9fff［0-9]))'
    r'(?=[\u3040-\u30ff\u4e00-\u9fff［］、。・0-9])',
  );
  static final _kana = RegExp(r'[\u3040-\u30ff]');
  static final _never = RegExp(r'(?!)');

  static final _shortButton = RegExp(r'\[[^\]]{1,20}\]');

  /// check-in 같은 말이 붙임표에서 갈라지지 않게 하는 자리
  static final _hyphen = RegExp(r'(?<=[a-z]-)(?=[a-z])');

  @override
  Widget build(BuildContext context) =>
      SizedBox(width: width, child: Text(text, style: style, textAlign: TextAlign.center));
}
