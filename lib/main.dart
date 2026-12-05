import 'dart:async';

import 'package:flutter/material.dart';

import 'data/database_helper.dart';
import 'data/repositories/sqlite_habit_repository.dart';
import 'data/repositories/sqlite_track_repository.dart';
import 'domain/repositories/repository_contracts.dart';
import 'domain/services/action_guard_service.dart';
import 'presentation/theme/app_theme.dart';
import 'presentation/viewmodels/tracker_view_model.dart';
import 'presentation/views/tracker_home.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({
    super.key,
    this.databaseHelper,
    this.habitRepository,
    this.trackRepository,
    this.actionGuardService,
    this.clock,
  });

  final DatabaseHelper? databaseHelper;
  final HabitRepository? habitRepository;
  final DailyTrackRepository? trackRepository;
  final ActionGuardService? actionGuardService;
  final DateTime Function()? clock;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late final DatabaseHelper _databaseHelper;
  late final bool _ownsDatabaseHelper;
  late final TrackerViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    final guard = widget.actionGuardService ?? ActionGuardService();
    _ownsDatabaseHelper = widget.databaseHelper == null;
    _databaseHelper = widget.databaseHelper ?? DatabaseHelper();
    final habits =
        widget.habitRepository ??
        SqliteHabitRepository(helper: _databaseHelper, guard: guard);
    final tracks =
        widget.trackRepository ??
        SqliteTrackRepository(helper: _databaseHelper, guard: guard);
    _viewModel = TrackerViewModel(
      habitRepo: habits,
      trackRepo: tracks,
      guardService: guard,
      clock: widget.clock,
    );
  }

  @override
  void dispose() {
    _viewModel.dispose();
    if (_ownsDatabaseHelper) unawaited(_databaseHelper.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Ritmo · Hábitos',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    home: TrackerHome(viewModel: _viewModel),
  );
}
