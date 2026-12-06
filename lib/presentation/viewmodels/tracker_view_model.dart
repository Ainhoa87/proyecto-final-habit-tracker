import 'package:flutter/foundation.dart';

import '../../domain/entities/daily_objective.dart';
import '../../domain/entities/daily_track.dart';
import '../../domain/entities/habit.dart';
import '../../domain/entities/habit_log.dart';
import '../../domain/repositories/repository_contracts.dart';
import '../../domain/services/action_guard_service.dart';
import '../../domain/usecases/calculate_daily_metrics.dart';
import '../../domain/usecases/calculate_monthly_summary.dart';
import '../../domain/usecases/manage_habits.dart';
import '../../domain/value_objects/date_only.dart';

enum SaveTrackStatus { saved, confirmationRequired, failed }

class CalendarDayData {
  const CalendarDayData.empty()
    : date = null,
      score = 0,
      hasTrack = false,
      isSelected = false;

  const CalendarDayData({
    required this.date,
    required this.score,
    required this.hasTrack,
    required this.isSelected,
  });

  final DateOnly? date;
  final double score;
  final bool hasTrack;
  final bool isSelected;
}

class HabitMonthlyProgress {
  const HabitMonthlyProgress({required this.habit, required this.rate});

  final Habit habit;
  final double rate;
}

class TrackerViewModel extends ChangeNotifier {
  TrackerViewModel({
    required HabitRepository habitRepo,
    required DailyTrackRepository trackRepo,
    required ActionGuardService guardService,
    DateTime Function()? clock,
  }) : _habitRepository = habitRepo,
       _trackRepository = trackRepo,
       _actionGuardService = guardService,
       _clock = clock ?? DateTime.now {
    _habitManagement = ManageHabits(
      repository: habitRepo,
      actionGuard: guardService,
    );
    final today = _clock();
    _selectedDate = DateOnly(today.year, today.month, today.day);
    _selectedYear = today.year;
    _selectedMonth = today.month;
  }

  final HabitRepository _habitRepository;
  final DailyTrackRepository _trackRepository;
  final ActionGuardService _actionGuardService;
  final DateTime Function() _clock;
  late final ManageHabits _habitManagement;
  final CalculateDailyMetrics _dailyMetrics = CalculateDailyMetrics();
  final CalculateMonthlySummary _monthlySummaryUseCase =
      CalculateMonthlySummary();

  late DateOnly _selectedDate;
  late int _selectedYear;
  late int _selectedMonth;
  bool _isInitialized = false;
  bool _isLoading = false;
  bool _isSaving = false;
  String? _errorMessage;
  String? _objectiveError;
  String? _habitError;
  List<Habit> _dailyHabits = const [];
  Map<int, bool> _habitCompletion = const {};
  List<DailyObjective> _objectives = const [];
  DailyTrackSnapshot? _savedTrack;
  MonthlySummary? _monthlySummary;
  List<Habit> _allHabits = const [];
  Map<String, DailyTrackSnapshot> _monthTracksByDate = const {};
  Map<String, double> _monthScoresByDate = const {};

  bool get isInitialized => _isInitialized;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get errorMessage => _errorMessage;
  String? get objectiveError => _objectiveError;
  String? get habitError => _habitError;
  DateOnly get selectedDate => _selectedDate;
  int get selectedYear => _selectedYear;
  int get selectedMonth => _selectedMonth;
  List<Habit> get dailyHabits => List.unmodifiable(_dailyHabits);
  List<Habit> get activeHabits => List.unmodifiable(
    _allHabits.where((habit) => habit.archivedDate == null),
  );
  List<DailyObjective> get objectives => List.unmodifiable(_objectives);
  int get completedHabitCount =>
      _dailyHabits.where((habit) => isHabitCompleted(habit.id)).length;
  int get totalHabitCount => _dailyHabits.length;
  MonthlySummary? get monthlySummary => _monthlySummary;
  bool get hasSavedTrack => _savedTrack != null;

  DailyMetrics get dailyMetrics => _dailyMetrics.calculate(
    habits: _dailyHabits,
    habitLogs: [
      for (final habit in _dailyHabits)
        HabitLog(
          habitId: habit.id,
          isCompleted: _habitCompletion[habit.id] ?? false,
        ),
    ],
    objectives: _objectives,
  );

