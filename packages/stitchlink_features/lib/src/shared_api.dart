/// Requests every account type makes.
library;

import 'package:stitchlink_mobile_kit/stitchlink_mobile_kit.dart';

typedef Body = Map<String, Object?>;

abstract final class SharedQueries {
  static Query profile() => const Query('/me/profile');
  static Query platform() => const Query('/platform/config');
  static Query dataExport() => const Query('/me/export');
  static Query sessions() => const Query('/auth/sessions');
  static Query loginActivity() => const Query('/auth/login-activity');
  static Query me() => const Query('/auth/me');
  static Query notifications([String? category]) => Query('/notifications', {'category': ?category});
  static Query notification(String id) => Query('/notifications/$id');
  static Query notificationCounts() => const Query('/notifications/counts');
  static Query notificationPreferences() => const Query('/notifications/preferences');
  static Query faqs(String audience, [String search = '']) =>
      Query('/support/faqs', {'audience': audience, if (search.isNotEmpty) 'q': search});
  static Query supportContact() => const Query('/support/contact');
  static Query contentPage(String slug) => Query('/support/pages/$slug');
  static Query tickets([String? status]) => Query('/support/tickets', {'status': ?status});
  static Query ticket(String id) => Query('/support/tickets/$id');
  static Query chats([String? orderId]) => Query('/messages/conversations', {'order_id': ?orderId});
  static Query messages(String id) => Query('/messages/conversations/$id', const {'limit': 100});
  static Query chatContacts(String orderId) => Query('/messages/contacts/$orderId');
}

abstract final class SharedCommands {
  static Command updateProfile(Body body) => Command('PATCH', '/me/profile', body: body);
  static Command changePassword(String current, String next) =>
      Command('POST', '/auth/change-password', body: {'current_password': current, 'new_password': next});
  static Command revokeSession(String id) => Command('DELETE', '/auth/sessions/$id');
  static Command setupTwoFactor(String method, String password) =>
      Command('POST', '/auth/2fa/setup', body: {'method': method, 'password': password});
  static Command confirmTwoFactor(String method, String code) =>
      Command('POST', '/auth/2fa/confirm/$method', body: {'code': code});
  static Command signOutOthers() => const Command('POST', '/auth/logout-all', params: {'keep_current': true});
  static Command deactivate(String password) => Command('POST', '/me/deactivate', body: {'password': password});
  static Command deleteAccount(String password) => Command('POST', '/me/delete', body: {'password': password});
  static Command readAllNotifications() => const Command('POST', '/notifications/read-all');
  static Command deleteNotification(String id) => Command('DELETE', '/notifications/$id');
  static Command saveNotificationPreferences(Body preferences) =>
      Command('PUT', '/notifications/preferences', body: {'preferences': preferences});
  static Command createTicket(Body body) => Command('POST', '/support/tickets', body: body);
  static Command replyTicket(String id, String body, List<String> files) =>
      Command('POST', '/support/tickets/$id/replies', body: {'body': body, 'file_ids': files});
  static Command openChat(String orderId, String userId) =>
      Command('POST', '/messages/conversations', body: {'order_id': orderId, 'user_id': userId});
  static Command sendMessage(String chatId, {String body = '', String? fileId}) => Command(
    'POST',
    '/messages/conversations/$chatId',
    body: {'type': fileId == null ? 'text' : 'image', 'body': body, 'file_id': ?fileId},
  );
  static Command markChatRead(String id) => Command('POST', '/messages/conversations/$id/read');
}
