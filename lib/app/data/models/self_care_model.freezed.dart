// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'self_care_model.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$SelfCareModel {

 String get status; String? get stoppedReason; int? get contactAfterDays; int? get missedDays; String? get contactSentAt; String? get nickname; String? get myEmail; List<SelfCareContactModel>? get contacts; String? get message; SelfCareOptionsModel? get options; bool? get includeLocation; SelfCareLocationModel? get lastLocation; String? get level; String? get lastSeen; int? get batteryLevel; List<int?>? get weeklySteps; int? get heartbeatHour; int? get heartbeatMinute;
/// Create a copy of SelfCareModel
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SelfCareModelCopyWith<SelfCareModel> get copyWith => _$SelfCareModelCopyWithImpl<SelfCareModel>(this as SelfCareModel, _$identity);

  /// Serializes this SelfCareModel to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as SelfCareModel;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SelfCareModel&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.stoppedReason, _this.stoppedReason) || other.stoppedReason == _this.stoppedReason)&&(identical(other.contactAfterDays, _this.contactAfterDays) || other.contactAfterDays == _this.contactAfterDays)&&(identical(other.missedDays, _this.missedDays) || other.missedDays == _this.missedDays)&&(identical(other.contactSentAt, _this.contactSentAt) || other.contactSentAt == _this.contactSentAt)&&(identical(other.nickname, _this.nickname) || other.nickname == _this.nickname)&&(identical(other.myEmail, _this.myEmail) || other.myEmail == _this.myEmail)&&const DeepCollectionEquality().equals(other.contacts, _this.contacts)&&(identical(other.message, _this.message) || other.message == _this.message)&&(identical(other.options, _this.options) || other.options == _this.options)&&(identical(other.includeLocation, _this.includeLocation) || other.includeLocation == _this.includeLocation)&&(identical(other.lastLocation, _this.lastLocation) || other.lastLocation == _this.lastLocation)&&(identical(other.level, _this.level) || other.level == _this.level)&&(identical(other.lastSeen, _this.lastSeen) || other.lastSeen == _this.lastSeen)&&(identical(other.batteryLevel, _this.batteryLevel) || other.batteryLevel == _this.batteryLevel)&&const DeepCollectionEquality().equals(other.weeklySteps, _this.weeklySteps)&&(identical(other.heartbeatHour, _this.heartbeatHour) || other.heartbeatHour == _this.heartbeatHour)&&(identical(other.heartbeatMinute, _this.heartbeatMinute) || other.heartbeatMinute == _this.heartbeatMinute));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as SelfCareModel;
  return Object.hash(runtimeType,_this.status,_this.stoppedReason,_this.contactAfterDays,_this.missedDays,_this.contactSentAt,_this.nickname,_this.myEmail,const DeepCollectionEquality().hash(_this.contacts),_this.message,_this.options,_this.includeLocation,_this.lastLocation,_this.level,_this.lastSeen,_this.batteryLevel,const DeepCollectionEquality().hash(_this.weeklySteps),_this.heartbeatHour,_this.heartbeatMinute);
}

@override
String toString() {
  final _this = this as SelfCareModel;
  return 'SelfCareModel(status: ${_this.status}, stoppedReason: ${_this.stoppedReason}, contactAfterDays: ${_this.contactAfterDays}, missedDays: ${_this.missedDays}, contactSentAt: ${_this.contactSentAt}, nickname: ${_this.nickname}, myEmail: ${_this.myEmail}, contacts: ${_this.contacts}, message: ${_this.message}, options: ${_this.options}, includeLocation: ${_this.includeLocation}, lastLocation: ${_this.lastLocation}, level: ${_this.level}, lastSeen: ${_this.lastSeen}, batteryLevel: ${_this.batteryLevel}, weeklySteps: ${_this.weeklySteps}, heartbeatHour: ${_this.heartbeatHour}, heartbeatMinute: ${_this.heartbeatMinute})';
}


}

