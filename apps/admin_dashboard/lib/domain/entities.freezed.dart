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
mixin _$SessionUser {

 String get id;@JsonKey(name: 'full_name') String get fullName; String? get email; String? get phone; List<String> get roles; List<String> get permissions;@JsonKey(name: 'two_factor_method') String get twoFactorMethod;@JsonKey(name: 'avatar_file_id') String? get avatarFileId; String get theme; String get language; String get timezone;@JsonKey(name: 'created_at') String? get createdAt;
/// Create a copy of SessionUser
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SessionUserCopyWith<SessionUser> get copyWith => _$SessionUserCopyWithImpl<SessionUser>(this as SessionUser, _$identity);

  /// Serializes this SessionUser to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SessionUser&&(identical(other.id, id) || other.id == id)&&(identical(other.fullName, fullName) || other.fullName == fullName)&&(identical(other.email, email) || other.email == email)&&(identical(other.phone, phone) || other.phone == phone)&&const DeepCollectionEquality().equals(other.roles, roles)&&const DeepCollectionEquality().equals(other.permissions, permissions)&&(identical(other.twoFactorMethod, twoFactorMethod) || other.twoFactorMethod == twoFactorMethod)&&(identical(other.avatarFileId, avatarFileId) || other.avatarFileId == avatarFileId)&&(identical(other.theme, theme) || other.theme == theme)&&(identical(other.language, language) || other.language == language)&&(identical(other.timezone, timezone) || other.timezone == timezone)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,fullName,email,phone,const DeepCollectionEquality().hash(roles),const DeepCollectionEquality().hash(permissions),twoFactorMethod,avatarFileId,theme,language,timezone,createdAt);

@override
String toString() {
  return 'SessionUser(id: $id, fullName: $fullName, email: $email, phone: $phone, roles: $roles, permissions: $permissions, twoFactorMethod: $twoFactorMethod, avatarFileId: $avatarFileId, theme: $theme, language: $language, timezone: $timezone, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class $SessionUserCopyWith<$Res>  {
  factory $SessionUserCopyWith(SessionUser value, $Res Function(SessionUser) _then) = _$SessionUserCopyWithImpl;
@useResult
$Res call({
 String id,@JsonKey(name: 'full_name') String fullName, String? email, String? phone, List<String> roles, List<String> permissions,@JsonKey(name: 'two_factor_method') String twoFactorMethod,@JsonKey(name: 'avatar_file_id') String? avatarFileId, String theme, String language, String timezone,@JsonKey(name: 'created_at') String? createdAt
});




}
/// @nodoc
class _$SessionUserCopyWithImpl<$Res>
    implements $SessionUserCopyWith<$Res> {
  _$SessionUserCopyWithImpl(this._self, this._then);

  final SessionUser _self;
  final $Res Function(SessionUser) _then;

/// Create a copy of SessionUser
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? fullName = null,Object? email = freezed,Object? phone = freezed,Object? roles = null,Object? permissions = null,Object? twoFactorMethod = null,Object? avatarFileId = freezed,Object? theme = null,Object? language = null,Object? timezone = null,Object? createdAt = freezed,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,fullName: null == fullName ? _self.fullName : fullName // ignore: cast_nullable_to_non_nullable
as String,email: freezed == email ? _self.email : email // ignore: cast_nullable_to_non_nullable
as String?,phone: freezed == phone ? _self.phone : phone // ignore: cast_nullable_to_non_nullable
as String?,roles: null == roles ? _self.roles : roles // ignore: cast_nullable_to_non_nullable
as List<String>,permissions: null == permissions ? _self.permissions : permissions // ignore: cast_nullable_to_non_nullable
as List<String>,twoFactorMethod: null == twoFactorMethod ? _self.twoFactorMethod : twoFactorMethod // ignore: cast_nullable_to_non_nullable
as String,avatarFileId: freezed == avatarFileId ? _self.avatarFileId : avatarFileId // ignore: cast_nullable_to_non_nullable
as String?,theme: null == theme ? _self.theme : theme // ignore: cast_nullable_to_non_nullable
as String,language: null == language ? _self.language : language // ignore: cast_nullable_to_non_nullable
as String,timezone: null == timezone ? _self.timezone : timezone // ignore: cast_nullable_to_non_nullable
as String,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [SessionUser].
extension SessionUserPatterns on SessionUser {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _SessionUser value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _SessionUser() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _SessionUser value)  $default,){
final _that = this;
switch (_that) {
case _SessionUser():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _SessionUser value)?  $default,){
final _that = this;
switch (_that) {
case _SessionUser() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id, @JsonKey(name: 'full_name')  String fullName,  String? email,  String? phone,  List<String> roles,  List<String> permissions, @JsonKey(name: 'two_factor_method')  String twoFactorMethod, @JsonKey(name: 'avatar_file_id')  String? avatarFileId,  String theme,  String language,  String timezone, @JsonKey(name: 'created_at')  String? createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _SessionUser() when $default != null:
return $default(_that.id,_that.fullName,_that.email,_that.phone,_that.roles,_that.permissions,_that.twoFactorMethod,_that.avatarFileId,_that.theme,_that.language,_that.timezone,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id, @JsonKey(name: 'full_name')  String fullName,  String? email,  String? phone,  List<String> roles,  List<String> permissions, @JsonKey(name: 'two_factor_method')  String twoFactorMethod, @JsonKey(name: 'avatar_file_id')  String? avatarFileId,  String theme,  String language,  String timezone, @JsonKey(name: 'created_at')  String? createdAt)  $default,) {final _that = this;
switch (_that) {
case _SessionUser():
return $default(_that.id,_that.fullName,_that.email,_that.phone,_that.roles,_that.permissions,_that.twoFactorMethod,_that.avatarFileId,_that.theme,_that.language,_that.timezone,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id, @JsonKey(name: 'full_name')  String fullName,  String? email,  String? phone,  List<String> roles,  List<String> permissions, @JsonKey(name: 'two_factor_method')  String twoFactorMethod, @JsonKey(name: 'avatar_file_id')  String? avatarFileId,  String theme,  String language,  String timezone, @JsonKey(name: 'created_at')  String? createdAt)?  $default,) {final _that = this;
switch (_that) {
case _SessionUser() when $default != null:
return $default(_that.id,_that.fullName,_that.email,_that.phone,_that.roles,_that.permissions,_that.twoFactorMethod,_that.avatarFileId,_that.theme,_that.language,_that.timezone,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _SessionUser extends SessionUser {
  const _SessionUser({required this.id, @JsonKey(name: 'full_name') required this.fullName, this.email, this.phone, final  List<String> roles = const <String>[], final  List<String> permissions = const <String>[], @JsonKey(name: 'two_factor_method') this.twoFactorMethod = 'none', @JsonKey(name: 'avatar_file_id') this.avatarFileId, this.theme = 'light', this.language = 'en', this.timezone = 'Asia/Karachi', @JsonKey(name: 'created_at') this.createdAt}): _roles = roles,_permissions = permissions,super._();
  factory _SessionUser.fromJson(Map<String, dynamic> json) => _$SessionUserFromJson(json);

@override final  String id;
@override@JsonKey(name: 'full_name') final  String fullName;
@override final  String? email;
@override final  String? phone;
 final  List<String> _roles;
@override@JsonKey() List<String> get roles {
  if (_roles is EqualUnmodifiableListView) return _roles;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_roles);
}

 final  List<String> _permissions;
@override@JsonKey() List<String> get permissions {
  if (_permissions is EqualUnmodifiableListView) return _permissions;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_permissions);
}

@override@JsonKey(name: 'two_factor_method') final  String twoFactorMethod;
@override@JsonKey(name: 'avatar_file_id') final  String? avatarFileId;
@override@JsonKey() final  String theme;
@override@JsonKey() final  String language;
@override@JsonKey() final  String timezone;
@override@JsonKey(name: 'created_at') final  String? createdAt;

/// Create a copy of SessionUser
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SessionUserCopyWith<_SessionUser> get copyWith => __$SessionUserCopyWithImpl<_SessionUser>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$SessionUserToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _SessionUser&&(identical(other.id, id) || other.id == id)&&(identical(other.fullName, fullName) || other.fullName == fullName)&&(identical(other.email, email) || other.email == email)&&(identical(other.phone, phone) || other.phone == phone)&&const DeepCollectionEquality().equals(other._roles, _roles)&&const DeepCollectionEquality().equals(other._permissions, _permissions)&&(identical(other.twoFactorMethod, twoFactorMethod) || other.twoFactorMethod == twoFactorMethod)&&(identical(other.avatarFileId, avatarFileId) || other.avatarFileId == avatarFileId)&&(identical(other.theme, theme) || other.theme == theme)&&(identical(other.language, language) || other.language == language)&&(identical(other.timezone, timezone) || other.timezone == timezone)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,fullName,email,phone,const DeepCollectionEquality().hash(_roles),const DeepCollectionEquality().hash(_permissions),twoFactorMethod,avatarFileId,theme,language,timezone,createdAt);

@override
String toString() {
  return 'SessionUser(id: $id, fullName: $fullName, email: $email, phone: $phone, roles: $roles, permissions: $permissions, twoFactorMethod: $twoFactorMethod, avatarFileId: $avatarFileId, theme: $theme, language: $language, timezone: $timezone, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$SessionUserCopyWith<$Res> implements $SessionUserCopyWith<$Res> {
  factory _$SessionUserCopyWith(_SessionUser value, $Res Function(_SessionUser) _then) = __$SessionUserCopyWithImpl;
@override @useResult
$Res call({
 String id,@JsonKey(name: 'full_name') String fullName, String? email, String? phone, List<String> roles, List<String> permissions,@JsonKey(name: 'two_factor_method') String twoFactorMethod,@JsonKey(name: 'avatar_file_id') String? avatarFileId, String theme, String language, String timezone,@JsonKey(name: 'created_at') String? createdAt
});




}
/// @nodoc
class __$SessionUserCopyWithImpl<$Res>
    implements _$SessionUserCopyWith<$Res> {
  __$SessionUserCopyWithImpl(this._self, this._then);

  final _SessionUser _self;
  final $Res Function(_SessionUser) _then;

/// Create a copy of SessionUser
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? fullName = null,Object? email = freezed,Object? phone = freezed,Object? roles = null,Object? permissions = null,Object? twoFactorMethod = null,Object? avatarFileId = freezed,Object? theme = null,Object? language = null,Object? timezone = null,Object? createdAt = freezed,}) {
  return _then(_SessionUser(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,fullName: null == fullName ? _self.fullName : fullName // ignore: cast_nullable_to_non_nullable
as String,email: freezed == email ? _self.email : email // ignore: cast_nullable_to_non_nullable
as String?,phone: freezed == phone ? _self.phone : phone // ignore: cast_nullable_to_non_nullable
as String?,roles: null == roles ? _self._roles : roles // ignore: cast_nullable_to_non_nullable
as List<String>,permissions: null == permissions ? _self._permissions : permissions // ignore: cast_nullable_to_non_nullable
as List<String>,twoFactorMethod: null == twoFactorMethod ? _self.twoFactorMethod : twoFactorMethod // ignore: cast_nullable_to_non_nullable
as String,avatarFileId: freezed == avatarFileId ? _self.avatarFileId : avatarFileId // ignore: cast_nullable_to_non_nullable
as String?,theme: null == theme ? _self.theme : theme // ignore: cast_nullable_to_non_nullable
as String,language: null == language ? _self.language : language // ignore: cast_nullable_to_non_nullable
as String,timezone: null == timezone ? _self.timezone : timezone // ignore: cast_nullable_to_non_nullable
as String,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc
mixin _$PageResult {

 List<Map<String, dynamic>> get items; int get page; int get pageSize; int get total; int get pages;
/// Create a copy of PageResult
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PageResultCopyWith<PageResult> get copyWith => _$PageResultCopyWithImpl<PageResult>(this as PageResult, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PageResult&&const DeepCollectionEquality().equals(other.items, items)&&(identical(other.page, page) || other.page == page)&&(identical(other.pageSize, pageSize) || other.pageSize == pageSize)&&(identical(other.total, total) || other.total == total)&&(identical(other.pages, pages) || other.pages == pages));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(items),page,pageSize,total,pages);

@override
String toString() {
  return 'PageResult(items: $items, page: $page, pageSize: $pageSize, total: $total, pages: $pages)';
}


}

/// @nodoc
abstract mixin class $PageResultCopyWith<$Res>  {
  factory $PageResultCopyWith(PageResult value, $Res Function(PageResult) _then) = _$PageResultCopyWithImpl;
@useResult
$Res call({
 List<Map<String, dynamic>> items, int page, int pageSize, int total, int pages
});




}
/// @nodoc
class _$PageResultCopyWithImpl<$Res>
    implements $PageResultCopyWith<$Res> {
  _$PageResultCopyWithImpl(this._self, this._then);

  final PageResult _self;
  final $Res Function(PageResult) _then;

/// Create a copy of PageResult
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? items = null,Object? page = null,Object? pageSize = null,Object? total = null,Object? pages = null,}) {
  return _then(_self.copyWith(
items: null == items ? _self.items : items // ignore: cast_nullable_to_non_nullable
as List<Map<String, dynamic>>,page: null == page ? _self.page : page // ignore: cast_nullable_to_non_nullable
as int,pageSize: null == pageSize ? _self.pageSize : pageSize // ignore: cast_nullable_to_non_nullable
as int,total: null == total ? _self.total : total // ignore: cast_nullable_to_non_nullable
as int,pages: null == pages ? _self.pages : pages // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [PageResult].
extension PageResultPatterns on PageResult {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PageResult value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PageResult() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PageResult value)  $default,){
final _that = this;
switch (_that) {
case _PageResult():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PageResult value)?  $default,){
final _that = this;
switch (_that) {
case _PageResult() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<Map<String, dynamic>> items,  int page,  int pageSize,  int total,  int pages)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PageResult() when $default != null:
return $default(_that.items,_that.page,_that.pageSize,_that.total,_that.pages);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<Map<String, dynamic>> items,  int page,  int pageSize,  int total,  int pages)  $default,) {final _that = this;
switch (_that) {
case _PageResult():
return $default(_that.items,_that.page,_that.pageSize,_that.total,_that.pages);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<Map<String, dynamic>> items,  int page,  int pageSize,  int total,  int pages)?  $default,) {final _that = this;
switch (_that) {
case _PageResult() when $default != null:
return $default(_that.items,_that.page,_that.pageSize,_that.total,_that.pages);case _:
  return null;

}
}

}

/// @nodoc


class _PageResult implements PageResult {
  const _PageResult({required final  List<Map<String, dynamic>> items, this.page = 1, this.pageSize = 20, this.total = 0, this.pages = 0}): _items = items;
  

 final  List<Map<String, dynamic>> _items;
@override List<Map<String, dynamic>> get items {
  if (_items is EqualUnmodifiableListView) return _items;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_items);
}

@override@JsonKey() final  int page;
@override@JsonKey() final  int pageSize;
@override@JsonKey() final  int total;
@override@JsonKey() final  int pages;

/// Create a copy of PageResult
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PageResultCopyWith<_PageResult> get copyWith => __$PageResultCopyWithImpl<_PageResult>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _PageResult&&const DeepCollectionEquality().equals(other._items, _items)&&(identical(other.page, page) || other.page == page)&&(identical(other.pageSize, pageSize) || other.pageSize == pageSize)&&(identical(other.total, total) || other.total == total)&&(identical(other.pages, pages) || other.pages == pages));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(_items),page,pageSize,total,pages);

@override
String toString() {
  return 'PageResult(items: $items, page: $page, pageSize: $pageSize, total: $total, pages: $pages)';
}


}

/// @nodoc
abstract mixin class _$PageResultCopyWith<$Res> implements $PageResultCopyWith<$Res> {
  factory _$PageResultCopyWith(_PageResult value, $Res Function(_PageResult) _then) = __$PageResultCopyWithImpl;
@override @useResult
$Res call({
 List<Map<String, dynamic>> items, int page, int pageSize, int total, int pages
});




}
/// @nodoc
class __$PageResultCopyWithImpl<$Res>
    implements _$PageResultCopyWith<$Res> {
  __$PageResultCopyWithImpl(this._self, this._then);

  final _PageResult _self;
  final $Res Function(_PageResult) _then;

/// Create a copy of PageResult
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? items = null,Object? page = null,Object? pageSize = null,Object? total = null,Object? pages = null,}) {
  return _then(_PageResult(
items: null == items ? _self._items : items // ignore: cast_nullable_to_non_nullable
as List<Map<String, dynamic>>,page: null == page ? _self.page : page // ignore: cast_nullable_to_non_nullable
as int,pageSize: null == pageSize ? _self.pageSize : pageSize // ignore: cast_nullable_to_non_nullable
as int,total: null == total ? _self.total : total // ignore: cast_nullable_to_non_nullable
as int,pages: null == pages ? _self.pages : pages // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc
mixin _$Query {

 String get path; Map<String, dynamic> get params;
/// Create a copy of Query
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$QueryCopyWith<Query> get copyWith => _$QueryCopyWithImpl<Query>(this as Query, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Query&&(identical(other.path, path) || other.path == path)&&const DeepCollectionEquality().equals(other.params, params));
}


@override
int get hashCode => Object.hash(runtimeType,path,const DeepCollectionEquality().hash(params));

@override
String toString() {
  return 'Query(path: $path, params: $params)';
}


}

/// @nodoc
abstract mixin class $QueryCopyWith<$Res>  {
  factory $QueryCopyWith(Query value, $Res Function(Query) _then) = _$QueryCopyWithImpl;
@useResult
$Res call({
 String path, Map<String, dynamic> params
});




}
/// @nodoc
class _$QueryCopyWithImpl<$Res>
    implements $QueryCopyWith<$Res> {
  _$QueryCopyWithImpl(this._self, this._then);

  final Query _self;
  final $Res Function(Query) _then;

/// Create a copy of Query
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? path = null,Object? params = null,}) {
  return _then(_self.copyWith(
path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,params: null == params ? _self.params : params // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,
  ));
}

}


