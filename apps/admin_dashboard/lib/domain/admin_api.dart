/// Application operations. The only place in the app that knows endpoint paths: views ask for a
/// [Query] or [Command] by name and never build requests themselves.
library;

import 'entities.dart';

abstract final class Queries {
  static Query _q(String path, [Map<String, dynamic> params = const {}]) => Query(path, params);

  // dashboard, search, activity
  static Query dashboard(int days) => _q('/admin/analytics/dashboard', {'days': days});
  static Query search(String q) => _q('/admin/search', {'q': q});
  static Query activity(String kind) => _q('/admin/activity', {'kind': kind});

  // people: kind is customers | tailors | riders
  static Query peopleStats(String kind, int days) => _q('/admin/$kind/stats', {'days': days});
  static Query people(String kind) => _q('/admin/$kind');
  static Query person(String kind, String id) => _q('/admin/$kind/$id');
  static Query customerMeasurements(String id) => _q('/admin/customers/$id/measurements');
  static Query customerActivity(String id) => _q('/admin/customers/$id/activity');
  static Query tailorPortfolio(String id) => _q('/admin/tailors/$id/portfolio');
  static Query performance(String kind, String id) => _q('/admin/$kind/$id/performance');
  static Query riderIdentity(String id) => _q('/admin/riders/$id/identity');
  static Query reviews(Map<String, dynamic> filter) => _q('/reviews', filter);
  static Query wallet(String userId) => _q('/admin/finance/wallets/$userId');
  static Query walletTransactions(String userId) => _q('/admin/finance/wallets/$userId/transactions');
  static Query fileUrl(String id) => _q('/files/$id/url');
  static Query registrationRequests(String kind) => _q('/admin/$kind', {'verification_status': 'submitted'});

  // orders
  static Query orderStats(int days) => _q('/admin/orders/stats', {'days': days});
  static Query orders([Map<String, dynamic> filter = const {}]) => _q('/admin/orders', filter);
  static Query order(String id) => _q('/admin/orders/$id');
  static Query orderTimeline(String id) => _q('/orders/$id/timeline');
  static Query cancellations() => _q('/admin/orders/cancellations');
  static Query issues() => _q('/admin/orders/issues');
  static Query tracking(String orderId) => _q('/tracking/orders/$orderId');
  static Query payments() => _q('/admin/finance/payments');

  // assignment
  static Query assignmentDashboard(int days) => _q('/admin/assignments/dashboard', {'days': days});
  static Query unassigned() => _q('/admin/assignments/unassigned');
  static Query tailorCandidates(String orderId) => _q('/admin/assignments/orders/$orderId/recommendations');
  static Query riderCandidates(String taskId) => _q('/admin/assignments/rider-tasks/$taskId/candidates');
  static Query riderQueue() => _q('/admin/assignments/rider-queue');
  static Query assignmentHistory() => _q('/admin/assignments/history');
  static Query assignmentConfig() => _q('/admin/assignments/config');

  // operations
  static Query operationsDashboard(int days) => _q('/admin/operations/dashboard', {'days': days});
  static Query tasks() => _q('/admin/operations/tasks');
  static Query task(String id) => _q('/admin/operations/tasks/$id');
  static Query liveRiders() => _q('/admin/operations/live');

  // deadlines
  static Query deadlineDashboard(int days) => _q('/admin/deadlines/dashboard', {'days': days});
  static Query riskOrders(String view, {int hours = 48}) =>
      _q('/admin/deadlines/orders', {'view': view, 'hours': hours});
  static Query riskOrder(String id) => _q('/admin/deadlines/orders/$id');
  static Query deadlineAlerts() => _q('/admin/deadlines/alerts');
  static Query extensions() => _q('/admin/deadlines/extensions');
  static Query workload() => _q('/admin/deadlines/workload');
  static Query deadlineConfig() => _q('/admin/deadlines/config');

  // reports & finance
  static Query reportCatalogue() => _q('/admin/reports');
  static Query report(String key, Map<String, dynamic> filter) => _q('/admin/reports/$key', filter);
  static Query reportFile(String key, Map<String, dynamic> filter) => _q('/admin/reports/$key/export', filter);
  static Query financeSummary(String start, String end) => _q('/admin/finance/summary', {'start': start, 'end': end});
  static Query refunds() => _q('/admin/finance/refunds');
  static Query withdrawals() => _q('/admin/finance/withdrawals');
  static Query payoutAccount(String id) => _q('/admin/finance/withdrawals/$id/account');
  static Query commissions() => _q('/admin/finance/commissions');

  // AI
  static Query aiOverview(int days) => _q('/admin/ai/overview', {'days': days});
  static Query aiRecommendations(int days) => _q('/admin/ai/recommendations', {'days': days});
  static Query aiRisk(int days) => _q('/admin/ai/risk', {'days': days});
  static Query aiRequests() => _q('/admin/ai/requests');
  static Query aiConfig() => _q('/admin/ai/config');

