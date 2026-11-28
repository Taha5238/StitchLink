/// State of the stitching and alteration booking flows. Prices and rules stay on the server:
/// this only collects choices and sends them.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

import '../../domain/customer_api.dart';
import '../../presentation/common.dart';

part 'booking_model.freezed.dart';

enum BookingStep {
  category,
  garmentType,
  fabric,
  design,
  preview,
  measurements,
  photos,
  alterationType,
  describe,
  instructions,
  deadline,
  tailor,
  pickup,
  address,
  slot,
  review,
}

const pickupSlots = [
  ('09:00:00', '11:00:00'),
  ('11:00:00', '13:00:00'),
  ('14:00:00', '16:00:00'),
  ('16:00:00', '18:00:00'),
  ('18:00:00', '20:00:00'),
];

@freezed
abstract class BookingDraft with _$BookingDraft {
  const BookingDraft._();

  const factory BookingDraft({
    @Default('stitching') String orderType,
    @Default(BookingStep.category) BookingStep step,

    /// Set while a single step is being edited from the review screen.
    @Default(false) bool editing,
    JsonMap? garment,
    JsonMap? service,
    @Default('customer') String fabricSource,
    JsonMap? fabricType,
    @Default('') String fabricColor,
    @Default(3.0) double fabricMeters,
    @Default(<String>[]) List<String> fabricPhotos,

    /// Chosen service options by id.
    @Default(<String, JsonMap>{}) Map<String, JsonMap> options,
    JsonMap? profile,
    String? frontPhoto,
    String? backPhoto,
    String? detailPhoto,
    @Default(<String>[]) List<String> morePhotos,
    @Default(<String>[]) List<String> referencePhotos,
    @Default('') String designNotes,
    @Default('') String instructions,
    @Default('normal') String urgency,
    DateTime? dueDate,

    /// Null lets the platform choose.
    JsonMap? workshop,
    @Default('doorstep') String pickupMethod,
    @Default('doorstep') String deliveryMethod,
    JsonMap? pickupAddress,
    DateTime? pickupDate,
    String? slotStart,
    @Default('') String pickupNotes,
    @Default('cash_on_delivery') String paymentMethod,
    @Default('') String coupon,

    /// Repeating a submission with the same key cannot create a second order.
    @Default('') String submitKey,
  }) = _BookingDraft;

  bool get stitching => orderType == 'stitching';

  List<BookingStep> get steps => [
    BookingStep.category,
    if (stitching) ...[
      BookingStep.garmentType,
      BookingStep.fabric,
      BookingStep.design,
      BookingStep.preview,
      BookingStep.measurements,
      BookingStep.instructions,
      BookingStep.deadline,
      BookingStep.tailor,
      BookingStep.pickup,
      if (pickupMethod == 'doorstep') ...[BookingStep.address, BookingStep.slot],
    ] else ...[
      BookingStep.photos,
      BookingStep.alterationType,
      BookingStep.describe,
      BookingStep.pickup,
      if (pickupMethod == 'doorstep') ...[BookingStep.address, BookingStep.slot],
      BookingStep.deadline,
      BookingStep.tailor,
    ],
    BookingStep.review,
  ];

  /// Why the current step is not complete, or null.
  String? get problem => switch (step) {
    BookingStep.category => garment == null ? 'Choose a garment to continue.' : null,
    BookingStep.garmentType => service == null ? 'Choose a style to continue.' : null,
    BookingStep.fabric =>
      fabricSource == 'tailor' && fabricType == null ? 'Choose the fabric you want from the tailor.' : null,
    BookingStep.measurements => profile == null ? 'Choose a measurement profile.' : null,
    BookingStep.photos => frontPhoto == null ? 'Add at least a front view photo.' : null,
    BookingStep.alterationType => service == null || options.isEmpty ? 'Choose what you want to change.' : null,
    BookingStep.describe => designNotes.trim().isEmpty ? 'Describe the changes you need.' : null,
    BookingStep.address => pickupAddress == null ? 'Choose a pickup address.' : null,
    BookingStep.slot => pickupDate == null || slotStart == null ? 'Choose a pickup date and time.' : null,
    _ => null,
  };

  String? get slotEnd => pickupSlots.where((s) => s.$1 == slotStart).firstOrNull?.$2;

  List<Map<String, String>> get _images => [
    if (frontPhoto != null) {'file_id': frontPhoto!, 'kind': 'garment_front'},
    if (backPhoto != null) {'file_id': backPhoto!, 'kind': 'garment_back'},
    if (detailPhoto != null) {'file_id': detailPhoto!, 'kind': 'garment_detail'},
    for (final id in morePhotos) {'file_id': id, 'kind': 'garment_detail'},
    for (final id in fabricPhotos) {'file_id': id, 'kind': 'fabric'},
    for (final id in referencePhotos) {'file_id': id, 'kind': 'reference'},
  ];

