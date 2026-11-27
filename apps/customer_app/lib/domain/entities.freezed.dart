// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'entities.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$CustomerUser {

 String get id;@JsonKey(name: 'full_name') String get fullName; String? get email; String? get phone;@JsonKey(name: 'avatar_file_id') String? get avatarFileId;
/// Create a copy of CustomerUser
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CustomerUserCopyWith<CustomerUser> get copyWith => _$CustomerUserCopyWithImpl<CustomerUser>(this as CustomerUser, _$identity);

  /// Serializes this CustomerUser to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is CustomerUser&&(identical(other.id, id) || other.id == id)&&(identical(other.fullName, fullName) || other.fullName == fullName)&&(identical(other.email, email) || other.email == email)&&(identical(other.phone, phone) || other.phone == phone)&&(identical(other.avatarFileId, avatarFileId) || other.avatarFileId == avatarFileId));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,fullName,email,phone,avatarFileId);

@override
String toString() {
  return 'CustomerUser(id: $id, fullName: $fullName, email: $email, phone: $phone, avatarFileId: $avatarFileId)';
}


}

/// @nodoc
abstract mixin class $CustomerUserCopyWith<$Res>  {
  factory $CustomerUserCopyWith(CustomerUser value, $Res Function(CustomerUser) _then) = _$CustomerUserCopyWithImpl;
@useResult
$Res call({
 String id,@JsonKey(name: 'full_name') String fullName, String? email, String? phone,@JsonKey(name: 'avatar_file_id') String? avatarFileId
});




}
/// @nodoc
class _$CustomerUserCopyWithImpl<$Res>
    implements $CustomerUserCopyWith<$Res> {
  _$CustomerUserCopyWithImpl(this._self, this._then);

  final CustomerUser _self;
  final $Res Function(CustomerUser) _then;

/// Create a copy of CustomerUser
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? fullName = null,Object? email = freezed,Object? phone = freezed,Object? avatarFileId = freezed,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,fullName: null == fullName ? _self.fullName : fullName // ignore: cast_nullable_to_non_nullable
as String,email: freezed == email ? _self.email : email // ignore: cast_nullable_to_non_nullable
as String?,phone: freezed == phone ? _self.phone : phone // ignore: cast_nullable_to_non_nullable
as String?,avatarFileId: freezed == avatarFileId ? _self.avatarFileId : avatarFileId // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [CustomerUser].
extension CustomerUserPatterns on CustomerUser {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _CustomerUser value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _CustomerUser() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _CustomerUser value)  $default,){
final _that = this;
switch (_that) {
case _CustomerUser():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _CustomerUser value)?  $default,){
final _that = this;
switch (_that) {
case _CustomerUser() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id, @JsonKey(name: 'full_name')  String fullName,  String? email,  String? phone, @JsonKey(name: 'avatar_file_id')  String? avatarFileId)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _CustomerUser() when $default != null:
return $default(_that.id,_that.fullName,_that.email,_that.phone,_that.avatarFileId);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id, @JsonKey(name: 'full_name')  String fullName,  String? email,  String? phone, @JsonKey(name: 'avatar_file_id')  String? avatarFileId)  $default,) {final _that = this;
switch (_that) {
case _CustomerUser():
return $default(_that.id,_that.fullName,_that.email,_that.phone,_that.avatarFileId);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id, @JsonKey(name: 'full_name')  String fullName,  String? email,  String? phone, @JsonKey(name: 'avatar_file_id')  String? avatarFileId)?  $default,) {final _that = this;
switch (_that) {
case _CustomerUser() when $default != null:
return $default(_that.id,_that.fullName,_that.email,_that.phone,_that.avatarFileId);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _CustomerUser implements CustomerUser {
  const _CustomerUser({required this.id, @JsonKey(name: 'full_name') required this.fullName, this.email, this.phone, @JsonKey(name: 'avatar_file_id') this.avatarFileId});
  factory _CustomerUser.fromJson(Map<String, dynamic> json) => _$CustomerUserFromJson(json);

@override final  String id;
@override@JsonKey(name: 'full_name') final  String fullName;
@override final  String? email;
@override final  String? phone;
@override@JsonKey(name: 'avatar_file_id') final  String? avatarFileId;

/// Create a copy of CustomerUser
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CustomerUserCopyWith<_CustomerUser> get copyWith => __$CustomerUserCopyWithImpl<_CustomerUser>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$CustomerUserToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _CustomerUser&&(identical(other.id, id) || other.id == id)&&(identical(other.fullName, fullName) || other.fullName == fullName)&&(identical(other.email, email) || other.email == email)&&(identical(other.phone, phone) || other.phone == phone)&&(identical(other.avatarFileId, avatarFileId) || other.avatarFileId == avatarFileId));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,fullName,email,phone,avatarFileId);

@override
String toString() {
  return 'CustomerUser(id: $id, fullName: $fullName, email: $email, phone: $phone, avatarFileId: $avatarFileId)';
}


}