  // settings & catalogue
  static Query settingsOverview() => _q('/admin/settings/overview');
  static Query settings(String section) => _q('/admin/settings/$section');
  static Query publicCategories() => _q('/services/categories');
  static Query garments() => _q('/admin/catalog/garments', {'page_size': 100});
  static Query collection(String path, [Map<String, dynamic> params = const {}]) => _q(path, params);

  // notifications
  static Query notificationDashboard(int days) => _q('/admin/notifications/dashboard', {'days': days});
  static Query audienceSize(String audiences) => _q('/admin/notifications/audience-size', {'audiences': audiences});
  static Query campaigns() => _q('/admin/notifications/campaigns');
  static Query deliveries() => _q('/admin/notifications/deliveries');
  static Query myNotifications() => _q('/notifications');
  static Query notificationCounts() => _q('/notifications/counts');
  static Query myPreferences() => _q('/notifications/preferences');

  // security & system
  static Query securityOverview(int days) => _q('/admin/security/overview', {'days': days});
  static Query auditLogs() => _q('/admin/audit-logs');
  static Query logins() => _q('/admin/security/logins');
  static Query sessions() => _q('/admin/security/sessions');
  static Query roles() => _q('/admin/roles');
  static Query permissions() => _q('/admin/permissions');
  static Query adminUsers() => _q('/admin/users');
  static Query apiKeys() => _q('/admin/api-keys');
  static Query webhooks() => _q('/admin/webhooks');
  static Query webhookEvents() => _q('/admin/webhooks/events');
  static Query backups() => _q('/admin/backups');
  static Query backupFile(String id) => _q('/admin/backups/$id/download');
  static Query health() => _q('/admin/health');
  static Query securityPolicy() => _q('/admin/security/policy');

  // support
  static Query tickets() => _q('/admin/support/tickets');
  static Query ticket(String id) => _q('/admin/support/tickets/$id');
  static Query ticketStats() => _q('/admin/support/stats');
  static Query faqs() => _q('/support/faqs', {'audience': 'admin'});
  static Query supportContact() => _q('/support/contact');
  static Query contentPage(String slug) => _q('/support/pages/$slug');

  // my account
  static Query myProfile() => _q('/me/profile');
  static Query mySessions() => _q('/auth/sessions');
  static Query myLogins() => _q('/auth/login-activity');
}

abstract final class Commands {
  // password recovery
  static Command forgotPassword(String email) =>
      Command('POST', '/auth/forgot-password', body: {'account_type': 'admin', 'identifier': email});
  static Command resetPassword(String email, String code, String password) => Command(
    'POST',
    '/auth/reset-password',
    body: {'account_type': 'admin', 'identifier': email, 'code': code, 'new_password': password},
  );

  // people
  static Command createAccount(String kind, Map<String, dynamic> body) => Command('POST', '/admin/$kind', body: body);
  static Command editAccount(String kind, String id, Map<String, dynamic> body) =>
      Command('PATCH', '/admin/$kind/$id', body: body);
  static Command accountStatus(String kind, String id, Map<String, dynamic> body) =>
      Command('POST', '/admin/$kind/$id/status', body: body);
  static Command reviewApplication(String kind, String id, bool approve, String? reason) =>
      Command('POST', '/admin/$kind/$id/review', body: {'approve': approve, 'reason': reason});
  static Command reviewDocument(String kind, String documentId, bool verified, String? note) =>
      Command('POST', '/admin/$kind/documents/$documentId/review', body: {'verified': verified, 'note': note});
  static Command tailorSpecializations(String id, List<String> values) =>
      Command('PUT', '/admin/tailors/$id/specializations', body: values);
  static Command tailorServices(String id, List<Map<String, dynamic>> services) =>
      Command('PUT', '/admin/tailors/$id/services', body: services);
  static Command removePortfolio(String tailorId, String itemId) =>
      Command('DELETE', '/admin/tailors/$tailorId/portfolio/$itemId');
  static Command moderateReview(String id, bool hidden, String reason) =>
      Command('POST', '/reviews/$id/moderate', body: {'hidden': hidden, 'reason': reason});

  // orders
  static Command reviewCancellation(String id, Map<String, dynamic> body) =>
      Command('POST', '/admin/orders/cancellations/$id', body: body);
  static Command cancelOrder(String id, String note, String? refund) =>
      Command('POST', '/admin/orders/$id/cancel', body: {'approve': true, 'note': note, 'refund_amount': refund});
  static Command issueAction(String id, String action, String note) =>
      Command('POST', '/admin/orders/issues/$id', body: {'action': action, 'note': note});
  static Command refund(String orderId, String amount, String reason) =>
      Command('POST', '/admin/finance/refunds', body: {'order_id': orderId, 'amount': amount, 'reason': reason});

