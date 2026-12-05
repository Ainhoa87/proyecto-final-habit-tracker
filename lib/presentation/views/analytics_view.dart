import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../viewmodels/tracker_view_model.dart';
import '../widgets/habit_progress_list.dart';
import '../widgets/metric_card.dart';

class AnalyticsView extends StatelessWidget {
  const AnalyticsView({super.key, required this.viewModel});

  final TrackerViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final monthName = _monthName(viewModel.selectedMonth);
    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 30),
          children: [
            Text(
              'TUS TENDENCIAS',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: AppColors.fuchsia,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Analítica',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                color: AppColors.navy,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '$monthName ${viewModel.selectedYear}',
              style: const TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 17),
            Row(
              children: [
                Expanded(
                  child: MetricCard(
                    label: 'Promedio diario',
                    value: '${(viewModel.averageDailyScore * 100).round()}%',
                    icon: Icons.show_chart_rounded,
                    accent: AppColors.fuchsia,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: MetricCard(
                    label: 'Días completados',
                    value: '${viewModel.monthlySummary?.completedDays ?? 0}',
                    icon: Icons.local_fire_department_outlined,
                    accent: AppColors.green,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 17, 16, 13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeading(title: 'Evolución diaria'),
                    const SizedBox(height: 2),
                    const Text(
                      'Calificación del día a lo largo del mes',
                      style: TextStyle(color: AppColors.muted, fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    DailyScoreChart(
                      scores: viewModel.monthlyDailyScores,
                      monthLabel: '$monthName ${viewModel.selectedYear}',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(17),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeading(title: 'Comparativa por hábito'),
                    const SizedBox(height: 4),
                    const Text(
                      'Días completados sobre los días del mes',
                      style: TextStyle(color: AppColors.muted, fontSize: 12),
                    ),
                    HabitProgressList(progress: viewModel.habitProgress),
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

  String _monthName(int month) => const [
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
  ][month - 1];
}

class DailyScoreChart extends StatelessWidget {
  const DailyScoreChart({
    super.key,
    required this.scores,
    required this.monthLabel,
  });

  final List<double> scores;
  final String monthLabel;

  @override
  Widget build(BuildContext context) {
    final pointsDescription = scores
        .asMap()
        .entries
        .map((entry) => 'día ${entry.key + 1}: ${(entry.value * 100).round()}%')
        .join(', ');
    return Semantics(
      key: const ValueKey('daily-score-chart'),
      label: 'Evolución diaria de $monthLabel. $pointsDescription',
      child: SizedBox(
        height: 230,
        width: double.infinity,
        child: CustomPaint(
          painter: _DailyScoreChartPainter(scores: scores),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

class _DailyScoreChartPainter extends CustomPainter {
  const _DailyScoreChartPainter({required this.scores});

  final List<double> scores;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    const left = 34.0;
    const right = 8.0;
    const top = 12.0;
    const bottom = 28.0;
    final plotWidth = math.max(0.0, size.width - left - right);
    final plotHeight = math.max(0.0, size.height - top - bottom);
    final gridPaint = Paint()
      ..color = const Color(0xFFE9E6EC)
      ..strokeWidth = 1;

    for (var step = 0; step <= 2; step++) {
      final fraction = step / 2;
      final y = top + plotHeight * fraction;
      canvas.drawLine(
        Offset(left, y),
        Offset(size.width - right, y),
        gridPaint,
      );
      _drawLabel(
        canvas,
        '${100 - step * 50}',
        Offset(0, y - 7),
        const TextStyle(color: AppColors.muted, fontSize: 10),
      );
    }

    if (scores.isEmpty) return;
    final path = Path();
    final points = <Offset>[];
    for (var index = 0; index < scores.length; index++) {
      final x = scores.length == 1
          ? left + plotWidth / 2
          : left + plotWidth * index / (scores.length - 1);
      final normalizedScore = scores[index].clamp(0.0, 1.0);
      final y = top + plotHeight * (1 - normalizedScore);
      final point = Offset(x, y);
      points.add(point);
      if (index == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }

    if (points.length > 1) {
      final linePaint = Paint()
        ..color = AppColors.fuchsia
        ..strokeWidth = 2.7
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(path, linePaint);
    }

    final pointPaint = Paint()..color = AppColors.fuchsia;
    for (final point in points) {
      canvas.drawCircle(point, 3.2, pointPaint);
      canvas.drawCircle(point, 1.5, Paint()..color = Colors.white);
    }

    final labels = <(int, String)>[
      (0, '1'),
      if (scores.length > 2)
        ((scores.length - 1) ~/ 2, '${((scores.length - 1) ~/ 2) + 1}'),
      if (scores.length > 1) (scores.length - 1, '${scores.length}'),
    ];
    for (final label in labels) {
      final point = points[label.$1];
      _drawLabel(
        canvas,
        label.$2,
        Offset(point.dx - 5, size.height - bottom + 8),
        const TextStyle(color: AppColors.muted, fontSize: 10),
      );
    }
  }

  void _drawLabel(Canvas canvas, String text, Offset offset, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant _DailyScoreChartPainter oldDelegate) =>
      !identical(oldDelegate.scores, scores);
}