/// Adds pattern-matching-related methods to [Query].
extension QueryPatterns on Query {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Query value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Query() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Query value)  $default,){
final _that = this;
switch (_that) {
case _Query():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Query value)?  $default,){
final _that = this;
switch (_that) {
case _Query() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String path,  Map<String, dynamic> params)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Query() when $default != null:
return $default(_that.path,_that.params);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String path,  Map<String, dynamic> params)  $default,) {final _that = this;
switch (_that) {
case _Query():
return $default(_that.path,_that.params);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String path,  Map<String, dynamic> params)?  $default,) {final _that = this;
switch (_that) {
case _Query() when $default != null:
return $default(_that.path,_that.params);case _:
  return null;

}
}

}

/// @nodoc


class _Query implements Query {
  const _Query(this.path, [final  Map<String, dynamic> params = const <String, dynamic>{}]): _params = params;
  

@override final  String path;
 final  Map<String, dynamic> _params;
@override@JsonKey() Map<String, dynamic> get params {
  if (_params is EqualUnmodifiableMapView) return _params;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_params);
}


/// Create a copy of Query
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$QueryCopyWith<_Query> get copyWith => __$QueryCopyWithImpl<_Query>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Query&&(identical(other.path, path) || other.path == path)&&const DeepCollectionEquality().equals(other._params, _params));
}