/// @nodoc
abstract mixin class $SelfCareModelCopyWith<$Res>  {
  factory $SelfCareModelCopyWith(SelfCareModel value, $Res Function(SelfCareModel) _then) = _$SelfCareModelCopyWithImpl;
@useResult
$Res call({
 String status, String? stoppedReason, int? contactAfterDays, int? missedDays, String? contactSentAt, String? nickname, String? myEmail, List<SelfCareContactModel>? contacts, String? message, SelfCareOptionsModel? options, bool? includeLocation, SelfCareLocationModel? lastLocation, String? level, String? lastSeen, int? batteryLevel, List<int?>? weeklySteps, int? heartbeatHour, int? heartbeatMinute
});


$SelfCareOptionsModelCopyWith<$Res>? get options;$SelfCareLocationModelCopyWith<$Res>? get lastLocation;

}
/// @nodoc
class _$SelfCareModelCopyWithImpl<$Res>
    implements $SelfCareModelCopyWith<$Res> {
  _$SelfCareModelCopyWithImpl(this._self, this._then);

  final SelfCareModel _self;
  final $Res Function(SelfCareModel) _then;

/// Create a copy of SelfCareModel
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? status = null,Object? stoppedReason = freezed,Object? contactAfterDays = freezed,Object? missedDays = freezed,Object? contactSentAt = freezed,Object? nickname = freezed,Object? myEmail = freezed,Object? contacts = freezed,Object? message = freezed,Object? options = freezed,Object? includeLocation = freezed,Object? lastLocation = freezed,Object? level = freezed,Object? lastSeen = freezed,Object? batteryLevel = freezed,Object? weeklySteps = freezed,Object? heartbeatHour = freezed,Object? heartbeatMinute = freezed,}) {
  return _then(SelfCareModel(
status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,stoppedReason: freezed == stoppedReason ? _self.stoppedReason : stoppedReason // ignore: cast_nullable_to_non_nullable
as String?,contactAfterDays: freezed == contactAfterDays ? _self.contactAfterDays : contactAfterDays // ignore: cast_nullable_to_non_nullable
as int?,missedDays: freezed == missedDays ? _self.missedDays : missedDays // ignore: cast_nullable_to_non_nullable
as int?,contactSentAt: freezed == contactSentAt ? _self.contactSentAt : contactSentAt // ignore: cast_nullable_to_non_nullable
as String?,nickname: freezed == nickname ? _self.nickname : nickname // ignore: cast_nullable_to_non_nullable
as String?,myEmail: freezed == myEmail ? _self.myEmail : myEmail // ignore: cast_nullable_to_non_nullable
as String?,contacts: freezed == contacts ? _self.contacts : contacts // ignore: cast_nullable_to_non_nullable
as List<SelfCareContactModel>?,message: freezed == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String?,options: freezed == options ? _self.options : options // ignore: cast_nullable_to_non_nullable
as SelfCareOptionsModel?,includeLocation: freezed == includeLocation ? _self.includeLocation : includeLocation // ignore: cast_nullable_to_non_nullable
as bool?,lastLocation: freezed == lastLocation ? _self.lastLocation : lastLocation // ignore: cast_nullable_to_non_nullable
as SelfCareLocationModel?,level: freezed == level ? _self.level : level // ignore: cast_nullable_to_non_nullable
as String?,lastSeen: freezed == lastSeen ? _self.lastSeen : lastSeen // ignore: cast_nullable_to_non_nullable
as String?,batteryLevel: freezed == batteryLevel ? _self.batteryLevel : batteryLevel // ignore: cast_nullable_to_non_nullable
as int?,weeklySteps: freezed == weeklySteps ? _self.weeklySteps : weeklySteps // ignore: cast_nullable_to_non_nullable
as List<int?>?,heartbeatHour: freezed == heartbeatHour ? _self.heartbeatHour : heartbeatHour // ignore: cast_nullable_to_non_nullable
as int?,heartbeatMinute: freezed == heartbeatMinute ? _self.heartbeatMinute : heartbeatMinute // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}
/// Create a copy of SelfCareModel
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$SelfCareOptionsModelCopyWith<$Res>? get options {
    if (_self.options == null) {
    return null;
  }

  return $SelfCareOptionsModelCopyWith<$Res>(_self.options!, (value) {
    return _then(_self.copyWith(options: value));
  });
}/// Create a copy of SelfCareModel
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$SelfCareLocationModelCopyWith<$Res>? get lastLocation {
    if (_self.lastLocation == null) {
    return null;
  }

  return $SelfCareLocationModelCopyWith<$Res>(_self.lastLocation!, (value) {
    return _then(_self.copyWith(lastLocation: value));
  });
}
}


/// Adds pattern-matching-related methods to [SelfCareModel].
extension SelfCareModelPatterns on SelfCareModel {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _SelfCareModel value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _SelfCareModel() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _SelfCareModel value)  $default,){
final _that = this;
switch (_that) {
case _SelfCareModel():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _SelfCareModel value)?  $default,){
final _that = this;
switch (_that) {
case _SelfCareModel() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String status,  String? stoppedReason,  int? contactAfterDays,  int? missedDays,  String? contactSentAt,  String? nickname,  String? myEmail,  List<SelfCareContactModel>? contacts,  String? message,  SelfCareOptionsModel? options,  bool? includeLocation,  SelfCareLocationModel? lastLocation,  String? level,  String? lastSeen,  int? batteryLevel,  List<int?>? weeklySteps,  int? heartbeatHour,  int? heartbeatMinute)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _SelfCareModel() when $default != null:
return $default(_that.status,_that.stoppedReason,_that.contactAfterDays,_that.missedDays,_that.contactSentAt,_that.nickname,_that.myEmail,_that.contacts,_that.message,_that.options,_that.includeLocation,_that.lastLocation,_that.level,_that.lastSeen,_that.batteryLevel,_that.weeklySteps,_that.heartbeatHour,_that.heartbeatMinute);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String status,  String? stoppedReason,  int? contactAfterDays,  int? missedDays,  String? contactSentAt,  String? nickname,  String? myEmail,  List<SelfCareContactModel>? contacts,  String? message,  SelfCareOptionsModel? options,  bool? includeLocation,  SelfCareLocationModel? lastLocation,  String? level,  String? lastSeen,  int? batteryLevel,  List<int?>? weeklySteps,  int? heartbeatHour,  int? heartbeatMinute)  $default,) {final _that = this;
switch (_that) {
case _SelfCareModel():
return $default(_that.status,_that.stoppedReason,_that.contactAfterDays,_that.missedDays,_that.contactSentAt,_that.nickname,_that.myEmail,_that.contacts,_that.message,_that.options,_that.includeLocation,_that.lastLocation,_that.level,_that.lastSeen,_that.batteryLevel,_that.weeklySteps,_that.heartbeatHour,_that.heartbeatMinute);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String status,  String? stoppedReason,  int? contactAfterDays,  int? missedDays,  String? contactSentAt,  String? nickname,  String? myEmail,  List<SelfCareContactModel>? contacts,  String? message,  SelfCareOptionsModel? options,  bool? includeLocation,  SelfCareLocationModel? lastLocation,  String? level,  String? lastSeen,  int? batteryLevel,  List<int?>? weeklySteps,  int? heartbeatHour,  int? heartbeatMinute)?  $default,) {final _that = this;
switch (_that) {
case _SelfCareModel() when $default != null:
return $default(_that.status,_that.stoppedReason,_that.contactAfterDays,_that.missedDays,_that.contactSentAt,_that.nickname,_that.myEmail,_that.contacts,_that.message,_that.options,_that.includeLocation,_that.lastLocation,_that.level,_that.lastSeen,_that.batteryLevel,_that.weeklySteps,_that.heartbeatHour,_that.heartbeatMinute);case _:
  return null;

}
}

}

