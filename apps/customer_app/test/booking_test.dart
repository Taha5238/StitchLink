import 'package:customer_app/features/booking/booking_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _garment = {'id': 'g1', 'name': 'Shirt'};
const _service = {'id': 's1', 'name': 'Shirt Stitching'};
const _address = {'id': 'a1'};

void main() {
  late ProviderContainer container;
  late BookingViewModel booking;
  BookingDraft draft() => container.read(bookingProvider);

  setUp(() {
    container = ProviderContainer();
    addTearDown(container.dispose);
    booking = container.read(bookingProvider.notifier);
  });

  test('a step cannot be left until its choice is made', () {
    booking.start('stitching');
    expect(booking.next(), 'Choose a garment to continue.');
    booking.chooseGarment(_garment);
    expect(booking.next(), isNull);
    expect(draft().step, BookingStep.garmentType);
    expect(booking.next(), 'Choose a style to continue.');
  });

  test('changing the garment drops the choices that depend on it', () {
    booking.start('stitching', garment: _garment);
    booking.update((d) => d.copyWith(service: _service, profile: {'id': 'p1'}));
    booking.chooseGarment({'id': 'g2'});
    expect(draft().service, isNull);
    expect(draft().profile, isNull);
  });

  test('one option per group, any number of extras', () {
    booking.start('stitching');
    Map<String, dynamic> option(String id, String group) => {'id': id, 'group_code': group};
    booking.toggleOption(option('classic', 'neck'), multiple: false);
    booking.toggleOption(option('band', 'neck'), multiple: false);
    booking.toggleOption(option('pocket', 'extras'), multiple: true);
    booking.toggleOption(option('embroidery', 'extras'), multiple: true);
    expect(draft().options.keys, {'band', 'pocket', 'embroidery'});
    booking.toggleOption(option('pocket', 'extras'), multiple: true);
    expect(draft().options.keys, {'band', 'embroidery'});
  });

  test('self drop-off removes the address and slot steps', () {
    booking.start('alteration');
    expect(draft().steps, containsAll([BookingStep.address, BookingStep.slot]));
    booking.update((d) => d.copyWith(pickupMethod: 'self'));
    expect(draft().steps, isNot(contains(BookingStep.address)));
    expect(draft().steps.last, BookingStep.review);
  });

  test('editing returns to the review, asking for a missing pickup address first', () {
    booking.start('stitching');
    booking.update((d) => d.copyWith(step: BookingStep.review, pickupMethod: 'self'));
    booking.edit(BookingStep.pickup);
    booking.update((d) => d.copyWith(pickupMethod: 'doorstep'));
    expect(booking.next(), isNull);
    expect(draft().step, BookingStep.address);
    booking.update((d) => d.copyWith(pickupAddress: _address, pickupDate: DateTime(2030), slotStart: '09:00:00'));
    expect(booking.next(), isNull);
    expect(draft().step, BookingStep.review);
  });

  test('the order carries the choices, the handover details and a stable key', () {
    booking.start('stitching', garment: _garment);
    final key = draft().submitKey;
    booking.update(
      (d) => d.copyWith(
        service: _service,
        profile: {'id': 'p1'},
        fabricPhotos: ['f1'],
        pickupAddress: _address,
        pickupDate: DateTime(2030, 3, 4),
        slotStart: '11:00:00',
        dueDate: DateTime(2030, 3, 20),
        instructions: ' Navy thread ',
      ),
    );
    final body = draft().orderBody;
    expect(body['pickup_date'], '2030-03-04');
    expect(body['pickup_slot_end'], '13:00:00');
    expect(body['due_date'], '2030-03-20');
    expect(body['delivery_address_id'], 'a1');
    expect(body['instructions'], 'Navy thread');
    final item = (body['items'] as List).single as Map;
    expect(item['measurement_profile_id'], 'p1');
    expect(item['images'], [
      {'file_id': 'f1', 'kind': 'fabric'},
    ]);
    expect(item.containsKey('price'), isFalse);
    expect(draft().submitKey, key);
  });
}
