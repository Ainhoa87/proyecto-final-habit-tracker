import '../date_validator.dart';

/// A validated calendar date normalized to `YYYY-MM-DD`.
final class DateOnly implements Comparable<DateOnly> {
  factory DateOnly(int year, int month, int day) {
    final candidate =
        '${year.toString().padLeft(4, '0')}-'
        '${month.toString().padLeft(2, '0')}-'
        '${day.toString().padLeft(2, '0')}';
    return DateOnly.parse(candidate);
  }

  factory DateOnly.parse(String value) {
    final normalized = DateValidator.normalizeOrThrow(value);
    final year = int.parse(normalized.substring(0, 4));
    if (year < 1) {
      throw ArgumentError.value(value, 'date', 'Year must be positive');
    }
    return DateOnly._(normalized);
  }

  const DateOnly._(this.value);

  final String value;

  int get year => int.parse(value.substring(0, 4));
  int get month => int.parse(value.substring(5, 7));
  int get day => int.parse(value.substring(8, 10));

  @override
  int compareTo(DateOnly other) => value.compareTo(other.value);

  @override
  bool operator ==(Object other) => other is DateOnly && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => value;
}