/// @nodoc

@JsonSerializable(fieldRename: FieldRename.snake)
class _SelfCareModel extends SelfCareModel {
  const _SelfCareModel({this.status = 'none', this.stoppedReason, this.contactAfterDays, this.missedDays, this.contactSentAt, this.nickname, this.myEmail,  List<SelfCareContactModel>? contacts, this.message, this.options, this.includeLocation, this.lastLocation, this.level, this.lastSeen, this.batteryLevel,  List<int?>? weeklySteps, this.heartbeatHour, this.heartbeatMinute}): _contacts = contacts,_weeklySteps = weeklySteps,super._();
  factory _SelfCareModel.fromJson(Map<String, dynamic> json) => _$SelfCareModelFromJson(json);

@override@JsonKey() final  String status;
@override final  String? stoppedReason;
@override final  int? contactAfterDays;
@override final  int? missedDays;
@override final  String? contactSentAt;
@override final  String? nickname;
@override final  String? myEmail;
 final  List<SelfCareContactModel>? _contacts;
@override List<SelfCareContactModel>? get contacts {
  final value = _contacts;
  if (value == null) return null;
  if (_contacts is EqualUnmodifiableListView) return _contacts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(value);
}

@override final  String? message;
@override final  SelfCareOptionsModel? options;
@override final  bool? includeLocation;
@override final  SelfCareLocationModel? lastLocation;
@override final  String? level;
@override final  String? lastSeen;
@override final  int? batteryLevel;
 final  List<int?>? _weeklySteps;
@override List<int?>? get weeklySteps {
  final value = _weeklySteps;
  if (value == null) return null;
  if (_weeklySteps is EqualUnmodifiableListView) return _weeklySteps;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(value);
}

@override final  int? heartbeatHour;
@override final  int? heartbeatMinute;

/// Create a copy of SelfCareModel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SelfCareModelCopyWith<_SelfCareModel> get copyWith => __$SelfCareModelCopyWithImpl<_SelfCareModel>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$SelfCareModelToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _SelfCareModel&&(identical(other.status, status) || other.status == status)&&(identical(other.stoppedReason, stoppedReason) || other.stoppedReason == stoppedReason)&&(identical(other.contactAfterDays, contactAfterDays) || other.contactAfterDays == contactAfterDays)&&(identical(other.missedDays, missedDays) || other.missedDays == missedDays)&&(identical(other.contactSentAt, contactSentAt) || other.contactSentAt == contactSentAt)&&(identical(other.nickname, nickname) || other.nickname == nickname)&&(identical(other.myEmail, myEmail) || other.myEmail == myEmail)&&const DeepCollectionEquality().equals(other.contacts, _contacts)&&(identical(other.message, message) || other.message == message)&&(identical(other.options, options) || other.options == options)&&(identical(other.includeLocation, includeLocation) || other.includeLocation == includeLocation)&&(identical(other.lastLocation, lastLocation) || other.lastLocation == lastLocation)&&(identical(other.level, level) || other.level == level)&&(identical(other.lastSeen, lastSeen) || other.lastSeen == lastSeen)&&(identical(other.batteryLevel, batteryLevel) || other.batteryLevel == batteryLevel)&&const DeepCollectionEquality().equals(other.weeklySteps, _weeklySteps)&&(identical(other.heartbeatHour, heartbeatHour) || other.heartbeatHour == heartbeatHour)&&(identical(other.heartbeatMinute, heartbeatMinute) || other.heartbeatMinute == heartbeatMinute));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,status,stoppedReason,contactAfterDays,missedDays,contactSentAt,nickname,myEmail,const DeepCollectionEquality().hash(_contacts),message,options,includeLocation,lastLocation,level,lastSeen,batteryLevel,const DeepCollectionEquality().hash(_weeklySteps),heartbeatHour,heartbeatMinute);
}

@override
String toString() {
    return 'SelfCareModel(status: $status, stoppedReason: $stoppedReason, contactAfterDays: $contactAfterDays, missedDays: $missedDays, contactSentAt: $contactSentAt, nickname: $nickname, myEmail: $myEmail, contacts: $contacts, message: $message, options: $options, includeLocation: $includeLocation, lastLocation: $lastLocation, level: $level, lastSeen: $lastSeen, batteryLevel: $batteryLevel, weeklySteps: $weeklySteps, heartbeatHour: $heartbeatHour, heartbeatMinute: $heartbeatMinute)';
}


}

