class HabitLog {
  const HabitLog({
    this.id = 0,
    this.habitId = 0,
    this.isCompleted = false,
  });

  final int id;
  final int habitId;
  final bool isCompleted;
  bool get completed => isCompleted;
}
