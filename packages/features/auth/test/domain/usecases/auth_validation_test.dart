import 'package:architecture/architecture.dart';
import 'package:feature_auth/src/domain/usecases/change_password.dart';
import 'package:feature_auth/src/domain/usecases/delete_account.dart';
import 'package:feature_auth/src/domain/usecases/register.dart';
import 'package:feature_auth/src/domain/usecases/restore_session.dart';
import 'package:feature_auth/src/domain/usecases/sign_in.dart';
import 'package:feature_auth/src/domain/usecases/sign_out.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_contracts/shared_contracts.dart';

import '../../support.dart';

class MockEntitlementsReader extends Mock implements EntitlementsReader {}

void main() {
  late MockAuthRepository repo;
  late MockEntitlementsReader entitlements;

  setUp(() {
    repo = MockAuthRepository();
    entitlements = MockEntitlementsReader();
    when(() => repo.accounts).thenReturn(const []);
  });

  group('SignInUseCase', () {
    test('rejects empty username without hitting repository', () async {
      final result = await SignInUseCase(repo)((username: '', password: 'pw'));

      expect(result, isA<Err<AuthUser>>());
      expect(
        (result as Err<AuthUser>).failure,
        isA<InvalidCredentialsFailure>(),
      );
      verifyZeroInteractions(repo);
    });

    test('rejects empty password without hitting repository', () async {
      final result = await SignInUseCase(repo)((
        username: 'alice',
        password: '',
      ));

      expect(result, isA<Err<AuthUser>>());
      verifyZeroInteractions(repo);
    });

    test('delegates to repository when both fields present', () async {
      when(
        () => repo.signIn(username: 'alice', password: 'pw'),
      ).thenAnswer((_) async => const Ok(testUser));

      final result = await SignInUseCase(repo)((
        username: 'alice',
        password: 'pw',
      ));

      expect(result, isA<Ok<AuthUser>>());
      verify(() => repo.signIn(username: 'alice', password: 'pw')).called(1);
    });

    test('blocks adding a 3rd account on free plan', () async {
      when(() => repo.accounts).thenReturn(const [
        AuthUser(id: 'u1', username: 'alice'),
        AuthUser(id: 'u2', username: 'bob'),
      ]);
      when(
        () => entitlements.hasFeature(PaidFeature.multiAccount),
      ).thenReturn(false);

      final result = await SignInUseCase(repo, entitlements)((
        username: 'charlie',
        password: 'pw',
      ));

      expect(result, isA<Err<AuthUser>>());
      expect(
        (result as Err<AuthUser>).failure,
        isA<FeatureLockedFailure>(),
      );
      verifyNever(() => repo.signIn(username: 'charlie', password: 'pw'));
    });

    test(
      'allows re-signing into existing account when 2 accounts exist on free plan',
      () async {
        when(() => repo.accounts).thenReturn(const [
          AuthUser(id: 'u1', username: 'alice'),
          AuthUser(id: 'u2', username: 'bob'),
        ]);
        when(
          () => entitlements.hasFeature(PaidFeature.multiAccount),
        ).thenReturn(false);
        when(
          () => repo.signIn(username: 'alice', password: 'pw'),
        ).thenAnswer((_) async => const Ok(testUser));

        final result = await SignInUseCase(repo, entitlements)((
          username: 'alice',
          password: 'pw',
        ));

        expect(result, isA<Ok<AuthUser>>());
        verify(() => repo.signIn(username: 'alice', password: 'pw')).called(1);
      },
    );

    test(
      'allows adding a 3rd account when multiAccount feature is unlocked',
      () async {
        when(() => repo.accounts).thenReturn(const [
          AuthUser(id: 'u1', username: 'alice'),
          AuthUser(id: 'u2', username: 'bob'),
        ]);
        when(
          () => entitlements.hasFeature(PaidFeature.multiAccount),
        ).thenReturn(true);
        when(
          () => repo.signIn(username: 'charlie', password: 'pw'),
        ).thenAnswer(
          (_) async => const Ok(AuthUser(id: 'u3', username: 'charlie')),
        );

        final result = await SignInUseCase(repo, entitlements)((
          username: 'charlie',
          password: 'pw',
        ));

        expect(result, isA<Ok<AuthUser>>());
        verify(
          () => repo.signIn(username: 'charlie', password: 'pw'),
        ).called(1);
      },
    );
  });

  group('RegisterUseCase', () {
    test('rejects empty credentials without hitting repository', () async {
      final result = await RegisterUseCase(repo)((username: '', password: ''));

      expect(result, isA<Err<AuthUser>>());
      expect(
        (result as Err<AuthUser>).failure,
        isA<InvalidCredentialsFailure>(),
      );
      verifyZeroInteractions(repo);
    });

    test('blocks registering a 3rd account on free plan', () async {
      when(() => repo.accounts).thenReturn(const [
        AuthUser(id: 'u1', username: 'alice'),
        AuthUser(id: 'u2', username: 'bob'),
      ]);
      when(
        () => entitlements.hasFeature(PaidFeature.multiAccount),
      ).thenReturn(false);

      final result = await RegisterUseCase(repo, entitlements)((
        username: 'charlie',
        password: 'pw',
      ));

      expect(result, isA<Err<AuthUser>>());
      expect(
        (result as Err<AuthUser>).failure,
        isA<FeatureLockedFailure>(),
      );
      verifyNever(() => repo.register(username: 'charlie', password: 'pw'));
    });

    test(
      'allows registering a 3rd account when multiAccount feature is unlocked',
      () async {
        when(() => repo.accounts).thenReturn(const [
          AuthUser(id: 'u1', username: 'alice'),
          AuthUser(id: 'u2', username: 'bob'),
        ]);
        when(
          () => entitlements.hasFeature(PaidFeature.multiAccount),
        ).thenReturn(true);
        when(
          () => repo.register(username: 'charlie', password: 'pw'),
        ).thenAnswer(
          (_) async => const Ok(AuthUser(id: 'u3', username: 'charlie')),
        );

        final result = await RegisterUseCase(repo, entitlements)((
          username: 'charlie',
          password: 'pw',
        ));

        expect(result, isA<Ok<AuthUser>>());
        verify(
          () => repo.register(username: 'charlie', password: 'pw'),
        ).called(1);
      },
    );
  });

  group('ChangePasswordUseCase', () {
    test('rejects empty currentPassword', () async {
      final result = await ChangePasswordUseCase(repo)(
        (currentPassword: '', newPassword: 'new'),
      );

      expect(result, isA<Err<void>>());
      expect(
        (result as Err<void>).failure,
        isA<InvalidCredentialsFailure>(),
      );
      verifyZeroInteractions(repo);
    });

    test('rejects empty newPassword', () async {
      final result = await ChangePasswordUseCase(repo)(
        (currentPassword: 'cur', newPassword: ''),
      );

      expect(result, isA<Err<void>>());
      verifyZeroInteractions(repo);
    });
  });

  group('session use cases', () {
    test('DeleteAccountUseCase delegates to repository', () async {
      when(() => repo.deleteAccount()).thenAnswer((_) async => const Ok(null));

      final result = await DeleteAccountUseCase(repo)();

      expect(result, isA<Ok<void>>());
      verify(() => repo.deleteAccount()).called(1);
    });

    test('RestoreSessionUseCase delegates to repository', () async {
      when(
        () => repo.restoreSession(),
      ).thenAnswer((_) async => const Ok(testUser));

      final result = await RestoreSessionUseCase(repo)();

      expect(result, isA<Ok<AuthUser>>());
      verify(() => repo.restoreSession()).called(1);
    });

    test('SignOutUseCase delegates to repository', () async {
      when(() => repo.signOut()).thenAnswer((_) async => const Ok(null));

      final result = await SignOutUseCase(repo)();

      expect(result, isA<Ok<void>>());
      verify(() => repo.signOut()).called(1);
    });

    test('SignOutUseCase maps thrown errors to UnknownFailure', () async {
      when(() => repo.signOut()).thenThrow(Exception('offline'));

      final result = await SignOutUseCase(repo)();

      expect(result, isA<Err<void>>());
      expect((result as Err<void>).failure, isA<UnknownFailure>());
    });
  });
}
