// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'booking_model.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$BookingDraft {

 String get orderType; BookingStep get step;/// Set while a single step is being edited from the review screen.
 bool get editing; JsonMap? get garment; JsonMap? get service; String get fabricSource; JsonMap? get fabricType; String get fabricColor; double get fabricMeters; List<String> get fabricPhotos;/// Chosen service options by id.
 Map<String, JsonMap> get options; JsonMap? get profile; String? get frontPhoto; String? get backPhoto; String? get detailPhoto; List<String> get morePhotos; List<String> get referencePhotos; String get designNotes; String get instructions; String get urgency; DateTime? get dueDate;/// Null lets the platform choose.
 JsonMap? get workshop; String get pickupMethod; String get deliveryMethod; JsonMap? get pickupAddress; DateTime? get pickupDate; String? get slotStart; String get pickupNotes; String get paymentMethod; String get coupon;/// Repeating a submission with the same key cannot create a second order.
 String get submitKey;
/// Create a copy of BookingDraft
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BookingDraftCopyWith<BookingDraft> get copyWith => _$BookingDraftCopyWithImpl<BookingDraft>(this as BookingDraft, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BookingDraft&&(identical(other.orderType, orderType) || other.orderType == orderType)&&(identical(other.step, step) || other.step == step)&&(identical(other.editing, editing) || other.editing == editing)&&const DeepCollectionEquality().equals(other.garment, garment)&&const DeepCollectionEquality().equals(other.service, service)&&(identical(other.fabricSource, fabricSource) || other.fabricSource == fabricSource)&&const DeepCollectionEquality().equals(other.fabricType, fabricType)&&(identical(other.fabricColor, fabricColor) || other.fabricColor == fabricColor)&&(identical(other.fabricMeters, fabricMeters) || other.fabricMeters == fabricMeters)&&const DeepCollectionEquality().equals(other.fabricPhotos, fabricPhotos)&&const DeepCollectionEquality().equals(other.options, options)&&const DeepCollectionEquality().equals(other.profile, profile)&&(identical(other.frontPhoto, frontPhoto) || other.frontPhoto == frontPhoto)&&(identical(other.backPhoto, backPhoto) || other.backPhoto == backPhoto)&&(identical(other.detailPhoto, detailPhoto) || other.detailPhoto == detailPhoto)&&const DeepCollectionEquality().equals(other.morePhotos, morePhotos)&&const DeepCollectionEquality().equals(other.referencePhotos, referencePhotos)&&(identical(other.designNotes, designNotes) || other.designNotes == designNotes)&&(identical(other.instructions, instructions) || other.instructions == instructions)&&(identical(other.urgency, urgency) || other.urgency == urgency)&&(identical(other.dueDate, dueDate) || other.dueDate == dueDate)&&const DeepCollectionEquality().equals(other.workshop, workshop)&&(identical(other.pickupMethod, pickupMethod) || other.pickupMethod == pickupMethod)&&(identical(other.deliveryMethod, deliveryMethod) || other.deliveryMethod == deliveryMethod)&&const DeepCollectionEquality().equals(other.pickupAddress, pickupAddress)&&(identical(other.pickupDate, pickupDate) || other.pickupDate == pickupDate)&&(identical(other.slotStart, slotStart) || other.slotStart == slotStart)&&(identical(other.pickupNotes, pickupNotes) || other.pickupNotes == pickupNotes)&&(identical(other.paymentMethod, paymentMethod) || other.paymentMethod == paymentMethod)&&(identical(other.coupon, coupon) || other.coupon == coupon)&&(identical(other.submitKey, submitKey) || other.submitKey == submitKey));
}


