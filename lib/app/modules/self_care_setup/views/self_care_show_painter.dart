import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:path_parsing/path_parsing.dart';
import 'package:anbucheck/app/core/utils/number_text.dart';
import 'package:anbucheck/app/core/utils/time_utils.dart';

/// 움직이는 소개의 장면 하나
class SelfCareShowScene {
  const SelfCareShowScene({required this.length, required this.lead, required this.first, this.second});

  /// 장면 길이(초)
  final double length;

  /// 글을 먼저 읽게 두고 그림이 움직이기 시작하는 때(초)
  final double lead;

  /// 그림 위의 글 — 첫 부분과 잠시 뒤에 나오는 둘째 부분(번역 키)
  final String first;
  final String? second;
}

/// "나를 위한 안부" 움직이는 소개의 그림.
///
/// 영상 파일이 아니라 시간([time])으로 그리는 그림이다 — 글자를 언어마다 번역 키로 바꾸고, 앱 용량과
/// 인터넷을 쓰지 않는다. 좌표는 시안(가로 335)의 것을 그대로 쓰고 화면 폭에 맞춰 늘린다.
class SelfCareShowPainter extends CustomPainter {
  SelfCareShowPainter(this.time, {this.fontFamily}) : super(repaint: time);

  /// 지금 시각(초)
  final ValueNotifier<double> time;

  /// 앱의 다른 글자와 같은 글꼴
  final String? fontFamily;

  static const width = 335.0;
  static const height = 500.0;

  static const scenes = [
    SelfCareShowScene(length: 7, lead: 0.5, first: 'self_care_show_who'),
    SelfCareShowScene(length: 7.2, lead: 1.3, first: 'self_care_show_usual', second: 'self_care_show_usual_result'),
    SelfCareShowScene(length: 7.2, lead: 1.7, first: 'self_care_show_silent', second: 'self_care_show_silent_result'),
    SelfCareShowScene(length: 5.3, lead: 1, first: 'self_care_show_ok', second: 'self_care_show_ok_result'),
    SelfCareShowScene(length: 6.2, lead: 1.1, first: 'self_care_show_email', second: 'self_care_show_email_result'),
    SelfCareShowScene(length: 8, lead: 1.7, first: 'self_care_show_contact', second: 'self_care_show_contact_result'),
  ];

  static final List<double> starts = () {
    var at = 0.0;
    return [for (final s in scenes) (at += s.length) - s.length];
  }();
  static final double total = scenes.fold(0, (sum, s) => sum + s.length);

  static int sceneAt(double t) {
    for (var i = 0; i < scenes.length; i++) {
      if (t < starts[i] + scenes[i].length) return i;
    }
    return scenes.length - 1;
  }

