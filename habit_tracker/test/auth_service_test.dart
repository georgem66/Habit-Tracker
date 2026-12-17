import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:habit_tracker/exceptions/auth_exception.dart';
import 'package:habit_tracker/models/user.dart';
import 'package:habit_tracker/services/auth_service.dart';
import 'package:mocktail/mocktail.dart';

class MockGoogleSignIn extends Mock implements GoogleSignIn {}

class MockGoogleSignInAccount extends Mock implements GoogleSignInAccount {}

class MockGoogleSignInAuthentication extends Mock
    implements GoogleSignInAuthentication {}

class _AuthError extends FirebaseAuthException {
  _AuthError(String code) : super(code: code);
}

class _ThrowingAuth extends MockFirebaseAuth {
  _ThrowingAuth(this.error);

  final Exception error;

  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    throw error;
  }

  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    throw error;
  }

  @override
  Future<UserCredential> signInWithCredential(
    AuthCredential? credential,
  ) async {
    throw error;
  }
}

class _RecordingAuth extends MockFirebaseAuth {
  _RecordingAuth({super.mockUser});

  AuthCredential? lastCredential;

  @override
  Future<UserCredential> signInWithCredential(AuthCredential? credential) {
    lastCredential = credential;
    return super.signInWithCredential(credential);
  }
}

class _RollbackAuth extends MockFirebaseAuth {
  _RollbackAuth(this.credential);

  final UserCredential credential;

  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    return credential;
  }
}

class MockUserCredential extends Mock implements UserCredential {}

class MockAppUser extends Mock implements User {}