@override
int get hashCode => Object.hashAll([runtimeType,orderType,step,editing,const DeepCollectionEquality().hash(garment),const DeepCollectionEquality().hash(service),fabricSource,const DeepCollectionEquality().hash(fabricType),fabricColor,fabricMeters,const DeepCollectionEquality().hash(fabricPhotos),const DeepCollectionEquality().hash(options),const DeepCollectionEquality().hash(profile),frontPhoto,backPhoto,detailPhoto,const DeepCollectionEquality().hash(morePhotos),const DeepCollectionEquality().hash(referencePhotos),designNotes,instructions,urgency,dueDate,const DeepCollectionEquality().hash(workshop),pickupMethod,deliveryMethod,const DeepCollectionEquality().hash(pickupAddress),pickupDate,slotStart,pickupNotes,paymentMethod,coupon,submitKey]);

@override
String toString() {
  return 'BookingDraft(orderType: $orderType, step: $step, editing: $editing, garment: $garment, service: $service, fabricSource: $fabricSource, fabricType: $fabricType, fabricColor: $fabricColor, fabricMeters: $fabricMeters, fabricPhotos: $fabricPhotos, options: $options, profile: $profile, frontPhoto: $frontPhoto, backPhoto: $backPhoto, detailPhoto: $detailPhoto, morePhotos: $morePhotos, referencePhotos: $referencePhotos, designNotes: $designNotes, instructions: $instructions, urgency: $urgency, dueDate: $dueDate, workshop: $workshop, pickupMethod: $pickupMethod, deliveryMethod: $deliveryMethod, pickupAddress: $pickupAddress, pickupDate: $pickupDate, slotStart: $slotStart, pickupNotes: $pickupNotes, paymentMethod: $paymentMethod, coupon: $coupon, submitKey: $submitKey)';
}


}