  static const _ink = Color(0xFF1A1C1C);
  static const _teal = Color(0xFF00685E);
  static const _indigo = Color(0xFF4355B9);
  static const _red = Color(0xFFE4606D);
  static const _shade = Color(0x1F2B3766);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / width);
    canvas.translate(0, -8);
    _draw(_Pen(canvas, fontFamily), time.value);
    canvas.restore();
  }

  @override
  bool shouldRepaint(SelfCareShowPainter oldDelegate) => oldDelegate.time != time || oldDelegate.fontFamily != fontFamily;

  // ── 장면 ──

  void _draw(_Pen p, double t) {
    final a = starts[1], b = starts[2], c = starts[3], d = starts[4], e = starts[5];
    const x = 0.35; // 장면이 겹쳐 바뀌는 시간
    double enter(double at) => _k(t, at - x / 2, x, _io);
    if (t < a + x) p.layer(1 - enter(a), () => _who(p, t));
    p.at(0, 144, () {
      if (t > a - x && t < b + x) p.layer(math.min(enter(a), 1 - enter(b)), () => _usual(p, t, t - a - scenes[1].lead));
      if (t > b - x && t < d + x) p.layer(t > c ? 1 - enter(d) : enter(b), () => _ask(p, t));
      if (t > d - x && t < e + x) p.layer(math.min(enter(d), 1 - enter(e)), () => _email(p, t));
      if (t > e - x) p.layer(enter(e), () => _contact(p, t));
    });
  }

  /// 0 추천 — 나이가 다른 세 사람
  void _who(_Pen p, double t) {
    p.rect(0, 0, width, 516, const Color(0xFFFFE9C9));
    p.circle(168, 440, 210, const Color(0xFFFFDDB0));
    p.fill('M0 462 q168 -34 335 0 v54 h-335z', const Color(0xFF8CC78F));
    p.fill('M0 482 q168 -24 335 0 v34 h-335z', const Color(0xFF6FB57A));
    const people = [
      (72.0, 0.98, _Look(Color(0xFFE4606D), Color(0xFFBF4856), Color(0xFF4A3226))),
      (168.0, 1.05, _Look(Color(0xFF1F9E8D), Color(0xFF14796C), Color(0xFF3A2C28))),
      (262.0, 0.96, _Look(Color(0xFF6C7FD1), Color(0xFF5062B0), Color(0xFFD5D3D0))),
    ];
    for (final (i, (px, z, look)) in people.indexed) {
      final q = _k(t, .15 + i * .14, .55, _back);
      final y = _mix(560, const [486.0, 492.0, 486.0][i], q) + math.sin(t * 2.4 + i * 1.7) * 1.2;
      p.at(px, y, sx: i == 2 ? -z : z, sy: z, () {
        _person(
          p,
          look,
          arm: i == 1
              ? (-3, -84, 150 + (t < 2.2 ? 12 * math.sin(t * 7) : 0))
              : (-1, -82, 4 + 3 * math.sin(t * 2 + i)),
        );
      });
    }
    // 추천 네 줄 — 언어에 따라 길면 두 줄이 되고, 그만큼 아래 칸이 밀린다.
    final rows = [for (var i = 1; i <= 4; i++) 'self_care_show_who_$i'.tr];
    const gap = 8.0, maxHeight = 244.0;
    var font = 16.5;
    late List<TextPainter> texts;
    late List<double> heights;
    for (;; font -= .5) {
      texts = [for (final r in rows) p.layout(r, font, FontWeight.w700, _ink, maxWidth: 238, maxLines: 3, height: 1.36)];
      heights = [for (final text in texts) math.max(48, text.height + 25)];
      final fits = heights.reduce((v, h) => v + h) + gap * 3 <= maxHeight && !texts.any((text) => text.didExceedMaxLines);
      if (fits || font <= 11) break;
    }
    var top = 86.0;
    for (var i = 0; i < rows.length; i++) {
      final h = heights[i], at = .9 + i * .75;
      final q = _k(t, at, .45, _back);
      p.at(168, top + h / 2, s: _mix(.85, 1, q), o: _cl((t - at) * 7), () {
        p.rrect(-148, -h / 2 + 5, 296, h, 24, const Color(0x22A97433));
        p.rrect(-148, -h / 2, 296, h, 24, Colors.white);
        p.circle(-123, 0, 13, _teal);
        p.stroke('M-129 0l4.5 5l8-10', Colors.white, 3.4, reveal: _k(t, at + .25, .3));
        final rtl = p.direction == TextDirection.rtl;
        texts[i].paint(p.canvas, Offset(rtl ? 137 - texts[i].width : -101, -texts[i].height / 2));
      });
      top += h + gap;
    }
  }

  /// 1 휴대폰을 쓴 뒤 걷는다
  void _usual(_Pen p, double t, double r) {
    final m = math.max(0.0, r - 1.9), go = _k(r, 1.7, .5, _io);
    p.gradientRect(0, -144, width, 516, const [Color(0xFFA9DCF3), Color(0xFFFFF3CF)]);
    p.circle(284, 136, 44, const Color(0x55FFE48A));
    p.circle(284, 136, 28, const Color(0xFFFFD65C));
    p.at(22 - t * 1.5, 104, () {
      p.fill('M0 0a13 13 0 0 1 24-7 16 16 0 0 1 30 3 11 11 0 0 1 2 21h-54a9 9 0 0 1-2-17z', Colors.white);
    });
    p.at(226 - t, 150, s: .9, () {
      p.fill('M0 0a10 10 0 0 1 18-5 12 12 0 0 1 23 2 8 8 0 0 1 2 16h-42a7 7 0 0 1-1-13z', const Color(0xC4FFFFFF));
    });
    // 풍경이 옆으로 흐르며 되풀이된다
    for (var i = 0; i < 2; i++) {
      p.at(i * 335 - (m * 9) % 335, 0, () {
        p.fill(
          'M-1 300 V236 h1 q44 -44 92 -12 q40 -46 92 -10 q50 -36 92 2 q34 -22 59 20 V300z',
          const Color(0xFFB9DFC0),
        );
      });
    }
    for (var i = 0; i < 2; i++) {
      p.at(i * 400 - (m * 46) % 400, 0, () {
        _tree(p, 40, 306, .95, const Color(0xFF69B57B), const Color(0xFF4F9B66));
        _tree(p, 176, 306, .72, const Color(0xFF83C58D), const Color(0xFF64AC76));
        _tree(p, 300, 306, 1.06, const Color(0xFF5DAA74), const Color(0xFF458F5E));
      });
    }
    p.rect(0, 300, width, 72, const Color(0xFF7DBE7A));
    p.rect(0, 318, width, 26, const Color(0xFFF3E2B8));
    p.rect(0, 338, width, 6, const Color(0xFFDCC793));
    for (var i = 0; i < 3; i++) {
      p.at(i * 200 - (m * 88) % 200, 0, () {
        p.fill('M20 366q4-18 6 0q4-24 7 0q5-14 6 0z', const Color(0xFF4F9B66));
        p.circle(110, 358, 4, Colors.white);
        p.circle(122, 364, 4, const Color(0xFFFFD65C));
      });
    }
    p.at(150, 332, s: 1.12, () {
      _person(
        p,
        const _Look(Color(0xFF1F9E8D), Color(0xFF14796C), Color(0xFF3A2C28)),
        phase: m * 6.2,
        amp: go,
        arm: go < 1 ? (-1, -84, _mix(-74 + (r > 0 ? 2.5 * math.sin(t * 9) : 0), 0, go)) : null,
        phone: go < .6,
      );
    });
    _chip(p, 88, 40, _k(r, .2, .4, _back), 'self_care_show_phone_used'.tr, check: _k(r, 1, .2));
    final steps = _mix(0, 4260, _k(r, 2, 1.5, _io)).round();
    _chip(
      p,
      247,
      40,
      _k(r, 1.9, .4, _back),
      'self_care_show_steps'.trParams({'steps': NumberText.format(steps)}),
      feet: true,
      check: _k(r, 3.5, .2),
    );
    p.at(168, 96, s: _k(r, 3.9, .5, _back), o: _cl((r - 3.9) * 6), () {
      p.rrect(-86, -24, 172, 48, 24, _teal);
      p.circle(-60, 0, 13, Colors.white);
      p.stroke('M-66 0l4.5 5l8-10', _teal, 3.5);
      p.text('self_care_show_today_ok'.tr, 15, 6, 16.5, FontWeight.w700, Colors.white, center: true, maxWidth: 116);
    });
  }

  /// 2 매일 물어보기 → 3 괜찮아요
  void _ask(_Pen p, double t) {
    final b = starts[2], q = t - b - scenes[2].lead, r = t - starts[3] - scenes[3].lead;
    const cycle = 1.68; // 하루
    final n = ((q - .1) / cycle).floor().clamp(0, 2);
    final u = q - .1 - n * cycle;
    // 하루가 저물 때 알림이 온다
    var night = q < 0
        ? 0.0
        : n < 2 || u < 1.1
            ? _k(u, .15, .5, _io) * (1 - (n < 2 ? _k(u, 1.4, .3, _io) : 0))
            : 1.0;
    if (r > 1.9) night = 1 - _k(r, 1.9, .9, _io);
    _room(p, night, _cl(r > 0 ? .4 : u / cycle));
    p.rect(0, 330, width, 42, const Color(0xFFB98558));
    p.rect(0, 322, width, 12, const Color(0xFFD9A878));

    final ok = r > 1.75;
    p.at(86, 128, s: ok ? 1 + .1 * math.sin(math.pi * _cl((r - 1.75) / .35)) : 1, () {
      _calendar(p, n + 1, ok || q < .1 ? 1 : _k(u, 0, .3), ok: ok, check: _k(r, 1.75, .4));
    });

    final gone = 1 - _k(r, 1.7, .3);
    _chip(p, 88, 38, (q < 0 ? _k(t, b + .5, .4, _back) : 1) * gone, 'self_care_show_no_phone'.tr, off: true);
    _chip(p, 247, 38, (q < 0 ? _k(t, b + .75, .4, _back) : 1) * gone, 'self_care_show_no_steps'.tr, feet: true, off: true);

    final buzz = q > 0 && u > .55 && u < 1.05 && r < 0 ? math.sin(u * 75) * 2.6 : 0.0;
    p.at(168, 280, r: buzz, () {
      p.rrect(-56, -108, 130, 246, 24, const Color(0x26000000));
      p.rrect(-64, -120, 128, 250, 24, const Color(0xFF1D2130));
      p.gradientRect(-57, -113, 114, 236, const [Color(0xFF5366D3), Color(0xFF8E7CF0)], radius: 18);
      p.layer(_k(r, 1.7, .3), () {
        p.gradientRect(-57, -113, 114, 236, const [Color(0xFF0B8A7C), Color(0xFF3FB79F)], radius: 18);
      });
      p.rrect(-18, -107, 36, 9, 4.5, const Color(0xFF1D2130));
      p.stroke('M-25 36 l17 19 l34 -40', Colors.white, 11, reveal: _k(r, 1.95, .4));
    });
    if (buzz != 0) {
      p.at(168, 280, () {
        p.stroke('M-76 -40q-9 14 0 28M-88 -48q-14 22 0 44', _indigo, 4);
        p.stroke('M76 -40q9 14 0 28M88 -48q14 22 0 44', _indigo, 4);
      });
    }

    final inn = _k(u, .5, .4, _back), leave = n < 2 ? _k(u, 1.45, .2, _io) : 0.0, done = _k(r, 1.75, .3, _io);
    final noti = q < 0 ? 0.0 : _cl((u - .5) * 7) * (1 - leave) * (1 - done);
    p.at(168, _mix(172, 228, inn) - leave * 16, s: _mix(.9, 1, inn) - done * .12, o: noti, () {
      final h = _mix(76, 128, _k(r, .1, .35));
      p.rrect(-128, -28, 256, h, 20, const Color(0x24000000));
      p.rrect(-128, -38, 256, h, 20, Colors.white);
      p.rrect(-116, -23, 46, 46, 13, const Color(0xFFE6F3F0));
      p.at(-93, 1, s: 1.15, () => _heart(p, _red));
      p.text('app_name'.tr, -58, -5, 13, FontWeight.w400, const Color(0xFF6A6F6D), maxWidth: 176);
      p.text('self_care_show_ask_${n + 1}'.tr, -58, 17, 17, FontWeight.w800, _ink, maxWidth: 176);
      if (r >= .15) {
        final rise = _k(r, .15, .4, _back);
        final press = 1 - .06 * math.sin(math.pi * _cl((r - 1.4) / .3));
        p.at(0, _mix(-12, 0, rise), s: _mix(.9, 1, rise) * press, () {
          p.rrect(-112, 32, 224, 46, 14, _teal);
          p.text('self_care_show_ok_button'.tr, 0, 61, 17.5, FontWeight.w800, Colors.white, center: true, maxWidth: 200);
        });
      }
    });
    if (r > 1.5) {
      final ripple = _cl((r - 1.5) / .6);
      p.ring(188, 282, 10 + 70 * _out(ripple), 5, _teal.withValues(alpha: 1 - ripple));
    }
    for (var i = 0; i < 6; i++) {
      final z = _cl((r - 2 - i * .12) / 1.7);
      if (z <= 0 || z >= 1) continue;
      p.at(
        168 + (i - 2.5) * 36 + math.sin(z * 6 + i) * 8,
        210 - 150 * _out(z) - (i % 2) * 18,
        s: .9 + .35 * (i % 3) * .5,
        o: math.min(1, (1 - z) * 2),
        () => _heart(p, const [_red, Color(0xFFF2A65A), Color(0xFF1F9E8D)][i % 3]),
      );
    }
    if (r >= .55) {
      final h = _k(r, .6, .75, _io), away = _k(r, 2, .6, _io);
      final press = math.sin(math.pi * _cl((r - 1.35) / .35)) * 8;
      p.at(_mix(300, 196, h) + away * 90, _mix(424, 286, h) + away * 140 - press * .4, s: 1 - press * .006, r: -14, () {
        p.fill(
          'M-9 6 q0 -10 9 -10 q9 0 9 10 v34 q26 1 33 14 q8 16 1 46 l-3 70 h-58 l-4 -66 q-18 -14 -24 -34 q0 -9 9 -8 q9 2 19 14 l9 2z',
          const Color(0xFFF4C6A0),
        );
        p.fill(
          'M9 40 q26 1 33 14 q8 16 1 46 l-3 70 h-18 q10 -60 4 -92 q-4 -24 -17 -38z',
          const Color(0xFFE5AE86),
        );
        p.rrect(-6, -1, 12, 11, 5.5, const Color(0xFFFBE1CC));
        p.rect(-26, 128, 68, 60, const Color(0xFF1F9E8D));
        p.fill('M22 128h20v60h-24z', const Color(0xFF14796C));
      });
    }
  }

  /// 4 내 이메일 — 고장 난 휴대폰 옆의 노트북
  void _email(_Pen p, double t) {
    final r = math.max(0.0, t - starts[4] - scenes[4].lead);
    final n = math.min(5, 1 + (_cl(r / 1.9) * 4.999).floor()), u = (r / 1.9 * 5) % 1;
    _room(
      p,
      r < 1.9 ? .5 - .5 * math.cos(r / 1.9 * math.pi * 8) : _mix(0, .75, _k(r, 1.9, .7, _io)),
      _cl(u),
    );
    p.rect(0, 330, width, 42, const Color(0xFFB98558));
    p.rect(0, 322, width, 12, const Color(0xFFD9A878));
    p.at(86, 128, s: 1 + .1 * math.sin(math.pi * _cl((r - 1.55) / .35)), () {
      _calendar(p, n, r > 0 && r < 1.9 ? _cl(u * 4) : 1);
    });
    p.at(56, 274, r: -8, () {
      p.rrect(-27, -52, 62, 114, 13, const Color(0x2B000000));
      p.rrect(-32, -58, 64, 116, 13, const Color(0xFF1D2130));
      p.rrect(-27, -53, 54, 106, 9, const Color(0xFF3A4054));
      p.stroke(
        'M-27 -14 l17 9 l-5 14 l20 4 l9 26 M-10 -5 l14 -18 l-4 -20 M5 13 l22 -9',
        const Color(0xFFAEB6CC),
        1.8,
        round: false,
      );
      p.layer(math.sin(t * 7) > 0 ? 1 : .45, () {
        p.strokeRRect(-13, 20, 23, 13, 3, 2, Colors.white);
        p.rect(11.5, 24, 2.5, 5, Colors.white);
        p.rect(-10, 23, 4, 7, const Color(0xFFFF8A65));
      });
    });
    p.at(212, 250, () {
      p.fill('M-104 80h208l-16 8h-176z', const Color(0x30000000));
      p.rrect(-86, -58, 172, 124, 12, const Color(0xFF3B4258));
      p.rrect(-79, -51, 158, 110, 6, const Color(0xFFF3F5FF));
      p.fill('M-79 -45a6 6 0 0 1 6-6h146a6 6 0 0 1 6 6v14h-158z', _indigo);
      p.text('self_care_my_email'.tr, -69, -36, 12.5, FontWeight.w700, Colors.white, maxWidth: 138);
      final m = _k(r, 3.25, .45, _back);
      p.at(0, _mix(14, 0, m), s: _mix(.85, 1, m), o: _cl((r - 3.25) * 7), () {
        p.rrect(-69, -21, 138, 68, 9, Colors.white);
        p.at(-54, -5, s: .62, () => _heart(p, _red));
        p.text('self_care_show_ask_mail'.tr, -41, 0, 13.5, FontWeight.w800, _ink, maxWidth: 104);
        p.rrect(-58, 13, 116, 26, 8, _teal);
        p.text('self_care_show_ok_button'.tr, 0, 31, 13, FontWeight.w700, Colors.white, center: true, maxWidth: 104);
      });
      p.fill('M-108 66h216l-8 14h-200z', const Color(0xFFAEB6CC));
      p.fill('M-108 66h216l-2 4h-212z', const Color(0xFFD5DAE8));
    });
    if (r >= 2.1) {
      final f = _k(r, 2.1, 1.2, _io);
      final (x, y) = _curve(f, (262, 60), (300, 170), (212, 240));
      p.at(
        x,
        y,
        s: _mix(.35, 1, _cl(f * 2)) * (1 - _k(r, 3.2, .25, _io) * .5),
        r: _mix(-14, 4, f),
        o: 1 - _k(r, 3.2, .25),
        () => _envelope(p, 1.25),
      );
    }
  }

  /// 5 내가 고른 분
  void _contact(_Pen p, double t) {
    final r = t - starts[5] - scenes[5].lead;
    p.gradientRect(
      0,
      -144,
      width,
      516,
      const [Color(0xFFA5D3F2), Color(0xFFFFE3C2), Color(0xFFFFE3C2)],
      stops: const [0, .62, 1],
    );
    p.circle(66, _mix(160, 84, _k(r, 0, 1.8)), 26, const Color(0xFFFFCB5B));
    p.fill('M0 232 q70 -56 150 -22 t185 -30 v200 h-335z', const Color(0xFFA8D5B4));
    p.fill('M0 262 q100 -34 190 -4 t145 -22 v140 h-335z', const Color(0xFF86C48D));
    p.fill('M0 304 q120 -22 335 4 v70 h-335z', const Color(0xFF67AE73));
    p.stroke('M82 338 C140 354 190 332 244 338', const Color(0xFFF3E2B8), 17);

    const flight = [((196.0, 176.0), 40.0, 142.0), ((289.0, 206.0), 120.0, 171.0), ((238.0, 290.0), 190.0, 253.0)];
    bool lit(int i) => r > 1.85 + i * .22 + .95;
    _house(p, 196, 214, .6, const Color(0xFFFFF6E2), const Color(0xFFEBDDBF), const Color(0xFFD9756A), const Color(0xFFB7574F), lit(0));
    _house(p, 289, 252, .68, const Color(0xFFFDEBD8), const Color(0xFFE8CFB2), const Color(0xFF6C7FD1), const Color(0xFF5062B0), lit(1));
    _house(p, 238, 342, .78, const Color(0xFFF4F1FF), const Color(0xFFDBD5EF), const Color(0xFFE0A24C), const Color(0xFFBC8032), lit(2));
    _house(p, 78, 336, 1.12, const Color(0xFFFFFDF4), const Color(0xFFEDE3C9), const Color(0xFF1F9E8D), const Color(0xFF14796C), r > 5.2);

    for (var i = 0; i < 3; i++) {
      final g = _k(r, 1.85 + i * .22 + .95, .45, _back);
      p.at(flight[i].$1.$1, flight[i].$3, s: g, o: _cl((r - 1.85 - i * .22 - .95) * 7), () {
        final label = p.layout(
          const ['self_care_show_family', 'self_care_show_friend', 'self_care_show_neighbor'][i].tr,
          15.5,
          FontWeight.w800,
          _ink,
          fitWidth: 74,
        );
        final w = math.max(54.0, label.width + 24);
        p.rrect(-w / 2, -15, w, 30, 15, Colors.white);
        p.fill('M-5 14h10l-5 7z', Colors.white);
        label.paint(p.canvas, Offset(-label.width / 2, -label.height / 2));
      });
    }
    // 소식을 받은 사람이 찾아온다
    final walk = _cl((r - 3.5) / 1.7);
    p.at(_mix(214, 148, walk), 346 + math.sin(walk * 3) * 3, sx: -.56, sy: .56, o: _cl((r - 3.45) * 6), () {
      _person(
        p,
        const _Look(Color(0xFF6C7FD1), Color(0xFF5062B0), Color(0xFF5A3A22)),
        phase: r * 7.5,
        amp: walk < 1 ? 1 : 0,
      );
    });
    p.at(166, 50, s: _k(r, .15, .4, _back), o: _cl((r - .15) * 7), () {
      final label = p.layout(formatTimeOfDay(9, 0), 15.5, FontWeight.w800, _ink, fitWidth: 110);
      final w = math.max(116.0, label.width + 56);
      p.rrect(-w / 2, -19, w, 38, 19, Colors.white);
      p.ring(-w / 2 + 20, 0, 10.5, 3, _indigo);
      p.at(-w / 2 + 20, 0, () => p.stroke('M0 -6v6h-5', _indigo, 2.6));
      label.paint(p.canvas, Offset((34 - label.width) / 2, -label.height / 2));
    });
    final rise = _k(r, .4, .45, _back), gone = _k(r, 1.7, .4, _io);
    p.at(88, _mix(262, 176, rise) + gone * 14, s: _mix(.4, 1, rise) * (1 - gone * .55), r: -4, o: _cl((r - .4) * 7) * (1 - gone), () {
      p.rrect(-45, -53, 98, 112, 8, const Color(0x1F000000));
      p.rrect(-49, -60, 98, 112, 8, const Color(0xFFFFFDF6));
      p.text('self_care_show_my_note'.tr, -37, -39, 12.5, FontWeight.w800, _indigo, maxWidth: 76);
      for (final (i, (y, w)) in const [(-20, 70), (-4, 56), (12, 66), (28, 36)].indexed) {
        p.stroke('M-36 ${y}h$w', const Color(0xFF8A8F9C), 4.5, reveal: _k(r, .65 + i * .16, .25));
      }
    });
    for (var i = 0; i < 3; i++) {
      final at = 1.85 + i * .22;
      if (r < at) continue;
      final f = _k(r, at, 1.05, _io);
      final ((hx, hy), bend, _) = flight[i];
      final (x, y) = _curve(f, (88, 186), (170, bend), (hx, hy + 14));
      p.at(x, y, s: _mix(.6, 1, _cl(f * 3)), r: _mix(-12, 10, f), o: 1 - _k(r, at + .95, .2), () => _envelope(p, .86));
    }
    final beat = _k(r, 5.15, .5, _back);
    p.at(80, 212 + math.sin(t * 3) * 2, s: 1.7 * beat + (r > 5.6 ? .12 * math.sin(t * 6) : 0), o: _cl((r - 5.15) * 7),
        () => _heart(p, _red));
  }

  // ── 그림 조각 ──

  void _heart(_Pen p, Color color) => p.fill(
        'M0 9c-11-8-13-13-9-17 3.5-3.2 7.5-1.3 9 2 1.5-3.3 5.5-5.2 9-2 4 4 2 9-9 17z',
        color,
      );

  void _envelope(_Pen p, double scale) => p.at(0, 0, s: scale, () {
        p.rect(-19, -7, 42, 28, const Color(0x262B3766));
        p.rrect(-21, -14, 42, 28, 4, const Color(0xFFFFFDF6));
        p.stroke('M-21 10 L-5 -1 M21 10 L5 -1', const Color(0xFFD9CFB2), 1.6, round: false);
        p.stroke('M-20 -12 L0 4 L20 -12', const Color(0xFFC9BD9B), 2);
        p.fill(
          'M0 6.5c-5-3.6-6.5-6-4.5-8 1.6-1.5 3.6-.6 4.5 1 .9-1.6 2.9-2.5 4.5-1 2 2 .5 4.4-4.5 8z',
          _red,
        );
      });

  /// 휴대폰 사용·걸음 표시. [off]면 "없음"(회색), [check]는 확인 표시가 나타나는 정도.
  void _chip(_Pen p, double x, double y, double q, String label, {bool feet = false, bool off = false, double check = 0}) {
    final color = off ? const Color(0xFF8A8F8D) : _indigo;
    p.at(x, y, s: _mix(.8, 1, q), o: _cl(q * 5), () {
      p.rrect(-76, -17, 152, 42, 21, _shade);
      p.rrect(-76, -22, 152, 42, 21, Colors.white);
      if (feet) {
        p.at(-57, -1, s: .82, () {
          p.ellipse(-4, -2, 4, 6.5, color);
          p.ellipse(-4, 9, 3, 2.8, color);
          p.ellipse(6, -7, 4, 6.5, color);
          p.ellipse(6, 4, 3, 2.8, color);
        });
      } else {
        p.rrect(-65, -12, 16, 22, 3, color);
        p.rect(-62.5, -8, 11, 12, Colors.white);
      }
      final rtl = p.direction == TextDirection.rtl;
      final width = off ? 106.0 : 82.0;
      final text = p.layout(label, 15, FontWeight.w700, off ? const Color(0xFF5D625F) : _ink, fitWidth: width);
      text.paint(p.canvas, Offset(rtl ? -41 + width - text.width : -41, -1 - text.height / 2));
      p.layer(_cl(check * 5), () {
        p.circle(57, -1, 11, _teal);
        p.stroke('M52 -1l4 4.5l7-8.5', Colors.white, 3);
      });
    });
  }

  void _tree(_Pen p, double x, double y, double s, Color light, Color dark) => p.at(x, y, s: s, () {
        p.rrect(-3.5, -26, 7, 28, 3, const Color(0xFF8A6246));
        p.ellipse(0, -48, 22, 27, light);
        p.fill('M0 -75a22 27 0 0 1 0 54c9-9 12-18 12-27s-3-18-12-27z', dark);
      });

  /// [phase]·[amp]는 걷는 걸음과 폭, [arm]은 앞팔의 자리와 각도(걷기 대신), [phone]은 손에 든 휴대폰.
  void _person(_Pen p, _Look look, {double phase = 0, double amp = 0, (double, double, double)? arm, bool phone = false}) {
    final s = math.sin(phase) * amp, up = -math.cos(phase).abs() * 2.5 * amp;
    const skin = Color(0xFFF4C6A0), skinShade = Color(0xFFE5AE86);
    p.ellipse(0, 3, 27, 5, const Color(0x2E1D3A2A));
    p.at(3, -82 + up, r: -s * 25, () {
      p.stroke('M0 0 L0 30', look.coatShade, 11);
      p.circle(0, 35, 5.5, skinShade);
    });
    p.at(-2, -50, r: s * 27, () {
      p.stroke('M0 0 L0 40', const Color(0xFF26315F), 12);
      p.fill('M-4 46h14a5 5 0 0 0-5-6h-9z', const Color(0xFFF4F1E6));
    });
    p.at(2, -50, r: -s * 27, () {
      p.stroke('M0 0 L0 40', const Color(0xFF33407A), 12);
      p.fill('M-4 46h14a5 5 0 0 0-5-6h-9z', Colors.white);
    });
    p.at(0, up, () {
      p.fill('M-15 -92 q15 -9 30 0 q5 24 3 46 q-18 6 -36 0 q-2 -22 3 -46z', look.coat);
      p.fill('M3 -96 q7 1 12 4 q5 24 3 46 q-7 2.5 -14 3 q6 -26 -1 -53z', look.coatShade);
      p.rrect(-5, -104, 10, 13, 5, skinShade);
      p.circle(1, -118, 18, skin);
      p.fill('M19 -116 a18 18 0 0 1 -14 15 q7 -8 5 -17z', skinShade);
      p.fill(
        'M-18 -114 q-3 -25 19 -25 q17 0 19 15 q-13 4 -24 -2 q-2 9 -7 10 q0 6 -2 8 q-4 -2 -5 -6z',
        look.hair,
      );
      p.circle(11, -117, 1.9, const Color(0xFF2A2320));
      p.stroke('M7 -108 q4 3 8 0', const Color(0xFF9C5A3C), 1.8);
      p.circle(5, -111, 3, const Color(0x73F09A86));
    });
    final (ax, ay, deg) = arm ?? (-1.0, -82 + up, s * 25);
    p.at(ax, ay, r: deg, () {
      p.stroke('M0 0 L0 30', look.coat, 11);
      p.stroke('M-2 0 L-2 30', const Color(0x22FFFFFF), 4);
      p.circle(0, 35, 5.5, skin);
      if (phone) {
        p.at(0, 36, r: -62, () => p.rrect(1, -10, 8, 21, 2.5, const Color(0xFF1D2130)));
      }
    });
  }

  void _house(_Pen p, double x, double y, double s, Color wall, Color wallShade, Color roof, Color roofShade, bool lit) =>
      p.at(x, y, s: s, () {
        p.ellipse(4, 1, 50, 6, const Color(0x2B1D3A2A));
        p.rect(22, -92, 12, 28, roofShade);
        p.fill('M-38 -52 L0 -84 L38 -52 V0 H-38z', wall);
        p.fill('M12 -74 L38 -52 V0 H12z', wallShade);
        p.fill('M-48 -48 L0 -90 L48 -48 L41 -41 L0 -76 L-41 -41z', roof);
        p.fill('M0 -90 L48 -48 L41 -41 L0 -76z', roofShade);
        p.rrect(-27, -38, 22, 20, 3, lit ? const Color(0xFFFFD65C) : const Color(0xFF8FA3C4));
        p.stroke('M-16 -38v20M-27 -28h22', Colors.white, 2, round: false);
        p.rrect(6, -34, 19, 34, 3, const Color(0xFF7A4E3A));
        p.circle(20, -16, 1.6, const Color(0xFFF4D58A));
      });

  /// 방의 낮과 밤 — [night] 0 낮, 1 밤. 해는 [day]로 지나간다.
  void _room(_Pen p, double night, double day) {
    Color tone(int light, int dark) => Color.lerp(Color(light), Color(dark), night)!;
    p.rect(0, -144, width, 516, tone(0xFFFCE7C8, 0xFFE3D6EA));
    p.rect(0, 292, width, 80, tone(0xFFEFCFA3, 0xFFCDB9D4));
    p.rect(0, 288, width, 6, const Color(0x55FFFFFF));
    p.at(206, 70, () {
      p.rrect(-1, 3, 112, 112, 10, const Color(0x1C000000));
      p.rrect(-5, -5, 112, 112, 10, Colors.white);
      p.canvas.save();
      p.canvas.clipRRect(RRect.fromLTRBR(0, 0, 102, 102, const Radius.circular(5)));
      p.rect(0, 0, 102, 102, tone(0xFFA9DCF3, 0xFF27316B));
      p.layer(night, () {
        for (final (x, y, r) in const [(20.0, 22.0, 1.6), (46.0, 14.0, 1.2), (84.0, 32.0, 1.7), (66.0, 46.0, 1.1), (28.0, 50.0, 1.2)]) {
          p.circle(x, y, r, Colors.white);
        }
      });
      p.circle(24 + 54 * day, 30 + 118 * night, 13, tone(0xFFFFD65C, 0xFFFF9D5C));
      p.circle(70, 34 + 90 * (1 - night), 11, const Color(0xFFFFF3C9));
      p.fill('M0 86 q24 -18 52 -6 t50 -6 v30 h-102z', tone(0xFF86C48D, 0xFF33527A));
      p.canvas.restore();
      p.stroke('M51 0v102M0 51h102', Colors.white, 5, round: false);
      p.rrect(-12, 106, 126, 9, 4, const Color(0xFFF6EEDA));
    });
  }

  /// 소식이 없는 날을 세는 달력 — [flip]은 숫자가 넘어간 정도.
  void _calendar(_Pen p, int day, double flip, {bool ok = false, double check = 0}) {
    p.rrect(-44, -38, 98, 104, 13, _shade);
    p.rrect(-49, -47, 98, 104, 13, Colors.white);
    p.fill('M-49 -20v-14a13 13 0 0 1 13-13h72a13 13 0 0 1 13 13v14z', ok ? _teal : _red);
    p.circle(-24, -47, 4.5, const Color(0xFF33407A));
    p.circle(24, -47, 4.5, const Color(0xFF33407A));
    p.text(
      (ok ? 'self_care_show_confirmed' : 'self_care_show_no_news').tr,
      0,
      -27,
      13,
      FontWeight.w700,
      Colors.white,
      center: true,
      maxWidth: 90,
    );
    if (ok) {
      p.stroke('M-19 18 l12 13 l25 -29', _teal, 9, reveal: check);
      return;
    }
    p.at(0, 18 * (1 - flip), sx: 1, sy: _mix(.1, 1, _cl(flip)), () {
      final label = NumberText.isArabic
          ? NumberText.trAr('self_care_days', 'days', day)
          : NumberText.tr('self_care_days', 'days', day);
      p.text(label, 0, 31, 40, FontWeight.w800, _ink, center: true, maxWidth: 86);
    });
  }

  // ── 움직임 계산 ──

  static double _cl(double v) => v.clamp(0.0, 1.0);
  static double _mix(double a, double b, double x) => a + (b - a) * x;
  static double _out(double x) => 1 - math.pow(1 - x, 3).toDouble();
  static double _io(double x) => x < .5 ? 4 * x * x * x : 1 - math.pow(-2 * x + 2, 3) / 2;

  /// 살짝 지나쳤다가 돌아오는 움직임
  static double _back(double x) => 1 + 2.9 * math.pow(x - 1, 3) + 1.9 * math.pow(x - 1, 2);

  /// [at]초에 시작해 [length]초 동안 0 → 1
  static double _k(double t, double at, double length, [double Function(double) ease = _out]) =>
      ease(_cl((t - at) / length));

  static (double, double) _curve(double f, (double, double) a, (double, double) b, (double, double) c) {
    double at(double a, double b, double c) => (1 - f) * (1 - f) * a + 2 * f * (1 - f) * b + f * f * c;
    return (at(a.$1, b.$1, c.$1), at(a.$2, b.$2, c.$2));
  }
}

