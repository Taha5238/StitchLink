/// Application operations. The only place in the app that knows endpoint paths: views ask for a
/// [Query] or [Command] by name and never build requests themselves.
library;

import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

typedef Body = Map<String, Object?>;

abstract final class Queries {
  // account
  static Query profile() => const Query('/me/profile');
  static Query customer() => const Query('/customers/me');
  static Query addresses() => const Query('/customers/me/addresses');
  static Query favorites([(double, double)? at]) => Query('/customers/me/favorites', {'lat': ?at?.$1, 'lng': ?at?.$2});
  static Query savedDesigns() => const Query('/customers/me/designs');
  static Query sessions() => const Query('/auth/sessions');
  static Query dataExport() => const Query('/me/export');

  // platform and catalogue
  static Query platform() => const Query('/platform/config');
  static Query serviceAreas() => const Query('/platform/service-areas');
  static Query categories() => const Query('/services/categories');
  static Query garments([String? orderType]) => Query('/services/garments', {'order_type': ?orderType});
  static Query services(String orderType, [String? garmentId]) =>
      Query('/services', {'order_type': orderType, 'garment_type_id': ?garmentId, 'page_size': 100});
  static Query options(String orderType, [String? garmentId]) =>
      Query('/services/options', {'order_type': orderType, 'garment_type_id': ?garmentId});
  static Query fabrics() => const Query('/services/fabrics');
  static Query urgency(String orderType) => Query('/services/urgency', {'order_type': orderType});
  static Query measurementFields() => const Query('/services/measurement-fields');

  // tailors
  static Query workshops(Map<String, Object?> filter) => Query('/workshops', filter);
  static Query workshop(String id, [(double, double)? at]) => Query('/workshops/$id', {'lat': ?at?.$1, 'lng': ?at?.$2});
  static Query workshopReviews(String id, [int? rating]) =>
      Query('/reviews/workshops/$id', {'rating': ?rating, 'page_size': 20});
  static Query workshopSummary(String id) => Query('/reviews/workshops/$id/summary');
  static Query myReviews() => const Query('/reviews/mine');

  // measurements
  static Query measurementProfiles([String? garmentId]) =>
      Query('/measurements/profiles', {'garment_type_id': ?garmentId});
  static Query measurementProfile(String id, [String? unit]) => Query('/measurements/profiles/$id', {'unit': ?unit});
  static Query compareVersions(String id, int first, int second, String unit) =>
      Query('/measurements/profiles/$id/compare', {'first': first, 'second': second, 'unit': unit});
  static Query profileOrders(String id) => Query('/measurements/profiles/$id/orders');
  static Query measurementJob(String id, String unit) => Query('/ai/measurements/$id', {'unit': unit});

  // AI studio and try-on
  static Query conversations() => const Query('/ai/consultation/conversations');
  static Query conversation(String id) => Query('/ai/consultation/conversations/$id');
  static Query designs() => const Query('/ai/consultation/designs', {'limit': 30});
  static Query design(String id) => Query('/ai/consultation/designs/$id');
  static Query prompts() => const Query('/ai/consultation/prompts');
  static Query outfits([String? category]) => Query('/ai/tryon/outfits', {'category': ?category, 'page_size': 100});
  static Query outfit(String id) => Query('/ai/tryon/outfits/$id');
  static Query tryOnJobs({bool? saved}) => Query('/ai/tryon/jobs', {'saved': ?saved});
  static Query tryOnJob(String id) => Query('/ai/tryon/jobs/$id');

  // orders
  static Query orders([String? group]) => Query('/orders', {'group': ?group});
  static Query order(String id) => Query('/orders/$id');
  static Query timeline(String id) => Query('/orders/$id/timeline');
  static Query issues(String id) => Query('/orders/$id/issues');
  static Query fittings(String id) => Query('/orders/$id/fittings');
  static Query revisions(String id) => Query('/orders/$id/revisions');
  static Query clarifications(String id) => Query('/orders/$id/clarifications');
  static Query receipt(String id) => Query('/orders/$id/receipt');
  static Query orderPayments(String id) => Query('/payments/orders/$id');
  static Query paymentHistory() => const Query('/payments/history');
  static Query tracking(String orderId) => Query('/tracking/orders/$orderId');