/// @nodoc
abstract mixin class $BookingDraftCopyWith<$Res>  {
  factory $BookingDraftCopyWith(BookingDraft value, $Res Function(BookingDraft) _then) = _$BookingDraftCopyWithImpl;
@useResult
$Res call({
 String orderType, BookingStep step, bool editing, JsonMap? garment, JsonMap? service, String fabricSource, JsonMap? fabricType, String fabricColor, double fabricMeters, List<String> fabricPhotos, Map<String, JsonMap> options, JsonMap? profile, String? frontPhoto, String? backPhoto, String? detailPhoto, List<String> morePhotos, List<String> referencePhotos, String designNotes, String instructions, String urgency, DateTime? dueDate, JsonMap? workshop, String pickupMethod, String deliveryMethod, JsonMap? pickupAddress, DateTime? pickupDate, String? slotStart, String pickupNotes, String paymentMethod, String coupon, String submitKey
});




}
/// @nodoc
class _$BookingDraftCopyWithImpl<$Res>
    implements $BookingDraftCopyWith<$Res> {
  _$BookingDraftCopyWithImpl(this._self, this._then);

  final BookingDraft _self;
  final $Res Function(BookingDraft) _then;

/// Create a copy of BookingDraft
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? orderType = null,Object? step = null,Object? editing = null,Object? garment = freezed,Object? service = freezed,Object? fabricSource = null,Object? fabricType = freezed,Object? fabricColor = null,Object? fabricMeters = null,Object? fabricPhotos = null,Object? options = null,Object? profile = freezed,Object? frontPhoto = freezed,Object? backPhoto = freezed,Object? detailPhoto = freezed,Object? morePhotos = null,Object? referencePhotos = null,Object? designNotes = null,Object? instructions = null,Object? urgency = null,Object? dueDate = freezed,Object? workshop = freezed,Object? pickupMethod = null,Object? deliveryMethod = null,Object? pickupAddress = freezed,Object? pickupDate = freezed,Object? slotStart = freezed,Object? pickupNotes = null,Object? paymentMethod = null,Object? coupon = null,Object? submitKey = null,}) {
  return _then(_self.copyWith(
orderType: null == orderType ? _self.orderType : orderType // ignore: cast_nullable_to_non_nullable
as String,step: null == step ? _self.step : step // ignore: cast_nullable_to_non_nullable
as BookingStep,editing: null == editing ? _self.editing : editing // ignore: cast_nullable_to_non_nullable
as bool,garment: freezed == garment ? _self.garment : garment // ignore: cast_nullable_to_non_nullable
as JsonMap?,service: freezed == service ? _self.service : service // ignore: cast_nullable_to_non_nullable
as JsonMap?,fabricSource: null == fabricSource ? _self.fabricSource : fabricSource // ignore: cast_nullable_to_non_nullable
as String,fabricType: freezed == fabricType ? _self.fabricType : fabricType // ignore: cast_nullable_to_non_nullable
as JsonMap?,fabricColor: null == fabricColor ? _self.fabricColor : fabricColor // ignore: cast_nullable_to_non_nullable
as String,fabricMeters: null == fabricMeters ? _self.fabricMeters : fabricMeters // ignore: cast_nullable_to_non_nullable
as double,fabricPhotos: null == fabricPhotos ? _self.fabricPhotos : fabricPhotos // ignore: cast_nullable_to_non_nullable
as List<String>,options: null == options ? _self.options : options // ignore: cast_nullable_to_non_nullable
as Map<String, JsonMap>,profile: freezed == profile ? _self.profile : profile // ignore: cast_nullable_to_non_nullable
as JsonMap?,frontPhoto: freezed == frontPhoto ? _self.frontPhoto : frontPhoto // ignore: cast_nullable_to_non_nullable
as String?,backPhoto: freezed == backPhoto ? _self.backPhoto : backPhoto // ignore: cast_nullable_to_non_nullable
as String?,detailPhoto: freezed == detailPhoto ? _self.detailPhoto : detailPhoto // ignore: cast_nullable_to_non_nullable
as String?,morePhotos: null == morePhotos ? _self.morePhotos : morePhotos // ignore: cast_nullable_to_non_nullable
as List<String>,referencePhotos: null == referencePhotos ? _self.referencePhotos : referencePhotos // ignore: cast_nullable_to_non_nullable
as List<String>,designNotes: null == designNotes ? _self.designNotes : designNotes // ignore: cast_nullable_to_non_nullable
as String,instructions: null == instructions ? _self.instructions : instructions // ignore: cast_nullable_to_non_nullable
as String,urgency: null == urgency ? _self.urgency : urgency // ignore: cast_nullable_to_non_nullable
as String,dueDate: freezed == dueDate ? _self.dueDate : dueDate // ignore: cast_nullable_to_non_nullable
as DateTime?,workshop: freezed == workshop ? _self.workshop : workshop // ignore: cast_nullable_to_non_nullable
as JsonMap?,pickupMethod: null == pickupMethod ? _self.pickupMethod : pickupMethod // ignore: cast_nullable_to_non_nullable
as String,deliveryMethod: null == deliveryMethod ? _self.deliveryMethod : deliveryMethod // ignore: cast_nullable_to_non_nullable
as String,pickupAddress: freezed == pickupAddress ? _self.pickupAddress : pickupAddress // ignore: cast_nullable_to_non_nullable
as JsonMap?,pickupDate: freezed == pickupDate ? _self.pickupDate : pickupDate // ignore: cast_nullable_to_non_nullable
as DateTime?,slotStart: freezed == slotStart ? _self.slotStart : slotStart // ignore: cast_nullable_to_non_nullable
as String?,pickupNotes: null == pickupNotes ? _self.pickupNotes : pickupNotes // ignore: cast_nullable_to_non_nullable
as String,paymentMethod: null == paymentMethod ? _self.paymentMethod : paymentMethod // ignore: cast_nullable_to_non_nullable
as String,coupon: null == coupon ? _self.coupon : coupon // ignore: cast_nullable_to_non_nullable
as String,submitKey: null == submitKey ? _self.submitKey : submitKey // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [BookingDraft].
extension BookingDraftPatterns on BookingDraft {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BookingDraft value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BookingDraft() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BookingDraft value)  $default,){
final _that = this;
switch (_that) {
case _BookingDraft():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BookingDraft value)?  $default,){
final _that = this;
switch (_that) {
case _BookingDraft() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String orderType,  BookingStep step,  bool editing,  JsonMap? garment,  JsonMap? service,  String fabricSource,  JsonMap? fabricType,  String fabricColor,  double fabricMeters,  List<String> fabricPhotos,  Map<String, JsonMap> options,  JsonMap? profile,  String? frontPhoto,  String? backPhoto,  String? detailPhoto,  List<String> morePhotos,  List<String> referencePhotos,  String designNotes,  String instructions,  String urgency,  DateTime? dueDate,  JsonMap? workshop,  String pickupMethod,  String deliveryMethod,  JsonMap? pickupAddress,  DateTime? pickupDate,  String? slotStart,  String pickupNotes,  String paymentMethod,  String coupon,  String submitKey)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BookingDraft() when $default != null:
return $default(_that.orderType,_that.step,_that.editing,_that.garment,_that.service,_that.fabricSource,_that.fabricType,_that.fabricColor,_that.fabricMeters,_that.fabricPhotos,_that.options,_that.profile,_that.frontPhoto,_that.backPhoto,_that.detailPhoto,_that.morePhotos,_that.referencePhotos,_that.designNotes,_that.instructions,_that.urgency,_that.dueDate,_that.workshop,_that.pickupMethod,_that.deliveryMethod,_that.pickupAddress,_that.pickupDate,_that.slotStart,_that.pickupNotes,_that.paymentMethod,_that.coupon,_that.submitKey);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String orderType,  BookingStep step,  bool editing,  JsonMap? garment,  JsonMap? service,  String fabricSource,  JsonMap? fabricType,  String fabricColor,  double fabricMeters,  List<String> fabricPhotos,  Map<String, JsonMap> options,  JsonMap? profile,  String? frontPhoto,  String? backPhoto,  String? detailPhoto,  List<String> morePhotos,  List<String> referencePhotos,  String designNotes,  String instructions,  String urgency,  DateTime? dueDate,  JsonMap? workshop,  String pickupMethod,  String deliveryMethod,  JsonMap? pickupAddress,  DateTime? pickupDate,  String? slotStart,  String pickupNotes,  String paymentMethod,  String coupon,  String submitKey)  $default,) {final _that = this;
switch (_that) {
case _BookingDraft():
return $default(_that.orderType,_that.step,_that.editing,_that.garment,_that.service,_that.fabricSource,_that.fabricType,_that.fabricColor,_that.fabricMeters,_that.fabricPhotos,_that.options,_that.profile,_that.frontPhoto,_that.backPhoto,_that.detailPhoto,_that.morePhotos,_that.referencePhotos,_that.designNotes,_that.instructions,_that.urgency,_that.dueDate,_that.workshop,_that.pickupMethod,_that.deliveryMethod,_that.pickupAddress,_that.pickupDate,_that.slotStart,_that.pickupNotes,_that.paymentMethod,_that.coupon,_that.submitKey);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String orderType,  BookingStep step,  bool editing,  JsonMap? garment,  JsonMap? service,  String fabricSource,  JsonMap? fabricType,  String fabricColor,  double fabricMeters,  List<String> fabricPhotos,  Map<String, JsonMap> options,  JsonMap? profile,  String? frontPhoto,  String? backPhoto,  String? detailPhoto,  List<String> morePhotos,  List<String> referencePhotos,  String designNotes,  String instructions,  String urgency,  DateTime? dueDate,  JsonMap? workshop,  String pickupMethod,  String deliveryMethod,  JsonMap? pickupAddress,  DateTime? pickupDate,  String? slotStart,  String pickupNotes,  String paymentMethod,  String coupon,  String submitKey)?  $default,) {final _that = this;
switch (_that) {
case _BookingDraft() when $default != null:
return $default(_that.orderType,_that.step,_that.editing,_that.garment,_that.service,_that.fabricSource,_that.fabricType,_that.fabricColor,_that.fabricMeters,_that.fabricPhotos,_that.options,_that.profile,_that.frontPhoto,_that.backPhoto,_that.detailPhoto,_that.morePhotos,_that.referencePhotos,_that.designNotes,_that.instructions,_that.urgency,_that.dueDate,_that.workshop,_that.pickupMethod,_that.deliveryMethod,_that.pickupAddress,_that.pickupDate,_that.slotStart,_that.pickupNotes,_that.paymentMethod,_that.coupon,_that.submitKey);case _:
  return null;

}
}

}

