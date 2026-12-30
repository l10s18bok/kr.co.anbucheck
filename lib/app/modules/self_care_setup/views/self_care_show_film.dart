import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:video_player/video_player.dart';
import 'package:anbucheck/app/core/utils/number_text.dart';
import 'package:anbucheck/app/core/utils/time_utils.dart';
import 'package:anbucheck/app/modules/self_care_setup/views/self_care_show_painter.dart';

/// 움직이는 소개의 3D 영상과 글자 자리.
///
/// 영상에는 글자가 없다 — 20개 언어가 영상 하나를 함께 쓴다. 영상 속 판·카드·달력의 네 귀퉁이가 프레임마다
/// 어디에 있는지를 json으로 함께 만들어 두고, 앱이 그 자리에 번역문을 쓴다([SelfCareShowTextPainter]).
/// 영상과 json은 `.ref/self-care-show-3d/build.sh`가 한꺼번에 만든다 — 하나만 바꾸면 글자가 어긋난다.
class SelfCareShowFilm {
  SelfCareShowFilm._(this.video, this.tracks);

  final VideoPlayerController video;
  final SelfCareShowTracks tracks;

  static const _videoAsset = 'assets/video/self_care_show.mp4';
  static const _tracksAsset = 'assets/video/self_care_show.json';

  /// 영상을 열지 못하면 null — 화면은 앱이 직접 그리는 그림으로 대신한다.
  static Future<SelfCareShowFilm?> open() async {
    VideoPlayerController? video;
    try {
      // 소리가 없는 영상이라 사용자가 듣던 음악을 멈추지 않는다.
      video = VideoPlayerController.asset(_videoAsset, videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true));
      await video.initialize();
      final json = jsonDecode(await rootBundle.loadString(_tracksAsset, cache: false)) as Map<String, dynamic>;
      return SelfCareShowFilm._(video, SelfCareShowTracks.fromJson(json));
    } catch (e) {
      debugPrint('[SelfCareShow] 영상을 열지 못해 그림으로 대신함: $e');
      video?.dispose().ignore();
      return null;
    }
  }

  void dispose() => video.dispose();
}

/// 프레임마다의 글자 자리
class SelfCareShowTracks {
  SelfCareShowTracks._(this.fps, this.unit, this.labels);

  factory SelfCareShowTracks.fromJson(Map<String, dynamic> json) => SelfCareShowTracks._(
        (json['fps'] as num).toDouble(),
        (json['unit'] as num).toDouble(),
        [
          for (final MapEntry(:key, :value) in (json['labels'] as Map<String, dynamic>).entries)
            SelfCareShowTrack(
              name: key,
              size: Size((value['w'] as num).toDouble(), (value['h'] as num).toDouble()),
              from: value['from'] as int,
              values: Int32List.fromList((value['q'] as List).cast<int>()),
            ),
        ],
      );

  final double fps;

  /// 좌표에 곱해 둔 수
  final double unit;
  final List<SelfCareShowTrack> labels;
}

class SelfCareShowTrack {
  const SelfCareShowTrack({required this.name, required this.size, required this.from, required this.values});

  final String name;

  /// 글자를 쓰는 네모의 크기(그림 좌표)
  final Size size;

  /// 처음 보이는 프레임
  final int from;

  /// 프레임마다 9개 — 진하기(0~100), 왼위·오위·오아래·왼아래의 x·y
  final Int32List values;
}

/// 영상 위에 글자를 쓴다 — 판이 기울면 글자도 같은 원근으로 기운다.
class SelfCareShowTextPainter extends CustomPainter {
  SelfCareShowTextPainter(this.time, this.tracks, {this.fontFamily}) : super(repaint: time);

  final ValueNotifier<double> time;
  final SelfCareShowTracks tracks;
  final String? fontFamily;

  static const _ink = Color(0xFF1A1C1C);
  static const _indigo = Color(0xFF4355B9);