@override
int get hashCode => Object.hash(runtimeType,path,const DeepCollectionEquality().hash(_params));

@override
String toString() {
  return 'Query(path: $path, params: $params)';
}


}

/// @nodoc
abstract mixin class _$QueryCopyWith<$Res> implements $QueryCopyWith<$Res> {
  factory _$QueryCopyWith(_Query value, $Res Function(_Query) _then) = __$QueryCopyWithImpl;
@override @useResult
$Res call({
 String path, Map<String, dynamic> params
});




}
/// @nodoc
class __$QueryCopyWithImpl<$Res>
    implements _$QueryCopyWith<$Res> {
  __$QueryCopyWithImpl(this._self, this._then);

  final _Query _self;
  final $Res Function(_Query) _then;

/// Create a copy of Query
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? path = null,Object? params = null,}) {
  return _then(_Query(
null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,null == params ? _self._params : params // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,
  ));
}


}

/// @nodoc
mixin _$Command {

 String get method; String get path; Object? get body; Map<String, dynamic>? get query;
/// Create a copy of Command
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CommandCopyWith<Command> get copyWith => _$CommandCopyWithImpl<Command>(this as Command, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Command&&(identical(other.method, method) || other.method == method)&&(identical(other.path, path) || other.path == path)&&const DeepCollectionEquality().equals(other.body, body)&&const DeepCollectionEquality().equals(other.query, query));
}


