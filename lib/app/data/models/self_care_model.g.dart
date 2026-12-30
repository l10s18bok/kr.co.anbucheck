// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'self_care_model.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_SelfCareModel _$SelfCareModelFromJson(Map json) => $checkedCreate(
  '_SelfCareModel',
  json,
  ($checkedConvert) {
    final val = _SelfCareModel(
      status: $checkedConvert('status', (v) => v as String? ?? 'none'),
      stoppedReason: $checkedConvert('stopped_reason', (v) => v as String?),
      contactAfterDays: $checkedConvert(
        'contact_after_days',
        (v) => (v as num?)?.toInt(),
      ),
      missedDays: $checkedConvert('missed_days', (v) => (v as num?)?.toInt()),
      contactSentAt: $checkedConvert('contact_sent_at', (v) => v as String?),
      nickname: $checkedConvert('nickname', (v) => v as String?),
      myEmail: $checkedConvert('my_email', (v) => v as String?),
      contacts: $checkedConvert(
        'contacts',
        (v) => (v as List<dynamic>?)
            ?.map(
              (e) => SelfCareContactModel.fromJson(
                Map<String, dynamic>.from(e as Map),
              ),
            )
            .toList(),
      ),
      message: $checkedConvert('message', (v) => v as String?),
      options: $checkedConvert(
        'options',
        (v) => v == null
            ? null
            : SelfCareOptionsModel.fromJson(
                Map<String, dynamic>.from(v as Map),
              ),
      ),
      includeLocation: $checkedConvert('include_location', (v) => v as bool?),
      lastLocation: $checkedConvert(
        'last_location',
        (v) => v == null
            ? null
            : SelfCareLocationModel.fromJson(
                Map<String, dynamic>.from(v as Map),
              ),
      ),
      level: $checkedConvert('level', (v) => v as String?),
      lastSeen: $checkedConvert('last_seen', (v) => v as String?),
      batteryLevel: $checkedConvert(
        'battery_level',
        (v) => (v as num?)?.toInt(),
      ),
      weeklySteps: $checkedConvert(
        'weekly_steps',
        (v) => (v as List<dynamic>?)?.map((e) => (e as num?)?.toInt()).toList(),
      ),
      heartbeatHour: $checkedConvert(
        'heartbeat_hour',
        (v) => (v as num?)?.toInt(),
      ),
      heartbeatMinute: $checkedConvert(
        'heartbeat_minute',
        (v) => (v as num?)?.toInt(),
      ),
    );
    return val;
  },
  fieldKeyMap: const {
    'stoppedReason': 'stopped_reason',
    'contactAfterDays': 'contact_after_days',
    'missedDays': 'missed_days',
    'contactSentAt': 'contact_sent_at',
    'myEmail': 'my_email',
    'includeLocation': 'include_location',
    'lastLocation': 'last_location',
    'lastSeen': 'last_seen',
    'batteryLevel': 'battery_level',
    'weeklySteps': 'weekly_steps',
    'heartbeatHour': 'heartbeat_hour',
    'heartbeatMinute': 'heartbeat_minute',
  },
);

Map<String, dynamic> _$SelfCareModelToJson(_SelfCareModel instance) =>
    <String, dynamic>{
      'status': instance.status,
      'stopped_reason': instance.stoppedReason,
      'contact_after_days': instance.contactAfterDays,
      'missed_days': instance.missedDays,
      'contact_sent_at': instance.contactSentAt,
      'nickname': instance.nickname,
      'my_email': instance.myEmail,
      'contacts': instance.contacts,
      'message': instance.message,
      'options': instance.options,
      'include_location': instance.includeLocation,
      'last_location': instance.lastLocation,
      'level': instance.level,
      'last_seen': instance.lastSeen,
      'battery_level': instance.batteryLevel,
      'weekly_steps': instance.weeklySteps,
      'heartbeat_hour': instance.heartbeatHour,
      'heartbeat_minute': instance.heartbeatMinute,
    };

