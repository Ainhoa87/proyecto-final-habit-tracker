import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/data/database_helper.dart';
import 'package:habit_tracker/data/repositories/sqlite_habit_repository.dart';
import 'package:habit_tracker/data/repositories/sqlite_track_repository.dart';
import 'package:habit_tracker/domain/services/action_guard_service.dart';
import 'package:habit_tracker/domain/value_objects/date_only.dart';
import 'package:habit_tracker/main.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late DatabaseHelper databaseHelper;
  late ActionGuardService actionGuard;
  late SqliteHabitRepository habits;
  late SqliteTrackRepository tracks;

  setUpAll(sqfliteFfiInit);

  setUp(() {
    databaseHelper = DatabaseHelper.inMemory(
      factory: databaseFactoryFfiNoIsolate,
      clock: () => DateTime(2025, 1, 15),
    );
    actionGuard = ActionGuardService();
    habits = SqliteHabitRepository(helper: databaseHelper, guard: actionGuard);
    tracks = SqliteTrackRepository(helper: databaseHelper, guard: actionGuard);
  });

  tearDown(() => databaseHelper.close());

  testWidgets(
    'marks habits, adds an objective, saves and shows updated metrics',
    (tester) async {
      await _pumpApp(tester, databaseHelper, actionGuard);

      expect(find.text('Registro diario'), findsOneWidget);
      expect(find.text('2025-01-15'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('add-objective')));
      await tester.pump();
      expect(
        find.text('Escribe un objetivo antes de agregarlo.'),
        findsOneWidget,
      );

      final activeHabits = await habits.listActiveFor(DateOnly(2025, 1, 15));
      for (final habit in activeHabits) {
        final checkbox = find.byKey(ValueKey('habit-checkbox-${habit.id}'));
        await tester.scrollUntilVisible(
          checkbox,
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(checkbox);
        await tester.pump();
      }

      final input = find.byKey(const ValueKey('objective-input'));
      await tester.scrollUntilVisible(
        input,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(input, 'Terminar la lectura');
      await tester.tap(find.byKey(const ValueKey('add-objective')));
      await tester.pump();
      expect(find.text('Terminar la lectura'), findsOneWidget);

      final objectiveCheckbox = find.byKey(
        const ValueKey('objective-checkbox-1'),
      );
      await tester.ensureVisible(objectiveCheckbox);
      await tester.tap(objectiveCheckbox);
      await tester.pump();

      final habitMetric = find.byKey(const ValueKey('daily-habits-metric'));
      await tester.ensureVisible(habitMetric);
      expect(
        find.descendant(of: habitMetric, matching: find.text('100%')),
        findsOneWidget,
      );

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('save-track')),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.byKey(const ValueKey('save-track')));
      await tester.pumpAndSettle();

      final saved = await tracks.getByDate(DateOnly(2025, 1, 15));
      expect(saved, isNotNull);
      expect(saved!.habitLogs, hasLength(7));
      expect(saved.habitLogs.every((log) => log.isCompleted), isTrue);
      expect(saved.objectives.single.text, 'Terminar la lectura');
      expect(saved.objectives.single.isCompleted, isTrue);

      await tester.tap(find.byKey(const ValueKey('nav-calendar')));
      await tester.pumpAndSettle();
      final completedDays = find.byKey(
        const ValueKey('monthly-completed-days'),
      );
      expect(
        find.descendant(of: completedDays, matching: find.text('1')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('calendar-day-2025-01-15')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('nav-analytics')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('daily-score-chart')), findsOneWidget);
      expect(find.text('Comparativa por hábito'), findsOneWidget);
    },
  );

  testWidgets('requires confirmation before overwriting and deleting a track', (
    tester,
  ) async {
    await _pumpApp(tester, databaseHelper, actionGuard);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('save-track')),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const ValueKey('save-track')));
    await tester.pumpAndSettle();
    expect(await tracks.getByDate(DateOnly(2025, 1, 15)), isNotNull);

    final firstHabit = (await habits.listOrdered()).first;
    final habitCheckbox = find.byKey(
      ValueKey('habit-checkbox-${firstHabit.id}'),
    );
    await tester.scrollUntilVisible(
      habitCheckbox,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(habitCheckbox);
    await tester.pump();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('save-track')),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const ValueKey('save-track')));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('¿Sobrescribir este día?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('confirm-overwrite')));
    await tester.pumpAndSettle();

    var saved = await tracks.getByDate(DateOnly(2025, 1, 15));
    expect(
      saved!.habitLogs
          .singleWhere((log) => log.habitId == firstHabit.id)
          .isCompleted,
      isTrue,
    );
    expect(
      actionGuard.auditLog.any(
        (entry) => entry.action == ActionGuardService.overwriteDailyTrack,
      ),
      isTrue,
    );

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('delete-track')),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const ValueKey('delete-track')));
    await tester.pumpAndSettle();
    expect(find.text('¿Borrar este track?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('confirm-delete')));
    await tester.pumpAndSettle();

    saved = await tracks.getByDate(DateOnly(2025, 1, 15));
    expect(saved, isNull);
    expect(
      actionGuard.auditLog.any(
        (entry) => entry.action == ActionGuardService.deleteDailyTrack,
      ),
      isTrue,
    );
  });
}

Future<void> _pumpApp(
  WidgetTester tester,
  DatabaseHelper databaseHelper,
  ActionGuardService actionGuard,
) async {
  tester.view.physicalSize = const Size(480, 1500);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MyApp(
      databaseHelper: databaseHelper,
      actionGuardService: actionGuard,
      clock: () => DateTime(2025, 1, 15),
    ),
  );
  await tester.pumpAndSettle();
}
