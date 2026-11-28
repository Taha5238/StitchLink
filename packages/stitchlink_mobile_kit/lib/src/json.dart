typedef JsonMap = Map<String, dynamic>;

/// Safe access to nested JSON: `order.text('workshop.name')`.
extension JsonPath on Map<String, dynamic> {
  Object? at(String path) {
    Object? value = this;
    for (final key in path.split('.')) {
      if (value is! Map) return null;
      value = value[key];
    }
    return value;
  }

  String text(String path, [String fallback = '—']) {
    final value = at(path);
    return value == null || '$value'.isEmpty ? fallback : '$value';
  }

  /// Numbers arrive either as JSON numbers or as decimal strings.
  num number(String path) => num.tryParse('${at(path)}') ?? 0;

  bool flag(String path) => at(path) == true;

  /// A nested object, empty when absent.
  JsonMap child(String path) => asMap(at(path));

  List<JsonMap> rows(String path) => asRows(at(path));

  List<String> strings(String path) => [for (final item in (at(path) as List? ?? const [])) '$item'];
}

JsonMap asMap(Object? value) => (value as Map? ?? const {}).cast<String, dynamic>();

List<JsonMap> asRows(Object? value) => [for (final item in (value as List? ?? const [])) asMap(item)];