  final _direction = Get.locale?.languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr;
  final _texts = <String, TextPainter>{};

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / SelfCareShowPainter.width);
    final frame = (time.value * tracks.fps + .01).floor();
    for (final track in tracks.labels) {
      final at = (frame - track.from) * 9;
      if (at < 0 || at + 9 > track.values.length || track.values[at] == 0) continue;
      final text = _textOf(track);
      if (text == null) continue;
      final (painter, centered) = text;
      final box = track.size;
      final left = centered
          ? (box.width - painter.width) / 2
          : _direction == TextDirection.rtl
              ? box.width - painter.width
              : 0.0;
      canvas
        ..save()
        ..transform(_surface(track.values, at + 1, box));
      final opacity = track.values[at] / 100;
      if (opacity < 1) canvas.saveLayer(null, Paint()..color = Colors.black.withValues(alpha: opacity));
      painter.paint(canvas, Offset(left, (box.height - painter.height) / 2));
      if (opacity < 1) canvas.restore();
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(SelfCareShowTextPainter old) => old.tracks != tracks || old.fontFamily != fontFamily;

  /// 네모([box])를 영상 속 판의 네 귀퉁이에 맞추는 원근 변환
  Float64List _surface(Int32List v, int i, Size box) {
    double at(int n) => v[i + n] / tracks.unit;
    final (x0, y0, x1, y1) = (at(0), at(1), at(2), at(3));
    final (x2, y2, x3, y3) = (at(4), at(5), at(6), at(7));
    final (dx1, dx2, dx3) = (x1 - x2, x3 - x2, x0 - x1 + x2 - x3);
    final (dy1, dy2, dy3) = (y1 - y2, y3 - y2, y0 - y1 + y2 - y3);
    final det = dx1 * dy2 - dx2 * dy1;
    final g = (dx3 * dy2 - dx2 * dy3) / det;
    final h = (dx1 * dy3 - dx3 * dy1) / det;
    final (w, l) = (box.width, box.height);
    return Float64List.fromList([
      (x1 - x0 + g * x1) / w, (y1 - y0 + g * y1) / w, 0, g / w, //
      (x3 - x0 + h * x3) / l, (y3 - y0 + h * y3) / l, 0, h / l, //
      0, 0, 1, 0, //
      x0, y0, 0, 1,
    ]);
  }

  // ── 어느 자리에 무엇을 쓰나 ──

  (TextPainter, bool)? _textOf(SelfCareShowTrack track) {
    (TextPainter, bool) line(String text, double size, Color color, {FontWeight weight = FontWeight.w800, bool center = false}) =>
        (_line(text, size, weight, color, track.size), center);
    final name = track.name;
    if (name.startsWith('who_')) return (_who(name, track.size), false);
    if (name.startsWith('day_')) return line(_days(int.parse(name[4])), 46, _ink, center: true);
    if (name.startsWith('ask_')) return line('self_care_show_$name'.tr, 17, _ink);
    if (name.startsWith('tag_')) return line('self_care_show_${name.substring(4)}'.tr, 15.5, _ink, center: true);
    return switch (name) {
      'chip_phone' => line('self_care_show_phone_used'.tr, 15, _ink, weight: FontWeight.w700),
      'chip_steps' => line(
          'self_care_show_steps'.trParams({'steps': NumberText.format(_steps())}), 15, _ink, weight: FontWeight.w700),
      'chip_today' => line('self_care_show_today_ok'.tr, 16.5, Colors.white, center: true),
      'chip_nophone' => line('self_care_show_no_phone'.tr, 15, const Color(0xFF4F5452), weight: FontWeight.w700),
      'chip_nosteps' => line('self_care_show_no_steps'.tr, 15, const Color(0xFF4F5452), weight: FontWeight.w700),
      'cal_no' => line('self_care_show_no_news'.tr, 15.5, Colors.white, center: true),
      'cal_ok' => line('self_care_show_confirmed'.tr, 15.5, Colors.white, center: true),
      'app' => line('app_name'.tr, 13, const Color(0xFF5D6260), weight: FontWeight.w500),
      'ok_btn' => line('self_care_show_ok_button'.tr, 18.5, Colors.white, center: true),
      'mail_head' => line('self_care_my_email'.tr, 16.5, Colors.white),
      'mail_ask' => line('self_care_show_ask_mail'.tr, 20, _ink),
      'mail_btn' => line('self_care_show_ok_button'.tr, 18, Colors.white, center: true),
      'note' => line('self_care_show_my_note'.tr, 14.5, _indigo),
      'clock' => line(formatTimeOfDay(9, 0), 16, _ink, center: true),
      _ => () {
          assert(false, '글을 정하지 않은 자리: $name');
          return null;
        }(),
    };
  }

  /// 걷는 동안 올라가는 걸음 수
  int _steps() {
    final r = time.value - SelfCareShowPainter.starts[1] - SelfCareShowPainter.scenes[1].lead;
    return (4260 * Curves.easeInOutCubic.transform(((r - 2) / 1.5).clamp(0.0, 1.0))).round();
  }

  String _days(int n) =>
      NumberText.isArabic ? NumberText.trAr('self_care_days', 'days', n) : NumberText.tr('self_care_days', 'days', n);

  TextPainter _make(String text, double size, FontWeight weight, Color color, {double? maxWidth, double? height}) =>
      TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(fontFamily: fontFamily, fontSize: size, fontWeight: weight, color: color, height: height),
        ),
        textDirection: _direction,
        maxLines: maxWidth == null ? 1 : 3,
      )..layout(maxWidth: maxWidth ?? double.infinity);

  /// 한 줄 — 네모보다 길면 글자를 줄인다.
  TextPainter _line(String text, double size, FontWeight weight, Color color, Size box) {
    // 세는 숫자가 끝없이 쌓이지 않게 한다.
    if (_texts.length > 200) _texts.clear();
    return _texts.putIfAbsent('$text|$size|${color.toARGB32()}|${box.width}', () {
      final painter = _make(text, size, weight, color);
      final fit = math.min(box.width / painter.width, box.height * 1.15 / painter.height);
      return fit >= 1 ? painter : _make(text, size * fit * .99, weight, color);
    });
  }

  /// 추천 네 줄 — 네 줄의 글자 크기를 같게 맞춘다.
  TextPainter _who(String name, Size box) => _texts.putIfAbsent(name, () {
        TextPainter make(int i, double size) => _make('self_care_show_who_$i'.tr, size, FontWeight.w700, _ink,
            maxWidth: box.width, height: 1.3);
        var size = 17.5;
        while (size > 10 &&
            [for (var i = 1; i <= 4; i++) make(i, size)].any((p) => p.didExceedMaxLines || p.height > box.height)) {
          size -= .5;
        }
        return make(int.parse(name[4]), size);
      });
}