  // messages
  static Query chatContacts(String orderId) => Query('/messages/contacts/$orderId');
  static Query chats([String? orderId]) => Query('/messages/conversations', {'order_id': ?orderId});
  static Query messages(String id) => Query('/messages/conversations/$id', const {'limit': 100});

  // notifications and support
  static Query notifications([String? category]) => Query('/notifications', {'category': ?category});
  static Query notification(String id) => Query('/notifications/$id');
  static Query notificationCounts() => const Query('/notifications/counts');
  static Query notificationPreferences() => const Query('/notifications/preferences');
  static Query faqs([String? search]) =>
      Query('/support/faqs', {'audience': 'customer', if (search != null && search.isNotEmpty) 'q': search});
  static Query supportContact() => const Query('/support/contact');
  static Query contentPage(String slug) => Query('/support/pages/$slug');
  static Query tickets([String? status]) => Query('/support/tickets', {'status': ?status});
  static Query ticket(String id) => Query('/support/tickets/$id');
}

abstract final class Commands {
  static Command _post(String path, [Object? body]) => Command('POST', path, body: body);
  static Command _put(String path, [Object? body]) => Command('PUT', path, body: body);
  static Command _patch(String path, Object body) => Command('PATCH', path, body: body);
  static Command _delete(String path) => Command('DELETE', path);

  // account
  static Command updateProfile(Body body) => _patch('/me/profile', body);
  static Command updatePreferences(Body body) => _patch('/customers/me', body);
  static Command saveAddress(Body body, [String? id]) =>
      id == null ? _post('/customers/me/addresses', body) : _put('/customers/me/addresses/$id', body);
  static Command deleteAddress(String id) => _delete('/customers/me/addresses/$id');
  static Command defaultAddress(String id) => _post('/customers/me/addresses/$id/default');
  static Command favorite(String workshopId, bool on) =>
      on ? _put('/customers/me/favorites/$workshopId') : _delete('/customers/me/favorites/$workshopId');
  static Command saveDesign(String title, {String? designId, String? tryOnId}) =>
      _post('/customers/me/designs', {'title': title, 'ai_design_id': ?designId, 'tryon_job_id': ?tryOnId});
  static Command removeDesign(String id) => _delete('/customers/me/designs/$id');
  static Command changePassword(String current, String next) =>
      _post('/auth/change-password', {'current_password': current, 'new_password': next});
  static Command revokeSession(String id) => _delete('/auth/sessions/$id');
  static Command signOutOthers() => const Command('POST', '/auth/logout-all', params: {'keep_current': true});
  static Command deactivate(String password) => _post('/me/deactivate', {'password': password});
  static Command deleteAccount(String password) => _post('/me/delete', {'password': password});

  // measurements
  static Command createProfile(Body body) => _post('/measurements/profiles', body);
  static Command updateProfileInfo(String id, Body body) => _patch('/measurements/profiles/$id', body);
  static Command deleteProfile(String id) => _delete('/measurements/profiles/$id');
  static Command addVersion(String id, Map<String, num> values, String unit, [String? notes]) =>
      _post('/measurements/profiles/$id/versions', {'values': values, 'unit': unit, 'notes': ?notes});
  static Command approveVersion(String id, int number) => _post('/measurements/profiles/$id/versions/$number/approve');
  static Command startMeasurement(Body body) => _post('/ai/measurements', body);
  static Command saveMeasurement(String jobId, Body body) => _post('/ai/measurements/$jobId/save', body);
  static Command deleteMeasurementPhotos(String jobId) => _delete('/ai/measurements/$jobId/photos');