  // assignment & operations
  static Command assignTailor(String orderId, String workshopId, String? reason) => Command(
    'POST',
    '/admin/assignments/tailor',
    body: {'order_id': orderId, 'workshop_id': workshopId, 'reason': reason},
  );
  static Command assignRider(String taskId, String riderId, String? reason) =>
      Command('POST', '/admin/assignments/rider', body: {'task_id': taskId, 'rider_id': riderId, 'reason': reason});
  static Command autoAssign(String orderId) => Command('POST', '/admin/assignments/orders/$orderId/auto');
  static Command saveAssignmentConfig(Map<String, dynamic> body) =>
      Command('PUT', '/admin/assignments/config', body: body);
  static Command cancelTask(String id, String reason) =>
      Command('POST', '/admin/operations/tasks/$id/cancel', body: {'reason': reason});
  static Command rescheduleTask(String id, Map<String, dynamic> body) =>
      Command('POST', '/tracking/tasks/$id/reschedule', body: body);
  static Command incentive(String taskId, String amount) =>
      Command('POST', '/admin/operations/tasks/$taskId/incentive', body: {'amount': amount});
  static Command createLeg(String orderId, String kind) =>
      Command('POST', '/admin/operations/orders/$orderId/delivery', query: {'kind': kind});

  // deadlines
  static Command reviewExtension(String id, bool approve, String? note) =>
      Command('POST', '/admin/deadlines/extensions/$id', body: {'approve': approve, 'note': note});
  static Command alertAction(String id, String status, String note) =>
      Command('POST', '/admin/deadlines/alerts/$id', body: {'status': status, 'note': note});
  static Command escalate(String orderId, String managerId, String note) =>
      Command('POST', '/admin/deadlines/orders/$orderId/escalate', body: {'manager_id': managerId, 'note': note});
  static const scanDeadlines = Command('POST', '/admin/deadlines/scan');
  static Command saveDeadlineConfig(Map<String, dynamic> body) => Command('PUT', '/admin/deadlines/config', body: body);

  // finance
  static Command reviewWithdrawal(String id, String action, {String? reference, String? note}) => Command(
    'POST',
    '/admin/finance/withdrawals/$id/review',
    body: {'action': action, 'reference': reference, 'note': note},
  );

  // generic configuration collections
  static Command create(String path, Object body) => Command('POST', path, body: body);
  static Command replace(String path, String id, Object body) => Command('PUT', '$path/$id', body: body);
  static Command remove(String path, String id) => Command('DELETE', '$path/$id');

  // settings, AI, notifications
  static Command saveSettings(String section, Map<String, dynamic> body) =>
      Command('PUT', '/admin/settings/$section', body: body);
  static Command saveAiConfig(Map<String, dynamic> body) => Command('PUT', '/admin/ai/config', body: body);
  static Command createCampaign(Map<String, dynamic> body) =>
      Command('POST', '/admin/notifications/campaigns', body: body);
  static Command campaignAction(String id, String action) =>
      Command('POST', '/admin/notifications/campaigns/$id/$action');
  static Command retryDelivery(String id) => Command('POST', '/admin/notifications/deliveries/$id/retry');
  static Command testMessage(String channel, String destination, String message) => Command(
    'POST',
    '/admin/notifications/test',
    body: {'channel': channel, 'destination': destination, 'message': message},
  );

  // security
  static Command createAdmin(Map<String, dynamic> body) => Command('POST', '/admin/users', body: body);
  static Command editAdmin(String id, Map<String, dynamic> body) => Command('PATCH', '/admin/users/$id', body: body);
  static Command adminStatus(String id, String status, String? reason) =>
      Command('POST', '/admin/users/$id/status', body: {'status': status, 'reason': reason});
  static Command endSession(String id) => Command('DELETE', '/admin/security/sessions/$id');
  static Command savePolicy(Map<String, dynamic> body) => Command('PUT', '/admin/security/policy', body: body);
  static Command toggleApiKey(String id, bool active) =>
      Command('PATCH', '/admin/api-keys/$id', query: {'active': active});
  static const createBackup = Command('POST', '/admin/backups');

  // support
  static Command replyTicket(String id, String body) =>
      Command('POST', '/admin/support/tickets/$id/replies', body: {'body': body});
  static Command updateTicket(String id, Map<String, dynamic> body) =>
      Command('PATCH', '/admin/support/tickets/$id', body: body);
  static Command openTicket(Map<String, dynamic> body) => Command('POST', '/support/tickets', body: body);

  // my account
  static Command updateProfile(Map<String, dynamic> body) => Command('PATCH', '/me/profile', body: body);
  static Command changePassword(String current, String next) =>
      Command('POST', '/auth/change-password', body: {'current_password': current, 'new_password': next});
  static Command setupTwoFactor(String method, String password) =>
      Command('POST', '/auth/2fa/setup', body: {'method': method, 'password': password});
  static Command confirmTwoFactor(String method, String code) =>
      Command('POST', '/auth/2fa/confirm/$method', body: {'code': code});
  static Command savePreferences(Map<String, bool> preferences) =>
      Command('PUT', '/notifications/preferences', body: {'preferences': preferences});
  static const markAllRead = Command('POST', '/notifications/read-all');
  static Command openNotification(String id) => Command('GET', '/notifications/$id');
  static Command endOwnSession(String id) => Command('DELETE', '/auth/sessions/$id');
}