class _Look {
  const _Look(this.coat, this.coatShade, this.hair);

  final Color coat;
  final Color coatShade;
  final Color hair;
}

/// 시안(SVG)의 그리기 명령을 캔버스로 옮기는 도구
class _Pen {
  _Pen(this.canvas, this.fontFamily);

  final Canvas canvas;
  final String? fontFamily;

  static final _paths = <String, Path>{};

  final direction = Get.locale?.languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr;

  static Path _path(String d) => _paths.putIfAbsent(d, () {
        final path = Path();
        writeSvgPathDataToPath(d, _PathWriter(path));
        return path;
      });

  /// ([x], [y])로 옮겨 [r]도 돌리고 [s]배로 그린다. [o]는 묶음 전체의 진하기.
  void at(double x, double y, VoidCallback draw, {double s = 1, double? sx, double? sy, double r = 0, double o = 1}) {
    canvas
      ..save()
      ..translate(x, y);
    if (r != 0) canvas.rotate(r * math.pi / 180);
    if (s != 1 || sx != null || sy != null) canvas.scale(sx ?? s, sy ?? s);
    layer(o, draw);
    canvas.restore();
  }

  void layer(double opacity, VoidCallback draw) {
    if (opacity <= .003) return;
    if (opacity >= .997) return draw();
    canvas.saveLayer(null, Paint()..color = Colors.black.withValues(alpha: opacity));
    draw();
    canvas.restore();
  }

