import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// 번역 문장 안의 `*굵게*` 표시를 굵은 글자로 그린다.
///
/// 언어마다 어순이 달라 문장을 조각내 이어 붙일 수 없으므로, 강조할 자리를 번역 값이 직접 정한다.
/// 자리표시자(@name)는 표시를 나눈 **뒤에** 채운다 — 사용자가 쓴 글에 `*`가 있어도 깨지지 않는다.
class MarkedText extends StatelessWidget {
  const MarkedText(
    this.translationKey, {
    super.key,
    this.params = const {},
    required this.style,
    this.boldStyle,
    this.textAlign,
  });

  final String translationKey;
  final Map<String, String> params;
  final TextStyle style;

  /// 강조 부분에 덧입힐 모양. 없으면 굵게만.
  final TextStyle? boldStyle;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final parts = translationKey.tr.split('*');
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          for (var i = 0; i < parts.length; i++)
            if (parts[i].isNotEmpty)
              TextSpan(
                text: _fill(parts[i]),
                style: i.isOdd ? (boldStyle ?? const TextStyle(fontWeight: FontWeight.w700)) : null,
              ),
        ],
      ),
      textAlign: textAlign,
    );
  }

  String _fill(String text) {
    var out = text;
    params.forEach((key, value) => out = out.replaceAll('@$key', value));
    return out;
  }
}