@override
int get hashCode => Object.hash(runtimeType,method,path,const DeepCollectionEquality().hash(body),const DeepCollectionEquality().hash(query));

@override
String toString() {
  return 'Command(method: $method, path: $path, body: $body, query: $query)';
}


}

/// @nodoc
abstract mixin class $CommandCopyWith<$Res>  {
  factory $CommandCopyWith(Command value, $Res Function(Command) _then) = _$CommandCopyWithImpl;
@useResult
$Res call({
 String method, String path, Object? body, Map<String, dynamic>? query
});




}
/// @nodoc
class _$CommandCopyWithImpl<$Res>
    implements $CommandCopyWith<$Res> {
  _$CommandCopyWithImpl(this._self, this._then);

  final Command _self;
  final $Res Function(Command) _then;

/// Create a copy of Command
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? method = null,Object? path = null,Object? body = freezed,Object? query = freezed,}) {
  return _then(_self.copyWith(
method: null == method ? _self.method : method // ignore: cast_nullable_to_non_nullable
as String,path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,body: freezed == body ? _self.body : body ,query: freezed == query ? _self.query : query // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>?,
  ));
}

}


/// Adds pattern-matching-related methods to [Command].
extension CommandPatterns on Command {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Command value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Command() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Command value)  $default,){
final _that = this;
switch (_that) {
case _Command():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Command value)?  $default,){
final _that = this;
switch (_that) {
case _Command() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String method,  String path,  Object? body,  Map<String, dynamic>? query)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Command() when $default != null:
return $default(_that.method,_that.path,_that.body,_that.query);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String method,  String path,  Object? body,  Map<String, dynamic>? query)  $default,) {final _that = this;
switch (_that) {
case _Command():
return $default(_that.method,_that.path,_that.body,_that.query);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String method,  String path,  Object? body,  Map<String, dynamic>? query)?  $default,) {final _that = this;
switch (_that) {
case _Command() when $default != null:
return $default(_that.method,_that.path,_that.body,_that.query);case _:
  return null;

}
}

}

