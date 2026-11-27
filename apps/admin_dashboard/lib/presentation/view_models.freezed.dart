// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'view_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$SessionState {





@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SessionState);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'SessionState()';
}


}

/// @nodoc
class $SessionStateCopyWith<$Res>  {
$SessionStateCopyWith(SessionState _, $Res Function(SessionState) __);
}


/// Adds pattern-matching-related methods to [SessionState].
extension SessionStatePatterns on SessionState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( Restoring value)?  restoring,TResult Function( SignedOut value)?  signedOut,TResult Function( AwaitingCode value)?  awaitingCode,TResult Function( SignedIn value)?  signedIn,required TResult orElse(),}){
final _that = this;
switch (_that) {
case Restoring() when restoring != null:
return restoring(_that);case SignedOut() when signedOut != null:
return signedOut(_that);case AwaitingCode() when awaitingCode != null:
return awaitingCode(_that);case SignedIn() when signedIn != null:
return signedIn(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( Restoring value)  restoring,required TResult Function( SignedOut value)  signedOut,required TResult Function( AwaitingCode value)  awaitingCode,required TResult Function( SignedIn value)  signedIn,}){
final _that = this;
switch (_that) {
case Restoring():
return restoring(_that);case SignedOut():
return signedOut(_that);case AwaitingCode():
return awaitingCode(_that);case SignedIn():
return signedIn(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( Restoring value)?  restoring,TResult? Function( SignedOut value)?  signedOut,TResult? Function( AwaitingCode value)?  awaitingCode,TResult? Function( SignedIn value)?  signedIn,}){
final _that = this;
switch (_that) {
case Restoring() when restoring != null:
return restoring(_that);case SignedOut() when signedOut != null:
return signedOut(_that);case AwaitingCode() when awaitingCode != null:
return awaitingCode(_that);case SignedIn() when signedIn != null:
return signedIn(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  restoring,TResult Function( String? notice,  String? error,  bool busy)?  signedOut,TResult Function( String challenge,  String method,  bool remember,  String? error,  bool busy)?  awaitingCode,TResult Function( SessionUser user)?  signedIn,required TResult orElse(),}) {final _that = this;
switch (_that) {
case Restoring() when restoring != null:
return restoring();case SignedOut() when signedOut != null:
return signedOut(_that.notice,_that.error,_that.busy);case AwaitingCode() when awaitingCode != null:
return awaitingCode(_that.challenge,_that.method,_that.remember,_that.error,_that.busy);case SignedIn() when signedIn != null:
return signedIn(_that.user);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  restoring,required TResult Function( String? notice,  String? error,  bool busy)  signedOut,required TResult Function( String challenge,  String method,  bool remember,  String? error,  bool busy)  awaitingCode,required TResult Function( SessionUser user)  signedIn,}) {final _that = this;
switch (_that) {
case Restoring():
return restoring();case SignedOut():
return signedOut(_that.notice,_that.error,_that.busy);case AwaitingCode():
return awaitingCode(_that.challenge,_that.method,_that.remember,_that.error,_that.busy);case SignedIn():
return signedIn(_that.user);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  restoring,TResult? Function( String? notice,  String? error,  bool busy)?  signedOut,TResult? Function( String challenge,  String method,  bool remember,  String? error,  bool busy)?  awaitingCode,TResult? Function( SessionUser user)?  signedIn,}) {final _that = this;
switch (_that) {
case Restoring() when restoring != null:
return restoring();case SignedOut() when signedOut != null:
return signedOut(_that.notice,_that.error,_that.busy);case AwaitingCode() when awaitingCode != null:
return awaitingCode(_that.challenge,_that.method,_that.remember,_that.error,_that.busy);case SignedIn() when signedIn != null:
return signedIn(_that.user);case _:
  return null;

}
}

}

/// @nodoc


class Restoring implements SessionState {
  const Restoring();
  






@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Restoring);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'SessionState.restoring()';
}


}




/// @nodoc


class SignedOut implements SessionState {
  const SignedOut({this.notice, this.error, this.busy = false});
  

 final  String? notice;
 final  String? error;
@JsonKey() final  bool busy;

/// Create a copy of SessionState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SignedOutCopyWith<SignedOut> get copyWith => _$SignedOutCopyWithImpl<SignedOut>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SignedOut&&(identical(other.notice, notice) || other.notice == notice)&&(identical(other.error, error) || other.error == error)&&(identical(other.busy, busy) || other.busy == busy));
}


@override
int get hashCode => Object.hash(runtimeType,notice,error,busy);

@override
String toString() {
  return 'SessionState.signedOut(notice: $notice, error: $error, busy: $busy)';
}


}

