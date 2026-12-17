import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Holds the app's [ThemeMode] and persists it locally with
/// `shared_preferences`.
class ThemeController extends ChangeNotifier {
  ThemeController({
    SharedPreferences? preferences,
    Future<SharedPreferences> Function()? preferencesLoader,
  }) : _preferencesLoader = preferencesLoader ?? SharedPreferences.getInstance {
    if (preferences != null) {
      _restoreFrom(preferences);
    } else {
      unawaited(_restoreFromPreferences());
    }
  }

  static const String themeModeKey = 'theme_mode';

  final Future<SharedPreferences> Function() _preferencesLoader;
  ThemeMode _mode = ThemeMode.system;
  SharedPreferences? _preferences;
  bool _hasExplicitSelection = false;
  bool _disposed = false;

  ThemeMode get mode => _mode;

  static String encodeThemeMode(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.system => 'system',
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
    };
  }

  static ThemeMode decodeThemeMode(String? value) {
    return switch (value) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  void _restoreFrom(SharedPreferences preferences) {
    _preferences = preferences;
    _mode = decodeThemeMode(preferences.getString(themeModeKey));
  }

  Future<void> _restoreFromPreferences() async {
    final preferences = await _resolvePreferences();
    if (preferences == null || _disposed || _hasExplicitSelection) {
      return;
    }
    final stored = decodeThemeMode(preferences.getString(themeModeKey));
    if (stored != _mode) {
      _mode = stored;
      notifyListeners();
    }
  }

  Future<SharedPreferences?> _resolvePreferences() async {
    final existing = _preferences;
    if (existing != null) {
      return existing;
    }
    try {
      final preferences = await _preferencesLoader();
      _preferences = preferences;
      return preferences;
    } catch (error) {
      if (kDebugMode) {
        debugPrint('Could not load theme preference: $error');
      }
      return null;
    }
  }

  Future<void> setMode(ThemeMode mode) async {
    _hasExplicitSelection = true;
    if (_mode != mode) {
      _mode = mode;
      notifyListeners();
    }
    final preferences = await _resolvePreferences();
    if (preferences == null) {
      return;
    }
    try {
      await preferences.setString(themeModeKey, encodeThemeMode(mode));
    } catch (error) {
      if (kDebugMode) {
        debugPrint('Could not save theme preference: $error');
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
