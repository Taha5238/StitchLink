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
mixin _$SessionState implements DiagnosticableTreeMixin {




@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  properties
    ..add(DiagnosticsProperty('type', 'SessionState'))
    ;
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SessionState);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( Starting value)?  starting,TResult Function( Onboarding value)?  onboarding,TResult Function( SignedOut value)?  signedOut,TResult Function( Verifying value)?  verifying,TResult Function( SecondFactor value)?  secondFactor,TResult Function( SignedIn value)?  signedIn,required TResult orElse(),}){
final _that = this;
switch (_that) {
case Starting() when starting != null:
return starting(_that);case Onboarding() when onboarding != null:
return onboarding(_that);case SignedOut() when signedOut != null:
return signedOut(_that);case Verifying() when verifying != null:
return verifying(_that);case SecondFactor() when secondFactor != null:
return secondFactor(_that);case SignedIn() when signedIn != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( Starting value)  starting,required TResult Function( Onboarding value)  onboarding,required TResult Function( SignedOut value)  signedOut,required TResult Function( Verifying value)  verifying,required TResult Function( SecondFactor value)  secondFactor,required TResult Function( SignedIn value)  signedIn,}){
final _that = this;
switch (_that) {
case Starting():
return starting(_that);case Onboarding():
return onboarding(_that);case SignedOut():
return signedOut(_that);case Verifying():
return verifying(_that);case SecondFactor():
return secondFactor(_that);case SignedIn():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( Starting value)?  starting,TResult? Function( Onboarding value)?  onboarding,TResult? Function( SignedOut value)?  signedOut,TResult? Function( Verifying value)?  verifying,TResult? Function( SecondFactor value)?  secondFactor,TResult? Function( SignedIn value)?  signedIn,}){
final _that = this;
switch (_that) {
case Starting() when starting != null:
return starting(_that);case Onboarding() when onboarding != null:
return onboarding(_that);case SignedOut() when signedOut != null:
return signedOut(_that);case Verifying() when verifying != null:
return verifying(_that);case SecondFactor() when secondFactor != null:
return secondFactor(_that);case SignedIn() when signedIn != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  starting,TResult Function()?  onboarding,TResult Function( String? notice)?  signedOut,TResult Function( String identifier,  OtpInfo otp,  bool registered)?  verifying,TResult Function( String challenge,  String method,  bool remember)?  secondFactor,TResult Function( CustomerUser user,  bool isNew)?  signedIn,required TResult orElse(),}) {final _that = this;
switch (_that) {
case Starting() when starting != null:
return starting();case Onboarding() when onboarding != null:
return onboarding();case SignedOut() when signedOut != null:
return signedOut(_that.notice);case Verifying() when verifying != null:
return verifying(_that.identifier,_that.otp,_that.registered);case SecondFactor() when secondFactor != null:
return secondFactor(_that.challenge,_that.method,_that.remember);case SignedIn() when signedIn != null:
return signedIn(_that.user,_that.isNew);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  starting,required TResult Function()  onboarding,required TResult Function( String? notice)  signedOut,required TResult Function( String identifier,  OtpInfo otp,  bool registered)  verifying,required TResult Function( String challenge,  String method,  bool remember)  secondFactor,required TResult Function( CustomerUser user,  bool isNew)  signedIn,}) {final _that = this;
switch (_that) {
case Starting():
return starting();case Onboarding():
return onboarding();case SignedOut():
return signedOut(_that.notice);case Verifying():
return verifying(_that.identifier,_that.otp,_that.registered);case SecondFactor():
return secondFactor(_that.challenge,_that.method,_that.remember);case SignedIn():
return signedIn(_that.user,_that.isNew);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  starting,TResult? Function()?  onboarding,TResult? Function( String? notice)?  signedOut,TResult? Function( String identifier,  OtpInfo otp,  bool registered)?  verifying,TResult? Function( String challenge,  String method,  bool remember)?  secondFactor,TResult? Function( CustomerUser user,  bool isNew)?  signedIn,}) {final _that = this;
switch (_that) {
case Starting() when starting != null:
return starting();case Onboarding() when onboarding != null:
return onboarding();case SignedOut() when signedOut != null:
return signedOut(_that.notice);case Verifying() when verifying != null:
return verifying(_that.identifier,_that.otp,_that.registered);case SecondFactor() when secondFactor != null:
return secondFactor(_that.challenge,_that.method,_that.remember);case SignedIn() when signedIn != null:
return signedIn(_that.user,_that.isNew);case _:
  return null;

}
}

}