/// @nodoc
abstract mixin class $SignedOutCopyWith<$Res> implements $SessionStateCopyWith<$Res> {
  factory $SignedOutCopyWith(SignedOut value, $Res Function(SignedOut) _then) = _$SignedOutCopyWithImpl;
@useResult
$Res call({
 String? notice, String? error, bool busy
});




}
/// @nodoc
class _$SignedOutCopyWithImpl<$Res>
    implements $SignedOutCopyWith<$Res> {
  _$SignedOutCopyWithImpl(this._self, this._then);

  final SignedOut _self;
  final $Res Function(SignedOut) _then;

/// Create a copy of SessionState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? notice = freezed,Object? error = freezed,Object? busy = null,}) {
  return _then(SignedOut(
notice: freezed == notice ? _self.notice : notice // ignore: cast_nullable_to_non_nullable
as String?,error: freezed == error ? _self.error : error // ignore: cast_nullable_to_non_nullable
as String?,busy: null == busy ? _self.busy : busy // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class AwaitingCode implements SessionState {
  const AwaitingCode({required this.challenge, required this.method, required this.remember, this.error, this.busy = false});
  

 final  String challenge;
 final  String method;
 final  bool remember;
 final  String? error;
@JsonKey() final  bool busy;

/// Create a copy of SessionState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AwaitingCodeCopyWith<AwaitingCode> get copyWith => _$AwaitingCodeCopyWithImpl<AwaitingCode>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AwaitingCode&&(identical(other.challenge, challenge) || other.challenge == challenge)&&(identical(other.method, method) || other.method == method)&&(identical(other.remember, remember) || other.remember == remember)&&(identical(other.error, error) || other.error == error)&&(identical(other.busy, busy) || other.busy == busy));
}


@override
int get hashCode => Object.hash(runtimeType,challenge,method,remember,error,busy);

@override
String toString() {
  return 'SessionState.awaitingCode(challenge: $challenge, method: $method, remember: $remember, error: $error, busy: $busy)';
}


}

/// @nodoc
abstract mixin class $AwaitingCodeCopyWith<$Res> implements $SessionStateCopyWith<$Res> {
  factory $AwaitingCodeCopyWith(AwaitingCode value, $Res Function(AwaitingCode) _then) = _$AwaitingCodeCopyWithImpl;
@useResult
$Res call({
 String challenge, String method, bool remember, String? error, bool busy
});




}
/// @nodoc
class _$AwaitingCodeCopyWithImpl<$Res>
    implements $AwaitingCodeCopyWith<$Res> {
  _$AwaitingCodeCopyWithImpl(this._self, this._then);

  final AwaitingCode _self;
  final $Res Function(AwaitingCode) _then;

/// Create a copy of SessionState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? challenge = null,Object? method = null,Object? remember = null,Object? error = freezed,Object? busy = null,}) {
  return _then(AwaitingCode(
challenge: null == challenge ? _self.challenge : challenge // ignore: cast_nullable_to_non_nullable
as String,method: null == method ? _self.method : method // ignore: cast_nullable_to_non_nullable
as String,remember: null == remember ? _self.remember : remember // ignore: cast_nullable_to_non_nullable
as bool,error: freezed == error ? _self.error : error // ignore: cast_nullable_to_non_nullable
as String?,busy: null == busy ? _self.busy : busy // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class SignedIn implements SessionState {
  const SignedIn(this.user);
  

 final  SessionUser user;

/// Create a copy of SessionState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SignedInCopyWith<SignedIn> get copyWith => _$SignedInCopyWithImpl<SignedIn>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SignedIn&&(identical(other.user, user) || other.user == user));
}


@override
int get hashCode => Object.hash(runtimeType,user);

@override
String toString() {
  return 'SessionState.signedIn(user: $user)';
}


}

/// @nodoc
abstract mixin class $SignedInCopyWith<$Res> implements $SessionStateCopyWith<$Res> {
  factory $SignedInCopyWith(SignedIn value, $Res Function(SignedIn) _then) = _$SignedInCopyWithImpl;
@useResult
$Res call({
 SessionUser user
});


$SessionUserCopyWith<$Res> get user;

}
/// @nodoc
class _$SignedInCopyWithImpl<$Res>
    implements $SignedInCopyWith<$Res> {
  _$SignedInCopyWithImpl(this._self, this._then);

  final SignedIn _self;
  final $Res Function(SignedIn) _then;

/// Create a copy of SessionState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? user = null,}) {
  return _then(SignedIn(
null == user ? _self.user : user // ignore: cast_nullable_to_non_nullable
as SessionUser,
  ));
}

/// Create a copy of SessionState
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
mixin _$ListState {

 int get page; String get search; String? get sort; int get tab; Map<String, String> get filters;
/// Create a copy of ListState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ListStateCopyWith<ListState> get copyWith => _$ListStateCopyWithImpl<ListState>(this as ListState, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ListState&&(identical(other.page, page) || other.page == page)&&(identical(other.search, search) || other.search == search)&&(identical(other.sort, sort) || other.sort == sort)&&(identical(other.tab, tab) || other.tab == tab)&&const DeepCollectionEquality().equals(other.filters, filters));
}


@override
int get hashCode => Object.hash(runtimeType,page,search,sort,tab,const DeepCollectionEquality().hash(filters));

@override
String toString() {
  return 'ListState(page: $page, search: $search, sort: $sort, tab: $tab, filters: $filters)';
}


}

/// @nodoc
abstract mixin class $ListStateCopyWith<$Res>  {
  factory $ListStateCopyWith(ListState value, $Res Function(ListState) _then) = _$ListStateCopyWithImpl;
@useResult
$Res call({
 int page, String search, String? sort, int tab, Map<String, String> filters
});




}
/// @nodoc
class _$ListStateCopyWithImpl<$Res>
    implements $ListStateCopyWith<$Res> {
  _$ListStateCopyWithImpl(this._self, this._then);

  final ListState _self;
  final $Res Function(ListState) _then;

/// Create a copy of ListState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? page = null,Object? search = null,Object? sort = freezed,Object? tab = null,Object? filters = null,}) {
  return _then(_self.copyWith(
page: null == page ? _self.page : page // ignore: cast_nullable_to_non_nullable
as int,search: null == search ? _self.search : search // ignore: cast_nullable_to_non_nullable
as String,sort: freezed == sort ? _self.sort : sort // ignore: cast_nullable_to_non_nullable
as String?,tab: null == tab ? _self.tab : tab // ignore: cast_nullable_to_non_nullable
as int,filters: null == filters ? _self.filters : filters // ignore: cast_nullable_to_non_nullable
as Map<String, String>,
  ));
}

}


