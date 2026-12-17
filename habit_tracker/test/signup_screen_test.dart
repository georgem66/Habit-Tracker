import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habit_tracker/exceptions/auth_exception.dart';
import 'package:habit_tracker/models/user.dart';
import 'package:habit_tracker/screens/auth/signup_screen.dart';
import 'package:habit_tracker/widgets/password_field.dart';
import 'package:mocktail/mocktail.dart';

import 'support/fakes.dart';

void main() {
  setUpAll(registerTestFallbackValues);

  late MockAuthService authService;

  setUp(() {
    authService = MockAuthService();
  });

  Widget buildSignup({WidgetBuilder? homeBuilder}) {
    return buildTestApp(
      authService: authService,
      home: SignupScreen(homeBuilder: homeBuilder),
    );
  }

  Widget destinationBuilder(BuildContext context) {
    return const Scaffold(body: Center(child: Text('Home destination')));
  }

  Future<void> fillForm(
    WidgetTester tester, {
    String name = 'New User',
    String email = 'new@example.com',
    String password = 'secret1',
    String? confirm,
  }) async {
    await tester.enterText(find.byType(TextFormField).at(0), name);
    await tester.enterText(find.byType(TextFormField).at(1), email);
    await tester.enterText(find.byType(TextFormField).at(2), password);
    await tester.enterText(
      find.byType(TextFormField).at(3),
      confirm ?? password,
    );
  }

  testWidgets('validates name, email, password, and confirmation', (
    tester,
  ) async {
    await tester.pumpWidget(buildSignup());

    expect(find.text('Create Account'), findsOneWidget);

    await tester.tap(find.text('Sign Up'));
    await tester.pump();

    expect(find.text('Please enter your name'), findsOneWidget);
    expect(find.text('Please enter your email'), findsOneWidget);
    expect(find.text('Please enter your password'), findsOneWidget);
    expect(find.text('Please confirm your password'), findsOneWidget);
    verifyNever(() => authService.signUp(any(), any(), any()));

    await fillForm(
      tester,
      name: 'a' * 51,
      email: 'not-an-email',
      password: '123',
      confirm: '456',
    );
    await tester.tap(find.text('Sign Up'));
    await tester.pump();

    expect(find.text('Name must be 50 characters or fewer'), findsOneWidget);
    expect(find.text('Please enter a valid email'), findsOneWidget);
    expect(find.text('Password must be at least 6 characters'), findsOneWidget);
    expect(find.text('Passwords do not match'), findsOneWidget);
    verifyNever(() => authService.signUp(any(), any(), any()));

    await fillForm(tester, confirm: 'secret2');
    await tester.tap(find.text('Sign Up'));
    await tester.pump();

    expect(find.text('Passwords do not match'), findsOneWidget);
    expect(find.text('Please enter a valid email'), findsNothing);
    verifyNever(() => authService.signUp(any(), any(), any()));
  });

  testWidgets('toggles each password field independently', (tester) async {
    await tester.pumpWidget(buildSignup());

    final passwordFields = find.byType(PasswordField);
    expect(passwordFields, findsNWidgets(2));
    expect(find.byTooltip('Show password'), findsNWidgets(2));

    EditableText editableAt(int index) {
      return tester.widget<EditableText>(
        find.descendant(
          of: passwordFields.at(index),
          matching: find.byType(EditableText),
        ),
      );
    }

    expect(editableAt(0).obscureText, isTrue);
    expect(editableAt(1).obscureText, isTrue);

    await tester.tap(find.byTooltip('Show password').first);
    await tester.pump();

    expect(find.byTooltip('Hide password'), findsOneWidget);
    expect(find.byTooltip('Show password'), findsOneWidget);
    expect(editableAt(0).obscureText, isFalse);
    expect(editableAt(1).obscureText, isTrue);

    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();

    expect(find.byTooltip('Hide password'), findsNWidgets(2));
    expect(editableAt(0).obscureText, isFalse);
    expect(editableAt(1).obscureText, isFalse);
  });

  testWidgets('trims name and email while preserving the password', (
    tester,
  ) async {
    when(
      () => authService.signUp(any(), any(), any()),
    ).thenAnswer((_) async => sampleUser());
    await tester.pumpWidget(buildSignup(homeBuilder: destinationBuilder));

    await fillForm(
      tester,
      name: '  New User  ',
      email: '  new@example.com  ',
      password: '  secret  ',
    );
    await tester.tap(find.text('Sign Up'));
    await tester.pumpAndSettle();

    verify(
      () => authService.signUp('new@example.com', '  secret  ', 'New User'),
    ).called(1);
    expect(find.text('Home destination'), findsOneWidget);
  });

  testWidgets('shows AuthException messages and allows another attempt', (
    tester,
  ) async {
    when(() => authService.signUp(any(), any(), any())).thenThrow(
      const AuthException('An account already exists for that email.'),
    );
    await tester.pumpWidget(buildSignup());

    await fillForm(tester);
    await tester.tap(find.text('Sign Up'));
    await tester.pumpAndSettle();

    expect(
      find.text('An account already exists for that email.'),
      findsOneWidget,
    );
    final button = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Sign Up'),
    );
    expect(button.onPressed, isNotNull);
  });

  testWidgets('shows a generic error for unexpected sign-up failures', (
    tester,
  ) async {
    when(
      () => authService.signUp(any(), any(), any()),
    ).thenThrow(Exception('offline'));
    await tester.pumpWidget(buildSignup());

    await fillForm(tester);
    await tester.tap(find.text('Sign Up'));
    await tester.pumpAndSettle();

    expect(
      find.text('Could not create your account. Please try again.'),
      findsOneWidget,
    );
    expect(find.text('Create Account'), findsOneWidget);
  });

  testWidgets('disables the form while sign-up is pending', (tester) async {
    final completer = Completer<UserModel>();
    when(
      () => authService.signUp(any(), any(), any()),
    ).thenAnswer((_) => completer.future);
    await tester.pumpWidget(buildSignup(homeBuilder: destinationBuilder));

    await fillForm(tester);
    await tester.tap(find.text('Sign Up'));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(
      tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
      isNull,
    );
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Login'))
          .onPressed,
      isNull,
    );

    completer.complete(sampleUser());
    await tester.pumpAndSettle();

    expect(find.text('Home destination'), findsOneWidget);
  });

  testWidgets('returns to the previous screen from the Login link', (
    tester,
  ) async {
    final results = <bool?>[];
    await tester.pumpWidget(
      buildTestApp(
        authService: authService,
        home: ScreenLauncher(
          screenBuilder: () => const SignupScreen(),
          onResult: results.add,
        ),
      ),
    );
    await tester.tap(find.text('Open screen'));
    await tester.pumpAndSettle();
    expect(find.text('Create Account'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Login'));
    await tester.pumpAndSettle();

    expect(find.text('Open screen'), findsOneWidget);
    expect(results, [null]);
  });
}