/// @nodoc
abstract mixin class _$CustomerUserCopyWith<$Res> implements $CustomerUserCopyWith<$Res> {
  factory _$CustomerUserCopyWith(_CustomerUser value, $Res Function(_CustomerUser) _then) = __$CustomerUserCopyWithImpl;
@override @useResult
$Res call({
 String id,@JsonKey(name: 'full_name') String fullName, String? email, String? phone,@JsonKey(name: 'avatar_file_id') String? avatarFileId
});




}
/// @nodoc
class __$CustomerUserCopyWithImpl<$Res>
    implements _$CustomerUserCopyWith<$Res> {
  __$CustomerUserCopyWithImpl(this._self, this._then);

  final _CustomerUser _self;
  final $Res Function(_CustomerUser) _then;

/// Create a copy of CustomerUser
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? fullName = null,Object? email = freezed,Object? phone = freezed,Object? avatarFileId = freezed,}) {
  return _then(_CustomerUser(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,fullName: null == fullName ? _self.fullName : fullName // ignore: cast_nullable_to_non_nullable
as String,email: freezed == email ? _self.email : email // ignore: cast_nullable_to_non_nullable
as String?,phone: freezed == phone ? _self.phone : phone // ignore: cast_nullable_to_non_nullable
as String?,avatarFileId: freezed == avatarFileId ? _self.avatarFileId : avatarFileId // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$ContentPage {

 String get title; String get body;
/// Create a copy of ContentPage
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ContentPageCopyWith<ContentPage> get copyWith => _$ContentPageCopyWithImpl<ContentPage>(this as ContentPage, _$identity);

  /// Serializes this ContentPage to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ContentPage&&(identical(other.title, title) || other.title == title)&&(identical(other.body, body) || other.body == body));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,title,body);

@override
String toString() {
  return 'ContentPage(title: $title, body: $body)';
}


}

/// @nodoc
abstract mixin class $ContentPageCopyWith<$Res>  {
  factory $ContentPageCopyWith(ContentPage value, $Res Function(ContentPage) _then) = _$ContentPageCopyWithImpl;
@useResult
$Res call({
 String title, String body
});




}
/// @nodoc
class _$ContentPageCopyWithImpl<$Res>
    implements $ContentPageCopyWith<$Res> {
  _$ContentPageCopyWithImpl(this._self, this._then);

  final ContentPage _self;
  final $Res Function(ContentPage) _then;

/// Create a copy of ContentPage
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? title = null,Object? body = null,}) {
  return _then(_self.copyWith(
title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [ContentPage].
extension ContentPagePatterns on ContentPage {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ContentPage value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ContentPage() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ContentPage value)  $default,){
final _that = this;
switch (_that) {
case _ContentPage():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ContentPage value)?  $default,){
final _that = this;
switch (_that) {
case _ContentPage() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String title,  String body)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ContentPage() when $default != null:
return $default(_that.title,_that.body);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String title,  String body)  $default,) {final _that = this;
switch (_that) {
case _ContentPage():
return $default(_that.title,_that.body);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String title,  String body)?  $default,) {final _that = this;
switch (_that) {
case _ContentPage() when $default != null:
return $default(_that.title,_that.body);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ContentPage implements ContentPage {
  const _ContentPage({required this.title, required this.body});
  factory _ContentPage.fromJson(Map<String, dynamic> json) => _$ContentPageFromJson(json);

@override final  String title;
@override final  String body;

/// Create a copy of ContentPage
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ContentPageCopyWith<_ContentPage> get copyWith => __$ContentPageCopyWithImpl<_ContentPage>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ContentPageToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ContentPage&&(identical(other.title, title) || other.title == title)&&(identical(other.body, body) || other.body == body));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,title,body);

@override
String toString() {
  return 'ContentPage(title: $title, body: $body)';
}


}

/// @nodoc
abstract mixin class _$ContentPageCopyWith<$Res> implements $ContentPageCopyWith<$Res> {
  factory _$ContentPageCopyWith(_ContentPage value, $Res Function(_ContentPage) _then) = __$ContentPageCopyWithImpl;
@override @useResult
$Res call({
 String title, String body
});




}
/// @nodoc
class __$ContentPageCopyWithImpl<$Res>
    implements _$ContentPageCopyWith<$Res> {
  __$ContentPageCopyWithImpl(this._self, this._then);

  final _ContentPage _self;
  final $Res Function(_ContentPage) _then;

/// Create a copy of ContentPage
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? title = null,Object? body = null,}) {
  return _then(_ContentPage(
title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,body: null == body ? _self.body : body // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on
