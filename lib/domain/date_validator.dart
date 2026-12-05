class DateValidator {
  const DateValidator._();

  static bool isValid(String value) {
    final normalized = value.trim();
    final pattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');
    final match = pattern.firstMatch(normalized);
    if (match == null) return false;

    final year = int.parse(match.group(1)!);
    final month = int.parse(match.group(2)!);
    final day = int.parse(match.group(3)!);
    if (month < 1 || month > 12 || day < 1) return false;

    const monthLengths = <int>[
      31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31,
    ];
    var length = monthLengths[month - 1];
    if (month == 2 && _isLeapYear(year)) length = 29;
    return day <= length;
  }

  static String normalizeOrThrow(String value) {
    final normalized = value.trim();
    if (!isValid(normalized)) {
      throw ArgumentError.value(value, 'date', 'Invalid calendar date');
    }
    return normalized;
  }

  static bool _isLeapYear(int year) =>
      year % 4 == 0 && (year % 100 != 0 || year % 400 == 0);
}
