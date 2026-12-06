import 'package:flutter/material.dart';

import '../../domain/entities/habit.dart';
import '../theme/app_theme.dart';
import '../viewmodels/tracker_view_model.dart';

class HabitManagementView extends StatefulWidget {
  const HabitManagementView({super.key, required this.viewModel});

  final TrackerViewModel viewModel;

  @override
  State<HabitManagementView> createState() => _HabitManagementViewState();
}

class _HabitManagementViewState extends State<HabitManagementView> {
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.viewModel,
    builder: (context, _) {
      final viewModel = widget.viewModel;
      final habits = viewModel.activeHabits;
      return Scaffold(
        appBar: AppBar(title: const Text('Administrar hábitos')),
        body: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Text(
              'Organiza tus hábitos recurrentes',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: AppColors.navy,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 5),
            const Text(
              'Puedes crear, editar, reordenar o archivar. El historial se conserva.',
              style: TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 14),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                key: const ValueKey('create-habit'),
                onPressed: viewModel.isSaving ? null : () => _editHabit(),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Crear hábito'),
              ),
            ),
            if (viewModel.habitError != null) ...[
              const SizedBox(height: 10),
              Text(
                viewModel.habitError!,
                key: const ValueKey('habit-management-error'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 12),
            if (habits.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(18),
                  child: Text('Aún no hay hábitos activos.'),
                ),
              )
            else
              ReorderableListView.builder(
                key: const ValueKey('habits-reorder-list'),
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                itemCount: habits.length,
                onReorder: _reorder,
                itemBuilder: (context, index) {
                  final habit = habits[index];
                  return Card(
                    key: ValueKey('managed-habit-${habit.id}'),
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text(
                        habit.name,
                        style: const TextStyle(
                          color: AppColors.navy,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text('Orden ${index + 1}'),
                      leading: const Icon(
                        Icons.repeat_rounded,
                        color: AppColors.green,
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            key: ValueKey('edit-habit-${habit.id}'),
                            tooltip: 'Editar ${habit.name}',
                            onPressed: viewModel.isSaving
                                ? null
                                : () => _editHabit(habit),
                            icon: const Icon(Icons.edit_outlined),
                          ),
                          IconButton(
                            key: ValueKey('archive-habit-${habit.id}'),
                            tooltip: 'Archivar ${habit.name}',
                            onPressed: viewModel.isSaving
                                ? null
                                : () => _archiveHabit(habit),
                            icon: const Icon(
                              Icons.archive_outlined,
                              color: AppColors.fuchsia,
                            ),
                          ),
                          ReorderableDragStartListener(
                            key: ValueKey('reorder-habit-${habit.id}'),
                            index: index,
                            child: const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 8),
                              child: Icon(Icons.drag_handle_rounded),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            if (viewModel.isSaving) ...[
              const SizedBox(height: 8),
              const LinearProgressIndicator(),
            ],
          ],
        ),
      );
    },
  );

  Future<void> _editHabit([Habit? habit]) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _HabitNameDialog(
        initialName: habit?.name ?? '',
        isEditing: habit != null,
      ),
    );
    if (!mounted || name == null) return;

    final saved = habit == null
        ? await widget.viewModel.createHabit(name)
        : await widget.viewModel.updateHabit(habit.id, name);
    if (!mounted) return;
    if (saved) {
      _showMessage(habit == null ? 'Hábito creado.' : 'Hábito actualizado.');
    }
  }

  Future<void> _reorder(int oldIndex, int newIndex) async {
    final habits = widget.viewModel.activeHabits.toList();
    if (newIndex > oldIndex) newIndex--;
    final habit = habits.removeAt(oldIndex);
    habits.insert(newIndex, habit);
    await widget.viewModel.reorderHabits(
      habits.map((item) => item.id).toList(growable: false),
    );
  }

  Future<void> _archiveHabit(Habit habit) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const ValueKey('archive-habit-dialog'),
        icon: const Icon(Icons.archive_outlined, color: AppColors.fuchsia),
        title: const Text('¿Archivar este hábito?'),
        content: Text(
          '“${habit.name}” dejará de aparecer en los registros nuevos. '
          'Se conservarán el hábito y sus registros históricos.',
        ),
        actions: [
          TextButton(
            key: const ValueKey('cancel-archive-habit'),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            key: const ValueKey('confirm-archive-habit'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Archivar'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (confirmed != true) {
      await widget.viewModel.archiveHabit(habit.id, confirmed: false);
      return;
    }

    final archived = await widget.viewModel.archiveHabit(
      habit.id,
      confirmed: true,
    );
    if (!mounted) return;
    if (archived) _showMessage('Hábito archivado; el historial se conservó.');
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

class _HabitNameDialog extends StatefulWidget {
  const _HabitNameDialog({required this.initialName, required this.isEditing});

  final String initialName;
  final bool isEditing;

  @override
  State<_HabitNameDialog> createState() => _HabitNameDialogState();
}

class _HabitNameDialogState extends State<_HabitNameDialog> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.isEditing ? 'Editar hábito' : 'Crear hábito'),
    content: TextField(
      key: const ValueKey('habit-name-input'),
      controller: _controller,
      autofocus: true,
      maxLength: 100,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => _save(),
      decoration: InputDecoration(
        labelText: 'Nombre del hábito',
        errorText: _error,
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        key: const ValueKey('save-habit-name'),
        onPressed: _save,
        child: const Text('Guardar'),
      ),
    ],
  );

  void _save() {
    final normalized = _controller.text.trim();
    if (normalized.isEmpty || normalized.length > 100) {
      setState(() {
        _error = normalized.isEmpty
            ? 'Escribe el nombre del hábito.'
            : 'El nombre no puede superar los 100 caracteres.';
      });
      return;
    }
    Navigator.of(context).pop(normalized);
  }
}