/// @nodoc
abstract mixin class _$SelfCareModelCopyWith<$Res> implements $SelfCareModelCopyWith<$Res> {
  factory _$SelfCareModelCopyWith(_SelfCareModel value, $Res Function(_SelfCareModel) _then) = __$SelfCareModelCopyWithImpl;
@override @useResult
$Res call({
 String status, String? stoppedReason, int? contactAfterDays, int? missedDays, String? contactSentAt, String? nickname, String? myEmail, List<SelfCareContactModel>? contacts, String? message, SelfCareOptionsModel? options, bool? includeLocation, SelfCareLocationModel? lastLocation, String? level, String? lastSeen, int? batteryLevel, List<int?>? weeklySteps, int? heartbeatHour, int? heartbeatMinute
});


@override $SelfCareOptionsModelCopyWith<$Res>? get options;@override $SelfCareLocationModelCopyWith<$Res>? get lastLocation;

}
/// @nodoc
class __$SelfCareModelCopyWithImpl<$Res>
    implements _$SelfCareModelCopyWith<$Res> {
  __$SelfCareModelCopyWithImpl(this._self, this._then);

  final _SelfCareModel _self;
  final $Res Function(_SelfCareModel) _then;

/// Create a copy of SelfCareModel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? status = null,Object? stoppedReason = freezed,Object? contactAfterDays = freezed,Object? missedDays = freezed,Object? contactSentAt = freezed,Object? nickname = freezed,Object? myEmail = freezed,Object? contacts = freezed,Object? message = freezed,Object? options = freezed,Object? includeLocation = freezed,Object? lastLocation = freezed,Object? level = freezed,Object? lastSeen = freezed,Object? batteryLevel = freezed,Object? weeklySteps = freezed,Object? heartbeatHour = freezed,Object? heartbeatMinute = freezed,}) {
  return _then(_SelfCareModel(
status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,stoppedReason: freezed == stoppedReason ? _self.stoppedReason : stoppedReason // ignore: cast_nullable_to_non_nullable
as String?,contactAfterDays: freezed == contactAfterDays ? _self.contactAfterDays : contactAfterDays // ignore: cast_nullable_to_non_nullable
as int?,missedDays: freezed == missedDays ? _self.missedDays : missedDays // ignore: cast_nullable_to_non_nullable
as int?,contactSentAt: freezed == contactSentAt ? _self.contactSentAt : contactSentAt // ignore: cast_nullable_to_non_nullable
as String?,nickname: freezed == nickname ? _self.nickname : nickname // ignore: cast_nullable_to_non_nullable
as String?,myEmail: freezed == myEmail ? _self.myEmail : myEmail // ignore: cast_nullable_to_non_nullable
as String?,contacts: freezed == contacts ? _self._contacts : contacts // ignore: cast_nullable_to_non_nullable
as List<SelfCareContactModel>?,message: freezed == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String?,options: freezed == options ? _self.options : options // ignore: cast_nullable_to_non_nullable
as SelfCareOptionsModel?,includeLocation: freezed == includeLocation ? _self.includeLocation : includeLocation // ignore: cast_nullable_to_non_nullable
as bool?,lastLocation: freezed == lastLocation ? _self.lastLocation : lastLocation // ignore: cast_nullable_to_non_nullable
as SelfCareLocationModel?,level: freezed == level ? _self.level : level // ignore: cast_nullable_to_non_nullable
as String?,lastSeen: freezed == lastSeen ? _self.lastSeen : lastSeen // ignore: cast_nullable_to_non_nullable
as String?,batteryLevel: freezed == batteryLevel ? _self.batteryLevel : batteryLevel // ignore: cast_nullable_to_non_nullable
as int?,weeklySteps: freezed == weeklySteps ? _self._weeklySteps : weeklySteps // ignore: cast_nullable_to_non_nullable
as List<int?>?,heartbeatHour: freezed == heartbeatHour ? _self.heartbeatHour : heartbeatHour // ignore: cast_nullable_to_non_nullable
as int?,heartbeatMinute: freezed == heartbeatMinute ? _self.heartbeatMinute : heartbeatMinute // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}

/// Create a copy of SelfCareModel
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$SelfCareOptionsModelCopyWith<$Res>? get options {
    if (_self.options == null) {
    return null;
  }

  return $SelfCareOptionsModelCopyWith<$Res>(_self.options!, (value) {
    return _then(_self.copyWith(options: value));
  });
}/// Create a copy of SelfCareModel
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$SelfCareLocationModelCopyWith<$Res>? get lastLocation {
    if (_self.lastLocation == null) {
    return null;
  }

  return $SelfCareLocationModelCopyWith<$Res>(_self.lastLocation!, (value) {
    return _then(_self.copyWith(lastLocation: value));
  });
}
}


/// @nodoc
mixin _$SelfCareContactModel {

 String get method; String get value; String? get country; String? get status; String? get statusAt;
/// Create a copy of SelfCareContactModel
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SelfCareContactModelCopyWith<SelfCareContactModel> get copyWith => _$SelfCareContactModelCopyWithImpl<SelfCareContactModel>(this as SelfCareContactModel, _$identity);

  /// Serializes this SelfCareContactModel to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as SelfCareContactModel;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SelfCareContactModel&&(identical(other.method, _this.method) || other.method == _this.method)&&(identical(other.value, _this.value) || other.value == _this.value)&&(identical(other.country, _this.country) || other.country == _this.country)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.statusAt, _this.statusAt) || other.statusAt == _this.statusAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as SelfCareContactModel;
  return Object.hash(runtimeType,_this.method,_this.value,_this.country,_this.status,_this.statusAt);
}

@override
String toString() {
  final _this = this as SelfCareContactModel;
  return 'SelfCareContactModel(method: ${_this.method}, value: ${_this.value}, country: ${_this.country}, status: ${_this.status}, statusAt: ${_this.statusAt})';
}


}

/// @nodoc
abstract mixin class $SelfCareContactModelCopyWith<$Res>  {
  factory $SelfCareContactModelCopyWith(SelfCareContactModel value, $Res Function(SelfCareContactModel) _then) = _$SelfCareContactModelCopyWithImpl;
@useResult
$Res call({
 String method, String value, String? country, String? status, String? statusAt
});




}
/// @nodoc
class _$SelfCareContactModelCopyWithImpl<$Res>
    implements $SelfCareContactModelCopyWith<$Res> {
  _$SelfCareContactModelCopyWithImpl(this._self, this._then);

  final SelfCareContactModel _self;
  final $Res Function(SelfCareContactModel) _then;

/// Create a copy of SelfCareContactModel
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? method = null,Object? value = null,Object? country = freezed,Object? status = freezed,Object? statusAt = freezed,}) {
  return _then(SelfCareContactModel(
method: null == method ? _self.method : method // ignore: cast_nullable_to_non_nullable
as String,value: null == value ? _self.value : value // ignore: cast_nullable_to_non_nullable
as String,country: freezed == country ? _self.country : country // ignore: cast_nullable_to_non_nullable
as String?,status: freezed == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String?,statusAt: freezed == statusAt ? _self.statusAt : statusAt // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [SelfCareContactModel].
extension SelfCareContactModelPatterns on SelfCareContactModel {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _SelfCareContactModel value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _SelfCareContactModel() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _SelfCareContactModel value)  $default,){
final _that = this;
switch (_that) {
case _SelfCareContactModel():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _SelfCareContactModel value)?  $default,){
final _that = this;
switch (_that) {
case _SelfCareContactModel() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String method,  String value,  String? country,  String? status,  String? statusAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _SelfCareContactModel() when $default != null:
return $default(_that.method,_that.value,_that.country,_that.status,_that.statusAt);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String method,  String value,  String? country,  String? status,  String? statusAt)  $default,) {final _that = this;
switch (_that) {
case _SelfCareContactModel():
return $default(_that.method,_that.value,_that.country,_that.status,_that.statusAt);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String method,  String value,  String? country,  String? status,  String? statusAt)?  $default,) {final _that = this;
switch (_that) {
case _SelfCareContactModel() when $default != null:
return $default(_that.method,_that.value,_that.country,_that.status,_that.statusAt);case _:
  return null;

}
}

}

/// @nodoc

@JsonSerializable(fieldRename: FieldRename.snake)
class _SelfCareContactModel extends SelfCareContactModel {
  const _SelfCareContactModel({required this.method, this.value = '', this.country, this.status, this.statusAt}): super._();
  factory _SelfCareContactModel.fromJson(Map<String, dynamic> json) => _$SelfCareContactModelFromJson(json);

@override final  String method;
@override@JsonKey() final  String value;
@override final  String? country;
@override final  String? status;
@override final  String? statusAt;

/// Create a copy of SelfCareContactModel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SelfCareContactModelCopyWith<_SelfCareContactModel> get copyWith => __$SelfCareContactModelCopyWithImpl<_SelfCareContactModel>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$SelfCareContactModelToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _SelfCareContactModel&&(identical(other.method, method) || other.method == method)&&(identical(other.value, value) || other.value == value)&&(identical(other.country, country) || other.country == country)&&(identical(other.status, status) || other.status == status)&&(identical(other.statusAt, statusAt) || other.statusAt == statusAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,method,value,country,status,statusAt);
}

@override
String toString() {
    return 'SelfCareContactModel(method: $method, value: $value, country: $country, status: $status, statusAt: $statusAt)';
}


}