  int get numberOfCalendarDays =>
      _monthlySummary?.validDays ??
      _monthlySummaryUseCase.daysInMonth(_selectedYear, _selectedMonth);

  String get deleteImpactDescription {
    final track = _savedTrack;
    if (track == null) return 'No hay un track guardado para eliminar.';
    return 'Se eliminará el registro del ${track.date.value}, '
        '${track.habitLogs.length} estados de hábitos y '
        '${track.objectives.length} objetivos asociados.';
  }

  String get overwriteImpactDescription {
    final track = _savedTrack;
    if (track == null) return 'Se guardará el registro del día seleccionado.';
    return 'Se reemplazarán el track del ${track.date.value}, '
        '${track.habitLogs.length} estados de hábitos y '
        '${track.objectives.length} objetivos por los datos actuales.';
  }

  bool isHabitCompleted(int habitId) => _habitCompletion[habitId] ?? false;

  List<HabitMonthlyProgress> get habitProgress {
    final percentages =
        _monthlySummary?.habitPercentages ?? const <int, double>{};
    return [
      for (final habit in _allHabits)
        if (percentages.containsKey(habit.id))
          HabitMonthlyProgress(habit: habit, rate: percentages[habit.id]!),
    ];
  }

  List<double> get monthlyDailyScores => [
    for (var day = 1; day <= numberOfCalendarDays; day++)
      _monthScoresByDate[_dateForDay(day).value] ?? 0,
  ];

  double get averageDailyScore {
    final scores = monthlyDailyScores;
    if (scores.isEmpty) return 0;
    return scores.reduce((a, b) => a + b) / scores.length;
  }

  List<CalendarDayData> get calendarDays {
    final offset = DateTime(_selectedYear, _selectedMonth, 1).weekday - 1;
    final days = <CalendarDayData>[
      for (var i = 0; i < offset; i++) const CalendarDayData.empty(),
    ];
    for (var day = 1; day <= numberOfCalendarDays; day++) {
      final date = _dateForDay(day);
      days.add(
        CalendarDayData(
          date: date,
          score: _monthScoresByDate[date.value] ?? 0,
          hasTrack: _monthTracksByDate.containsKey(date.value),
          isSelected: date == _selectedDate,
        ),
      );
    }
    return days;
  }

  Future<void> initialize() async {
    if (_isInitialized || _isLoading) return;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _loadDailyTrack();
      await _loadMonth();
      _isInitialized = true;
    } catch (_) {
      _errorMessage = 'No se pudieron cargar los datos. Inténtalo de nuevo.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> retry() async {
    _isInitialized = false;
    await initialize();
  }

  Future<void> selectDate(DateOnly date) async {
    if (_isSaving) return;
    _selectedDate = date;
    final monthChanged =
        _selectedYear != date.year || _selectedMonth != date.month;
    _selectedYear = date.year;
    _selectedMonth = date.month;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _loadDailyTrack();
      if (monthChanged) await _loadMonth();
    } catch (_) {
      _errorMessage = 'No se pudieron cargar los datos de esa fecha.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> selectMonth(int year, int month) async {
    if (_isSaving) return;
    _monthlySummaryUseCase.daysInMonth(year, month);
    _selectedYear = year;
    _selectedMonth = month;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _loadMonth();
    } catch (_) {
      _errorMessage = 'No se pudieron cargar las métricas del mes.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void toggleHabit(int habitId, bool completed) {
    _habitCompletion = {..._habitCompletion, habitId: completed};
    notifyListeners();
  }

  bool addObjective(String text) {
    final normalized = text.trim();
    if (normalized.isEmpty || normalized.length > 100) {
      _objectiveError = normalized.isEmpty
          ? 'Escribe un objetivo antes de agregarlo.'
          : 'El objetivo no puede superar los 100 caracteres.';
      notifyListeners();
      return false;
    }
    final nextId = _objectives.isEmpty
        ? 1
        : _objectives.map((item) => item.id).reduce((a, b) => a > b ? a : b) +
              1;
    _objectives = [
      ..._objectives,
      DailyObjective.createValidated(id: nextId, text: normalized),
    ];
    _objectiveError = null;
    notifyListeners();
    return true;
  }

