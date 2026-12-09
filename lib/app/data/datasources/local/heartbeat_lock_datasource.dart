import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart' as sql;
import 'package:sqflite/sqflite.dart' show DatabaseException;

/// heartbeat 전송 시작 직전 획득하는 cross-isolate atomic 락.
///
/// Android WorkManager는 워커(one-off / periodic)마다 새 FlutterEngine/isolate를
/// 생성하므로 Dart static 플래그·SharedPreferences 기반 mutex는 cross-isolate에서
/// CAS(compare-and-swap)가 아니다. 두 isolate가 같은 ms에 `reload → get → save`를
///수행하면 둘 다 in_flight=null을 보고 둘 다 save해 락이 무력화된다.
///
/// 이 datasource는 SQLite `UNIQUE` 제약 + **단일 `INSERT` 문**을 cross-isolate 원자 연산으로 쓴다.
/// 동시에 여러 isolate가 같은 키를 `INSERT`해도 하나만 성공하고 나머지는 `UNIQUE` 예외로 실패한다.
///
/// ⚠️ **트랜잭션으로 묶지 말 것, 연결을 닫지 말 것, `singleInstance: false`로 바꾸지 말 것**
/// (2026-11-30 샤오미 실측 + 에뮬레이터에서 isolate 3개 동시 진입으로 재현). sqflite(Android)의 실제 구조:
///   - 같은 경로의 연결은 **프로세스 전체에서 하나로 공유**된다(네이티브 `_singleInstancesByPath`가 static —
///     워커 isolate·엔진을 가리지 않는다). 그래서
///       · 호출마다 `close()`하면 먼저 끝난 워커가 남의 연결까지 닫는다 → `database_closed 1`
///         (11-30 20:08 샤오미: `lock-held` 스킵이어야 할 워커 둘이 에러)
///       · Dart `transaction()`은 isolate 안에서만 줄을 세우므로, 공유 연결 위에서 두 isolate의
///         트랜잭션이 섞인다 → `no current transaction` 에러로 **잡은 워커가 실패로 착각하고 아무도 안 보냄**
///         (에뮬레이터 재현 — 가장 위험한 경우)
///   - 네이티브 작업 스레드는 프로세스에 **하나**(`THREAD_COUNT = 1`)다. 동시 첫 열기에서 연결이 여러 개
///     생기면(공유 목록 등록이 열기 완료 뒤라 경합), 트랜잭션을 쥔 연결의 COMMIT이 busy 대기 중인 다른 연결
///     뒤에 줄 서서 **교착** → 예전 코드에서 4분 29초 정지 후 `SQLITE_BUSY`(에뮬레이터 실측).
/// 단일 문(자동 커밋)은 그 한 스레드 위에서 끝까지 실행되므로 연결이 몇 개든 문장 사이에 잠금을 쥐지 않는다
/// — 교착·섞임이 원천적으로 없다.
///
/// ⚠️ **Kotlin v2(`HeartbeatSharedLock.kt`)도 이 표에 같은 키로 INSERT한다**(2026-12-09 — v2 전송 중에 들어온
/// 알람 경로가 같은 키를 또 보낸 삼성 실측). 파일 이름·표·열·TTL(30초)·키 형식(`yyyy-MM-dd_HH:mm`)·
/// `acquired_at`의 벽시계 ms 눈금을 바꾸면 **양쪽을 함께** 바꿀 것. DB 생성은 이 클래스만 한다(Kotlin은 만들지 않는다).
class HeartbeatLockDatasource {
  static const _dbName = 'heartbeat_locks.db';
  static const _table = 'heartbeat_locks';

  /// 크래시 isolate가 남긴 락을 새 진입자가 이어받기 위한 TTL (ms).
  /// 정상 전송은 센서/API 포함 최대 ~15초 내 끝나므로 30초면 충분하다.
  static const _ttlMs = 30000;

  /// isolate당 한 번 열고 **닫지 않는다**(이유는 클래스 주석). 열기 실패는 캐시하지 않는다.
  static Future<sql.Database>? _dbFuture;

  static Future<sql.Database> _db() {
    return _dbFuture ??= _open().then((db) => db, onError: (Object e) {
      _dbFuture = null;
      throw e;
    });
  }

  static Future<sql.Database> _open() async {
    final path = '${await sql.getDatabasesPath()}/$_dbName';
    return sql.openDatabase(
      path,
      version: 1,
      // 다른 isolate가 writer lock을 잡고 있을 때 SQLITE_BUSY를 바로 던지지 않고
      // 최대 5초까지 SQLite 내부에서 재시도하게 한다. 대부분의 동시 INSERT 경합은
      // 이 구간 안에 UniqueConstraintError(=다른 isolate가 먼저 INSERT 성공)로
      // 자연 수렴해 catch 블록의 단일 경로로 처리된다.
      //
      // ⚠️ Android sqflite는 값을 반환하는 PRAGMA를 `execute()`로 실행하면
      // "Queries can be performed using SQLiteDatabase query or rawQuery methods only"
      // 에러로 거부한다. `rawQuery()`를 사용해야 한다 (iOS는 어느 쪽도 OK).
      onConfigure: (db) async {
        await db.rawQuery('PRAGMA busy_timeout = 5000');
      },
      onCreate: (db, _) async {
        await db.execute(
          'CREATE TABLE $_table ('
          'scheduled_key TEXT PRIMARY KEY, '
          'acquired_at INTEGER NOT NULL'
          ')',
        );
      },
    );
  }

