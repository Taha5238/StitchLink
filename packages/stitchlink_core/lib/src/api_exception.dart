/// The single error type that leaves the data layer.
class ApiException implements Exception {
  const ApiException(this.message, {this.code = 'unknown', this.status, this.details});

  final String message;
  final String code;
  final int? status;
  final Object? details;

  bool get isNetwork => code == 'network';

  /// Field level or list details from the API, flattened for display.
  String get fullMessage {
    final extra = details;
    if (extra is List && extra.isNotEmpty) {
      final lines = extra.map((e) {
        if (e is Map) return '${e['field'] ?? ''}: ${e['message'] ?? ''}';
        return '$e';
      });
      return '$message\n${lines.join('\n')}';
    }
    return message;
  }

  @override
  String toString() => message;
}
