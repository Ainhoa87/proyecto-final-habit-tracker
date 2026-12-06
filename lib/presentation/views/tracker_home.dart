import 'dart:async';

import 'package:flutter/material.dart';

import '../../domain/value_objects/date_only.dart';
import '../theme/app_theme.dart';
import '../viewmodels/tracker_view_model.dart';
import 'analytics_view.dart';
import 'calendar_view.dart';
import 'daily_view.dart';
import 'habit_management_view.dart';

class TrackerHome extends StatefulWidget {
  const TrackerHome({super.key, required this.viewModel});

  final TrackerViewModel viewModel;

  @override
  State<TrackerHome> createState() => _TrackerHomeState();
}

class _TrackerHomeState extends State<TrackerHome> {
  int _selectedIndex = 0;

  static const _titles = ['Hoy', 'Calendario', 'Analítica'];

  @override
  void initState() {
    super.initState();
    unawaited(widget.viewModel.initialize());
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.viewModel,
    builder: (context, _) {
      final viewModel = widget.viewModel;
      return Scaffold(
        appBar: AppBar(
          actions: [
            IconButton(
              key: const ValueKey('manage-habits'),
              tooltip: 'Administrar hábitos',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => HabitManagementView(viewModel: viewModel),
                ),
              ),
              icon: const Icon(Icons.tune_rounded),
            ),
          ],
          title: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(Icons.bolt_rounded, size: 21),
              ),
              const SizedBox(width: 11),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('RITMO'),
                  Text(
                    _titles[_selectedIndex],
                    style: const TextStyle(
                      color: Color(0xFFD9E0EB),
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        body: viewModel.isLoading && !viewModel.isInitialized
            ? const Center(child: CircularProgressIndicator())
            : viewModel.errorMessage != null && !viewModel.isInitialized
            ? _LoadError(
                message: viewModel.errorMessage!,
                onRetry: viewModel.retry,
              )
            : IndexedStack(
                index: _selectedIndex,
                children: [
                  DailyView(viewModel: viewModel),
                  CalendarView(
                    viewModel: viewModel,
                    onOpenDate: (date) => _openDate(date),
                  ),
                  AnalyticsView(viewModel: viewModel),
                ],
              ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: (index) {
            setState(() => _selectedIndex = index);
          },
          destinations: const [
            NavigationDestination(
              key: ValueKey('nav-today'),
              icon: Icon(Icons.today_outlined),
              selectedIcon: Icon(Icons.today_rounded),
              label: 'Hoy',
            ),
            NavigationDestination(
              key: ValueKey('nav-calendar'),
              icon: Icon(Icons.calendar_month_outlined),
              selectedIcon: Icon(Icons.calendar_month_rounded),
              label: 'Calendario',
            ),
            NavigationDestination(
              key: ValueKey('nav-analytics'),
              icon: Icon(Icons.insights_outlined),
              selectedIcon: Icon(Icons.insights_rounded),
              label: 'Analítica',
            ),
          ],
        ),
      );
    },
  );

  Future<void> _openDate(DateOnly date) async {
    await widget.viewModel.selectDate(date);
    if (mounted) setState(() => _selectedIndex = 0);
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_rounded, size: 42, color: AppColors.muted),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Reintentar'),
          ),
        ],
      ),
    ),
  );
}
