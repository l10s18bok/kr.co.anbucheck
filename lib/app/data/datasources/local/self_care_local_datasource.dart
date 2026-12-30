import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// 셀프케어 로컬 저장소 — 등록 중 쓰던 내용과, 화면을 바로 그리기 위한 마지막 서버 값.
///
/// ⚠️ 원본은 서버다. 여기 값으로 "확인됨"을 보여 주지 않는다.
class SelfCareLocalDatasource {
  static const _draftKey = 'self_care_draft';
  static const _cacheKey = 'self_care_cache';

  /// 오늘 앱을 열어 확인을 마친 날짜(yyyy-MM-dd) — 앱을 열 때마다 서버를 부르지 않기 위해 쓴다.
  static const _confirmedDateKey = 'self_care_confirmed_date';

  Future<Map<String, dynamic>?> getDraft() => _getMap(_draftKey);
  Future<void> saveDraft(Map<String, dynamic> draft) => _saveMap(_draftKey, draft);
  Future<void> clearDraft() async => (await SharedPreferences.getInstance()).remove(_draftKey);

  Future<Map<String, dynamic>?> getCache() => _getMap(_cacheKey);
  Future<void> saveCache(Map<String, dynamic> cache) => _saveMap(_cacheKey, cache);

  Future<String?> getConfirmedDate() async =>
      (await SharedPreferences.getInstance()).getString(_confirmedDateKey);
  Future<void> saveConfirmedDate(String date) async =>
      (await SharedPreferences.getInstance()).setString(_confirmedDateKey, date);

  Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_draftKey);
    await prefs.remove(_cacheKey);
    await prefs.remove(_confirmedDateKey);
  }

  Future<Map<String, dynamic>?> _getMap(String key) async {
    final raw = (await SharedPreferences.getInstance()).getString(key);
    if (raw == null) return null;
    try {
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return null; // 손상된 값은 없던 것으로 본다
    }
  }

  Future<void> _saveMap(String key, Map<String, dynamic> value) async =>
      (await SharedPreferences.getInstance()).setString(key, jsonEncode(value));
}
