import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:anbucheck/app/core/translations/app_translations.dart';
import 'package:anbucheck/app/modules/self_care_setup/views/self_care_show_film.dart';
import 'package:anbucheck/app/modules/self_care_setup/views/self_care_show_painter.dart';

/// 3D 소개의 글자 자리(json)가 장면 시간표와 맞고, 모든 언어의 글을 쓸 수 있는지.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final tracks = SelfCareShowTracks.fromJson(
      jsonDecode(File('assets/video/self_care_show.json').readAsStringSync()) as Map<String, dynamic>);

  test('영상과 글자 자리가 장면이 끝날 때까지 이어진다', () {
    expect(File('assets/video/self_care_show.mp4').existsSync(), isTrue);
    final last = tracks.labels.map((l) => l.from + l.values.length ~/ 9).reduce((a, b) => a > b ? a : b);
    expect(last / tracks.fps, greaterThanOrEqualTo(SelfCareShowPainter.total));
  });

  for (final locale in AppTranslations().keys.keys) {
    test('모든 자리에 글을 쓴다 — $locale', () {
      Get.clearTranslations();
      Get.addTranslations(AppTranslations().keys);
      final parts = locale.split('_');
      Get.locale = Locale(parts[0], parts[1]);
      final time = ValueNotifier<double>(0);
      final painter = SelfCareShowTextPainter(time, tracks);
      for (var t = 0.0; t < SelfCareShowPainter.total; t += .25) {
        time.value = t;
        final recorder = ui.PictureRecorder();
        painter.paint(Canvas(recorder), const Size(335, 500));
        recorder.endRecording().dispose();
      }
      time.dispose();
    });
  }
}
