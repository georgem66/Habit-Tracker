import 'package:flutter/material.dart';
import 'package:habit_tracker/exceptions/habit_limit_exception.dart';
import 'package:habit_tracker/models/habit.dart';
import 'package:habit_tracker/services/habit_service.dart';
import 'package:habit_tracker/utils/validators.dart';

/// Creates a new habit, or edits an existing one when [habit] is provided.
class HabitCreationScreen extends StatefulWidget {
  final int maxHabits;
  final Habit? habit;
  final HabitService? habitService;

  const HabitCreationScreen({
    super.key,
    required this.maxHabits,
    this.habit,
    this.habitService,
  });

  bool get isEditing => habit != null;

  @override
  State<HabitCreationScreen> createState() => _HabitCreationScreenState();
}

class _HabitCreationScreenState extends State<HabitCreationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  late final HabitService _habitService = widget.habitService ?? HabitService();
  bool _isLoading = false;
  String _errorMessage = '';

  static const List<_HabitIdea> _ideas = [
    _HabitIdea(
      title: 'Read 20 pages',
      description: 'Daily reading to expand knowledge',
      icon: Icons.book,
    ),
    _HabitIdea(
      title: 'Drink 8 glasses of water',
      description: 'Stay hydrated throughout the day',
      icon: Icons.water_drop,
    ),
    _HabitIdea(
      title: 'Exercise for 30 minutes',
      description: 'Stay active and healthy',
      icon: Icons.fitness_center,
    ),
    _HabitIdea(
      title: 'Journal for 5 minutes',
      description: 'Reflect on daily experiences',
      icon: Icons.edit_note,
    ),
  ];

  bool get _isEditing => widget.isEditing;

  @override
  void initState() {
    super.initState();
    final habit = widget.habit;
    if (habit != null) {
      _titleController.text = habit.title;
      _descriptionController.text = habit.description;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _showError(String message) {
    if (!mounted) {
      return;
    }
    setState(() {
      _errorMessage = message;
      _isLoading = false;
    });
  }

  Future<void> _saveHabit() async {
    if (_isLoading || !_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    final title = _titleController.text.trim();
    final description = _descriptionController.text.trim();

    try {
      final existing = widget.habit;
      if (existing != null) {
        await _habitService.updateHabit(
          existing.copyWith(title: title, description: description),
        );
      } else {
        await _habitService.createHabit(title, description);
      }
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(true);
    } on HabitLimitException catch (e) {
      _showError(e.message);
    } catch (_) {
      _showError(
        _isEditing
            ? 'Could not update the habit. Please try again.'
            : 'Could not create the habit. Please try again.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Habit' : 'Create New Habit'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: colorScheme.onPrimaryContainer,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _isEditing
                              ? 'Update the title or description. Your '
                                    'completion history and streak stay the '
                                    'same.'
                              : 'You can track up to ${widget.maxHabits} '
                                    'habits on your current plan.',
                          style: TextStyle(
                            color: colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                TextFormField(
                  controller: _titleController,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Habit Title',
                    hintText: 'e.g., Meditate 10 mins',
                    prefixIcon: Icon(Icons.title),
                  ),
                  validator: validateHabitTitle,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _descriptionController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Description (Optional)',
                    hintText: 'e.g., Use a meditation app for guidance',
                    prefixIcon: Icon(Icons.description),
                    alignLabelWithHint: true,
                  ),
                ),
                if (_errorMessage.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Text(
                      _errorMessage,
                      style: TextStyle(color: colorScheme.error),
                      textAlign: TextAlign.center,
                    ),
                  ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: _isLoading ? null : _saveHabit,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    backgroundColor: colorScheme.primary,
                    foregroundColor: colorScheme.onPrimary,
                  ),
                  child: _isLoading
                      ? SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: colorScheme.onPrimary,
                          ),
                        )
                      : Text(_isEditing ? 'Save Changes' : 'Create Habit'),
                ),
                if (!_isEditing) ...[
                  const SizedBox(height: 32),
                  Text(
                    'Need ideas? Tap one to fill the form:',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ..._ideas.map(
                    (idea) => ListTile(
                      leading: Icon(idea.icon),
                      title: Text(idea.title),
                      subtitle: Text(idea.description),
                      onTap: () {
                        setState(() {
                          _titleController.text = idea.title;
                          _descriptionController.text = idea.description;
                        });
                      },
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HabitIdea {
  final String title;
  final String description;
  final IconData icon;

  const _HabitIdea({
    required this.title,
    required this.description,
    required this.icon,
  });
}
