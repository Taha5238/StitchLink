/// Display formatting shared by all apps. Money arrives from the API as decimal strings.
abstract final class SlFormat {
  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec', //
  ];

  static String _grouped(String digits) =>
      digits.replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');

  /// `PKR 4,500` — decimals are shown only when they are not zero.
  static String money(Object? value, [String currency = 'PKR']) {
    if (value == null) return '—';
    final text = value.toString().trim();
    final negative = text.startsWith('-');
    final parts = text.replaceFirst('-', '').split('.');
    final fraction = parts.length > 1 ? parts[1].padRight(2, '0').substring(0, 2) : '00';
    final amount = '${_grouped(parts.first)}${fraction == '00' ? '' : '.$fraction'}';
    return '${negative ? '- ' : ''}$currency $amount';
  }

  static String number(Object? value) {
    if (value == null) return '—';
    final parts = value.toString().split('.');
    return [_grouped(parts.first), ...parts.skip(1)].join('.');
  }

  static DateTime? _parse(Object? value) => value == null ? null : DateTime.tryParse('$value')?.toLocal();

  /// `06 Nov 2026`
  static String date(Object? value) {
    final d = _parse(value);
    if (d == null) return '—';
    return '${d.day.toString().padLeft(2, '0')} ${_months[d.month - 1]} ${d.year}';
  }

  /// `06 Nov 2026, 10:24 AM`
  static String dateTime(Object? value) {
    final d = _parse(value);
    if (d == null) return '—';
    final hour = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final minute = d.minute.toString().padLeft(2, '0');
    return '${date(value)}, ${hour.toString().padLeft(2, '0')}:$minute ${d.hour < 12 ? 'AM' : 'PM'}';
  }

  /// `awaiting_acceptance` becomes `Awaiting Acceptance`.
  static String title(Object? value) {
    if (value == null || '$value'.isEmpty) return '—';
    return '$value'
        .split(RegExp(r'[_\s.]+'))
        .where((w) => w.isNotEmpty)
        .map((w) => w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }
}