/// @nodoc


class _Command implements Command {
  const _Command(this.method, this.path, {this.body, final  Map<String, dynamic>? query}): _query = query;
  

@override final  String method;
@override final  String path;
@override final  Object? body;
 final  Map<String, dynamic>? _query;
@override Map<String, dynamic>? get query {
  final value = _query;
  if (value == null) return null;
  if (_query is EqualUnmodifiableMapView) return _query;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}


/// Create a copy of Command
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$CommandCopyWith<_Command> get copyWith => __$CommandCopyWithImpl<_Command>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Command&&(identical(other.method, method) || other.method == method)&&(identical(other.path, path) || other.path == path)&&const DeepCollectionEquality().equals(other.body, body)&&const DeepCollectionEquality().equals(other._query, _query));
}


@override
int get hashCode => Object.hash(runtimeType,method,path,const DeepCollectionEquality().hash(body),const DeepCollectionEquality().hash(_query));

@override
String toString() {
  return 'Command(method: $method, path: $path, body: $body, query: $query)';
}


}

/// @nodoc
abstract mixin class _$CommandCopyWith<$Res> implements $CommandCopyWith<$Res> {
  factory _$CommandCopyWith(_Command value, $Res Function(_Command) _then) = __$CommandCopyWithImpl;
@override @useResult
$Res call({
 String method, String path, Object? body, Map<String, dynamic>? query
});




}
/// @nodoc
class __$CommandCopyWithImpl<$Res>
    implements _$CommandCopyWith<$Res> {
  __$CommandCopyWithImpl(this._self, this._then);

  final _Command _self;
  final $Res Function(_Command) _then;

/// Create a copy of Command
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? method = null,Object? path = null,Object? body = freezed,Object? query = freezed,}) {
  return _then(_Command(
null == method ? _self.method : method // ignore: cast_nullable_to_non_nullable
as String,null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,body: freezed == body ? _self.body : body ,query: freezed == query ? _self._query : query // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>?,
  ));
}


}