/// @nodoc


class _BookingDraft extends BookingDraft {
  const _BookingDraft({this.orderType = 'stitching', this.step = BookingStep.category, this.editing = false, final  JsonMap? garment, final  JsonMap? service, this.fabricSource = 'customer', final  JsonMap? fabricType, this.fabricColor = '', this.fabricMeters = 3.0, final  List<String> fabricPhotos = const <String>[], final  Map<String, JsonMap> options = const <String, JsonMap>{}, final  JsonMap? profile, this.frontPhoto, this.backPhoto, this.detailPhoto, final  List<String> morePhotos = const <String>[], final  List<String> referencePhotos = const <String>[], this.designNotes = '', this.instructions = '', this.urgency = 'normal', this.dueDate, final  JsonMap? workshop, this.pickupMethod = 'doorstep', this.deliveryMethod = 'doorstep', final  JsonMap? pickupAddress, this.pickupDate, this.slotStart, this.pickupNotes = '', this.paymentMethod = 'cash_on_delivery', this.coupon = '', this.submitKey = ''}): _garment = garment,_service = service,_fabricType = fabricType,_fabricPhotos = fabricPhotos,_options = options,_profile = profile,_morePhotos = morePhotos,_referencePhotos = referencePhotos,_workshop = workshop,_pickupAddress = pickupAddress,super._();
  

@override@JsonKey() final  String orderType;
@override@JsonKey() final  BookingStep step;
/// Set while a single step is being edited from the review screen.
@override@JsonKey() final  bool editing;
 final  JsonMap? _garment;
@override JsonMap? get garment {
  final value = _garment;
  if (value == null) return null;
  if (_garment is EqualUnmodifiableMapView) return _garment;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}