class _ThrowingFirestore extends FakeFirebaseFirestore {
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) {
    throw Exception('firestore offline');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeFirebaseFirestore db;
  late MockFirebaseAuth auth;
  late MockGoogleSignIn google;
  late AuthService service;

  final ada = MockUser(
    uid: 'user-1',
    email: 'ada@example.com',
    displayName: 'Ada Lovelace',
  );

  setUp(() {
    db = FakeFirebaseFirestore();
    auth = MockFirebaseAuth(mockUser: ada);
    google = MockGoogleSignIn();
    service = AuthService(auth: auth, db: db, googleSignIn: google);
  });

  test('isUserLoggedIn reflects the current auth session', () async {
    expect(await service.isUserLoggedIn(), isFalse);
    expect(service.currentUser, isNull);
    expect(service.isGoogleSignInConfigured, isTrue);

    await service.signIn('ada@example.com', 'secret123');

    expect(await service.isUserLoggedIn(), isTrue);
    expect(service.currentUser?.uid, 'user-1');
  });

  group('authErrorMessage', () {
    test('maps Firebase auth codes to friendly messages', () {
      const expected = {
        'invalid-email': 'Please enter a valid email address.',
        'user-disabled': 'This account has been disabled.',
        'user-not-found': 'Incorrect email or password.',
        'wrong-password': 'Incorrect email or password.',
        'invalid-credential': 'Incorrect email or password.',
        'email-already-in-use': 'An account already exists for that email.',
        'weak-password': 'Password must be at least 6 characters.',
        'operation-not-allowed':
            'This sign-in method is not enabled in Firebase.',
        'network-request-failed':
            'Network error. Check your connection and try again.',
        'popup-closed-by-user': 'Sign-in was cancelled.',
        'cancelled-popup-request': 'Sign-in was cancelled.',
        'account-exists-with-different-credential':
            'An account already exists with a different sign-in method.',
        'something-unexpected': 'Authentication failed. Please try again.',
      };

      for (final entry in expected.entries) {
        expect(
          authErrorMessage(_AuthError(entry.key)),
          entry.value,
          reason: entry.key,
        );
      }
    });
  });

  group('signUp', () {
    test('updates display name, writes profile, and notifies', () async {
      var notifications = 0;
      service.addListener(() => notifications++);

      final created = await service.signUp(
        'new@example.com',
        'password123',
        'New User',
      );

      expect(created.id, isNotEmpty);
      expect(created.email, 'new@example.com');
      expect(created.displayName, 'New User');
      expect(created.points, 0);
      expect(created.isPremium, isFalse);
      expect(created.maxHabits, 3);
      expect(auth.currentUser?.uid, created.id);
      expect(auth.currentUser?.displayName, 'New User');
      expect(notifications, 1);

      final doc = await db.collection('users').doc(created.id).get();
      expect(doc.data(), containsPair('id', created.id));
      expect(doc.data(), containsPair('email', 'new@example.com'));
      expect(doc.data(), containsPair('displayName', 'New User'));
      expect(doc.data(), containsPair('points', 0));
      expect(doc.data(), containsPair('isPremium', false));
      expect(doc.data(), containsPair('maxHabits', 3));
    });

    test('rolls back the auth user when display name update fails', () async {
      final user = MockAppUser();
      final credential = MockUserCredential();
      when(() => credential.user).thenReturn(user);
      when(() => user.uid).thenReturn('orphan-1');
      when(
        () => user.updateDisplayName(any()),
      ).thenThrow(Exception('network down'));
      when(user.delete).thenAnswer((_) async {});
      final rollbackService = AuthService(
        auth: _RollbackAuth(credential),
        db: db,
        googleSignIn: google,
      );

      await expectLater(
        rollbackService.signUp('new@example.com', 'password123', 'New User'),
        throwsA(
          isA<AuthException>().having(
            (error) => error.message,
            'message',
            'Could not create your account. Try again.',
          ),
        ),
      );

      verify(() => user.updateDisplayName('New User')).called(1);
      verify(user.delete).called(1);
      expect((await db.collection('users').get()).docs, isEmpty);
    });

    test('rolls back the auth user when the profile write fails', () async {
      final user = MockAppUser();
      final credential = MockUserCredential();
      when(() => credential.user).thenReturn(user);
      when(() => user.uid).thenReturn('orphan-2');
      when(() => user.updateDisplayName(any())).thenAnswer((_) async {});
      when(user.delete).thenAnswer((_) async {});
      final rollbackService = AuthService(
        auth: _RollbackAuth(credential),
        db: _ThrowingFirestore(),
        googleSignIn: google,
      );

      await expectLater(
        rollbackService.signUp('new@example.com', 'password123', 'New User'),
        throwsA(
          isA<AuthException>().having(
            (error) => error.message,
            'message',
            'Could not create your account. Try again.',
          ),
        ),
      );

      verify(() => user.updateDisplayName('New User')).called(1);
      verify(user.delete).called(1);
    });

    test('does not mask the error when rollback deletion fails', () async {
      final user = MockAppUser();
      final credential = MockUserCredential();
      when(() => credential.user).thenReturn(user);
      when(() => user.uid).thenReturn('orphan-3');
      when(
        () => user.updateDisplayName(any()),
      ).thenThrow(Exception('network down'));
      when(user.delete).thenThrow(Exception('cleanup failed'));
      final rollbackService = AuthService(
        auth: _RollbackAuth(credential),
        db: db,
        googleSignIn: google,
      );

      await expectLater(
        rollbackService.signUp('new@example.com', 'password123', 'New User'),
        throwsA(
          isA<AuthException>().having(
            (error) => error.message,
            'message',
            'Could not create your account. Try again.',
          ),
        ),
      );

      verify(user.delete).called(1);
    });

    test('translates FirebaseAuthException into AuthException', () async {
      final failing = AuthService(
        auth: _ThrowingAuth(_AuthError('email-already-in-use')),
        db: db,
        googleSignIn: google,
      );

      await expectLater(
        failing.signUp('ada@example.com', 'secret123', 'Ada'),
        throwsA(
          isA<AuthException>().having(
            (error) => error.message,
            'message',
            'An account already exists for that email.',
          ),
        ),
      );
    });

    test('wraps unexpected errors in a generic AuthException', () async {
      final failing = AuthService(
        auth: _ThrowingAuth(Exception('network down')),
        db: db,
        googleSignIn: google,
      );

      await expectLater(
        failing.signUp('ada@example.com', 'secret123', 'Ada'),
        throwsA(
          isA<AuthException>().having(
            (error) => error.message,
            'message',
            'Could not create your account. Try again.',
          ),
        ),
      );
    });
  });

  group('signIn', () {
    test('returns an existing profile without overwriting it', () async {
      await db.collection('users').doc('user-1').set({
        'id': 'stale-id',
        'email': 'ada@example.com',
        'displayName': 'Countess Ada',
        'points': 40,
        'isPremium': true,
        'maxHabits': 10,
      });
      var notifications = 0;
      service.addListener(() => notifications++);

      final user = await service.signIn('ada@example.com', 'secret123');

      expect(user.id, 'user-1');
      expect(user.displayName, 'Countess Ada');
      expect(user.points, 40);
      expect(user.isPremium, isTrue);
      expect(user.maxHabits, 10);
      expect(notifications, 1);

      final data = (await db.collection('users').doc('user-1').get()).data();
      expect(data?['displayName'], 'Countess Ada');
      expect(data?['points'], 40);
    });

    test('creates a missing profile using the auth display name', () async {
      final user = await service.signIn('ada@example.com', 'secret123');

      expect(user.id, 'user-1');
      expect(user.email, 'ada@example.com');
      expect(user.displayName, 'Ada Lovelace');
      expect(user.points, 0);
      expect(user.maxHabits, 3);

      final data = (await db.collection('users').doc('user-1').get()).data();
      expect(data?['displayName'], 'Ada Lovelace');
      expect(data?['maxHabits'], 3);
    });

    test('wraps profile read failures in a generic AuthException', () async {
      final failing = AuthService(
        auth: MockFirebaseAuth(mockUser: ada),
        db: _ThrowingFirestore(),
        googleSignIn: google,
      );

      await expectLater(
        failing.signIn('ada@example.com', 'secret123'),
        throwsA(
          isA<AuthException>().having(
            (error) => error.message,
            'message',
            'Sign in failed. Please try again.',
          ),
        ),
      );
    });

    test(
      'falls back to the email prefix or User for blank display names',
      () async {
        final emailOnly = AuthService(
          auth: MockFirebaseAuth(
            mockUser: MockUser(uid: 'user-2', email: 'grace@example.com'),
          ),
          db: db,
          googleSignIn: google,
        );
        final fromEmail = await emailOnly.signIn('grace@example.com', 'secret');
        expect(fromEmail.id, 'user-2');
        expect(fromEmail.displayName, 'grace');

        final noEmail = AuthService(
          auth: MockFirebaseAuth(
            mockUser: MockUser(uid: 'user-3', email: 'not-an-email'),
          ),
          db: db,
          googleSignIn: google,
        );
        final fallback = await noEmail.signIn('not-an-email', 'secret');
        expect(fallback.id, 'user-3');
        expect(fallback.displayName, 'User');
      },
    );

    test('translates FirebaseAuthException into AuthException', () async {
      final failing = AuthService(
        auth: _ThrowingAuth(_AuthError('wrong-password')),
        db: db,
        googleSignIn: google,
      );

      await expectLater(
        failing.signIn('ada@example.com', 'wrong'),
        throwsA(
          isA<AuthException>().having(
            (error) => error.message,
            'message',
            'Incorrect email or password.',
          ),
        ),
      );
    });

    test('wraps unexpected errors in a generic AuthException', () async {
      final failing = AuthService(
        auth: _ThrowingAuth(Exception('network down')),
        db: db,
        googleSignIn: google,
      );

      await expectLater(
        failing.signIn('ada@example.com', 'secret123'),
        throwsA(
          isA<AuthException>().having(
            (error) => error.message,
            'message',
            'Sign in failed. Please try again.',
          ),
        ),
      );
    });
  });

  group('signInWithGoogle', () {
    test('returns null when the user cancels', () async {
      when(() => google.signIn()).thenAnswer((_) async => null);

      final result = await service.signInWithGoogle();

      expect(result, isNull);
      expect(service.currentUser, isNull);
      verify(() => google.signIn()).called(1);
    });

    test('forwards tokens and provisions a profile', () async {
      final account = MockGoogleSignInAccount();
      final details = MockGoogleSignInAuthentication();
      final recordingAuth = _RecordingAuth(
        mockUser: MockUser(
          uid: 'google-1',
          email: 'grace@example.com',
          displayName: 'Grace Hopper',
        ),
      );
      final googleService = AuthService(
        auth: recordingAuth,
        db: db,
        googleSignIn: google,
      );
      when(() => google.signIn()).thenAnswer((_) async => account);
      when(() => account.authentication).thenAnswer((_) async => details);
      when(() => details.accessToken).thenReturn('access-token');
      when(() => details.idToken).thenReturn('id-token');

      var notifications = 0;
      googleService.addListener(() => notifications++);

      final user = await googleService.signInWithGoogle();

      expect(user?.id, 'google-1');
      expect(user?.email, 'grace@example.com');
      expect(user?.displayName, 'Grace Hopper');
      expect(notifications, 1);

      final credential = recordingAuth.lastCredential as OAuthCredential?;
      expect(credential?.accessToken, 'access-token');
      expect(credential?.idToken, 'id-token');

      final data = (await db.collection('users').doc('google-1').get()).data();
      expect(data?['displayName'], 'Grace Hopper');
      expect(data?['email'], 'grace@example.com');
    });

    test('translates FirebaseAuthException into AuthException', () async {
      final account = MockGoogleSignInAccount();
      final details = MockGoogleSignInAuthentication();
      final failing = AuthService(
        auth: _ThrowingAuth(
          _AuthError('account-exists-with-different-credential'),
        ),
        db: db,
        googleSignIn: google,
      );
      when(() => google.signIn()).thenAnswer((_) async => account);
      when(() => account.authentication).thenAnswer((_) async => details);
      when(() => details.accessToken).thenReturn('access-token');
      when(() => details.idToken).thenReturn('id-token');

      await expectLater(
        failing.signInWithGoogle(),
        throwsA(
          isA<AuthException>().having(
            (error) => error.message,
            'message',
            'An account already exists with a different sign-in method.',
          ),
        ),
      );
    });

    test('wraps unexpected errors in AuthException', () async {
      when(() => google.signIn()).thenThrow(StateError('popup failed'));

      await expectLater(
        service.signInWithGoogle(),
        throwsA(
          isA<AuthException>().having(
            (error) => error.message,
            'message',
            'Google sign-in failed. Please try again.',
          ),
        ),
      );
    });

    test('wraps profile read failures in a generic AuthException', () async {
      final account = MockGoogleSignInAccount();
      final details = MockGoogleSignInAuthentication();
      final failing = AuthService(
        auth: _RecordingAuth(mockUser: ada),
        db: _ThrowingFirestore(),
        googleSignIn: google,
      );
      when(() => google.signIn()).thenAnswer((_) async => account);
      when(() => account.authentication).thenAnswer((_) async => details);
      when(() => details.accessToken).thenReturn('access-token');
      when(() => details.idToken).thenReturn('id-token');

      await expectLater(
        failing.signInWithGoogle(),
        throwsA(
          isA<AuthException>().having(
            (error) => error.message,
            'message',
            'Google sign-in failed. Please try again.',
          ),
        ),
      );
    });
  });

  group('signOut', () {
    test('clears the session and notifies', () async {
      await service.signIn('ada@example.com', 'secret123');
      when(() => google.signOut()).thenAnswer((_) async => null);
      var notifications = 0;
      service.addListener(() => notifications++);

      await service.signOut();

      expect(service.currentUser, isNull);
      expect(await service.isUserLoggedIn(), isFalse);
      expect(notifications, 1);
      verify(() => google.signOut()).called(1);
    });

    test('still signs out of Firebase when Google sign-out fails', () async {
      await service.signIn('ada@example.com', 'secret123');
      when(() => google.signOut()).thenThrow(StateError('google unavailable'));
      var notifications = 0;
      service.addListener(() => notifications++);

      await service.signOut();

      expect(service.currentUser, isNull);
      expect(notifications, 1);
    });
  });

  group('profile updates', () {
    test(
      'getCurrentUserData handles signed-out and signed-in states',
      () async {
        expect(await service.getCurrentUserData(), isNull);

        await db
            .collection('users')
            .doc('user-1')
            .set(
              const UserModel(
                id: 'user-1',
                email: 'ada@example.com',
                displayName: 'Ada Byron',
                points: 15,
              ).toMap(),
            );
        final signedInAuth = MockFirebaseAuth(signedIn: true, mockUser: ada);
        final signedInService = AuthService(
          auth: signedInAuth,
          db: db,
          googleSignIn: google,
        );

        final profile = await signedInService.getCurrentUserData();

        expect(profile?.id, 'user-1');
        expect(profile?.displayName, 'Ada Byron');
        expect(profile?.points, 15);
      },
    );

    test('getCurrentUserData rethrows Firestore errors for retry UI', () async {
      final signedInService = AuthService(
        auth: MockFirebaseAuth(signedIn: true, mockUser: ada),
        db: _ThrowingFirestore(),
        googleSignIn: google,
      );

      await expectLater(
        signedInService.getCurrentUserData(),
        throwsA(isA<Exception>()),
      );
    });

    test('updateUserData persists changes and notifies', () async {
      final signedInAuth = MockFirebaseAuth(signedIn: true, mockUser: ada);
      final signedInService = AuthService(
        auth: signedInAuth,
        db: db,
        googleSignIn: google,
      );
      await db
          .collection('users')
          .doc('user-1')
          .set(
            const UserModel(
              id: 'user-1',
              email: 'ada@example.com',
              displayName: 'Ada',
            ).toMap(),
          );
      var notifications = 0;
      signedInService.addListener(() => notifications++);

      await signedInService.updateUserData(
        const UserModel(
          id: 'user-1',
          email: 'ada@example.com',
          displayName: 'Ada Byron',
          points: 50,
        ),
      );

      final data = (await db.collection('users').doc('user-1').get()).data();
      expect(data?['displayName'], 'Ada Byron');
      expect(data?['points'], 50);
      expect(notifications, 1);
    });

    test(
      'updateUserData writes with merge when the profile is missing',
      () async {
        final signedInAuth = MockFirebaseAuth(signedIn: true, mockUser: ada);
        final signedInService = AuthService(
          auth: signedInAuth,
          db: db,
          googleSignIn: google,
        );

        await signedInService.updateUserData(
          const UserModel(
            id: 'user-1',
            email: 'ada@example.com',
            displayName: 'Ada Byron',
            points: 50,
            isPremium: true,
            maxHabits: 10,
          ),
        );

        final data = (await db.collection('users').doc('user-1').get()).data();
        expect(data?['displayName'], 'Ada Byron');
        expect(data?['points'], 50);
        expect(data?['isPremium'], isTrue);
        expect(data?['maxHabits'], 10);
      },
    );

    test('updatePoints increments stored points and notifies', () async {
      final signedInAuth = MockFirebaseAuth(signedIn: true, mockUser: ada);
      final signedInService = AuthService(
        auth: signedInAuth,
        db: db,
        googleSignIn: google,
      );
      await db
          .collection('users')
          .doc('user-1')
          .set(
            const UserModel(
              id: 'user-1',
              email: 'ada@example.com',
              displayName: 'Ada',
              points: 25,
            ).toMap(),
          );
      var notifications = 0;
      signedInService.addListener(() => notifications++);

      await signedInService.updatePoints(10);
      await signedInService.updatePoints(-5);

      final data = (await db.collection('users').doc('user-1').get()).data();
      expect(data?['points'], 30);
      expect(notifications, 2);
    });

    test('updatePoints is a no-op when signed out', () async {
      await service.updatePoints(10);

      expect(service.currentUser, isNull);
    });

    test(
      'updatePremiumStatus applies the demo toggle and requires auth',
      () async {
        await expectLater(
          service.updatePremiumStatus(true),
          throwsA(
            isA<AuthException>().having(
              (error) => error.message,
              'message',
              contains('signed in'),
            ),
          ),
        );

        final signedInAuth = MockFirebaseAuth(signedIn: true, mockUser: ada);
        final signedInService = AuthService(
          auth: signedInAuth,
          db: db,
          googleSignIn: google,
        );
        await db
            .collection('users')
            .doc('user-1')
            .set(
              const UserModel(
                id: 'user-1',
                email: 'ada@example.com',
                displayName: 'Ada',
              ).toMap(),
            );
        var notifications = 0;
        signedInService.addListener(() => notifications++);

        await signedInService.updatePremiumStatus(true);

        final upgraded = (await db.collection('users').doc('user-1').get())
            .data();
        expect(upgraded?['isPremium'], isTrue);
        expect(upgraded?['maxHabits'], 10);
        expect(notifications, 1);

        await signedInService.updatePremiumStatus(false);

        final downgraded = (await db.collection('users').doc('user-1').get())
            .data();
        expect(downgraded?['isPremium'], isFalse);
        expect(downgraded?['maxHabits'], 3);
        expect(notifications, 2);
      },
    );
  });
}