/// @nodoc
mixin _$LoginOutcome {





@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LoginOutcome);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'LoginOutcome()';
}


}

/// @nodoc
class $LoginOutcomeCopyWith<$Res>  {
$LoginOutcomeCopyWith(LoginOutcome _, $Res Function(LoginOutcome) __);
}


/// Adds pattern-matching-related methods to [LoginOutcome].
extension LoginOutcomePatterns on LoginOutcome {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( SignedInOutcome value)?  signedIn,TResult Function( NeedsCodeOutcome value)?  needsCode,required TResult orElse(),}){
final _that = this;
switch (_that) {
case SignedInOutcome() when signedIn != null:
return signedIn(_that);case NeedsCodeOutcome() when needsCode != null:
return needsCode(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( SignedInOutcome value)  signedIn,required TResult Function( NeedsCodeOutcome value)  needsCode,}){
final _that = this;
switch (_that) {
case SignedInOutcome():
return signedIn(_that);case NeedsCodeOutcome():
return needsCode(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( SignedInOutcome value)?  signedIn,TResult? Function( NeedsCodeOutcome value)?  needsCode,}){
final _that = this;
switch (_that) {
case SignedInOutcome() when signedIn != null:
return signedIn(_that);case NeedsCodeOutcome() when needsCode != null:
return needsCode(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( SessionUser user)?  signedIn,TResult Function( String challenge,  String method)?  needsCode,required TResult orElse(),}) {final _that = this;
switch (_that) {
case SignedInOutcome() when signedIn != null:
return signedIn(_that.user);case NeedsCodeOutcome() when needsCode != null:
return needsCode(_that.challenge,_that.method);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( SessionUser user)  signedIn,required TResult Function( String challenge,  String method)  needsCode,}) {final _that = this;
switch (_that) {
case SignedInOutcome():
return signedIn(_that.user);case NeedsCodeOutcome():
return needsCode(_that.challenge,_that.method);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( SessionUser user)?  signedIn,TResult? Function( String challenge,  String method)?  needsCode,}) {final _that = this;
switch (_that) {
case SignedInOutcome() when signedIn != null:
return signedIn(_that.user);case NeedsCodeOutcome() when needsCode != null:
return needsCode(_that.challenge,_that.method);case _:
  return null;

}
}

}

/// @nodoc


class SignedInOutcome implements LoginOutcome {
  const SignedInOutcome(this.user);
  

 final  SessionUser user;

/// Create a copy of LoginOutcome
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SignedInOutcomeCopyWith<SignedInOutcome> get copyWith => _$SignedInOutcomeCopyWithImpl<SignedInOutcome>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SignedInOutcome&&(identical(other.user, user) || other.user == user));
}


@override
int get hashCode => Object.hash(runtimeType,user);

@override
String toString() {
  return 'LoginOutcome.signedIn(user: $user)';
}


}

