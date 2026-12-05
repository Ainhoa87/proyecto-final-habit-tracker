import 'package:flutter/material.dart';

import '../../domain/entities/daily_objective.dart';
import '../../domain/value_objects/date_only.dart';
import '../theme/app_theme.dart';
import '../viewmodels/tracker_view_model.dart';
import '../widgets/metric_card.dart';

class DailyView extends StatefulWidget {
  const DailyView({super.key, required this.viewModel});

  final TrackerViewModel viewModel;

  @override
  State<DailyView> createState() => _DailyViewState();
}

class _DailyViewState extends State<DailyView> {
  final TextEditingController _objectiveController = TextEditingController();

  @override
  void dispose() {
    _objectiveController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;
    final metrics = viewModel.dailyMetrics;
    return Stack(
      children: [
        ListView(
          padding: const EdgeInsets.fromLTRB(18, 20, 18, 30),
          children: [
            _dailyHeading(viewModel: viewModel, onPickDate: _pickDate),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: MetricCard(
                    key: const ValueKey('daily-habits-metric'),
                    label: 'Hábitos',
                    value: _formatRate(metrics.habitsCompletionRate),
                    icon: Icons.check_circle_outline_rounded,
                    accent: AppColors.green,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: MetricCard(
                    label: 'Objetivos',
                    value: metrics.objectivesCompletionRate == null
                        ? '—'
                        : _formatRate(metrics.objectivesCompletionRate!),
                    icon: Icons.flag_outlined,
                    accent: AppColors.fuchsia,
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: MetricCard(
                    label: 'Calificación',
                    value: _formatRate(metrics.dailyScore),
                    icon: Icons.bolt_rounded,
                    accent: AppColors.navy,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 25),
            SectionHeading(
              title: 'Hábitos de hoy',
              trailing: Text(
                '${viewModel.completedHabitCount}/${viewModel.totalHabitCount}',
                style: const TextStyle(
                  color: AppColors.muted,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: 10),
            if (viewModel.dailyHabits.isEmpty)
              const _EmptyCard(
                icon: Icons.spa_outlined,
                message: 'No hay hábitos activos para esta fecha.',
              )
            else
              ...viewModel.dailyHabits.map(
                (habit) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    color: viewModel.isHabitCompleted(habit.id)
                        ? AppColors.paleGreen
                        : Colors.white,
                    child: CheckboxListTile(
                      key: ValueKey('habit-checkbox-${habit.id}'),
                      value: viewModel.isHabitCompleted(habit.id),
                      onChanged: (value) =>
                          viewModel.toggleHabit(habit.id, value ?? false),
                      controlAffinity: ListTileControlAffinity.leading,
                      activeColor: AppColors.green,
                      title: Text(
                        habit.name,
                        style: const TextStyle(
                          color: AppColors.navy,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      secondary: const Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 14,
                        color: AppColors.muted,
                      ),
                      dense: false,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 17),
            SectionHeading(
              title: 'Objetivos del día',
              trailing: Text(
                '${viewModel.objectives.length} agregados',
                style: const TextStyle(
                  color: AppColors.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: [
                    TextField(
                      key: const ValueKey('objective-input'),
                      controller: _objectiveController,
                      maxLength: 100,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _addObjective(),
                      decoration: const InputDecoration(
                        labelText: 'Escribe un objetivo',
                        hintText: 'Ej. Preparar la presentación',
                        counterText: '',
                        prefixIcon: Icon(Icons.edit_note_rounded),
                      ),
                    ),
                    if (viewModel.objectiveError != null) ...[
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            viewModel.objectiveError!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        key: const ValueKey('add-objective'),
                        onPressed: _addObjective,
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('+ Agregar objetivo'),
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.fuchsia,
                          textStyle: const TextStyle(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (viewModel.objectives.isNotEmpty) ...[
              const SizedBox(height: 8),
              ...viewModel.objectives.map(_objectiveTile),
            ],
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: FilledButton.icon(
                    key: const ValueKey('save-track'),
                    onPressed: viewModel.isSaving ? null : _saveTrack,
                    icon: const Icon(Icons.save_outlined),
                    label: const Text('Guardar Track'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: OutlinedButton.icon(
                    key: const ValueKey('delete-track'),
                    onPressed: !viewModel.hasSavedTrack || viewModel.isSaving
                        ? null
                        : _deleteTrack,
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: const Text('Borrar Track'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Theme.of(context).colorScheme.error,
                      side: BorderSide(
                        color: Theme.of(context).colorScheme.error
                            .withValues(alpha: 0.35),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (viewModel.errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                viewModel.errorMessage!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
        if (viewModel.isLoading && viewModel.isInitialized)
          const Align(
            alignment: Alignment.topCenter,
            child: LinearProgressIndicator(minHeight: 2),
          ),
      ],
    );
  }

  Widget _objectiveTile(DailyObjective objective) => Card(
    key: ValueKey('objective-${objective.id}'),
    margin: const EdgeInsets.only(bottom: 7),
    child: CheckboxListTile(
      key: ValueKey('objective-checkbox-${objective.id}'),
      value: objective.isCompleted,
      onChanged: (value) =>
          widget.viewModel.toggleObjective(objective.id, value ?? false),
      controlAffinity: ListTileControlAffinity.leading,
      activeColor: AppColors.green,
      title: Text(objective.text),
      secondary: IconButton(
        tooltip: 'Quitar objetivo',
        onPressed: () => widget.viewModel.removeObjective(objective.id),
        icon: const Icon(Icons.close_rounded),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
    ),
  );

  Widget _dailyHeading({
    required TrackerViewModel viewModel,
    required VoidCallback onPickDate,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        'UN DÍA A LA VEZ',
        style: TextStyle(
          color: AppColors.fuchsia,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.2,
        ),
      ),
      const SizedBox(height: 6),
      Text(
        'Registro diario',
        style: Theme.of(context).textTheme.headlineSmall
            ?.copyWith(color: AppColors.navy, fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 11),
      Align(
        alignment: Alignment.centerLeft,
        child: OutlinedButton.icon(
          key: const ValueKey('date-selector'),
          onPressed: onPickDate,
          icon: const Icon(Icons.calendar_today_rounded, size: 18),
          label: Text(viewModel.selectedDate.value),
        ),
      ),
    ],
  );

  Future<void> _pickDate() async {
    final selected = widget.viewModel.selectedDate;
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime(selected.year, selected.month, selected.day),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100, 12, 31),
      helpText: 'Selecciona una fecha',
      cancelText: 'Cancelar',
      confirmText: 'Elegir',
    );
    if (date != null) {
      await widget.viewModel.selectDate(
        DateOnly(date.year, date.month, date.day),
      );
    }
  }

  void _addObjective() {
    if (widget.viewModel.addObjective(_objectiveController.text)) {
      _objectiveController.clear();
      FocusScope.of(context).unfocus();
    }
  }

  Future<void> _saveTrack() async {
    var result = await widget.viewModel.saveTrack();
    if (result == SaveTrackStatus.confirmationRequired && mounted) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          key: const ValueKey('overwrite-dialog'),
          icon: const Icon(
            Icons.warning_amber_rounded,
            color: AppColors.fuchsia,
          ),
          title: const Text('¿Sobrescribir este día?'),
          content: Text(widget.viewModel.overwriteImpactDescription),
          actions: [
            TextButton(
              key: const ValueKey('cancel-overwrite'),
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              key: const ValueKey('confirm-overwrite'),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Sobrescribir'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (confirmed == true) {
        result = await widget.viewModel.saveTrack(confirmOverwrite: true);
      } else {
        widget.viewModel.cancelOverwrite();
      }
    }

    if (!mounted) return;
    if (result == SaveTrackStatus.saved) {
      _showMessage('Track guardado.');
    } else if (result == SaveTrackStatus.failed) {
      _showMessage(widget.viewModel.errorMessage ?? 'No se pudo guardar.');
    }
  }

  Future<void> _deleteTrack() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const ValueKey('delete-dialog'),
        icon: const Icon(
          Icons.delete_outline_rounded,
          color: AppColors.fuchsia,
        ),
        title: const Text('¿Borrar este track?'),
        content: Text(widget.viewModel.deleteImpactDescription),
        actions: [
          TextButton(
            key: const ValueKey('cancel-delete'),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const ValueKey('confirm-delete'),
            style: FilledButton.styleFrom(backgroundColor: AppColors.fuchsia),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Borrar'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    final deleted = await widget.viewModel.deleteTrack(
      confirmed: confirmed == true,
    );
    if (!mounted) return;
    if (deleted) _showMessage('Track borrado.');
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _formatRate(double rate) => '${(rate * 100).round()}%';
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          Icon(icon, color: AppColors.muted),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: AppColors.muted),
            ),
          ),
        ],
      ),
    ),
  );
}