 final  JsonMap? _service;
@override JsonMap? get service {
  final value = _service;
  if (value == null) return null;
  if (_service is EqualUnmodifiableMapView) return _service;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}

@override@JsonKey() final  String fabricSource;
 final  JsonMap? _fabricType;
@override JsonMap? get fabricType {
  final value = _fabricType;
  if (value == null) return null;
  if (_fabricType is EqualUnmodifiableMapView) return _fabricType;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}

@override@JsonKey() final  String fabricColor;
@override@JsonKey() final  double fabricMeters;
 final  List<String> _fabricPhotos;
@override@JsonKey() List<String> get fabricPhotos {
  if (_fabricPhotos is EqualUnmodifiableListView) return _fabricPhotos;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_fabricPhotos);
}

/// Chosen service options by id.
 final  Map<String, JsonMap> _options;
/// Chosen service options by id.
@override@JsonKey() Map<String, JsonMap> get options {
  if (_options is EqualUnmodifiableMapView) return _options;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_options);
}

 final  JsonMap? _profile;
@override JsonMap? get profile {
  final value = _profile;
  if (value == null) return null;
  if (_profile is EqualUnmodifiableMapView) return _profile;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}

@override final  String? frontPhoto;
@override final  String? backPhoto;
@override final  String? detailPhoto;
 final  List<String> _morePhotos;
@override@JsonKey() List<String> get morePhotos {
  if (_morePhotos is EqualUnmodifiableListView) return _morePhotos;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_morePhotos);
}

 final  List<String> _referencePhotos;
@override@JsonKey() List<String> get referencePhotos {
  if (_referencePhotos is EqualUnmodifiableListView) return _referencePhotos;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_referencePhotos);
}

