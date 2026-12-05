import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../viewmodels/tracker_view_model.dart';

class HabitProgressList extends StatelessWidget {
  const HabitProgressList({super.key, required this.progress});

  final List<HabitMonthlyProgress> progress;

  @override
  Widget build(BuildContext context) {
    if (progress.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 18),
        child: Text(
          'Aún no hay hábitos para comparar este mes.',
          style: TextStyle(color: AppColors.muted),
        ),
      );
    }
    return Column(
      children: [
        for (final item in progress)
          Padding(
            padding: const EdgeInsets.only(top: 15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.habit.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.navy,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      '${(item.rate * 100).round()}%',
                      style: const TextStyle(
                        color: AppColors.navy,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: LinearProgressIndicator(
                    value: item.rate,
                    minHeight: 9,
                    backgroundColor: AppColors.palePink,
                    color: item.rate >= 1 ? AppColors.green : AppColors.fuchsia,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