/// @nodoc
abstract mixin class $SignedInOutcomeCopyWith<$Res> implements $LoginOutcomeCopyWith<$Res> {
  factory $SignedInOutcomeCopyWith(SignedInOutcome value, $Res Function(SignedInOutcome) _then) = _$SignedInOutcomeCopyWithImpl;
@useResult
$Res call({
 SessionUser user
});


$SessionUserCopyWith<$Res> get user;

}
/// @nodoc
class _$SignedInOutcomeCopyWithImpl<$Res>
    implements $SignedInOutcomeCopyWith<$Res> {
  _$SignedInOutcomeCopyWithImpl(this._self, this._then);

  final SignedInOutcome _self;
  final $Res Function(SignedInOutcome) _then;

/// Create a copy of LoginOutcome
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? user = null,}) {
  return _then(SignedInOutcome(
null == user ? _self.user : user // ignore: cast_nullable_to_non_nullable
as SessionUser,
  ));
}

/// Create a copy of LoginOutcome
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$SessionUserCopyWith<$Res> get user {
  
  return $SessionUserCopyWith<$Res>(_self.user, (value) {
    return _then(_self.copyWith(user: value));
  });
}
}

/// @nodoc


class NeedsCodeOutcome implements LoginOutcome {
  const NeedsCodeOutcome({required this.challenge, required this.method});
  