/// @nodoc
abstract mixin class _$SelfCareContactModelCopyWith<$Res> implements $SelfCareContactModelCopyWith<$Res> {
  factory _$SelfCareContactModelCopyWith(_SelfCareContactModel value, $Res Function(_SelfCareContactModel) _then) = __$SelfCareContactModelCopyWithImpl;
@override @useResult
$Res call({
 String method, String value, String? country, String? status, String? statusAt
});




}
/// @nodoc
class __$SelfCareContactModelCopyWithImpl<$Res>
    implements _$SelfCareContactModelCopyWith<$Res> {
  __$SelfCareContactModelCopyWithImpl(this._self, this._then);

  final _SelfCareContactModel _self;
  final $Res Function(_SelfCareContactModel) _then;

/// Create a copy of SelfCareContactModel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? method = null,Object? value = null,Object? country = freezed,Object? status = freezed,Object? statusAt = freezed,}) {
  return _then(_SelfCareContactModel(
method: null == method ? _self.method : method // ignore: cast_nullable_to_non_nullable
as String,value: null == value ? _self.value : value // ignore: cast_nullable_to_non_nullable
as String,country: freezed == country ? _self.country : country // ignore: cast_nullable_to_non_nullable
as String?,status: freezed == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String?,statusAt: freezed == statusAt ? _self.statusAt : statusAt // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$SelfCareOptionsModel {

 List<String> get methods; List<SelfCareCountryModel> get countries;
/// Create a copy of SelfCareOptionsModel
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SelfCareOptionsModelCopyWith<SelfCareOptionsModel> get copyWith => _$SelfCareOptionsModelCopyWithImpl<SelfCareOptionsModel>(this as SelfCareOptionsModel, _$identity);

  /// Serializes this SelfCareOptionsModel to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as SelfCareOptionsModel;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SelfCareOptionsModel&&const DeepCollectionEquality().equals(other.methods, _this.methods)&&const DeepCollectionEquality().equals(other.countries, _this.countries));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as SelfCareOptionsModel;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.methods),const DeepCollectionEquality().hash(_this.countries));
}

@override
String toString() {
  final _this = this as SelfCareOptionsModel;
  return 'SelfCareOptionsModel(methods: ${_this.methods}, countries: ${_this.countries})';
}


}

/// @nodoc
abstract mixin class $SelfCareOptionsModelCopyWith<$Res>  {
  factory $SelfCareOptionsModelCopyWith(SelfCareOptionsModel value, $Res Function(SelfCareOptionsModel) _then) = _$SelfCareOptionsModelCopyWithImpl;
@useResult
$Res call({
 List<String> methods, List<SelfCareCountryModel> countries
});




}
/// @nodoc
class _$SelfCareOptionsModelCopyWithImpl<$Res>
    implements $SelfCareOptionsModelCopyWith<$Res> {
  _$SelfCareOptionsModelCopyWithImpl(this._self, this._then);

  final SelfCareOptionsModel _self;
  final $Res Function(SelfCareOptionsModel) _then;

/// Create a copy of SelfCareOptionsModel
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? methods = null,Object? countries = null,}) {
  return _then(SelfCareOptionsModel(
methods: null == methods ? _self.methods : methods // ignore: cast_nullable_to_non_nullable
as List<String>,countries: null == countries ? _self.countries : countries // ignore: cast_nullable_to_non_nullable
as List<SelfCareCountryModel>,
  ));
}

}


