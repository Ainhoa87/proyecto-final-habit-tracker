import 'package:flutter/material.dart';

import '../../domain/value_objects/date_only.dart';
import '../theme/app_theme.dart';
import '../viewmodels/tracker_view_model.dart';
import '../widgets/habit_progress_list.dart';
import '../widgets/metric_card.dart';

class CalendarView extends StatelessWidget {
  const CalendarView({
    super.key,
    required this.viewModel,
    required this.onOpenDate,
  });

  final TrackerViewModel viewModel;
  final ValueChanged<DateOnly> onOpenDate;

  static const _months = [
    'Enero',
    'Febrero',
    'Marzo',
    'Abril',
    'Mayo',
    'Junio',
    'Julio',
    'Agosto',
    'Septiembre',
    'Octubre',
    'Noviembre',
    'Diciembre',
  ];

  @override
  Widget build(BuildContext context) {
    final summary = viewModel.monthlySummary;
    final habitProgress = viewModel.habitProgress;
    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 30),
          children: [
            Text(
              'TU PROGRESO',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: AppColors.fuchsia,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Matriz mensual',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: AppColors.navy,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 14),
            _MonthSelector(
              year: viewModel.selectedYear,
              month: viewModel.selectedMonth,
              onMonthChanged: (month) =>
                  viewModel.selectMonth(viewModel.selectedYear, month),
              onYearChanged: (year) =>
                  viewModel.selectMonth(year, viewModel.selectedMonth),
            ),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 15, 12, 12),
                child: Column(
                  children: [
                    const Row(
                      children: [
                        _WeekdayLabel('L'),
                        _WeekdayLabel('M'),
                        _WeekdayLabel('X'),
                        _WeekdayLabel('J'),
                        _WeekdayLabel('V'),
                        _WeekdayLabel('S'),
                        _WeekdayLabel('D'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    GridView.count(
                      key: const ValueKey('monthly-calendar-grid'),
                      crossAxisCount: 7,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 4,
                      crossAxisSpacing: 4,
                      childAspectRatio: 0.94,
                      children: [
                        for (final day in viewModel.calendarDays)
                          _CalendarDayTile(
                            data: day,
                            onTap: day.date == null
                                ? null
                                : () => onOpenDate(day.date!),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    const _CalendarLegend(),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: MetricCard(
                    key: const ValueKey('monthly-best-habit'),
                    label: 'Mejor Hábito',
                    value: summary?.bestHabit?.name ?? '—',
                    icon: Icons.emoji_events_outlined,
                    accent: AppColors.green,
                    helper: summary == null || summary.bestHabit == null
                        ? 'Sin hábitos activos'
                        : '${((summary.habitPercentages[summary.bestHabit!.id] ?? 0) * 100).round()}% del mes',
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: MetricCard(
                    key: const ValueKey('monthly-worst-habit'),
                    label: 'Peor Hábito',
                    value: summary?.worstHabit?.name ?? '—',
                    icon: Icons.trending_down_rounded,
                    accent: AppColors.fuchsia,
                    helper: summary == null || summary.worstHabit == null
                        ? 'Sin hábitos activos'
                        : '${((summary.habitPercentages[summary.worstHabit!.id] ?? 0) * 100).round()}% del mes',
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: MetricCard(
                    key: const ValueKey('monthly-completed-days'),
                    label: 'Días Completados',
                    value: '${summary?.completedDays ?? 0}',
                    icon: Icons.local_fire_department_outlined,
                    accent: AppColors.navy,
                    helper: 'este mes',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 19),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(17),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeading(title: 'Avance por hábito'),
                    HabitProgressList(progress: habitProgress),
                  ],
                ),
              ),
            ),
            if (viewModel.errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                viewModel.errorMessage!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
        if (viewModel.isLoading)
          const Align(
            alignment: Alignment.topCenter,
            child: LinearProgressIndicator(minHeight: 2),
          ),
      ],
    );
  }
}

class _MonthSelector extends StatelessWidget {
  const _MonthSelector({
    required this.year,
    required this.month,
    required this.onMonthChanged,
    required this.onYearChanged,
  });

  final int year;
  final int month;
  final ValueChanged<int> onMonthChanged;
  final ValueChanged<int> onYearChanged;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        flex: 3,
        child: _SelectorCard(
          child: DropdownButton<int>(
            key: const ValueKey('month-selector'),
            value: month,
            isExpanded: true,
            underline: const SizedBox.shrink(),
            items: [
              for (var value = 1; value <= CalendarView._months.length; value++)
                DropdownMenuItem(
                  value: value,
                  child: Text(CalendarView._months[value - 1]),
                ),
            ],
            onChanged: (value) {
              if (value != null) onMonthChanged(value);
            },
          ),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        flex: 2,
        child: _SelectorCard(
          child: DropdownButton<int>(
            key: const ValueKey('year-selector'),
            value: year,
            isExpanded: true,
            underline: const SizedBox.shrink(),
            items: [
              for (var value = year - 5; value <= year + 5; value++)
                DropdownMenuItem(value: value, child: Text('$value')),
            ],
            onChanged: (value) {
              if (value != null) onYearChanged(value);
            },
          ),
        ),
      ),
    ],
  );
}

class _SelectorCard extends StatelessWidget {
  const _SelectorCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: child,
    ),
  );
}

class _WeekdayLabel extends StatelessWidget {
  const _WeekdayLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Center(
      child: Text(
        text,
        style: const TextStyle(
          color: AppColors.muted,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
  );
}

class _CalendarDayTile extends StatelessWidget {
  const _CalendarDayTile({required this.data, required this.onTap});

  final CalendarDayData data;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final date = data.date;
    if (date == null) return const SizedBox.shrink();
    final color = _colorForScore(data.score);
    return Semantics(
      button: true,
      label: '${date.value}, ${(data.score * 100).round()}% de cumplimiento',
      child: Tooltip(
        message: '${date.value} · ${(data.score * 100).round()}%',
        child: Material(
          color: color,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
            side: BorderSide(
              color: data.isSelected ? AppColors.navy : Colors.transparent,
              width: data.isSelected ? 2 : 0,
            ),
          ),
          child: InkWell(
            key: ValueKey('calendar-day-${date.value}'),
            onTap: onTap,
            borderRadius: BorderRadius.circular(11),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Text(
                  '${date.day}',
                  style: TextStyle(
                    color: data.score >= 0.75
                        ? AppColors.navy
                        : AppColors.navySoft,
                    fontSize: 12,
                    fontWeight: data.isSelected
                        ? FontWeight.w800
                        : FontWeight.w600,
                  ),
                ),
                if (data.hasTrack)
                  Positioned(
                    bottom: 4,
                    child: Container(
                      width: 4,
                      height: 4,
                      decoration: const BoxDecoration(
                        color: AppColors.fuchsia,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Color _colorForScore(double score) {
    if (score >= 0.8) return AppColors.paleGreen;
    if (score >= 0.4) return const Color(0xFFFFDCE9);
    if (score > 0) return const Color(0xFFFFF0F5);
    return const Color(0xFFF1EFF3);
  }
}

class _CalendarLegend extends StatelessWidget {
  const _CalendarLegend();

  @override
  Widget build(BuildContext context) => const Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      _LegendItem(color: Color(0xFFF1EFF3), label: 'Sin avance'),
      SizedBox(width: 12),
      _LegendItem(color: Color(0xFFFFDCE9), label: 'En progreso'),
      SizedBox(width: 12),
      _LegendItem(color: AppColors.paleGreen, label: 'Alto'),
    ],
  );
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 5),
      Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 10)),
    ],
  );
}