@override@JsonKey() final  String designNotes;
@override@JsonKey() final  String instructions;
@override@JsonKey() final  String urgency;
@override final  DateTime? dueDate;
/// Null lets the platform choose.
 final  JsonMap? _workshop;
/// Null lets the platform choose.
@override JsonMap? get workshop {
  final value = _workshop;
  if (value == null) return null;
  if (_workshop is EqualUnmodifiableMapView) return _workshop;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}

@override@JsonKey() final  String pickupMethod;
@override@JsonKey() final  String deliveryMethod;
 final  JsonMap? _pickupAddress;
@override JsonMap? get pickupAddress {
  final value = _pickupAddress;
  if (value == null) return null;
  if (_pickupAddress is EqualUnmodifiableMapView) return _pickupAddress;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}

@override final  DateTime? pickupDate;
@override final  String? slotStart;
@override@JsonKey() final  String pickupNotes;
@override@JsonKey() final  String paymentMethod;
@override@JsonKey() final  String coupon;
/// Repeating a submission with the same key cannot create a second order.
@override@JsonKey() final  String submitKey;

/// Create a copy of BookingDraft
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BookingDraftCopyWith<_BookingDraft> get copyWith => __$BookingDraftCopyWithImpl<_BookingDraft>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _BookingDraft&&(identical(other.orderType, orderType) || other.orderType == orderType)&&(identical(other.step, step) || other.step == step)&&(identical(other.editing, editing) || other.editing == editing)&&const DeepCollectionEquality().equals(other._garment, _garment)&&const DeepCollectionEquality().equals(other._service, _service)&&(identical(other.fabricSource, fabricSource) || other.fabricSource == fabricSource)&&const DeepCollectionEquality().equals(other._fabricType, _fabricType)&&(identical(other.fabricColor, fabricColor) || other.fabricColor == fabricColor)&&(identical(other.fabricMeters, fabricMeters) || other.fabricMeters == fabricMeters)&&const DeepCollectionEquality().equals(other._fabricPhotos, _fabricPhotos)&&const DeepCollectionEquality().equals(other._options, _options)&&const DeepCollectionEquality().equals(other._profile, _profile)&&(identical(other.frontPhoto, frontPhoto) || other.frontPhoto == frontPhoto)&&(identical(other.backPhoto, backPhoto) || other.backPhoto == backPhoto)&&(identical(other.detailPhoto, detailPhoto) || other.detailPhoto == detailPhoto)&&const DeepCollectionEquality().equals(other._morePhotos, _morePhotos)&&const DeepCollectionEquality().equals(other._referencePhotos, _referencePhotos)&&(identical(other.designNotes, designNotes) || other.designNotes == designNotes)&&(identical(other.instructions, instructions) || other.instructions == instructions)&&(identical(other.urgency, urgency) || other.urgency == urgency)&&(identical(other.dueDate, dueDate) || other.dueDate == dueDate)&&const DeepCollectionEquality().equals(other._workshop, _workshop)&&(identical(other.pickupMethod, pickupMethod) || other.pickupMethod == pickupMethod)&&(identical(other.deliveryMethod, deliveryMethod) || other.deliveryMethod == deliveryMethod)&&const DeepCollectionEquality().equals(other._pickupAddress, _pickupAddress)&&(identical(other.pickupDate, pickupDate) || other.pickupDate == pickupDate)&&(identical(other.slotStart, slotStart) || other.slotStart == slotStart)&&(identical(other.pickupNotes, pickupNotes) || other.pickupNotes == pickupNotes)&&(identical(other.paymentMethod, paymentMethod) || other.paymentMethod == paymentMethod)&&(identical(other.coupon, coupon) || other.coupon == coupon)&&(identical(other.submitKey, submitKey) || other.submitKey == submitKey));
}


