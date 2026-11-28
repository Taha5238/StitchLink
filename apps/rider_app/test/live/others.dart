/// The customer's and tailor's side of a trip, driven through the public API so the rider app can be
/// tested against real work. Development accounts only.
library;

import 'package:stitchlink_core/stitchlink_core.dart';
import 'package:stitchlink_features/testing.dart';

const customerPhone = '+923120000001';
const tailorPhones = ['+923110000001', '+923110000002', '+923110000003'];
const otherRiderPhone = '+923130000002';

class Actor {
  Actor._(this._api);

  final ApiClient _api;
  static final _signedIn = <String, Actor>{};

  static Future<Actor> signIn(String type, String phone) async {
    final saved = _signedIn[phone];
    if (saved != null) return saved;
    final api = ApiClient(baseUrl: liveApi, store: MemoryTokenStore());
    final auth = AuthApi(api, accountType: type, device: const {'device_name': 'Live test', 'platform': 'test'});
    await auth.login(phone, livePassword, remember: false);
    return _signedIn[phone] = Actor._(api);
  }

  Future<dynamic> call(String method, String path, [Object? body]) async =>
      (await _api.request(method, path, body: body))['data'];
}

class Trip {
  Trip(this.orderId, this.tailor, this.customer);

  final String orderId;
  final Actor tailor;
  final Actor customer;

  Future<Map<String, dynamic>> order(Actor viewer) async =>
      (await viewer('GET', '/orders/$orderId') as Map).cast<String, dynamic>();

  /// A new cash order, accepted by whichever demo workshop is offered it.
  static Future<Trip> create() async {
    final customer = await Actor.signIn('customer', customerPhone);
    final tailors = [for (final phone in tailorPhones) await Actor.signIn('tailor', phone)];
    // Earlier test runs fill the demo workshops.
    for (final tailor in tailors) {
      await tailor('PATCH', '/workshops/me/settings', {
        'accepting_orders': true,
        'daily_capacity': 200,
        'weekly_capacity': 1000,
        'max_orders_per_day': 200,
      });
    }
    final services = await customer('GET', '/services?order_type=stitching&page_size=100') as List;
    final service = services.firstWhere((s) => '${s['name']}' == 'Shirt Stitching') as Map;
    final profiles = await customer('GET', '/measurements/profiles') as List;
    final profile =
        profiles.firstWhere(
              (p) => p['garment_type_id'] == service['garment_type_id'] && p['current']?['approved'] == true,
            )
            as Map;
    final address = (await customer('GET', '/customers/me/addresses') as List).first as Map;
    final today = DateTime.now();
    final order =
        await customer('POST', '/orders', {
              'order_type': 'stitching',
              'items': [
                {'service_id': service['id'], 'measurement_profile_id': profile['id'], 'fabric_source': 'customer'},
              ],
              'pickup_address_id': address['id'],
              'pickup_date':
                  '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}',
              'pickup_slot_start': '11:00',
              'pickup_slot_end': '13:00',
              'payment_method': 'cash_on_delivery',
            })
            as Map;
    final id = '${order['id']}';
    for (final tailor in tailors) {
      final requests = await tailor('GET', '/assignments/requests') as List;
      if (requests.any((r) => r['id'] == id)) {
        await tailor('POST', '/assignments/orders/$id/accept');
        return Trip(id, tailor, customer);
      }
    }
    throw StateError('No demo workshop was offered the order.');
  }

  /// The workshop finishes the garment, which creates the delivery trip.
  Future<void> finishProduction() async {
    final status = (await order(tailor))['status'];
    if (status == 'assigned') await tailor('POST', '/orders/$orderId/received');
    await tailor('POST', '/production/orders/$orderId/start');
    final checklist = await tailor('GET', '/production/checklist') as List;
    await tailor('POST', '/production/orders/$orderId/quality-check', {
      'items': {for (final item in checklist) '${item['code']}': true},
    });
    await tailor('POST', '/production/orders/$orderId/ready');
  }
}
