import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:anbucheck/app/domain/entities/self_care_entity.dart';

part 'self_care_model.freezed.dart';
part 'self_care_model.g.dart';

/// GET /api/v1/self-care 응답. 서버가 필드를 빠뜨리면 null(모름)로 둔다.
@freezed
abstract class SelfCareModel with _$SelfCareModel {
  const SelfCareModel._();

  @JsonSerializable(fieldRename: FieldRename.snake)
  const factory SelfCareModel({
    @Default('none') String status,
    String? stoppedReason,
    int? contactAfterDays,
    int? missedDays,
    String? contactSentAt,
    String? nickname,
    String? myEmail,
    List<SelfCareContactModel>? contacts,
    String? message,
    SelfCareOptionsModel? options,
    bool? includeLocation,
    SelfCareLocationModel? lastLocation,
    String? level,
    String? lastSeen,
    int? batteryLevel,
    List<int?>? weeklySteps,
    int? heartbeatHour,
    int? heartbeatMinute,
  }) = _SelfCareModel;

  factory SelfCareModel.fromJson(Map<String, dynamic> json) => _$SelfCareModelFromJson(json);

  SelfCareEntity toEntity() => SelfCareEntity(
        status: SelfCareStatus.values.asNameMap()[status] ?? SelfCareStatus.none,
        stopReason: SelfCareStopReason.values.asNameMap()[stoppedReason],
        contactAfterDays: contactAfterDays,
        missedDays: missedDays,
        contactSentAt: parseServerTime(contactSentAt),
        nickname: nickname ?? '',
        myEmail: myEmail ?? '',
        contacts: [for (final c in contacts ?? const <SelfCareContactModel>[]) ?c.toEntity()],
        message: message ?? '',
        options: options?.toEntity(),
        includeLocation: includeLocation ?? true,
        lastLocation: lastLocation?.toEntity(),
        level: level ?? 'normal',
        lastSeen: parseServerTime(lastSeen),
        batteryLevel: batteryLevel,
        weeklySteps: weeklySteps ?? const [],
        heartbeatHour: heartbeatHour ?? 18,
        heartbeatMinute: heartbeatMinute ?? 0,
      );

  /// 서버 시각(ISO 8601)을 기기 시간으로. 읽을 수 없으면 null.
  static DateTime? parseServerTime(String? raw) => DateTime.tryParse(raw ?? '')?.toLocal();
}

@freezed
abstract class SelfCareContactModel with _$SelfCareContactModel {
  const SelfCareContactModel._();

  @JsonSerializable(fieldRename: FieldRename.snake)
  const factory SelfCareContactModel({
    required String method,
    @Default('') String value,
    String? country,
    String? status,
    String? statusAt,
  }) = _SelfCareContactModel;

  factory SelfCareContactModel.fromJson(Map<String, dynamic> json) => _$SelfCareContactModelFromJson(json);

  factory SelfCareContactModel.fromEntity(SelfCareContact c) => SelfCareContactModel(
        method: c.method.name,
        value: c.value,
        country: c.country,
        status: c.status?.name,
        statusAt: c.statusAt?.toUtc().toIso8601String(),
      );

  /// 이 앱이 모르는 방법이면 null
  SelfCareContact? toEntity() {
    final known = SelfCareMethod.values.asNameMap()[method];
    if (known == null) return null;
    return SelfCareContact(
      method: known,
      value: value,
      country: country,
      status: SelfCareContactStatus.values.asNameMap()[status],
      statusAt: SelfCareModel.parseServerTime(statusAt),
    );
  }
}

/// 연락 방법과 나라 목록 — 서버가 켜고 늘린다. 나라 이름은 요청한 언어로 온다.
@freezed
abstract class SelfCareOptionsModel with _$SelfCareOptionsModel {
  const SelfCareOptionsModel._();

  @JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
  const factory SelfCareOptionsModel({
    @Default([]) List<String> methods,
    @Default([]) List<SelfCareCountryModel> countries,
  }) = _SelfCareOptionsModel;

  factory SelfCareOptionsModel.fromJson(Map<String, dynamic> json) => _$SelfCareOptionsModelFromJson(json);

  factory SelfCareOptionsModel.fromEntity(SelfCareOptions o) => SelfCareOptionsModel(
        methods: [for (final m in o.methods) m.name],
        countries: [
          for (final c in o.countries)
            SelfCareCountryModel(
              id: c.id,
              name: c.name,
              code: c.code,
              trunk: c.trunk,
              example: c.example,
              mobilePattern: c.mobilePattern,
            ),
        ],
      );

  SelfCareOptions toEntity() {
    final names = SelfCareMethod.values.asNameMap();
    final known = [
      for (final m in methods)
        // 나라 목록 없이는 번호를 받을 수 없으므로 문자·전화를 보이지 않는다.
        if (names[m] case final method? when method == SelfCareMethod.email || countries.isNotEmpty) method,
    ];
    return SelfCareOptions(
      methods: known.isEmpty ? const [SelfCareMethod.email] : known,
      countries: [
        for (final c in countries)
          SelfCareCountry(
            id: c.id,
            name: c.name,
            code: c.code,
            trunk: c.trunk,
            example: c.example,
            mobilePattern: c.mobilePattern,
          ),
      ],
    );
  }
}

@freezed
abstract class SelfCareCountryModel with _$SelfCareCountryModel {
  @JsonSerializable(fieldRename: FieldRename.snake)
  const factory SelfCareCountryModel({
    required String id,
    required String name,
    required String code,
    @Default('') String trunk,
    @Default('') String example,
    @Default('') String mobilePattern,
  }) = _SelfCareCountryModel;

  factory SelfCareCountryModel.fromJson(Map<String, dynamic> json) => _$SelfCareCountryModelFromJson(json);
}

@freezed
abstract class SelfCareLocationModel with _$SelfCareLocationModel {
  const SelfCareLocationModel._();

  @JsonSerializable(fieldRename: FieldRename.snake)
  const factory SelfCareLocationModel({
    required double lat,
    required double lng,
    double? accuracy,
    String? capturedAt,
  }) = _SelfCareLocationModel;

  factory SelfCareLocationModel.fromJson(Map<String, dynamic> json) => _$SelfCareLocationModelFromJson(json);

  SelfCareLocation toEntity() => SelfCareLocation(
        lat: lat,
        lng: lng,
        accuracy: accuracy,
        capturedAt: SelfCareModel.parseServerTime(capturedAt),
      );
}