_SelfCareContactModel _$SelfCareContactModelFromJson(Map json) =>
    $checkedCreate('_SelfCareContactModel', json, ($checkedConvert) {
      final val = _SelfCareContactModel(
        method: $checkedConvert('method', (v) => v as String),
        value: $checkedConvert('value', (v) => v as String? ?? ''),
        country: $checkedConvert('country', (v) => v as String?),
        status: $checkedConvert('status', (v) => v as String?),
        statusAt: $checkedConvert('status_at', (v) => v as String?),
      );
      return val;
    }, fieldKeyMap: const {'statusAt': 'status_at'});

Map<String, dynamic> _$SelfCareContactModelToJson(
  _SelfCareContactModel instance,
) => <String, dynamic>{
  'method': instance.method,
  'value': instance.value,
  'country': instance.country,
  'status': instance.status,
  'status_at': instance.statusAt,
};

_SelfCareOptionsModel _$SelfCareOptionsModelFromJson(
  Map json,
) => $checkedCreate('_SelfCareOptionsModel', json, ($checkedConvert) {
  final val = _SelfCareOptionsModel(
    methods: $checkedConvert(
      'methods',
      (v) =>
          (v as List<dynamic>?)?.map((e) => e as String).toList() ?? const [],
    ),
    countries: $checkedConvert(
      'countries',
      (v) =>
          (v as List<dynamic>?)
              ?.map(
                (e) => SelfCareCountryModel.fromJson(
                  Map<String, dynamic>.from(e as Map),
                ),
              )
              .toList() ??
          const [],
    ),
  );
  return val;
});

Map<String, dynamic> _$SelfCareOptionsModelToJson(
  _SelfCareOptionsModel instance,
) => <String, dynamic>{
  'methods': instance.methods,
  'countries': instance.countries.map((e) => e.toJson()).toList(),
};

_SelfCareCountryModel _$SelfCareCountryModelFromJson(Map json) =>
    $checkedCreate('_SelfCareCountryModel', json, ($checkedConvert) {
      final val = _SelfCareCountryModel(
        id: $checkedConvert('id', (v) => v as String),
        name: $checkedConvert('name', (v) => v as String),
        code: $checkedConvert('code', (v) => v as String),
        trunk: $checkedConvert('trunk', (v) => v as String? ?? ''),
        example: $checkedConvert('example', (v) => v as String? ?? ''),
        mobilePattern: $checkedConvert(
          'mobile_pattern',
          (v) => v as String? ?? '',
        ),
      );
      return val;
    }, fieldKeyMap: const {'mobilePattern': 'mobile_pattern'});

Map<String, dynamic> _$SelfCareCountryModelToJson(
  _SelfCareCountryModel instance,
) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'code': instance.code,
  'trunk': instance.trunk,
  'example': instance.example,
  'mobile_pattern': instance.mobilePattern,
};

_SelfCareLocationModel _$SelfCareLocationModelFromJson(Map json) =>
    $checkedCreate('_SelfCareLocationModel', json, ($checkedConvert) {
      final val = _SelfCareLocationModel(
        lat: $checkedConvert('lat', (v) => (v as num).toDouble()),
        lng: $checkedConvert('lng', (v) => (v as num).toDouble()),
        accuracy: $checkedConvert('accuracy', (v) => (v as num?)?.toDouble()),
        capturedAt: $checkedConvert('captured_at', (v) => v as String?),
      );
      return val;
    }, fieldKeyMap: const {'capturedAt': 'captured_at'});

Map<String, dynamic> _$SelfCareLocationModelToJson(
  _SelfCareLocationModel instance,
) => <String, dynamic>{
  'lat': instance.lat,
  'lng': instance.lng,
  'accuracy': instance.accuracy,
  'captured_at': instance.capturedAt,
};