/// Adds pattern-matching-related methods to [ListState].
extension ListStatePatterns on ListState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ListState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ListState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ListState value)  $default,){
final _that = this;
switch (_that) {
case _ListState():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ListState value)?  $default,){
final _that = this;
switch (_that) {
case _ListState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int page,  String search,  String? sort,  int tab,  Map<String, String> filters)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ListState() when $default != null:
return $default(_that.page,_that.search,_that.sort,_that.tab,_that.filters);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int page,  String search,  String? sort,  int tab,  Map<String, String> filters)  $default,) {final _that = this;
switch (_that) {
case _ListState():
return $default(_that.page,_that.search,_that.sort,_that.tab,_that.filters);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int page,  String search,  String? sort,  int tab,  Map<String, String> filters)?  $default,) {final _that = this;
switch (_that) {
case _ListState() when $default != null:
return $default(_that.page,_that.search,_that.sort,_that.tab,_that.filters);case _:
  return null;

}
}

}

/// @nodoc


class _ListState implements ListState {
  const _ListState({this.page = 1, this.search = '', this.sort, this.tab = 0, final  Map<String, String> filters = const <String, String>{}}): _filters = filters;
  

@override@JsonKey() final  int page;
@override@JsonKey() final  String search;
@override final  String? sort;
@override@JsonKey() final  int tab;
 final  Map<String, String> _filters;
@override@JsonKey() Map<String, String> get filters {
  if (_filters is EqualUnmodifiableMapView) return _filters;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_filters);
}


/// Create a copy of ListState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ListStateCopyWith<_ListState> get copyWith => __$ListStateCopyWithImpl<_ListState>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _ListState&&(identical(other.page, page) || other.page == page)&&(identical(other.search, search) || other.search == search)&&(identical(other.sort, sort) || other.sort == sort)&&(identical(other.tab, tab) || other.tab == tab)&&const DeepCollectionEquality().equals(other._filters, _filters));
}


@override
int get hashCode => Object.hash(runtimeType,page,search,sort,tab,const DeepCollectionEquality().hash(_filters));

@override
String toString() {
  return 'ListState(page: $page, search: $search, sort: $sort, tab: $tab, filters: $filters)';
}


}

/// @nodoc
abstract mixin class _$ListStateCopyWith<$Res> implements $ListStateCopyWith<$Res> {
  factory _$ListStateCopyWith(_ListState value, $Res Function(_ListState) _then) = __$ListStateCopyWithImpl;
@override @useResult
$Res call({
 int page, String search, String? sort, int tab, Map<String, String> filters
});




}
/// @nodoc
class __$ListStateCopyWithImpl<$Res>
    implements _$ListStateCopyWith<$Res> {
  __$ListStateCopyWithImpl(this._self, this._then);

  final _ListState _self;
  final $Res Function(_ListState) _then;

/// Create a copy of ListState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? page = null,Object? search = null,Object? sort = freezed,Object? tab = null,Object? filters = null,}) {
  return _then(_ListState(
page: null == page ? _self.page : page // ignore: cast_nullable_to_non_nullable
as int,search: null == search ? _self.search : search // ignore: cast_nullable_to_non_nullable
as String,sort: freezed == sort ? _self.sort : sort // ignore: cast_nullable_to_non_nullable
as String?,tab: null == tab ? _self.tab : tab // ignore: cast_nullable_to_non_nullable
as int,filters: null == filters ? _self._filters : filters // ignore: cast_nullable_to_non_nullable
as Map<String, String>,
  ));
}


}

