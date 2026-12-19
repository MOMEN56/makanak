import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:makanak/core/errors/failures.dart';
import 'package:makanak/features/auth/domain/entities/profile_entity.dart';
import 'package:makanak/features/auth/domain/repos/auth_repo.dart';
import 'package:makanak/features/auth/presentation/manager/auth_cubit/auth_cubit.dart';
import 'package:makanak/features/auth/presentation/manager/auth_cubit/auth_state.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supa;

import 'support/fake_auth_repo.dart';

void main() {
  late FakeAuthRepo repo;
  late AuthCubit cubit;

  setUp(() {
    repo = FakeAuthRepo();
    cubit = AuthCubit(repo);
  });

  tearDown(() async {
    await cubit.close();
    await repo.events.close();
  });

  test('sign-out during startup profile sync beats a late success', () async {
    repo.current = session();
    final initializing = cubit.initialize();
    await repo.syncing.future;
    repo.current = null;
    repo.events.add(const supa.AuthState(supa.AuthChangeEvent.signedOut, null));
    repo.profile.complete(right(const ProfileEntity(id: 'first')));
    await initializing;
    expect(cubit.state, isA<AuthUnauthenticated>());
  });

  test(
    'a failed profile sync cannot manufacture an authenticated user',
    () async {
      repo.current = session();
      repo.profile.complete(left(const Failure('profile')));
      await cubit.initialize();
      expect(cubit.state, isNot(isA<AuthAuthenticated>()));
    },
  );

  test('normal logged-out start does not sync or authenticate', () async {
    await cubit.initialize();
    expect(cubit.state, isA<AuthUnauthenticated>());
    expect(repo.validations, 0);
    expect(cubit.authenticatedUserId, isNull);
  });

  test('an initial session replay does not duplicate sync', () async {
    repo.current = session();
    final init = cubit.initialize();
    repo.events.add(
      supa.AuthState(supa.AuthChangeEvent.initialSession, repo.current),
    );
    repo.profile.complete(right(const ProfileEntity(id: 'first')));
    await init;
    expect(repo.syncCount, 1);
    expect(cubit.authenticatedUserId, 'first');
    repo.current = null;
    expect(cubit.authenticatedUserId, isNull);
  });

  test(
    'a newer sign-in wins during initialization even if old sync finishes last',
    () async {
      repo.current = session();
      final init = cubit.initialize();
      await repo.syncing.future;
      final next = cubit.stream.firstWhere((s) => s is AuthAuthenticated);
      repo.current = session('second');
      repo.events.add(
        supa.AuthState(supa.AuthChangeEvent.signedIn, repo.current),
      );
      await next;
      repo.profile.complete(right(const ProfileEntity(id: 'first')));
      await init;
      expect(cubit.authenticatedUserId, 'second');
    },
  );

  test('an invalidation error cancels profile sync', () async {
    repo.current = session();
    final init = cubit.initialize();
    await repo.syncing.future;
    repo.events.addError(
      const supa.AuthException('invalid', statusCode: '401'),
    );
    repo.profile.complete(right(const ProfileEntity(id: 'first')));
    await init;
    expect(cubit.state, isA<AuthUnauthenticated>());
  });

  test('loss of session without a stream event blocks a late result', () async {
    repo.current = session();
    final init = cubit.initialize();
    await repo.syncing.future;
    repo.current = null;
    repo.profile.complete(right(const ProfileEntity(id: 'first')));
    await init;
    expect(cubit.state, isA<AuthUnauthenticated>());
  });

  test(
    'OAuth callback before the browser launch completes is retained',
    () async {
      await cubit.initialize();
      final signIn = cubit.signInWithGoogle();
      repo.current = session('google');
      repo.events.add(
        supa.AuthState(supa.AuthChangeEvent.signedIn, repo.current),
      );
      repo.login.complete(
        right(const AuthOperationResult(message: 'continue')),
      );
      await signIn;
      expect(cubit.authenticatedUserId, 'google');
    },
  );

  test('a sign-out during Google login invalidates its response', () async {
    await cubit.initialize();
    final signIn = cubit.signInWithGoogle();
    repo.events.add(const supa.AuthState(supa.AuthChangeEvent.signedOut, null));
    repo.login.complete(right(AuthOperationResult(session: session('google'))));
    await signIn;
    expect(cubit.state, isA<AuthUnauthenticated>());
  });
}
