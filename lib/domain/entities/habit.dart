import '../date_validator.dart';

class Habit {
  Habit({
    this.id = 0,
    String name = '',
    String? text,
    this.orderIndex = 0,
    String createdDate = '',
    String? archivedDate,
  })  : name = (name.isNotEmpty ? name : (text ?? '')).trim(),
        createdDate =
            createdDate.isEmpty ? '' : DateValidator.normalizeOrThrow(createdDate),
        archivedDate = _normalizeOptionalDate(archivedDate) {
    if (this.name.isEmpty || this.name.length > 100) {
      throw ArgumentError.value(
        this.name,
        'name',
        'Habit text must contain 1 to 100 characters',
      );
    }
  }

  final int id;
  final String name;
  String get text => name;
  final int orderIndex;
  final String createdDate;
  final String? archivedDate;

  bool get isActive => archivedDate == null;

  bool isActiveOn(String date) {
    final normalized = DateValidator.normalizeOrThrow(date);
    if (normalized.compareTo(createdDate) < 0) return false;
    if (archivedDate != null && normalized.compareTo(archivedDate!) >= 0) {
      return false;
    }
    return true;
  }

  static String? _normalizeOptionalDate(String? value) =>
      value == null ? null : DateValidator.normalizeOrThrow(value);
}