/// Adds pattern-matching-related methods to [SelfCareOptionsModel].
extension SelfCareOptionsModelPatterns on SelfCareOptionsModel {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _SelfCareOptionsModel value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _SelfCareOptionsModel() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _SelfCareOptionsModel value)  $default,){
final _that = this;
switch (_that) {
case _SelfCareOptionsModel():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _SelfCareOptionsModel value)?  $default,){
final _that = this;
switch (_that) {
case _SelfCareOptionsModel() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<String> methods,  List<SelfCareCountryModel> countries)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _SelfCareOptionsModel() when $default != null:
return $default(_that.methods,_that.countries);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<String> methods,  List<SelfCareCountryModel> countries)  $default,) {final _that = this;
switch (_that) {
case _SelfCareOptionsModel():
return $default(_that.methods,_that.countries);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<String> methods,  List<SelfCareCountryModel> countries)?  $default,) {final _that = this;
switch (_that) {
case _SelfCareOptionsModel() when $default != null:
return $default(_that.methods,_that.countries);case _:
  return null;

}
}

}

/// @nodoc

@JsonSerializable(fieldRename: FieldRename.snake, explicitToJson: true)
class _SelfCareOptionsModel extends SelfCareOptionsModel {
  const _SelfCareOptionsModel({ List<String> methods = const [],  List<SelfCareCountryModel> countries = const []}): _methods = methods,_countries = countries,super._();
  factory _SelfCareOptionsModel.fromJson(Map<String, dynamic> json) => _$SelfCareOptionsModelFromJson(json);

 final  List<String> _methods;
@override@JsonKey() List<String> get methods {
  if (_methods is EqualUnmodifiableListView) return _methods;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_methods);
}

 final  List<SelfCareCountryModel> _countries;
@override@JsonKey() List<SelfCareCountryModel> get countries {
  if (_countries is EqualUnmodifiableListView) return _countries;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_countries);
}


/// Create a copy of SelfCareOptionsModel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SelfCareOptionsModelCopyWith<_SelfCareOptionsModel> get copyWith => __$SelfCareOptionsModelCopyWithImpl<_SelfCareOptionsModel>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$SelfCareOptionsModelToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _SelfCareOptionsModel&&const DeepCollectionEquality().equals(other.methods, _methods)&&const DeepCollectionEquality().equals(other.countries, _countries));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_methods),const DeepCollectionEquality().hash(_countries));
}

@override
String toString() {
    return 'SelfCareOptionsModel(methods: $methods, countries: $countries)';
}


}

/// @nodoc
abstract mixin class _$SelfCareOptionsModelCopyWith<$Res> implements $SelfCareOptionsModelCopyWith<$Res> {
  factory _$SelfCareOptionsModelCopyWith(_SelfCareOptionsModel value, $Res Function(_SelfCareOptionsModel) _then) = __$SelfCareOptionsModelCopyWithImpl;
@override @useResult
$Res call({
 List<String> methods, List<SelfCareCountryModel> countries
});




}
/// @nodoc
class __$SelfCareOptionsModelCopyWithImpl<$Res>
    implements _$SelfCareOptionsModelCopyWith<$Res> {
  __$SelfCareOptionsModelCopyWithImpl(this._self, this._then);

  final _SelfCareOptionsModel _self;
  final $Res Function(_SelfCareOptionsModel) _then;

/// Create a copy of SelfCareOptionsModel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? methods = null,Object? countries = null,}) {
  return _then(_SelfCareOptionsModel(
methods: null == methods ? _self._methods : methods // ignore: cast_nullable_to_non_nullable
as List<String>,countries: null == countries ? _self._countries : countries // ignore: cast_nullable_to_non_nullable
as List<SelfCareCountryModel>,
  ));
}


}


/// @nodoc
mixin _$SelfCareCountryModel {

 String get id; String get name; String get code; String get trunk; String get example; String get mobilePattern;
/// Create a copy of SelfCareCountryModel
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SelfCareCountryModelCopyWith<SelfCareCountryModel> get copyWith => _$SelfCareCountryModelCopyWithImpl<SelfCareCountryModel>(this as SelfCareCountryModel, _$identity);

  /// Serializes this SelfCareCountryModel to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as SelfCareCountryModel;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SelfCareCountryModel&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.code, _this.code) || other.code == _this.code)&&(identical(other.trunk, _this.trunk) || other.trunk == _this.trunk)&&(identical(other.example, _this.example) || other.example == _this.example)&&(identical(other.mobilePattern, _this.mobilePattern) || other.mobilePattern == _this.mobilePattern));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as SelfCareCountryModel;
  return Object.hash(runtimeType,_this.id,_this.name,_this.code,_this.trunk,_this.example,_this.mobilePattern);
}

@override
String toString() {
  final _this = this as SelfCareCountryModel;
  return 'SelfCareCountryModel(id: ${_this.id}, name: ${_this.name}, code: ${_this.code}, trunk: ${_this.trunk}, example: ${_this.example}, mobilePattern: ${_this.mobilePattern})';
}


}

