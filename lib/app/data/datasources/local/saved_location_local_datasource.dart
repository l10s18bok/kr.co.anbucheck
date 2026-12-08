import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// 보호자가 지도에서 "이 위치 저장"으로 남긴 대상자 위치 — 대상자별 마지막 1건만.
///
/// 서버에 보내지 않고 보호자 기기에만 둔다. 대상자가 직접 보낸 위치(긴급 도움 요청·안부 알림 탭
/// 위치 공유)를 보호자가 다시 보려고 남기는 것이며, 연결 해제·탈퇴·모드 변경 때 함께 지운다.
class SavedLocation {
  final double lat;
  final double lng;
  final double? accuracy;
  final DateTime? capturedAt;

  const SavedLocation({
    required this.lat,
    required this.lng,
    this.accuracy,
    this.capturedAt,
  });

  Map<String, dynamic> toJson() => {
    'lat': lat,
    'lng': lng,
    if (accuracy != null) 'accuracy': accuracy,
    if (capturedAt != null)
      'captured_at': capturedAt!.toUtc().toIso8601String(),
  };

  static SavedLocation? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final lat = (raw['lat'] as num?)?.toDouble();
    final lng = (raw['lng'] as num?)?.toDouble();
    if (lat == null || lng == null) return null;
    final at = raw['captured_at'];
    return SavedLocation(
      lat: lat,
      lng: lng,
      accuracy: (raw['accuracy'] as num?)?.toDouble(),
      capturedAt: at is String ? DateTime.tryParse(at) : null,
    );
  }

  /// 같은 위치를 다시 저장하려는지 — 좌표와 수집 시각이 같으면 같은 건이다.
  bool sameAs(double lat, double lng, DateTime? capturedAt) =>
      this.lat == lat &&
      this.lng == lng &&
      this.capturedAt?.toUtc() == capturedAt?.toUtc();
}

class SavedLocationLocalDatasource {
  static const _key = 'subject_saved_locations';

  Future<Map<String, SavedLocation>> getAll() async {
    final prefs = await SharedPreferences.getInstance();
    final json = prefs.getString(_key);
    if (json == null) return {};
    try {
      final map = jsonDecode(json) as Map<String, dynamic>;
      final out = <String, SavedLocation>{};
      map.forEach((k, v) {
        final loc = SavedLocation.fromJson(v);
        if (loc != null) out[k] = loc;
      });
      return out;
    } catch (_) {
      return {};
    }
  }

  Future<SavedLocation?> get(String inviteCode) async {
    final all = await getAll();
    return all[inviteCode];
  }

  Future<void> save(String inviteCode, SavedLocation location) async {
    final all = await getAll();
    all[inviteCode] = location;
    await _write(all);
  }

  Future<void> remove(String inviteCode) async {
    final all = await getAll();
    if (all.remove(inviteCode) != null) await _write(all);
  }

  /// 목록에서 사라진 대상자 정리용 — 주어진 코드만 지운다.
  Future<void> removeAll(Iterable<String> inviteCodes) async {
    final all = await getAll();
    var changed = false;
    for (final c in inviteCodes) {
      if (all.remove(c) != null) changed = true;
    }
    if (changed) await _write(all);
  }

  Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }

  Future<void> _write(Map<String, SavedLocation> all) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode(all.map((k, v) => MapEntry(k, v.toJson()))),
    );
  }
}
