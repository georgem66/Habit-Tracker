import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/exceptions/auth_exception.dart';
import 'package:habit_tracker/models/user.dart';
import 'package:habit_tracker/screens/auth/login_screen.dart';
import 'package:habit_tracker/widgets/password_field.dart';
import 'package:mocktail/mocktail.dart';

import 'support/fakes.dart';

void main() {
  setUpAll(registerTestFallbackValues);

  late MockAuthService authService;

  setUp(() {
    authService = MockAuthService();
  });

  Widget buildLogin({WidgetBuilder? homeBuilder}) {
    return buildTestApp(
      authService: authService,
      home: LoginScreen(homeBuilder: homeBuilder),
    );
  }

  Widget destinationBuilder(BuildContext context) {
    return const Scaffold(body: Center(child: Text('Home destination')));
  }

  Future<void> fillCredentials(WidgetTester tester) async {
    await tester.enterText(find.byType(TextFormField).at(0), 'ada@example.com');
    await tester.enterText(find.byType(TextFormField).at(1), 'secret');
  }

  testWidgets('renders branding and validates empty or malformed input', (
    tester,
  ) async {
    await tester.pumpWidget(buildLogin());

    expect(find.text('Habit Tracker'), findsOneWidget);
    expect(
      find.text('Build better days, one habit at a time.'),
      findsOneWidget,
    );
    expect(find.text('Login'), findsOneWidget);
    expect(find.text('Sign in with Google'), findsOneWidget);

    await tester.tap(find.text('Login'));
    await tester.pump();

    expect(find.text('Please enter your email'), findsOneWidget);
    expect(find.text('Please enter your password'), findsOneWidget);
    verifyNever(() => authService.signIn(any(), any()));

    await tester.enterText(find.byType(TextFormField).at(0), 'ada');
    await tester.enterText(find.byType(TextFormField).at(1), '123');
    await tester.tap(find.text('Login'));
    await tester.pump();

    expect(find.text('Please enter a valid email'), findsOneWidget);
    expect(find.text('Password must be at least 6 characters'), findsOneWidget);
    verifyNever(() => authService.signIn(any(), any()));
  });

  testWidgets('toggles password visibility', (tester) async {
    await tester.pumpWidget(buildLogin());

    final passwordEditable = find.descendant(
      of: find.byType(PasswordField),
      matching: find.byType(EditableText),
    );
    expect(find.byTooltip('Show password'), findsOneWidget);
    expect(tester.widget<EditableText>(passwordEditable).obscureText, isTrue);

    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();

    expect(find.byTooltip('Hide password'), findsOneWidget);
    expect(tester.widget<EditableText>(passwordEditable).obscureText, isFalse);

    await tester.tap(find.byTooltip('Hide password'));
    await tester.pump();

    expect(find.byTooltip('Show password'), findsOneWidget);
    expect(tester.widget<EditableText>(passwordEditable).obscureText, isTrue);
  });

  testWidgets('submits from the keyboard and navigates on success', (
    tester,
  ) async {
    when(
      () => authService.signIn(any(), any()),
    ).thenAnswer((_) async => sampleUser());
    await tester.pumpWidget(buildLogin(homeBuilder: destinationBuilder));

    await tester.enterText(
      find.byType(TextFormField).at(0),
      '  ada@example.com  ',
    );
    await tester.enterText(find.byType(TextFormField).at(1), '  secret  ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    verify(() => authService.signIn('ada@example.com', '  secret  ')).called(1);
    expect(find.text('Home destination'), findsOneWidget);
    expect(find.text('Habit Tracker'), findsNothing);
  });

  testWidgets('shows AuthException messages and re-enables the form', (
    tester,
  ) async {
    when(
      () => authService.signIn(any(), any()),
    ).thenThrow(const AuthException('Incorrect email or password.'));
    await tester.pumpWidget(buildLogin());

    await fillCredentials(tester);
    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();

    expect(find.text('Incorrect email or password.'), findsOneWidget);
    final button = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Login'),
    );
    expect(button.onPressed, isNotNull);
  });

  testWidgets('shows a generic error for unexpected sign-in failures', (
    tester,
  ) async {
    when(
      () => authService.signIn(any(), any()),
    ).thenThrow(Exception('offline'));
    await tester.pumpWidget(buildLogin());

    await fillCredentials(tester);
    await tester.tap(find.text('Login'));
    await tester.pumpAndSettle();

    expect(
      find.text('Sign in failed. Check your connection and try again.'),
      findsOneWidget,
    );
    expect(find.text('Habit Tracker'), findsOneWidget);
  });

  testWidgets('disables both auth actions while a sign-in is pending', (
    tester,
  ) async {
    final completer = Completer<UserModel>();
    when(
      () => authService.signIn(any(), any()),
    ).thenAnswer((_) => completer.future);
    await tester.pumpWidget(buildLogin(homeBuilder: destinationBuilder));

    await fillCredentials(tester);
    await tester.tap(find.text('Login'));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(
      tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
      isNull,
    );
    expect(
      tester.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed,
      isNull,
    );
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Sign up'))
          .onPressed,
      isNull,
    );

    completer.complete(sampleUser());
    await tester.pumpAndSettle();

    expect(find.text('Home destination'), findsOneWidget);
  });

  testWidgets('handles a cancelled Google sign-in without navigating', (
    tester,
  ) async {
    when(() => authService.signInWithGoogle()).thenAnswer((_) async => null);
    await tester.pumpWidget(buildLogin(homeBuilder: destinationBuilder));

    await tester.tap(find.text('Sign in with Google'));
    await tester.pumpAndSettle();

    verify(() => authService.signInWithGoogle()).called(1);
    expect(find.text('Habit Tracker'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    final googleButton = tester.widget<OutlinedButton>(
      find.byType(OutlinedButton),
    );
    expect(googleButton.onPressed, isNotNull);
  });

  testWidgets('navigates after a successful Google sign-in', (tester) async {
    when(
      () => authService.signInWithGoogle(),
    ).thenAnswer((_) async => sampleUser());
    await tester.pumpWidget(buildLogin(homeBuilder: destinationBuilder));

    await tester.tap(find.text('Sign in with Google'));
    await tester.pumpAndSettle();

    expect(find.text('Home destination'), findsOneWidget);
  });

  testWidgets('shows Google AuthException and generic failure messages', (
    tester,
  ) async {
    when(() => authService.signInWithGoogle()).thenThrow(
      const AuthException('Google sign-in failed. Please try again.'),
    );
    await tester.pumpWidget(buildLogin());

    await tester.tap(find.text('Sign in with Google'));
    await tester.pumpAndSettle();
    expect(
      find.text('Google sign-in failed. Please try again.'),
      findsOneWidget,
    );

    when(
      () => authService.signInWithGoogle(),
    ).thenThrow(Exception('popup crashed'));
    await tester.tap(find.text('Sign in with Google'));
    await tester.pumpAndSettle();
    expect(
      find.text('Google sign-in failed. Check your connection and try again.'),
      findsOneWidget,
    );
    expect(
      tester.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed,
      isNotNull,
    );
  });

  testWidgets('opens the sign-up screen from the link', (tester) async {
    await tester.pumpWidget(buildLogin());

    await tester.tap(find.widgetWithText(TextButton, 'Sign up'));
    await tester.pumpAndSettle();

    expect(find.text('Create Account'), findsOneWidget);
    expect(find.text('Sign Up'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('Habit Tracker'), findsOneWidget);
  });
}