@override
int get hashCode => Object.hashAll([runtimeType,orderType,step,editing,const DeepCollectionEquality().hash(_garment),const DeepCollectionEquality().hash(_service),fabricSource,const DeepCollectionEquality().hash(_fabricType),fabricColor,fabricMeters,const DeepCollectionEquality().hash(_fabricPhotos),const DeepCollectionEquality().hash(_options),const DeepCollectionEquality().hash(_profile),frontPhoto,backPhoto,detailPhoto,const DeepCollectionEquality().hash(_morePhotos),const DeepCollectionEquality().hash(_referencePhotos),designNotes,instructions,urgency,dueDate,const DeepCollectionEquality().hash(_workshop),pickupMethod,deliveryMethod,const DeepCollectionEquality().hash(_pickupAddress),pickupDate,slotStart,pickupNotes,paymentMethod,coupon,submitKey]);

@override
String toString() {
  return 'BookingDraft(orderType: $orderType, step: $step, editing: $editing, garment: $garment, service: $service, fabricSource: $fabricSource, fabricType: $fabricType, fabricColor: $fabricColor, fabricMeters: $fabricMeters, fabricPhotos: $fabricPhotos, options: $options, profile: $profile, frontPhoto: $frontPhoto, backPhoto: $backPhoto, detailPhoto: $detailPhoto, morePhotos: $morePhotos, referencePhotos: $referencePhotos, designNotes: $designNotes, instructions: $instructions, urgency: $urgency, dueDate: $dueDate, workshop: $workshop, pickupMethod: $pickupMethod, deliveryMethod: $deliveryMethod, pickupAddress: $pickupAddress, pickupDate: $pickupDate, slotStart: $slotStart, pickupNotes: $pickupNotes, paymentMethod: $paymentMethod, coupon: $coupon, submitKey: $submitKey)';
}


}

