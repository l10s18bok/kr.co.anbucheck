package kr.co.anbucheck.live

import android.content.ContentValues
import android.content.Context
import android.database.DatabaseErrorHandler
import android.database.sqlite.SQLiteCantOpenDatabaseException
import android.database.sqlite.SQLiteConstraintException
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteDatabaseLockedException
import android.database.sqlite.SQLiteException
import android.util.Log

/**
 * Dart `HeartbeatLockDatasource`(`heartbeat_locks.db`)와 **같은 SQLite 락**에 Kotlin v2가 참여한다.
 *
 * 왜: Dart 경로(알람이 띄운 워커·one-off·periodic·포그라운드)는 이 락으로 서로를 막지만 Kotlin v2는
 * 락 밖이었다. "보냄" 마커는 **전송 성공 뒤에만** 생기므로, v2 전송이 진행 중인 1~2초 사이에 Dart가
 * 마커를 보면 둘 다 보낸다(2026-12-09 삼성 실측: v2 수신 1초 뒤 알람 경로 BEGIN → 같은 키 POST 2회,
 * 서버 dedup이 둘째를 거름). 같은 키(`yyyy-MM-dd_HH:mm`)로 같은 표에 INSERT해 네 경로 모두를 하나의
 * CAS로 묶는다.
 *
 * ⚠️ 지킬 것 (Dart 쪽 클래스 주석의 실측 사고와 같은 이유):
 *  - **DB를 만들지 않는다.** 파일이 없으면 [Acquire.NO_DB] — 호출부는 지금처럼 락 없이 보낸다.
 *    Kotlin이 먼저 만들면 sqflite의 `onCreate`(user_version 0일 때 CREATE TABLE)가 "이미 있음"으로 실패한다.
 *    `journal_mode`·`user_version`도 건드리지 않는다.
 *  - **트랜잭션 없이 단일 문만**(청소 DELETE, INSERT, 해제 DELETE). 락을 쥔 채 기다리는 문장이 없으니
 *    sqflite 연결과 교착할 수 없다. 이 연결은 sqflite의 공유 연결과 **별개**라 열고 닫아도 Dart에 영향 없다.
 *  - `acquired_at`은 **벽시계**(`System.currentTimeMillis`)다 — Dart TTL 청소(`now - 30000`)와 같은 눈금이어야
 *    한다. `elapsedRealtime`을 넣으면 Dart가 그 행을 즉시 지워 락이 소리 없이 무력화된다.
 *  - 손상 처리기는 **아무것도 하지 않는다** — 안드로이드 기본 처리기는 손상 판정 시 파일을 지운다.
 */
class HeartbeatSharedLock(private val context: Context) {

    enum class Acquire {
        /** 락을 잡았다 — 끝나면 [release]. */
        ACQUIRED,
        /** 다른 경로가 같은 키를 잡고 있다(UNIQUE 충돌) 또는 그 순간 DB가 쓰기 중(busy). */
        HELD,
        /** 락 DB·표가 아직 없다(Dart가 한 번도 보내지 않은 기기). */
        NO_DB,
        /** 그 밖의 오류 — 호출부는 락 없이 보낸다(의심스러우면 보내는 쪽으로 실패). */
        ERROR,
    }

    private var db: SQLiteDatabase? = null

    /** 직전 [tryAcquire]의 실패 사유 — 진단 로그 전용. */
    var lastError: String? = null
        private set

    fun tryAcquire(scheduledKey: String): Acquire {
        lastError = null
        val d = db ?: run {
            val file = context.getDatabasePath(DB_NAME)
            if (!file.exists()) return Acquire.NO_DB
            try {
                // OPEN_READWRITE만 — CREATE_IF_NECESSARY를 주지 않는다(위 주석).
                SQLiteDatabase.openDatabase(file.path, null, SQLiteDatabase.OPEN_READWRITE, NO_OP_ERROR_HANDLER)
                    .also { db = it }
            } catch (e: SQLiteDatabaseLockedException) {
                lastError = "open-busy"
                return Acquire.HELD
            } catch (e: SQLiteCantOpenDatabaseException) {
                lastError = "open: ${e.message}"
                return Acquire.NO_DB
            } catch (e: Exception) {
                lastError = "open: ${e.javaClass.simpleName}: ${e.message}"
                return Acquire.ERROR
            }
        }
        val nowMs = System.currentTimeMillis()
        return try {
            // TTL 초과분(죽은 경로가 남긴 행·지난 날짜 행) 청소 — 단일 문. 30초 넘은 행만 지우므로 방금
            // 다른 경로가 넣은 행은 지울 수 없다.
            d.execSQL("DELETE FROM $TABLE WHERE acquired_at < ?", arrayOf<Any>(nowMs - TTL_MS))
            // ★ CAS — 단일 INSERT. insertOrThrow여야 UNIQUE 충돌을 예외로 구분할 수 있다(insert()는 -1만 준다).
            d.insertOrThrow(TABLE, null, ContentValues().apply {
                put("scheduled_key", scheduledKey)
                put("acquired_at", nowMs)
            })
            Acquire.ACQUIRED
        } catch (e: SQLiteConstraintException) {
            Acquire.HELD
        } catch (e: SQLiteDatabaseLockedException) {
            lastError = "busy"
            Acquire.HELD
        } catch (e: SQLiteException) {
            lastError = "${e.javaClass.simpleName}: ${e.message}"
            if (e.message?.contains("no such table") == true) Acquire.NO_DB else Acquire.ERROR
        } catch (e: Exception) {
            lastError = "${e.javaClass.simpleName}: ${e.message}"
            Acquire.ERROR
        }
    }

    /** 락 해제. 던지지 않는다 — 해제 실패 행은 다음 진입자의 TTL(30초) 청소가 지운다. */
    fun release(scheduledKey: String) {
        try {
            db?.delete(TABLE, "scheduled_key = ?", arrayOf(scheduledKey))
        } catch (e: Exception) {
            Log.w(TAG, "LOCK release 실패 — TTL 청소에 맡김 key=$scheduledKey: ${e.javaClass.simpleName}")
        }
    }

    /** 이 연결만 닫는다(sqflite 공유 연결과 별개). */
    fun close() {
        try { db?.close() } catch (_: Exception) {}
        db = null
    }

    companion object {
        private const val TAG = "AnbuFcmV2"
        /** Dart `HeartbeatLockDatasource._dbName`·`_table`·`_ttlMs`와 같아야 한다. */
        private const val DB_NAME = "heartbeat_locks.db"
        private const val TABLE = "heartbeat_locks"
        private const val TTL_MS = 30_000L
        private val NO_OP_ERROR_HANDLER = DatabaseErrorHandler { /* 파일을 지우지 않는다 */ }
    }
}
