/// Workshop operations. With the shared requests of `stitchlink_features`, the only place that
/// knows endpoint paths.
library;

import 'package:stitchlink_features/stitchlink_features.dart';
import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

abstract final class Queries {
  // account and registration
  static Query me() => const Query('/tailors/me');
  static Query services() => const Query('/services', {'page_size': 100});

  // workshop
  static Query workshop() => const Query('/workshops/me');
  static Query capacity() => const Query('/workshops/me/capacity');
  static Query calendar(String start, String end) => Query('/workshops/me/calendar', {'start': start, 'end': end});
  static Query closures() => const Query('/workshops/me/closures');
  static Query portfolio() => const Query('/workshops/me/portfolio');

  // orders and production
  static Query requests() => const Query('/assignments/requests');
  static Query orders([String? group]) => Query('/orders', {'group': ?group});
  static Query order(String id) => Query('/orders/$id');
  static Query timeline(String id) => Query('/orders/$id/timeline');
  static Query clarifications(String id) => Query('/orders/$id/clarifications');
  static Query issues(String id) => Query('/orders/$id/issues');
  static Query fittings(String id) => Query('/orders/$id/fittings');
  static Query revisions(String id) => Query('/orders/$id/revisions');
  static Query productionDashboard() => const Query('/production/dashboard');
  static Query production(String id) => Query('/production/orders/$id');
  static Query checklist() => const Query('/production/checklist');
  static Query extensions() => const Query('/deadlines/extensions');
  static Query tracking(String orderId) => Query('/tracking/orders/$orderId');

  // measurements
  static Query measurementStats() => const Query('/measurements/workshop/stats');
  static Query measurementProfiles() => const Query('/measurements/workshop/profiles');
  static Query measurementProfile(String id, [String? unit]) =>
      Query('/measurements/workshop/profiles/$id', {'unit': ?unit});
  static Query garments() => const Query('/services/garments');

  // money
  static Query earnings() => const Query('/wallet/overview');
  static Query earningsReport(String start, String end) => Query('/wallet/report', {'start': start, 'end': end});
  static Query transactions([String? kind]) => Query('/wallet/transactions', {'kind': ?kind});
  static Query orderEarning(String orderId) => Query('/wallet/orders/$orderId');
  static Query payoutMethods() => const Query('/wallet/methods');
  static Query withdrawals() => const Query('/wallet/withdrawals');

  // growth
  static Query dashboard() => const Query('/analytics/tailor/dashboard');
  static Query performance(int days) => Query('/analytics/tailor/performance', {'days': days});
  static Query retention() => const Query('/analytics/tailor/retention');
  static Query insights() => const Query('/analytics/tailor/insights');
  static Query reviews([int? rating]) => Query('/reviews/my-workshop', {'rating': ?rating});
  static Query review(String id) => Query('/reviews/$id');
}

abstract final class Commands {
  static Command _post(String path, [Object? body]) => Command('POST', path, body: body);
  static Command _put(String path, Object body) => Command('PUT', path, body: body);
  static Command _delete(String path) => Command('DELETE', path);

  // registration and workshop
  static Command saveWorkshop(Body body) => _put('/workshops/me', body);
  static Command saveAddress(Body body) => _put('/workshops/me/address', body);
  static Command saveSpecializations(List<String> values) =>
      _put('/workshops/me/specializations', {'specializations': values});
  static Command saveServices(List<Body> services) => _put('/workshops/me/services', services);
  static Command saveHours(List<Body> days) => _put('/workshops/me/hours', {'days': days});
  static Command saveAcceptance(Body body) => Command('PATCH', '/workshops/me/settings', body: body);
  static Command saveCalendar(List<Body> days) => _put('/workshops/me/calendar', {'days': days});
  static Command saveClosure(Body body, [String? id]) =>
      id == null ? _post('/workshops/me/closures', body) : _put('/workshops/me/closures/$id', body);
  static Command deleteClosure(String id) => _delete('/workshops/me/closures/$id');
  static Command addPortfolio(String fileId, String title) =>
      _post('/workshops/me/portfolio', {'file_id': fileId, 'title': title});
  static Command deletePortfolio(String id) => _delete('/workshops/me/portfolio/$id');
  static Command saveDocument(String type, String fileId) => _put('/tailors/me/documents/$type', {'file_id': fileId});
  static Command submitRegistration() => _post('/tailors/me/submit');

  // orders and production
  static Command accept(String orderId) => _post('/assignments/orders/$orderId/accept');
  static Command reject(String orderId, String reason) =>
      _post('/assignments/orders/$orderId/reject', {'reason': reason});
  static Command withdraw(String orderId, String reason) =>
      _post('/assignments/orders/$orderId/withdraw', {'reason': reason});
  static Command received(String orderId) => _post('/orders/$orderId/received');
  static Command handOver(String orderId, {required bool cashReceived}) =>
      _post('/orders/$orderId/hand-over', {'cash_received': cashReceived});
  static Command startWork(String orderId) => _post('/production/orders/$orderId/start');
  static Command progress(String orderId, String stage, String note, List<String> photos) => _post(
    '/production/orders/$orderId/updates',
    {'stage': stage, if (note.isNotEmpty) 'note': note, 'photo_ids': photos},
  );
  static Command qualityCheck(String orderId, Map<String, bool> items, String note) =>
      _post('/production/orders/$orderId/quality-check', {'items': items, if (note.isNotEmpty) 'note': note});
  static Command markReady(String orderId) => _post('/production/orders/$orderId/ready');
  static Command askClarification(String orderId, String reason, String message) =>
      _post('/orders/$orderId/clarifications', {'reason': reason, 'message': message});
  static Command requestExtension(String orderId, String date, String reason) =>
      _post('/deadlines/extensions', {'order_id': orderId, 'requested_due': date, 'reason': reason});
  static Command completeFitting(String orderId, String id) => _post('/orders/$orderId/fittings/$id/complete');
  static Command revisionAction(String orderId, String id, String action, [String? note]) =>
      _post('/orders/$orderId/revisions/$id', {'action': action, 'note': ?note});

  // measurements
  static Command addMeasurementVersion(String profileId, Map<String, num> values, String unit, String notes) => _post(
    '/measurements/workshop/profiles/$profileId/versions',
    {'values': values, 'unit': unit, if (notes.isNotEmpty) 'notes': notes},
  );
  static Command confirmVersion(String versionId) => _post('/measurements/workshop/versions/$versionId/confirm');

  // money and growth
  static Command savePayoutMethod(Body body, [String? id]) =>
      id == null ? _post('/wallet/methods', body) : _put('/wallet/methods/$id', body);
  static Command deletePayoutMethod(String id) => _delete('/wallet/methods/$id');
  static Command withdrawFunds(num amount, String methodId, String key) => Command(
    'POST',
    '/wallet/withdrawals',
    body: {'amount': amount, 'payout_method_id': methodId},
    idempotencyKey: key,
  );
  static Command respondToReview(String id, String response) => _post('/reviews/$id/response', {'response': response});
}