  /// 락 획득 시도. 성공 시 true, 이미 다른 isolate가 잡고 있으면 false.
  ///
  /// 호출 직전 TTL(30s) 초과한 stale 행을 일괄 삭제해 크래시한 이전 isolate가
  /// 남긴 락을 새 진입자가 이어받을 수 있게 한다. 청소와 INSERT는 **각각 단일 문**이다 — 청소는 30초 넘은
  /// 행만 지우므로 방금 다른 isolate가 넣은 행을 지울 수 없고, 원자성은 INSERT 한 문이 책임진다.
  /// 직전 [tryAcquire]가 `false`를 반환한 사유 — 진단 로그 전용(판정에 쓰지 말 것).
  ///
  /// `false`는 "다른 isolate가 이미 잡았다"(정상 CAS)와 "DB가 잠겨 못 잡았다"를 한 값으로
  /// 뭉친다. 호출부가 이걸 로그에 실어야 둘을 사후에 가를 수 있다 — 2026-10-14 실측에서
  /// 워커가 떴는데 전송 바이트 0·실패 알림 없이 끝났고, 이 구분이 없어 원인을 못 좁혔다.
  ///   - `lock-held`      : UNIQUE 충돌 — 다른 isolate가 같은 키를 이미 잡았다
  ///   - `lock-busy`      : busy_timeout(5초)을 넘겼다(DB 최초 생성 중에만 생길 수 있다)
  ///   - `lock-open-busy` : DB open 단계에서 busy
  String? lastSkipReason;

  Future<bool> tryAcquire(String scheduledKey) async {
    lastSkipReason = null;
    final sql.Database db;
    try {
      db = await _db();
    } on DatabaseException catch (e) {
      // sqflite는 open 과정에서 내부적으로 'BEGIN EXCLUSIVE' 트랜잭션을 실행하는데,
      // 다른 isolate가 이미 writer lock을 잡고 있으면 busy_timeout(5s)을 넘겨도
      // SQLITE_BUSY로 실패할 수 있다. 이 경로도 "다른 isolate가 먼저 잡았다"는
      // 의미이므로 UniqueConstraintError와 동일하게 false 반환으로 처리한다.
      if (_isBusyError(e)) {
        debugPrint('[HeartbeatLock] DB open busy — 스킵 ($scheduledKey)');
        lastSkipReason = 'lock-open-busy';
        return false;
      }
      rethrow;
    }
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    try {
      // TTL 초과분(크래시한 isolate가 남긴 행·지난 날짜 행) 청소 — 단일 문
      await db.delete(
        _table,
        where: 'acquired_at < ?',
        whereArgs: [nowMs - _ttlMs],
      );
      // ★ CAS — 단일 INSERT. 트랜잭션으로 감싸지 말 것(클래스 주석)
      await db.insert(_table, {
        'scheduled_key': scheduledKey,
        'acquired_at': nowMs,
      });
      debugPrint('[HeartbeatLock] 락 획득 ($scheduledKey)');
      return true;
    } on DatabaseException catch (e) {
      // UniqueConstraint: 다른 isolate가 이미 INSERT 성공 (CAS 본래 경로)
      // SQLITE_BUSY / "database is locked": 다른 연결이 DB 최초 생성(open의 버전 설정 트랜잭션)
      //   중일 때만 생긴다. 그 연결이 곧 락을 잡으므로 "나는 전송 안 함"으로 처리한다.
      if (e.isUniqueConstraintError() || _isBusyError(e)) {
        debugPrint('[HeartbeatLock] 다른 isolate 전송 중 — 스킵 ($scheduledKey)');
        lastSkipReason =
            e.isUniqueConstraintError() ? 'lock-held' : 'lock-busy';
        return false;
      }
      rethrow;
    }
  }

  static bool _isBusyError(DatabaseException e) {
    final msg = e.toString();
    return msg.contains('SQLITE_BUSY') || msg.contains('database is locked');
  }

  /// 락 해제 (전송 완료 or 실패 후 finally에서 호출)
  ///
  /// 예외를 밖으로 던지지 않는다 — 전송 경로의 `finally`에서 불리므로, 여기서 던지면 **이미 끝난
  /// 전송**이 `execute()`에서 예외로 바뀐다. 해제에 실패한 행은 다음 진입자의 TTL(30초) 청소가 지운다.
  Future<void> release(String scheduledKey) async {
    try {
      final db = await _db();
      await db.delete(
        _table,
        where: 'scheduled_key = ?',
        whereArgs: [scheduledKey],
      );
    } on DatabaseException catch (e) {
      debugPrint('[HeartbeatLock] 해제 실패 — TTL 청소에 맡김 ($scheduledKey): $e');
    }
  }

  /// 탈퇴/모드변경/G+S 비활성화 시 전체 청소
  Future<void> clearAll() async {
    final db = await _db();
    await db.delete(_table);
  }
}