/// @nodoc
abstract mixin class _$BookingDraftCopyWith<$Res> implements $BookingDraftCopyWith<$Res> {
  factory _$BookingDraftCopyWith(_BookingDraft value, $Res Function(_BookingDraft) _then) = __$BookingDraftCopyWithImpl;
@override @useResult
$Res call({
 String orderType, BookingStep step, bool editing, JsonMap? garment, JsonMap? service, String fabricSource, JsonMap? fabricType, String fabricColor, double fabricMeters, List<String> fabricPhotos, Map<String, JsonMap> options, JsonMap? profile, String? frontPhoto, String? backPhoto, String? detailPhoto, List<String> morePhotos, List<String> referencePhotos, String designNotes, String instructions, String urgency, DateTime? dueDate, JsonMap? workshop, String pickupMethod, String deliveryMethod, JsonMap? pickupAddress, DateTime? pickupDate, String? slotStart, String pickupNotes, String paymentMethod, String coupon, String submitKey
});




}
/// @nodoc
class __$BookingDraftCopyWithImpl<$Res>
    implements _$BookingDraftCopyWith<$Res> {
  __$BookingDraftCopyWithImpl(this._self, this._then);

  final _BookingDraft _self;
  final $Res Function(_BookingDraft) _then;

/// Create a copy of BookingDraft
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? orderType = null,Object? step = null,Object? editing = null,Object? garment = freezed,Object? service = freezed,Object? fabricSource = null,Object? fabricType = freezed,Object? fabricColor = null,Object? fabricMeters = null,Object? fabricPhotos = null,Object? options = null,Object? profile = freezed,Object? frontPhoto = freezed,Object? backPhoto = freezed,Object? detailPhoto = freezed,Object? morePhotos = null,Object? referencePhotos = null,Object? designNotes = null,Object? instructions = null,Object? urgency = null,Object? dueDate = freezed,Object? workshop = freezed,Object? pickupMethod = null,Object? deliveryMethod = null,Object? pickupAddress = freezed,Object? pickupDate = freezed,Object? slotStart = freezed,Object? pickupNotes = null,Object? paymentMethod = null,Object? coupon = null,Object? submitKey = null,}) {
  return _then(_BookingDraft(
orderType: null == orderType ? _self.orderType : orderType // ignore: cast_nullable_to_non_nullable
as String,step: null == step ? _self.step : step // ignore: cast_nullable_to_non_nullable
as BookingStep,editing: null == editing ? _self.editing : editing // ignore: cast_nullable_to_non_nullable
as bool,garment: freezed == garment ? _self._garment : garment // ignore: cast_nullable_to_non_nullable
as JsonMap?,service: freezed == service ? _self._service : service // ignore: cast_nullable_to_non_nullable
as JsonMap?,fabricSource: null == fabricSource ? _self.fabricSource : fabricSource // ignore: cast_nullable_to_non_nullable
as String,fabricType: freezed == fabricType ? _self._fabricType : fabricType // ignore: cast_nullable_to_non_nullable
as JsonMap?,fabricColor: null == fabricColor ? _self.fabricColor : fabricColor // ignore: cast_nullable_to_non_nullable
as String,fabricMeters: null == fabricMeters ? _self.fabricMeters : fabricMeters // ignore: cast_nullable_to_non_nullable
as double,fabricPhotos: null == fabricPhotos ? _self._fabricPhotos : fabricPhotos // ignore: cast_nullable_to_non_nullable
as List<String>,options: null == options ? _self._options : options // ignore: cast_nullable_to_non_nullable
as Map<String, JsonMap>,profile: freezed == profile ? _self._profile : profile // ignore: cast_nullable_to_non_nullable
as JsonMap?,frontPhoto: freezed == frontPhoto ? _self.frontPhoto : frontPhoto // ignore: cast_nullable_to_non_nullable
as String?,backPhoto: freezed == backPhoto ? _self.backPhoto : backPhoto // ignore: cast_nullable_to_non_nullable
as String?,detailPhoto: freezed == detailPhoto ? _self.detailPhoto : detailPhoto // ignore: cast_nullable_to_non_nullable
as String?,morePhotos: null == morePhotos ? _self._morePhotos : morePhotos // ignore: cast_nullable_to_non_nullable
as List<String>,referencePhotos: null == referencePhotos ? _self._referencePhotos : referencePhotos // ignore: cast_nullable_to_non_nullable
as List<String>,designNotes: null == designNotes ? _self.designNotes : designNotes // ignore: cast_nullable_to_non_nullable
as String,instructions: null == instructions ? _self.instructions : instructions // ignore: cast_nullable_to_non_nullable
as String,urgency: null == urgency ? _self.urgency : urgency // ignore: cast_nullable_to_non_nullable
as String,dueDate: freezed == dueDate ? _self.dueDate : dueDate // ignore: cast_nullable_to_non_nullable
as DateTime?,workshop: freezed == workshop ? _self._workshop : workshop // ignore: cast_nullable_to_non_nullable
as JsonMap?,pickupMethod: null == pickupMethod ? _self.pickupMethod : pickupMethod // ignore: cast_nullable_to_non_nullable
as String,deliveryMethod: null == deliveryMethod ? _self.deliveryMethod : deliveryMethod // ignore: cast_nullable_to_non_nullable
as String,pickupAddress: freezed == pickupAddress ? _self._pickupAddress : pickupAddress // ignore: cast_nullable_to_non_nullable
as JsonMap?,pickupDate: freezed == pickupDate ? _self.pickupDate : pickupDate // ignore: cast_nullable_to_non_nullable
as DateTime?,slotStart: freezed == slotStart ? _self.slotStart : slotStart // ignore: cast_nullable_to_non_nullable
as String?,pickupNotes: null == pickupNotes ? _self.pickupNotes : pickupNotes // ignore: cast_nullable_to_non_nullable
as String,paymentMethod: null == paymentMethod ? _self.paymentMethod : paymentMethod // ignore: cast_nullable_to_non_nullable
as String,coupon: null == coupon ? _self.coupon : coupon // ignore: cast_nullable_to_non_nullable
as String,submitKey: null == submitKey ? _self.submitKey : submitKey // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on