/// @nodoc
mixin _$ActionResult {





@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ActionResult);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'ActionResult()';
}


}

/// @nodoc
class $ActionResultCopyWith<$Res>  {
$ActionResultCopyWith(ActionResult _, $Res Function(ActionResult) __);
}


/// Adds pattern-matching-related methods to [ActionResult].
extension ActionResultPatterns on ActionResult {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( ActionSuccess value)?  success,TResult Function( ActionFailure value)?  failure,required TResult orElse(),}){
final _that = this;
switch (_that) {
case ActionSuccess() when success != null:
return success(_that);case ActionFailure() when failure != null:
return failure(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( ActionSuccess value)  success,required TResult Function( ActionFailure value)  failure,}){
final _that = this;
switch (_that) {
case ActionSuccess():
return success(_that);case ActionFailure():
return failure(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( ActionSuccess value)?  success,TResult? Function( ActionFailure value)?  failure,}){
final _that = this;
switch (_that) {
case ActionSuccess() when success != null:
return success(_that);case ActionFailure() when failure != null:
return failure(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( Object? data)?  success,TResult Function( String message)?  failure,required TResult orElse(),}) {final _that = this;
switch (_that) {
case ActionSuccess() when success != null:
return success(_that.data);case ActionFailure() when failure != null:
return failure(_that.message);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( Object? data)  success,required TResult Function( String message)  failure,}) {final _that = this;
switch (_that) {
case ActionSuccess():
return success(_that.data);case ActionFailure():
return failure(_that.message);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( Object? data)?  success,TResult? Function( String message)?  failure,}) {final _that = this;
switch (_that) {
case ActionSuccess() when success != null:
return success(_that.data);case ActionFailure() when failure != null:
return failure(_that.message);case _:
  return null;

}
}

}

/// @nodoc


class ActionSuccess implements ActionResult {
  const ActionSuccess(this.data);
  

 final  Object? data;

/// Create a copy of ActionResult
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ActionSuccessCopyWith<ActionSuccess> get copyWith => _$ActionSuccessCopyWithImpl<ActionSuccess>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ActionSuccess&&const DeepCollectionEquality().equals(other.data, data));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(data));

@override
String toString() {
  return 'ActionResult.success(data: $data)';
}


}

/// @nodoc
abstract mixin class $ActionSuccessCopyWith<$Res> implements $ActionResultCopyWith<$Res> {
  factory $ActionSuccessCopyWith(ActionSuccess value, $Res Function(ActionSuccess) _then) = _$ActionSuccessCopyWithImpl;
@useResult
$Res call({
 Object? data
});




}
/// @nodoc
class _$ActionSuccessCopyWithImpl<$Res>
    implements $ActionSuccessCopyWith<$Res> {
  _$ActionSuccessCopyWithImpl(this._self, this._then);

  final ActionSuccess _self;
  final $Res Function(ActionSuccess) _then;

/// Create a copy of ActionResult
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? data = freezed,}) {
  return _then(ActionSuccess(
freezed == data ? _self.data : data ,
  ));
}


}

/// @nodoc


class ActionFailure implements ActionResult {
  const ActionFailure(this.message);
  

 final  String message;

/// Create a copy of ActionResult
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ActionFailureCopyWith<ActionFailure> get copyWith => _$ActionFailureCopyWithImpl<ActionFailure>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ActionFailure&&(identical(other.message, message) || other.message == message));
}


@override
int get hashCode => Object.hash(runtimeType,message);

@override
String toString() {
  return 'ActionResult.failure(message: $message)';
}


}

/// @nodoc
abstract mixin class $ActionFailureCopyWith<$Res> implements $ActionResultCopyWith<$Res> {
  factory $ActionFailureCopyWith(ActionFailure value, $Res Function(ActionFailure) _then) = _$ActionFailureCopyWithImpl;
@useResult
$Res call({
 String message
});




}
/// @nodoc
class _$ActionFailureCopyWithImpl<$Res>
    implements $ActionFailureCopyWith<$Res> {
  _$ActionFailureCopyWithImpl(this._self, this._then);

  final ActionFailure _self;
  final $Res Function(ActionFailure) _then;

/// Create a copy of ActionResult
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? message = null,}) {
  return _then(ActionFailure(
null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on
