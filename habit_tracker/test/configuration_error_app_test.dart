import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/widgets/configuration_error_app.dart';

void main() {
  testWidgets('ConfigurationErrorApp renders setup guidance and detail', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ConfigurationErrorApp(
        message: 'No Firebase web configuration was provided.',
      ),
    );

    expect(find.text('Firebase setup required'), findsOneWidget);
    expect(
      find.textContaining('FIREBASE_* --dart-define values'),
      findsOneWidget,
    );
    expect(
      find.text('No Firebase web configuration was provided.'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.settings_suggest), findsOneWidget);
  });
}