/// @nodoc


class Starting with DiagnosticableTreeMixin implements SessionState {
  const Starting();
  





@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  properties
    ..add(DiagnosticsProperty('type', 'SessionState.starting'))
    ;
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Starting);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  return 'SessionState.starting()';
}


}




/// @nodoc


class Onboarding with DiagnosticableTreeMixin implements SessionState {
  const Onboarding();
  





@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  properties
    ..add(DiagnosticsProperty('type', 'SessionState.onboarding'))
    ;
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Onboarding);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  return 'SessionState.onboarding()';
}


}




/// @nodoc


class SignedOut with DiagnosticableTreeMixin implements SessionState {
  const SignedOut({this.notice});
  

 final  String? notice;

/// Create a copy of SessionState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SignedOutCopyWith<SignedOut> get copyWith => _$SignedOutCopyWithImpl<SignedOut>(this, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  properties
    ..add(DiagnosticsProperty('type', 'SessionState.signedOut'))
    ..add(DiagnosticsProperty('notice', notice));
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SignedOut&&(identical(other.notice, notice) || other.notice == notice));
}


@override
int get hashCode => Object.hash(runtimeType,notice);

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  return 'SessionState.signedOut(notice: $notice)';
}


}

/// @nodoc
abstract mixin class $SignedOutCopyWith<$Res> implements $SessionStateCopyWith<$Res> {
  factory $SignedOutCopyWith(SignedOut value, $Res Function(SignedOut) _then) = _$SignedOutCopyWithImpl;
@useResult
$Res call({
 String? notice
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
@pragma('vm:prefer-inline') $Res call({Object? notice = freezed,}) {
  return _then(SignedOut(
notice: freezed == notice ? _self.notice : notice // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc


class Verifying with DiagnosticableTreeMixin implements SessionState {
  const Verifying({required this.identifier, required this.otp, this.registered = false});
  

 final  String identifier;
 final  OtpInfo otp;
@JsonKey() final  bool registered;

/// Create a copy of SessionState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$VerifyingCopyWith<Verifying> get copyWith => _$VerifyingCopyWithImpl<Verifying>(this, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  properties
    ..add(DiagnosticsProperty('type', 'SessionState.verifying'))
    ..add(DiagnosticsProperty('identifier', identifier))..add(DiagnosticsProperty('otp', otp))..add(DiagnosticsProperty('registered', registered));
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Verifying&&(identical(other.identifier, identifier) || other.identifier == identifier)&&(identical(other.otp, otp) || other.otp == otp)&&(identical(other.registered, registered) || other.registered == registered));
}


@override
int get hashCode => Object.hash(runtimeType,identifier,otp,registered);

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  return 'SessionState.verifying(identifier: $identifier, otp: $otp, registered: $registered)';
}


}

/// @nodoc
abstract mixin class $VerifyingCopyWith<$Res> implements $SessionStateCopyWith<$Res> {
  factory $VerifyingCopyWith(Verifying value, $Res Function(Verifying) _then) = _$VerifyingCopyWithImpl;
@useResult
$Res call({
 String identifier, OtpInfo otp, bool registered
});




}
/// @nodoc
class _$VerifyingCopyWithImpl<$Res>
    implements $VerifyingCopyWith<$Res> {
  _$VerifyingCopyWithImpl(this._self, this._then);

  final Verifying _self;
  final $Res Function(Verifying) _then;

/// Create a copy of SessionState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? identifier = null,Object? otp = null,Object? registered = null,}) {
  return _then(Verifying(
identifier: null == identifier ? _self.identifier : identifier // ignore: cast_nullable_to_non_nullable
as String,otp: null == otp ? _self.otp : otp // ignore: cast_nullable_to_non_nullable
as OtpInfo,registered: null == registered ? _self.registered : registered // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class SecondFactor with DiagnosticableTreeMixin implements SessionState {
  const SecondFactor({required this.challenge, required this.method, required this.remember});
  

 final  String challenge;
 final  String method;
 final  bool remember;

/// Create a copy of SessionState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SecondFactorCopyWith<SecondFactor> get copyWith => _$SecondFactorCopyWithImpl<SecondFactor>(this, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  properties
    ..add(DiagnosticsProperty('type', 'SessionState.secondFactor'))
    ..add(DiagnosticsProperty('challenge', challenge))..add(DiagnosticsProperty('method', method))..add(DiagnosticsProperty('remember', remember));
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SecondFactor&&(identical(other.challenge, challenge) || other.challenge == challenge)&&(identical(other.method, method) || other.method == method)&&(identical(other.remember, remember) || other.remember == remember));
}


@override
int get hashCode => Object.hash(runtimeType,challenge,method,remember);

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  return 'SessionState.secondFactor(challenge: $challenge, method: $method, remember: $remember)';
}


}

/// @nodoc
abstract mixin class $SecondFactorCopyWith<$Res> implements $SessionStateCopyWith<$Res> {
  factory $SecondFactorCopyWith(SecondFactor value, $Res Function(SecondFactor) _then) = _$SecondFactorCopyWithImpl;
@useResult
$Res call({
 String challenge, String method, bool remember
});




}
/// @nodoc
class _$SecondFactorCopyWithImpl<$Res>
    implements $SecondFactorCopyWith<$Res> {
  _$SecondFactorCopyWithImpl(this._self, this._then);

  final SecondFactor _self;
  final $Res Function(SecondFactor) _then;

/// Create a copy of SessionState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? challenge = null,Object? method = null,Object? remember = null,}) {
  return _then(SecondFactor(
challenge: null == challenge ? _self.challenge : challenge // ignore: cast_nullable_to_non_nullable
as String,method: null == method ? _self.method : method // ignore: cast_nullable_to_non_nullable
as String,remember: null == remember ? _self.remember : remember // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc


class SignedIn with DiagnosticableTreeMixin implements SessionState {
  const SignedIn(this.user, {this.isNew = false});
  

 final  CustomerUser user;
@JsonKey() final  bool isNew;

/// Create a copy of SessionState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SignedInCopyWith<SignedIn> get copyWith => _$SignedInCopyWithImpl<SignedIn>(this, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  properties
    ..add(DiagnosticsProperty('type', 'SessionState.signedIn'))
    ..add(DiagnosticsProperty('user', user))..add(DiagnosticsProperty('isNew', isNew));
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SignedIn&&(identical(other.user, user) || other.user == user)&&(identical(other.isNew, isNew) || other.isNew == isNew));
}


@override
int get hashCode => Object.hash(runtimeType,user,isNew);

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  return 'SessionState.signedIn(user: $user, isNew: $isNew)';
}


}

/// @nodoc
abstract mixin class $SignedInCopyWith<$Res> implements $SessionStateCopyWith<$Res> {
  factory $SignedInCopyWith(SignedIn value, $Res Function(SignedIn) _then) = _$SignedInCopyWithImpl;
@useResult
$Res call({
 CustomerUser user, bool isNew
});


$CustomerUserCopyWith<$Res> get user;

}
/// @nodoc
class _$SignedInCopyWithImpl<$Res>
    implements $SignedInCopyWith<$Res> {
  _$SignedInCopyWithImpl(this._self, this._then);

  final SignedIn _self;
  final $Res Function(SignedIn) _then;

/// Create a copy of SessionState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? user = null,Object? isNew = null,}) {
  return _then(SignedIn(
null == user ? _self.user : user // ignore: cast_nullable_to_non_nullable
as CustomerUser,isNew: null == isNew ? _self.isNew : isNew // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

/// Create a copy of SessionState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$CustomerUserCopyWith<$Res> get user {
  
  return $CustomerUserCopyWith<$Res>(_self.user, (value) {
    return _then(_self.copyWith(user: value));
  });
}
}

// dart format on