  // AI studio and try-on
  static Command ask(String message, [String? conversationId]) =>
      _post('/ai/consultation/messages', {'message': message, 'conversation_id': ?conversationId});
  static Command deleteConversation(String id) => _delete('/ai/consultation/conversations/$id');
  static Command startTryOn({required String personFileId, String? outfitId, String? garmentFileId}) => _post(
    '/ai/tryon/jobs',
    {'consent': true, 'person_file_id': personFileId, 'outfit_id': ?outfitId, 'garment_file_id': ?garmentFileId},
  );
  static Command retryTryOn(String id) => _post('/ai/tryon/jobs/$id/retry');
  static Command saveLook(String id, bool saved) => _put('/ai/tryon/jobs/$id/saved', {'saved': saved});
  static Command deleteTryOn(String id) => _delete('/ai/tryon/jobs/$id');

  // orders
  static Command quote(Body body) => _post('/orders/quote', body);
  static Command createOrder(Body body, String key) => Command('POST', '/orders', body: body, idempotencyKey: key);
  static Command pay(String orderId, String method, String key) =>
      Command('POST', '/payments/orders/$orderId/pay', body: {'method': method}, idempotencyKey: key);
  static Command cancelOrder(String id, String reason, [String? details]) =>
      _post('/orders/$id/cancel', {'reason': reason, 'details': ?details});
  static Command reportIssue(String id, String type, String description, List<String> files) =>
      _post('/orders/$id/issues', {'issue_type': type, 'description': description, 'file_ids': files});
  static Command confirmDelivery(String id) => _post('/orders/$id/confirm-delivery');
  static Command replyClarification(String orderId, String requestId, Body body) =>
      _post('/orders/$orderId/clarifications/$requestId/reply', body);
  static Command bookFitting(String orderId, DateTime startsAt, String location) =>
      _post('/orders/$orderId/fittings', {'starts_at': startsAt.toUtc().toIso8601String(), 'location': location});
  static Command rescheduleFitting(String orderId, String id, DateTime startsAt) =>
      _put('/orders/$orderId/fittings/$id', {'starts_at': startsAt.toUtc().toIso8601String()});
  static Command cancelFitting(String orderId, String id, String reason) =>
      _post('/orders/$orderId/fittings/$id/cancel', {'reason': reason});
  static Command completeFitting(String orderId, String id) => _post('/orders/$orderId/fittings/$id/complete');
  static Command fittingFeedback(String orderId, String id, Body body) =>
      _post('/orders/$orderId/fittings/$id/feedback', body);
  static Command requestRevision(String orderId, List<String> changes, String details, List<String> photos) =>
      _post('/orders/$orderId/revisions', {'changes': changes, 'details': details, 'photo_ids': photos});
  static Command rescheduleTask(String taskId, Body body) => _post('/tracking/tasks/$taskId/reschedule', body);
  static Command review(Body body) => _post('/reviews', body);

  // messages
  static Command openChat(String orderId, String userId) =>
      _post('/messages/conversations', {'order_id': orderId, 'user_id': userId});
  static Command sendMessage(String chatId, {String body = '', String? fileId}) => _post(
    '/messages/conversations/$chatId',
    {'type': fileId == null ? 'text' : 'image', 'body': body, 'file_id': ?fileId},
  );
  static Command markChatRead(String id) => _post('/messages/conversations/$id/read');

  // notifications and support
  static Command readAllNotifications() => _post('/notifications/read-all');
  static Command deleteNotification(String id) => _delete('/notifications/$id');
  static Command saveNotificationPreferences(Body preferences) =>
      _put('/notifications/preferences', {'preferences': preferences});
  static Command createTicket(Body body) => _post('/support/tickets', body);
  static Command replyTicket(String id, String body, List<String> files) =>
      _post('/support/tickets/$id/replies', {'body': body, 'file_ids': files});
}