  void toggleObjective(int objectiveId, bool completed) {
    _objectives = [
      for (final objective in _objectives)
        if (objective.id == objectiveId)
          DailyObjective.createValidated(
            id: objective.id,
            text: objective.text,
            isCompleted: completed,
          )
        else
          objective,
    ];
    notifyListeners();
  }

  void removeObjective(int objectiveId) {
    _objectives = _objectives
        .where((objective) => objective.id != objectiveId)
        .toList(growable: false);
    notifyListeners();
  }

  Future<bool> createHabit(String name) async {
    final normalized = name.trim();
    if (!_isValidHabitName(normalized)) return false;
    if (_isSaving) return false;

    _isSaving = true;
    _habitError = null;
    notifyListeners();
    try {
      final orderIndex = activeHabits.fold<int>(
        0,
        (next, habit) => habit.orderIndex >= next ? habit.orderIndex + 1 : next,
      );
      final now = _clock();
      await _habitManagement.create(
        name: normalized,
        createdDate: DateOnly(now.year, now.month, now.day),
        orderIndex: orderIndex,
      );
      await _reloadAfterHabitChange();
      return true;
    } catch (_) {
      _habitError = 'No se pudo crear el hábito. Inténtalo de nuevo.';
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> updateHabit(int habitId, String name) async {
    final normalized = name.trim();
    if (!_isValidHabitName(normalized)) return false;
    if (_isSaving) return false;
    final habit = _habitById(habitId);
    if (habit == null || habit.archivedDate != null) return false;

    _isSaving = true;
    _habitError = null;
    notifyListeners();
    try {
      await _habitManagement.rename(habit, normalized);
      await _reloadAfterHabitChange();
      return true;
    } catch (_) {
      _habitError = 'No se pudo actualizar el hábito. Inténtalo de nuevo.';
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> reorderHabits(List<int> orderedHabitIds) async {
    if (_isSaving) return false;
    _isSaving = true;
    _habitError = null;
    notifyListeners();
    try {
      await _habitManagement.reorder(orderedHabitIds);
      await _reloadAfterHabitChange();
      return true;
    } catch (_) {
      _habitError = 'No se pudo cambiar el orden de los hábitos.';
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> archiveHabit(int habitId, {required bool confirmed}) async {
    if (_isSaving) return false;
    final habit = _habitById(habitId);
    if (habit == null || habit.archivedDate != null) return false;

    if (!confirmed) {
      await _habitManagement.archive(
        habitId: habitId,
        archivedDate: _today,
        confirmed: false,
      );
      return false;
    }

    _isSaving = true;
    _habitError = null;
    notifyListeners();
    try {
      await _habitManagement.archive(
        habitId: habitId,
        archivedDate: _today,
        confirmed: true,
      );
      await _reloadAfterHabitChange();
      return true;
    } catch (_) {
      _habitError = 'No se pudo archivar el hábito. Inténtalo de nuevo.';
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<SaveTrackStatus> saveTrack({bool confirmOverwrite = false}) async {
    if (_isSaving) return SaveTrackStatus.failed;
    _isSaving = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final snapshot = _buildSnapshot();
      final UpsertResult result;
      if (confirmOverwrite) {
        final authorization = _actionGuardService.evaluate(
          action: ActionGuardService.overwriteDailyTrack,
          confirmed: true,
          impact: ActionGuardImpact.dailyTrackAndRelatedRecordsReplaced,
        );
        result = await _trackRepository.upsertByDate(
          snapshot,
          existingDatePolicy: ExistingDatePolicy.replaceConfirmed,
          authorization: authorization,
        );
      } else {
        result = await _trackRepository.upsertByDate(
          snapshot,
          existingDatePolicy: ExistingDatePolicy.preserveExisting,
        );
      }
      if (result.status == UpsertStatus.dateAlreadyExists) {
        return SaveTrackStatus.confirmationRequired;
      }
      await _reloadAfterTrackChange();
      return SaveTrackStatus.saved;
    } catch (_) {
      _errorMessage = 'No se pudo guardar el track. Inténtalo de nuevo.';
      return SaveTrackStatus.failed;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  void cancelOverwrite() {
    _actionGuardService.evaluate(
      action: ActionGuardService.overwriteDailyTrack,
      confirmed: false,
      impact: ActionGuardImpact.dailyTrackAndRelatedRecordsReplaced,
    );
  }

  Future<bool> deleteTrack({required bool confirmed}) async {
    if (_savedTrack == null || _isSaving) return false;
    final authorization = _actionGuardService.evaluate(
      action: ActionGuardService.deleteDailyTrack,
      confirmed: confirmed,
      impact: ActionGuardImpact.dailyTrackAndRelatedRecordsDeleted,
    );
    if (!authorization.authorized) return false;

    _isSaving = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _trackRepository.deleteByDate(
        _selectedDate,
        authorization: authorization,
      );
      await _reloadAfterTrackChange();
      return true;
    } catch (_) {
      _errorMessage = 'No se pudo borrar el track. Inténtalo de nuevo.';
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<void> _loadDailyTrack() async {
    final habits = await _habitRepository.listActiveFor(_selectedDate);
    final saved = await _trackRepository.getByDate(_selectedDate);
    final completedIds = {
      for (final log in saved?.habitLogs ?? const <HabitLog>[])
        if (log.isCompleted) log.habitId,
    };
    _dailyHabits = habits;
    _habitCompletion = {
      for (final habit in habits) habit.id: completedIds.contains(habit.id),
    };
    _objectives = List.unmodifiable(saved?.objectives ?? const []);
    _savedTrack = saved;
    _objectiveError = null;
  }

  Future<void> _loadMonth() async {
    final firstDay = DateOnly(_selectedYear, _selectedMonth, 1);
    final lastDay = DateOnly(
      _selectedYear,
      _selectedMonth,
      _monthlySummaryUseCase.daysInMonth(_selectedYear, _selectedMonth),
    );
    final habits = await _habitRepository.listOrdered();
    final summaries = await _trackRepository.getBetween(firstDay, lastDay);
    final snapshots = await Future.wait(
      summaries.map((summary) => _trackRepository.getByDate(summary.date)),
    );
    final byDate = <String, DailyTrackSnapshot>{};
    for (final snapshot in snapshots.whereType<DailyTrackSnapshot>()) {
      byDate[snapshot.date.value] = snapshot;
    }
    final tracks = byDate.values.map((snapshot) => snapshot.track).toList();
    final monthlySummary = _monthlySummaryUseCase.calculate(
      year: _selectedYear,
      month: _selectedMonth,
      habits: habits,
      tracks: tracks,
    );
    final scores = <String, double>{};
    for (var day = 1; day <= monthlySummary.validDays; day++) {
      final date = DateOnly(_selectedYear, _selectedMonth, day);
      final dailyHabits = await _habitRepository.listActiveFor(date);
      final snapshot = byDate[date.value];
      scores[date.value] = _dailyMetrics
          .calculate(
            habits: dailyHabits,
            habitLogs: snapshot?.habitLogs ?? const [],
            objectives: snapshot?.objectives ?? const [],
          )
          .dailyScore;
    }
    _allHabits = habits;
    _monthTracksByDate = byDate;
    _monthScoresByDate = scores;
    _monthlySummary = monthlySummary;
  }

  DailyTrackSnapshot _buildSnapshot() => DailyTrackSnapshot(
    track: DailyTrack(
      date: _selectedDate.value,
      habitLogs: [
        for (final habit in _dailyHabits)
          HabitLog(
            habitId: habit.id,
            isCompleted: _habitCompletion[habit.id] ?? false,
          ),
      ],
      objectives: _objectives,
    ),
  );

  Future<void> _reloadAfterTrackChange() async {
    await _loadDailyTrack();
    await _loadMonth();
  }

  bool _isValidHabitName(String name) {
    if (name.isNotEmpty && name.length <= 100) {
      _habitError = null;
      return true;
    }
    _habitError = name.isEmpty
        ? 'Escribe el nombre del hábito.'
        : 'El nombre no puede superar los 100 caracteres.';
    notifyListeners();
    return false;
  }

  Habit? _habitById(int id) {
    for (final habit in _allHabits) {
      if (habit.id == id) return habit;
    }
    return null;
  }

  DateOnly get _today {
    final now = _clock();
    return DateOnly(now.year, now.month, now.day);
  }

  Future<void> _reloadAfterHabitChange() async {
    await _loadDailyTrack();
    await _loadMonth();
  }

  DateOnly _dateForDay(int day) => DateOnly(_selectedYear, _selectedMonth, day);
}