/// @nodoc
abstract mixin class $SelfCareCountryModelCopyWith<$Res>  {
  factory $SelfCareCountryModelCopyWith(SelfCareCountryModel value, $Res Function(SelfCareCountryModel) _then) = _$SelfCareCountryModelCopyWithImpl;
@useResult
$Res call({
 String id, String name, String code, String trunk, String example, String mobilePattern
});




}
/// @nodoc
class _$SelfCareCountryModelCopyWithImpl<$Res>
    implements $SelfCareCountryModelCopyWith<$Res> {
  _$SelfCareCountryModelCopyWithImpl(this._self, this._then);

  final SelfCareCountryModel _self;
  final $Res Function(SelfCareCountryModel) _then;

/// Create a copy of SelfCareCountryModel
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? code = null,Object? trunk = null,Object? example = null,Object? mobilePattern = null,}) {
  return _then(SelfCareCountryModel(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as String,trunk: null == trunk ? _self.trunk : trunk // ignore: cast_nullable_to_non_nullable
as String,example: null == example ? _self.example : example // ignore: cast_nullable_to_non_nullable
as String,mobilePattern: null == mobilePattern ? _self.mobilePattern : mobilePattern // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [SelfCareCountryModel].
extension SelfCareCountryModelPatterns on SelfCareCountryModel {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _SelfCareCountryModel value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _SelfCareCountryModel() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _SelfCareCountryModel value)  $default,){
final _that = this;
switch (_that) {
case _SelfCareCountryModel():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _SelfCareCountryModel value)?  $default,){
final _that = this;
switch (_that) {
case _SelfCareCountryModel() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  String code,  String trunk,  String example,  String mobilePattern)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _SelfCareCountryModel() when $default != null:
return $default(_that.id,_that.name,_that.code,_that.trunk,_that.example,_that.mobilePattern);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  String code,  String trunk,  String example,  String mobilePattern)  $default,) {final _that = this;
switch (_that) {
case _SelfCareCountryModel():
return $default(_that.id,_that.name,_that.code,_that.trunk,_that.example,_that.mobilePattern);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  String code,  String trunk,  String example,  String mobilePattern)?  $default,) {final _that = this;
switch (_that) {
case _SelfCareCountryModel() when $default != null:
return $default(_that.id,_that.name,_that.code,_that.trunk,_that.example,_that.mobilePattern);case _:
  return null;

}
}

}

/// @nodoc

@JsonSerializable(fieldRename: FieldRename.snake)
class _SelfCareCountryModel implements SelfCareCountryModel {
  const _SelfCareCountryModel({required this.id, required this.name, required this.code, this.trunk = '', this.example = '', this.mobilePattern = ''});
  factory _SelfCareCountryModel.fromJson(Map<String, dynamic> json) => _$SelfCareCountryModelFromJson(json);

@override final  String id;
@override final  String name;
@override final  String code;
@override@JsonKey() final  String trunk;
@override@JsonKey() final  String example;
@override@JsonKey() final  String mobilePattern;

/// Create a copy of SelfCareCountryModel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SelfCareCountryModelCopyWith<_SelfCareCountryModel> get copyWith => __$SelfCareCountryModelCopyWithImpl<_SelfCareCountryModel>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$SelfCareCountryModelToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _SelfCareCountryModel&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.code, code) || other.code == code)&&(identical(other.trunk, trunk) || other.trunk == trunk)&&(identical(other.example, example) || other.example == example)&&(identical(other.mobilePattern, mobilePattern) || other.mobilePattern == mobilePattern));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,name,code,trunk,example,mobilePattern);
}

@override
String toString() {
    return 'SelfCareCountryModel(id: $id, name: $name, code: $code, trunk: $trunk, example: $example, mobilePattern: $mobilePattern)';
}


}

