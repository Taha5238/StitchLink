/// Rider operations. With the shared requests of `stitchlink_features`, the only place that knows
/// endpoint paths.
library;

import 'package:stitchlink_features/stitchlink_features.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

abstract final class Queries {
  static Query me() => const Query('/riders/me');
  static Query availability() => const Query('/riders/me/availability');
  static Query performance() => const Query('/riders/me/performance');
  static Query summary() => const Query('/deliveries/summary');
  static Query tasks(String scope, [String? kind]) => Query('/deliveries/tasks', {'scope': scope, 'kind': ?kind});
  static Query task(String id) => Query('/deliveries/tasks/$id');
  static Query taskEarning(String id) => Query('/wallet/tasks/$id');
  static Query reviewSummary() => const Query('/reviews/my-rider');
}

abstract final class Commands {
  static Command _post(String path, [Object? body]) => Command('POST', path, body: body);
  static Command _put(String path, Object body) => Command('PUT', path, body: body);

  // registration and profile
  static Command saveDetails(Body body) => Command('PATCH', '/riders/me', body: body);
  static Command saveVehicle(Body body) => _put('/riders/me/vehicle', body);
  static Command saveDocument(String type, String fileId) => _put('/riders/me/documents/$type', {'file_id': fileId});
  static Command submitRegistration() => _post('/riders/me/submit');

  // availability
  static Command setOnline(bool online) => _put('/riders/me/online', {'online': online});
  static Command saveSchedule(List<Body> days, {bool? auto}) =>
      _put('/riders/me/schedule', {'days': days, 'auto_schedule': ?auto});
  static Command saveBreak(Body body) => _put('/riders/me/break', body);
  static Command shareLocation(double latitude, double longitude) => _post('/riders/me/location', {
    'latitude': double.parse(latitude.toStringAsFixed(6)),
    'longitude': double.parse(longitude.toStringAsFixed(6)),
  });

  // trips
  static Command respond(String taskId, bool accept, [String? reason]) =>
      _post('/deliveries/tasks/$taskId/respond', {'accept': accept, 'reason': ?reason});
  static Command step(String taskId, String action, [(double, double)? at]) => _post('/deliveries/tasks/$taskId/step', {
    'action': action,
    if (at != null) ...{
      'latitude': double.parse(at.$1.toStringAsFixed(6)),
      'longitude': double.parse(at.$2.toStringAsFixed(6)),
    },
  });
  static Command collect(String taskId, String code) => _post('/deliveries/tasks/$taskId/collect', {'qr_code': code});
  static Command complete(String taskId, {String? otp, String? proofId, bool cashCollected = false}) => _post(
    '/deliveries/tasks/$taskId/complete',
    {'otp': ?otp, 'proof_file_id': ?proofId, 'cash_collected': cashCollected},
  );
  static Command fail(String taskId, String reason, [String? note]) =>
      _post('/deliveries/tasks/$taskId/fail', {'reason': reason, 'note': ?note});
  static Command cancel(String taskId, String reason) => _post('/deliveries/tasks/$taskId/cancel', {'reason': reason});
}