 final  String challenge;
 final  String method;

/// Create a copy of LoginOutcome
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$NeedsCodeOutcomeCopyWith<NeedsCodeOutcome> get copyWith => _$NeedsCodeOutcomeCopyWithImpl<NeedsCodeOutcome>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is NeedsCodeOutcome&&(identical(other.challenge, challenge) || other.challenge == challenge)&&(identical(other.method, method) || other.method == method));
}


@override
int get hashCode => Object.hash(runtimeType,challenge,method);

@override
String toString() {
  return 'LoginOutcome.needsCode(challenge: $challenge, method: $method)';
}


}

/// @nodoc
abstract mixin class $NeedsCodeOutcomeCopyWith<$Res> implements $LoginOutcomeCopyWith<$Res> {
  factory $NeedsCodeOutcomeCopyWith(NeedsCodeOutcome value, $Res Function(NeedsCodeOutcome) _then) = _$NeedsCodeOutcomeCopyWithImpl;
@useResult
$Res call({
 String challenge, String method
});




}
/// @nodoc
class _$NeedsCodeOutcomeCopyWithImpl<$Res>
    implements $NeedsCodeOutcomeCopyWith<$Res> {
  _$NeedsCodeOutcomeCopyWithImpl(this._self, this._then);

  final NeedsCodeOutcome _self;
  final $Res Function(NeedsCodeOutcome) _then;

/// Create a copy of LoginOutcome
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? challenge = null,Object? method = null,}) {
  return _then(NeedsCodeOutcome(
challenge: null == challenge ? _self.challenge : challenge // ignore: cast_nullable_to_non_nullable
as String,method: null == method ? _self.method : method // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on