/// @nodoc
abstract mixin class _$SelfCareCountryModelCopyWith<$Res> implements $SelfCareCountryModelCopyWith<$Res> {
  factory _$SelfCareCountryModelCopyWith(_SelfCareCountryModel value, $Res Function(_SelfCareCountryModel) _then) = __$SelfCareCountryModelCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, String code, String trunk, String example, String mobilePattern
});




}
/// @nodoc
class __$SelfCareCountryModelCopyWithImpl<$Res>
    implements _$SelfCareCountryModelCopyWith<$Res> {
  __$SelfCareCountryModelCopyWithImpl(this._self, this._then);

  final _SelfCareCountryModel _self;
  final $Res Function(_SelfCareCountryModel) _then;

/// Create a copy of SelfCareCountryModel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? code = null,Object? trunk = null,Object? example = null,Object? mobilePattern = null,}) {
  return _then(_SelfCareCountryModel(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as String,trunk: null == trunk ? _self.trunk : trunk // ignore: cast_nullable_to_non_nullable
as String,example: null == example ? _self.example : example // ignore: cast_nullable_to_non_nullable
as String,mobilePattern: null == mobilePattern ? _self.mobilePattern : mobilePattern // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$SelfCareLocationModel {

 double get lat; double get lng; double? get accuracy; String? get capturedAt;
/// Create a copy of SelfCareLocationModel
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SelfCareLocationModelCopyWith<SelfCareLocationModel> get copyWith => _$SelfCareLocationModelCopyWithImpl<SelfCareLocationModel>(this as SelfCareLocationModel, _$identity);

  /// Serializes this SelfCareLocationModel to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as SelfCareLocationModel;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SelfCareLocationModel&&(identical(other.lat, _this.lat) || other.lat == _this.lat)&&(identical(other.lng, _this.lng) || other.lng == _this.lng)&&(identical(other.accuracy, _this.accuracy) || other.accuracy == _this.accuracy)&&(identical(other.capturedAt, _this.capturedAt) || other.capturedAt == _this.capturedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as SelfCareLocationModel;
  return Object.hash(runtimeType,_this.lat,_this.lng,_this.accuracy,_this.capturedAt);
}

@override
String toString() {
  final _this = this as SelfCareLocationModel;
  return 'SelfCareLocationModel(lat: ${_this.lat}, lng: ${_this.lng}, accuracy: ${_this.accuracy}, capturedAt: ${_this.capturedAt})';
}


}

/// @nodoc
abstract mixin class $SelfCareLocationModelCopyWith<$Res>  {
  factory $SelfCareLocationModelCopyWith(SelfCareLocationModel value, $Res Function(SelfCareLocationModel) _then) = _$SelfCareLocationModelCopyWithImpl;
@useResult
$Res call({
 double lat, double lng, double? accuracy, String? capturedAt
});




}
/// @nodoc
class _$SelfCareLocationModelCopyWithImpl<$Res>
    implements $SelfCareLocationModelCopyWith<$Res> {
  _$SelfCareLocationModelCopyWithImpl(this._self, this._then);

  final SelfCareLocationModel _self;
  final $Res Function(SelfCareLocationModel) _then;

/// Create a copy of SelfCareLocationModel
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? lat = null,Object? lng = null,Object? accuracy = freezed,Object? capturedAt = freezed,}) {
  return _then(SelfCareLocationModel(
lat: null == lat ? _self.lat : lat // ignore: cast_nullable_to_non_nullable
as double,lng: null == lng ? _self.lng : lng // ignore: cast_nullable_to_non_nullable
as double,accuracy: freezed == accuracy ? _self.accuracy : accuracy // ignore: cast_nullable_to_non_nullable
as double?,capturedAt: freezed == capturedAt ? _self.capturedAt : capturedAt // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [SelfCareLocationModel].
extension SelfCareLocationModelPatterns on SelfCareLocationModel {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _SelfCareLocationModel value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _SelfCareLocationModel() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _SelfCareLocationModel value)  $default,){
final _that = this;
switch (_that) {
case _SelfCareLocationModel():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _SelfCareLocationModel value)?  $default,){
final _that = this;
switch (_that) {
case _SelfCareLocationModel() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( double lat,  double lng,  double? accuracy,  String? capturedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _SelfCareLocationModel() when $default != null:
return $default(_that.lat,_that.lng,_that.accuracy,_that.capturedAt);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( double lat,  double lng,  double? accuracy,  String? capturedAt)  $default,) {final _that = this;
switch (_that) {
case _SelfCareLocationModel():
return $default(_that.lat,_that.lng,_that.accuracy,_that.capturedAt);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( double lat,  double lng,  double? accuracy,  String? capturedAt)?  $default,) {final _that = this;
switch (_that) {
case _SelfCareLocationModel() when $default != null:
return $default(_that.lat,_that.lng,_that.accuracy,_that.capturedAt);case _:
  return null;

}
}

}

/// @nodoc

@JsonSerializable(fieldRename: FieldRename.snake)
class _SelfCareLocationModel extends SelfCareLocationModel {
  const _SelfCareLocationModel({required this.lat, required this.lng, this.accuracy, this.capturedAt}): super._();
  factory _SelfCareLocationModel.fromJson(Map<String, dynamic> json) => _$SelfCareLocationModelFromJson(json);

@override final  double lat;
@override final  double lng;
@override final  double? accuracy;
@override final  String? capturedAt;

/// Create a copy of SelfCareLocationModel
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SelfCareLocationModelCopyWith<_SelfCareLocationModel> get copyWith => __$SelfCareLocationModelCopyWithImpl<_SelfCareLocationModel>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$SelfCareLocationModelToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _SelfCareLocationModel&&(identical(other.lat, lat) || other.lat == lat)&&(identical(other.lng, lng) || other.lng == lng)&&(identical(other.accuracy, accuracy) || other.accuracy == accuracy)&&(identical(other.capturedAt, capturedAt) || other.capturedAt == capturedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,lat,lng,accuracy,capturedAt);
}

@override
String toString() {
    return 'SelfCareLocationModel(lat: $lat, lng: $lng, accuracy: $accuracy, capturedAt: $capturedAt)';
}


}

/// @nodoc
abstract mixin class _$SelfCareLocationModelCopyWith<$Res> implements $SelfCareLocationModelCopyWith<$Res> {
  factory _$SelfCareLocationModelCopyWith(_SelfCareLocationModel value, $Res Function(_SelfCareLocationModel) _then) = __$SelfCareLocationModelCopyWithImpl;
@override @useResult
$Res call({
 double lat, double lng, double? accuracy, String? capturedAt
});




}
/// @nodoc
class __$SelfCareLocationModelCopyWithImpl<$Res>
    implements _$SelfCareLocationModelCopyWith<$Res> {
  __$SelfCareLocationModelCopyWithImpl(this._self, this._then);

  final _SelfCareLocationModel _self;
  final $Res Function(_SelfCareLocationModel) _then;

/// Create a copy of SelfCareLocationModel
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? lat = null,Object? lng = null,Object? accuracy = freezed,Object? capturedAt = freezed,}) {
  return _then(_SelfCareLocationModel(
lat: null == lat ? _self.lat : lat // ignore: cast_nullable_to_non_nullable
as double,lng: null == lng ? _self.lng : lng // ignore: cast_nullable_to_non_nullable
as double,accuracy: freezed == accuracy ? _self.accuracy : accuracy // ignore: cast_nullable_to_non_nullable
as double?,capturedAt: freezed == capturedAt ? _self.capturedAt : capturedAt // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