  Body get item => {
    'service_id': service!['id'],
    'option_ids': options.keys.toList(),
    'measurement_profile_id': ?profile?['id'],
    if (stitching) ...{
      'fabric_source': fabricSource,
      'fabric_type_id': ?fabricType?['id'],
      if (fabricColor.isNotEmpty) 'fabric_color': fabricColor,
      'fabric_meters': fabricMeters.toStringAsFixed(2),
    },
    if (designNotes.trim().isNotEmpty) 'design_notes': designNotes.trim(),
    'images': _images,
  };

  /// Everything the price depends on.
  Body get quoteBody => {
    'order_type': orderType,
    'items': [item],
    'urgency': urgency,
    'workshop_id': ?workshop?['id'],
    'pickup_method': pickupMethod,
    'delivery_method': deliveryMethod,
    if (coupon.trim().isNotEmpty) 'coupon_code': coupon.trim(),
  };

  Body get orderBody => {
    ...quoteBody,
    'due_date': ?(dueDate == null ? null : isoDate(dueDate!)),
    if (instructions.trim().isNotEmpty) 'instructions': instructions.trim(),
    if (pickupMethod == 'doorstep') ...{
      'pickup_address_id': pickupAddress?['id'],
      'pickup_date': isoDate(pickupDate!),
      'pickup_slot_start': slotStart,
      'pickup_slot_end': slotEnd,
      if (pickupNotes.trim().isNotEmpty) 'pickup_notes': pickupNotes.trim(),
    },
    if (deliveryMethod == 'doorstep') 'delivery_address_id': ?pickupAddress?['id'],
    'payment_method': paymentMethod,
  };
}

class BookingViewModel extends Notifier<BookingDraft> {
  @override
  BookingDraft build() => const BookingDraft();

  /// Starts a fresh booking, optionally with the tailor and garment already chosen.
  void start(String orderType, {JsonMap? workshop, JsonMap? garment}) => state = BookingDraft(
    orderType: orderType,
    workshop: workshop,
    garment: garment,
    submitKey: newKey(),
    step: garment == null
        ? BookingStep.category
        : (orderType == 'stitching' ? BookingStep.garmentType : BookingStep.photos),
  );

  void update(BookingDraft Function(BookingDraft draft) change) => state = change(state);

  /// A different garment invalidates the choices that depend on it.
  void chooseGarment(JsonMap garment) {
    if (state.garment?['id'] == garment['id']) return;
    state = state.copyWith(garment: garment, service: null, options: const {}, profile: null);
  }

  /// One option per group, except groups where several may be combined.
  void toggleOption(JsonMap option, {required bool multiple}) {
    final id = '${option['id']}';
    final next = {...state.options};
    if (next.remove(id) == null) {
      if (!multiple) next.removeWhere((_, o) => o['group_code'] == option['group_code']);
      next[id] = option;
    } else if (!multiple) {
      next[id] = option;
    }
    state = state.copyWith(options: next);
  }

  /// Returns why the step cannot be left, or null after moving on.
  String? next() {
    final problem = state.problem;
    if (problem != null) return problem;
    final steps = state.steps;
    final index = steps.indexOf(state.step);
    var target = state.editing ? BookingStep.review : steps[index + 1];
    var editing = false;
    // Switching to doorstep pickup while editing still needs an address and a time.
    if (state.editing && state.pickupMethod == 'doorstep') {
      if (state.pickupAddress == null) {
        (target, editing) = (BookingStep.address, true);
      } else if (state.pickupDate == null || state.slotStart == null) {
        (target, editing) = (BookingStep.slot, true);
      }
    }
    state = state.copyWith(step: target, editing: editing);
    return null;
  }

  /// Returns false when the flow should be left.
  bool back() {
    if (state.editing) {
      state = state.copyWith(step: BookingStep.review, editing: false);
      return true;
    }
    final index = state.steps.indexOf(state.step);
    if (index <= 0) return false;
    state = state.copyWith(step: state.steps[index - 1]);
    return true;
  }

  void edit(BookingStep step) => state = state.copyWith(step: step, editing: true);
}

final bookingProvider = NotifierProvider<BookingViewModel, BookingDraft>(BookingViewModel.new);

/// The server's price for the current choices.
final quoteProvider = FutureProvider.autoDispose<JsonMap>((ref) async {
  final draft = ref.watch(bookingProvider);
  return asMap(await ref.watch(dataRepositoryProvider).execute(Commands.quote(draft.quoteBody)));
});