  static Paint _paint(Color color) => Paint()..color = color;

  void fill(String d, Color color) => canvas.drawPath(_path(d), _paint(color));

  /// [reveal]만큼만 앞에서부터 그린다(체크 표시가 그려지는 효과).
  void stroke(String d, Color color, double width, {bool round = true, double reveal = 1}) {
    if (reveal <= 0) return;
    var path = _path(d);
    if (reveal < 1) {
      final part = Path();
      for (final metric in path.computeMetrics()) {
        part.addPath(metric.extractPath(0, metric.length * reveal), Offset.zero);
      }
      path = part;
    }
    canvas.drawPath(
      path,
      _paint(color)
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = round ? StrokeCap.round : StrokeCap.butt
        ..strokeJoin = round ? StrokeJoin.round : StrokeJoin.miter,
    );
  }

  void rect(double x, double y, double w, double h, Color color) =>
      canvas.drawRect(Rect.fromLTWH(x, y, w, h), _paint(color));

  static RRect _round(double x, double y, double w, double h, double radius) =>
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(math.min(radius, math.min(w, h) / 2)));

  void rrect(double x, double y, double w, double h, double radius, Color color) =>
      canvas.drawRRect(_round(x, y, w, h, radius), _paint(color));

  void strokeRRect(double x, double y, double w, double h, double radius, double line, Color color) => canvas.drawRRect(
        _round(x, y, w, h, radius),
        _paint(color)
          ..style = PaintingStyle.stroke
          ..strokeWidth = line,
      );

  void gradientRect(double x, double y, double w, double h, List<Color> colors, {double radius = 0, List<double>? stops}) =>
      canvas.drawRRect(
        _round(x, y, w, h, radius),
        Paint()..shader = ui.Gradient.linear(Offset(x, y), Offset(x, y + h), colors, stops),
      );

  void circle(double x, double y, double r, Color color) => canvas.drawCircle(Offset(x, y), r, _paint(color));

  void ring(double x, double y, double r, double line, Color color) => canvas.drawCircle(
        Offset(x, y),
        r,
        _paint(color)
          ..style = PaintingStyle.stroke
          ..strokeWidth = line,
      );

  void ellipse(double x, double y, double rx, double ry, Color color) =>
      canvas.drawOval(Rect.fromCenter(center: Offset(x, y), width: rx * 2, height: ry * 2), _paint(color));

  static final _texts = <(String, double, FontWeight, Color, double, TextDirection), TextPainter>{};

  /// 글자를 준비한다. [fitWidth]를 주면 한 줄로 그 폭에 들어갈 때까지 글자를 줄이고, [maxWidth]를 주면 줄을 바꾼다.
  TextPainter layout(
    String text,
    double size,
    FontWeight weight,
    Color color, {
    double? fitWidth,
    double? maxWidth,
    int maxLines = 1,
    double? height,
  }) {
    final key = (text, size, weight, color, fitWidth ?? maxWidth ?? 0, direction);
    final cached = _texts[key];
    if (cached != null) return cached;
    TextPainter make(double fontSize) => TextPainter(
          text: TextSpan(
            text: text,
            style: TextStyle(
              fontFamily: fontFamily,
              fontSize: fontSize,
              fontWeight: weight,
              color: color,
              height: height,
            ),
          ),
          textDirection: direction,
          maxLines: maxLines,
        )..layout(maxWidth: maxWidth ?? double.infinity);
    var painter = make(size);
    if (fitWidth != null && painter.width > fitWidth) painter = make(size * fitWidth / painter.width * .99);
    // 세는 숫자처럼 계속 바뀌는 글자로 끝없이 쌓이지 않게 한다.
    if (_texts.length > 300) _texts.clear();
    return _texts[key] = painter;
  }

  /// 글자 밑선이 [y]에 오게 쓴다. [center]면 [x]가 가운데.
  void text(
    String value,
    double x,
    double y,
    double size,
    FontWeight weight,
    Color color, {
    bool center = false,
    required double maxWidth,
  }) {
    final painter = layout(value, size, weight, color, fitWidth: maxWidth);
    final left = center
        ? x - painter.width / 2
        : direction == TextDirection.rtl
            ? x + maxWidth - painter.width
            : x;
    painter.paint(canvas, Offset(left, y - painter.computeDistanceToActualBaseline(TextBaseline.alphabetic)));
  }
}

class _PathWriter extends PathProxy {
  _PathWriter(this._path);

  final Path _path;

  @override
  void moveTo(double x, double y) => _path.moveTo(x, y);

  @override
  void lineTo(double x, double y) => _path.lineTo(x, y);

  @override
  void cubicTo(double x1, double y1, double x2, double y2, double x3, double y3) =>
      _path.cubicTo(x1, y1, x2, y2, x3, y3);

  @override
  void close() => _path.close();
}
