import 'dart:async';

import 'package:flutter/material.dart';
import 'package:habit_tracker/models/habit.dart';
import 'package:habit_tracker/models/user.dart';
import 'package:habit_tracker/screens/habit_creation_screen.dart';
import 'package:habit_tracker/screens/premium_screen.dart';
import 'package:habit_tracker/screens/profile_screen.dart';
import 'package:habit_tracker/services/auth_service.dart';
import 'package:habit_tracker/services/habit_service.dart';
import 'package:habit_tracker/services/quote_service.dart';
import 'package:habit_tracker/widgets/habit_card.dart';
import 'package:habit_tracker/widgets/premium_banner.dart';
import 'package:habit_tracker/widgets/quote_popup.dart';
import 'package:provider/provider.dart';

class HomeScreen extends StatefulWidget {
  final HabitService? habitService;
  final QuoteService? quoteService;

  const HomeScreen({super.key, this.habitService, this.quoteService});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final HabitService _habitService;
  late final QuoteService _quoteService;
  late final AuthService _authService;
  late Stream<List<Habit>> _habitsStream;
  UserModel? _userData;
  bool _isLoading = true;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _habitService = widget.habitService ?? HabitService();
    _quoteService = widget.quoteService ?? QuoteService();
    unawaited(_quoteService.loadQuotes());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) {
      return;
    }
    _initialized = true;
    _authService = Provider.of<AuthService>(context, listen: false);
    _habitsStream = _habitService.getHabits();
    unawaited(_loadUserData());
  }

  Future<void> _loadUserData() async {
    try {
      final userData = await _authService.getCurrentUserData();
      if (!mounted) {
        return;
      }
      setState(() {
        _userData = userData;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isLoading = false;
      });
      _showMessage(
        'Could not load your profile. Check your connection and try again.',
        isError: true,
      );
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) {
      return;
    }
    final colorScheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: isError
            ? Text(message, style: TextStyle(color: colorScheme.onError))
            : Text(message),
        backgroundColor: isError ? colorScheme.error : null,
      ),
    );
  }

  Future<void> _navigateToAddHabit() async {
    final userData = _userData;
    if (userData == null) {
      _showMessage('Your profile is still loading. Please try again.');
      return;
    }

    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => HabitCreationScreen(
          maxHabits: userData.maxHabits,
          habitService: _habitService,
        ),
      ),
    );

    if (created == true) {
      await _loadUserData();
    }
  }

  Future<void> _editHabit(Habit habit) async {
    final userData = _userData;
    if (userData == null) {
      _showMessage('Your profile is still loading. Please try again.');
      return;
    }

    final updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => HabitCreationScreen(
          maxHabits: userData.maxHabits,
          habit: habit,
          habitService: _habitService,
        ),
      ),
    );
    if (updated == true) {
      _showMessage('Habit updated.');
    }
  }

  Future<void> _openPremium() async {
    final upgraded = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => const PremiumScreen()),
    );
    if (upgraded == true) {
      await _loadUserData();
    }
  }

  Future<void> _openProfile() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const ProfileScreen()),
    );
    if (!mounted) {
      return;
    }
    await _loadUserData();
  }

  void _showQuotePopup() {
    final quote = _quoteService.getRandomQuote();
    unawaited(
      showDialog<void>(
        context: context,
        builder: (_) => QuotePopup(quote: quote),
      ),
    );
  }

  void _onHabitCompleted() {
    _showQuotePopup();
    unawaited(_loadUserData());
  }

  void _onHabitDeleted() {
    unawaited(_loadUserData());
  }

  void _retryHabits() {
    setState(() {
      _habitsStream = _habitService.getHabits();
    });
  }

  void _retryProfile() {
    setState(() {
      _isLoading = true;
    });
    unawaited(_loadUserData());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Habits'),
        actions: [
          if (_userData != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Center(
                child: Semantics(
                  label: '${_userData!.points} points',
                  excludeSemantics: true,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.stars, color: Colors.amber, size: 18),
                      const SizedBox(width: 4),
                      Text(
                        '${_userData!.points}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          IconButton(
            tooltip: 'Profile',
            icon: const Icon(Icons.account_circle),
            onPressed: _openProfile,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                if (_userData == null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: Material(
                      color: colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Icon(
                              Icons.cloud_off,
                              color: colorScheme.onErrorContainer,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Could not load your profile.',
                                style: TextStyle(
                                  color: colorScheme.onErrorContainer,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: _retryProfile,
                              style: TextButton.styleFrom(
                                foregroundColor: colorScheme.onErrorContainer,
                              ),
                              child: const Text('Retry'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else if (!_userData!.isPremium)
                  PremiumBanner(onTap: _openPremium),
                Expanded(child: _buildHabits()),
              ],
            ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Add habit',
        onPressed: _navigateToAddHabit,
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildHabits() {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return StreamBuilder<List<Habit>>(
      stream: _habitsStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.error_outline, size: 48, color: colorScheme.error),
                  const SizedBox(height: 16),
                  Text(
                    'Error loading habits',
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Check your connection and Firestore security rules.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: _retryHabits,
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final habits = snapshot.data ?? const <Habit>[];
        if (habits.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.check_box_outline_blank,
                    size: 80,
                    color: colorScheme.outline,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No habits yet',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Tap the + button to add a new habit',
                    style: TextStyle(color: colorScheme.onSurfaceVariant),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: _navigateToAddHabit,
                    icon: const Icon(Icons.add),
                    label: const Text('Add Your First Habit'),
                  ),
                ],
              ),
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: _loadUserData,
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: habits.length,
            itemBuilder: (context, index) {
              final habit = habits[index];
              return HabitCard(
                key: ValueKey(habit.id),
                habit: habit,
                habitService: _habitService,
                onCompleted: _onHabitCompleted,
                onDeleted: _onHabitDeleted,
                onEdit: () => _editHabit(habit),
              );
            },
          ),
        );
      },
    );
  }
}
