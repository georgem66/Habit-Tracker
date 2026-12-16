import 'package:flutter/material.dart';
import 'package:habit_tracker/exceptions/habit_limit_exception.dart';
import 'package:habit_tracker/services/habit_service.dart';

class HabitCreationScreen extends StatefulWidget {
  final int maxHabits;

  const HabitCreationScreen({super.key, required this.maxHabits});

  @override
  State<HabitCreationScreen> createState() => _HabitCreationScreenState();
}

class _HabitCreationScreenState extends State<HabitCreationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final HabitService _habitService = HabitService();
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

  Future<void> _createHabit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      await _habitService.createHabit(
        _titleController.text.trim(),
        _descriptionController.text.trim(),
      );
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(true);
    } on HabitLimitException catch (e) {
      _showError(e.message);
    } catch (_) {
      _showError('Could not create the habit. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Create New Habit')),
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
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.blue.shade100),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: Colors.blue.shade700,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'You can track up to ${widget.maxHabits} habits '
                          'on your current plan.',
                          style: TextStyle(color: Colors.blue.shade700),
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
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Please enter a title for your habit';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _descriptionController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Description (Optional)',
                    hintText: 'e.g., Use a meditation app for guidance',
                    prefixIcon: Icon(Icons.description),
                    border: OutlineInputBorder(),
                    alignLabelWithHint: true,
                  ),
                ),
                if (_errorMessage.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Text(
                      _errorMessage,
                      style: TextStyle(color: Theme.of(context).colorScheme.error),
                      textAlign: TextAlign.center,
                    ),
                  ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: _isLoading ? null : _createHabit,
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Create Habit'),
                ),
                const SizedBox(height: 32),
                const Text(
                  'Need ideas? Tap one to fill the form:',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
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
