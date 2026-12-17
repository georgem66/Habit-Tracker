import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/theme/app_theme.dart';
import 'package:habit_tracker/theme/theme_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('AppTheme', () {
    test('builds Material 3 light and dark themes', () {
      final light = AppTheme.light();
      final dark = AppTheme.dark();

      expect(light.brightness, Brightness.light);
      expect(dark.brightness, Brightness.dark);
      expect(light.useMaterial3, isTrue);
      expect(dark.useMaterial3, isTrue);
      expect(light.colorScheme.brightness, Brightness.light);
      expect(dark.colorScheme.brightness, Brightness.dark);
    });
  });

  group('ThemeController', () {
    test('defaults to system mode', () {
      final controller = ThemeController(
        preferencesLoader: SharedPreferences.getInstance,
      );
      addTearDown(controller.dispose);

      expect(controller.mode, ThemeMode.system);
    });

    test('encodes and decodes theme modes defensively', () {
      expect(ThemeController.encodeThemeMode(ThemeMode.system), 'system');
      expect(ThemeController.encodeThemeMode(ThemeMode.light), 'light');
      expect(ThemeController.encodeThemeMode(ThemeMode.dark), 'dark');

      expect(ThemeController.decodeThemeMode('system'), ThemeMode.system);
      expect(ThemeController.decodeThemeMode('light'), ThemeMode.light);
      expect(ThemeController.decodeThemeMode('dark'), ThemeMode.dark);
      expect(ThemeController.decodeThemeMode('sepia'), ThemeMode.system);
      expect(ThemeController.decodeThemeMode(null), ThemeMode.system);
    });

    test('restores a persisted mode when preferences are supplied', () async {
      SharedPreferences.setMockInitialValues({
        ThemeController.themeModeKey: 'dark',
      });
      final preferences = await SharedPreferences.getInstance();
      final controller = ThemeController(preferences: preferences);
      addTearDown(controller.dispose);

      expect(controller.mode, ThemeMode.dark);
    });

    test('falls back to system for unknown stored values', () async {
      SharedPreferences.setMockInitialValues({
        ThemeController.themeModeKey: 'neon',
      });
      final preferences = await SharedPreferences.getInstance();
      final controller = ThemeController(preferences: preferences);
      addTearDown(controller.dispose);

      expect(controller.mode, ThemeMode.system);
    });

    test('loads a persisted mode asynchronously and notifies', () async {
      SharedPreferences.setMockInitialValues({
        ThemeController.themeModeKey: 'light',
      });
      final controller = ThemeController(
        preferencesLoader: SharedPreferences.getInstance,
      );
      addTearDown(controller.dispose);
      var notifications = 0;
      controller.addListener(() => notifications++);

      expect(controller.mode, ThemeMode.system);

      await pumpEventQueue();

      expect(controller.mode, ThemeMode.light);
      expect(notifications, 1);
    });

    test(
      'setMode updates, notifies, and persists for the next launch',
      () async {
        final preferences = await SharedPreferences.getInstance();
        final controller = ThemeController(preferences: preferences);
        addTearDown(controller.dispose);
        var notifications = 0;
        controller.addListener(() => notifications++);

        await controller.setMode(ThemeMode.dark);

        expect(controller.mode, ThemeMode.dark);
        expect(notifications, 1);
        expect(preferences.getString(ThemeController.themeModeKey), 'dark');

        await controller.setMode(ThemeMode.dark);
        expect(notifications, 1);

        final restored = ThemeController(preferences: preferences);
        addTearDown(restored.dispose);
        expect(restored.mode, ThemeMode.dark);
      },
    );

    test('an explicit choice wins over a slower stored load', () async {
      SharedPreferences.setMockInitialValues({
        ThemeController.themeModeKey: 'dark',
      });
      final controller = ThemeController(
        preferencesLoader: () async {
          await Future<void>.delayed(Duration.zero);
          return SharedPreferences.getInstance();
        },
      );
      addTearDown(controller.dispose);

      await controller.setMode(ThemeMode.light);
      await pumpEventQueue();

      expect(controller.mode, ThemeMode.light);
      final preferences = await SharedPreferences.getInstance();
      expect(preferences.getString(ThemeController.themeModeKey), 'light');
    });

    test('survives a failing preferences loader', () async {
      final controller = ThemeController(
        preferencesLoader: () async => throw Exception('prefs unavailable'),
      );
      addTearDown(controller.dispose);

      await pumpEventQueue();
      expect(controller.mode, ThemeMode.system);

      await controller.setMode(ThemeMode.dark);
      expect(controller.mode, ThemeMode.dark);
    });

    test('does not notify after being disposed during load', () async {
      final controller = ThemeController(
        preferencesLoader: () async {
          await Future<void>.delayed(Duration.zero);
          return SharedPreferences.getInstance();
        },
      );

      controller.dispose();
      await pumpEventQueue();
    });
  });
}
