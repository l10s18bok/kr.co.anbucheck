import 'package:anbucheck/app/core/services/app_open_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('열 때마다 서버에 알린다 — 하루 1회로 거르지 않는다', () async {
    final sent = <String>[];
    for (var i = 0; i < 3; i++) {
      await AppOpenService.report(readToken: () async => 'tok', send: (t) async => sent.add(t));
    }
    expect(sent, ['tok', 'tok', 'tok']);
  });

  test('실패해도 앱을 막지 않고, 다음에 열 때 다시 보낸다', () async {
    var tries = 0;
    Future<void> send(String _) async {
      if (++tries == 1) throw Exception('통신 실패');
    }

    await AppOpenService.report(readToken: () async => 'tok', send: send);
    await AppOpenService.report(readToken: () async => 'tok', send: send);
    expect(tries, 2);
  });

  test('가입 전이면 부르지 않는다', () async {
    var called = false;
    await AppOpenService.report(readToken: () async => null, send: (_) async => called = true);
    expect(called, isFalse);
  });
}
