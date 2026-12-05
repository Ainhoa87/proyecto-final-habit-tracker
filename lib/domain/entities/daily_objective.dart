class DailyObjective {
  DailyObjective({
    this.id = 0,
    required String text,
    this.isCompleted = false,
  }) : text = text.trim();

  final int id;
  final String text;
  final bool isCompleted;
  bool get completed => isCompleted;
  bool get isValid => text.trim().isNotEmpty && text.trim().length <= 100;

  static DailyObjective createValidated({
    int id = 0,
    required String text,
    bool isCompleted = false,
  }) {
    final normalized = text.trim();
    if (normalized.isEmpty || normalized.length > 100) {
      throw ArgumentError.value(
        text,
        'text',
        'Objective text must contain 1 to 100 characters',
      );
    }
    return DailyObjective(id: id, text: normalized, isCompleted: isCompleted);
  }
}
