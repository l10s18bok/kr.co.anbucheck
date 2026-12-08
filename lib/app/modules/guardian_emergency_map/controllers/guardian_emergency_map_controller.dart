import 'dart:io';

import 'package:get/get.dart';
import 'package:anbucheck/app/core/utils/app_nav.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:anbucheck/app/core/base/base_controller.dart';
import 'package:anbucheck/app/core/utils/app_snackbar.dart';
import 'package:anbucheck/app/data/datasources/local/saved_location_local_datasource.dart';

/// 긴급 도움 요청 위치 지도 페이지 컨트롤러
/// arguments로 { lat, lng, accuracy, capturedAt, subjectNickname, inviteCode, isShare, isSaved } 수신
/// isShare=true는 대상자가 안부 알림을 탭해 보낸 위치 공유(긴급 아님) — 제목만 바뀐다.
/// isSaved=true는 연결관리에서 연 "마지막으로 저장한 위치" — 저장 버튼 없이 보기만 한다.
/// 알림에서 연 지도(긴급·공유)는 "이 위치 저장"으로 대상자별 마지막 1건을 보호자 기기에 남긴다.
class GuardianEmergencyMapController extends BaseController {
  final Rx<double?> lat = Rx<double?>(null);
  final Rx<double?> lng = Rx<double?>(null);
  final Rx<double?> accuracy = Rx<double?>(null);
  final Rx<DateTime?> capturedAt = Rx<DateTime?>(null);
  final RxString subjectNickname = ''.obs;
  final RxString inviteCode = ''.obs;
  final RxBool isShare = false.obs;
  final RxBool isSaved = false.obs;

  /// 지금 보는 위치가 이미 저장된 그 위치인가 — 버튼을 "저장됨"으로 바꾼다.
  final RxBool savedHere = false.obs;

  final _locationDs = SavedLocationLocalDatasource();

  GoogleMapController? _mapController;

  @override
  void onInit() {
    super.onInit();
    final args = AppNav.arguments;
    if (args is Map) {
      lat.value = _parseDouble(args['lat']);
      lng.value = _parseDouble(args['lng']);
      accuracy.value = _parseDouble(args['accuracy']);
      final raw = args['capturedAt'];
      if (raw is DateTime) {
        capturedAt.value = raw;
      } else if (raw is String && raw.isNotEmpty) {
        capturedAt.value = DateTime.tryParse(raw);
      }
      subjectNickname.value = (args['subjectNickname'] as String?) ?? '';
      inviteCode.value = (args['inviteCode'] as String?) ?? '';
      isShare.value = args['isShare'] == true;
      isSaved.value = args['isSaved'] == true;
    }
    if (canSave) _checkSavedHere();
  }

  /// 저장 버튼을 보일지 — 알림에서 연 지도이고 누구의 위치인지(초대 코드) 알 때만.
  bool get canSave =>
      !isSaved.value && hasLocation && inviteCode.value.isNotEmpty;

  Future<void> _checkSavedHere() async {
    final saved = await _locationDs.get(inviteCode.value);
    savedHere.value =
        saved != null && saved.sameAs(lat.value!, lng.value!, capturedAt.value);
  }

  /// 대상자별 마지막 1건만 남긴다 — 이전에 저장한 위치는 덮어쓴다.
  Future<void> saveLocation() async {
    if (!canSave || savedHere.value) return;
    try {
      await _locationDs.save(
        inviteCode.value,
        SavedLocation(
          lat: lat.value!,
          lng: lng.value!,
          accuracy: accuracy.value,
          capturedAt: capturedAt.value,
        ),
      );
      savedHere.value = true;
      AppSnackbar.show('common_complete'.tr, 'saved_location_saved_body'.tr);
    } catch (_) {
      AppSnackbar.show('common_error'.tr, 'saved_location_save_failed'.tr);
    }
  }

  double? _parseDouble(dynamic v) {
    if (v is double) return v;
    if (v is int) return v.toDouble();
    if (v is String) return double.tryParse(v);
    return null;
  }

  bool get hasLocation => lat.value != null && lng.value != null;

  LatLng? get latLng => hasLocation ? LatLng(lat.value!, lng.value!) : null;

  String get displayName {
    final n = subjectNickname.value;
    if (n.isNotEmpty) return n;
    return inviteCode.value;
  }

  void onMapCreated(GoogleMapController controller) {
    _mapController = controller;
  }

  @override
  void onClose() {
    _mapController?.dispose();
    super.onClose();
  }

  Future<void> openExternalMap() async {
    final pos = latLng;
    if (pos == null) return;
    final lat = pos.latitude;
    final lng = pos.longitude;

    if (Platform.isIOS) {
      // Apple Maps scheme — 미설치 기기 없으므로 폴백 불필요
      final appleUri = Uri.parse('maps://?q=$lat,$lng');
      if (await canLaunchUrl(appleUri)) {
        await launchUrl(appleUri, mode: LaunchMode.externalApplication);
        return;
      }
      // canLaunchUrl 실패 시 웹 폴백
      await launchUrl(
        Uri.parse('https://maps.apple.com/?q=$lat,$lng'),
        mode: LaunchMode.externalApplication,
      );
    } else {
      // Android: geo: scheme → 기기 기본 지도 앱 선택기
      final geoUri = Uri.parse('geo:$lat,$lng?q=$lat,$lng');
      if (await canLaunchUrl(geoUri)) {
        await launchUrl(geoUri, mode: LaunchMode.externalApplication);
        return;
      }
      // geo: 미지원 시 Google Maps 웹 폴백
      await launchUrl(
        Uri.parse('https://www.google.com/maps/?q=$lat,$lng'),
        mode: LaunchMode.externalApplication,
      );
    }
  }
}
