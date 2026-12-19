import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:makanak/core/services/google_sign_in_service.dart';
import 'package:makanak/core/services/notification_service/push_notification_service.dart';
import 'package:makanak/core/services/supabase_auth_service.dart';
import 'package:makanak/core/utils/app_strings.dart';
import 'package:makanak/features/auth/data/data_sources/profile_remote_data_source.dart';
import 'package:makanak/features/auth/data/repos/auth_repo_impl.dart';
import 'package:makanak/features/auth/presentation/manager/auth_cubit/auth_cubit.dart';
import 'package:makanak/features/auth/presentation/manager/auth_cubit/auth_state.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supa;

import 'support/fake_auth_repo.dart' show session;

class _Supabase extends Fake implements SupabaseAuthService {
  final events = StreamController<supa.AuthState>.broadcast(sync: true);
  @override
  Stream<supa.AuthState> get onAuthStateChange => events.stream;
  @override
  supa.Session? currentSession;
  Object? refreshError;
  Object? validationError;
  int refreshed = 0;
  int verified = 0;
  bool confirmEmail = false;

  @override
  Future<supa.Session?> refreshSession() async {
    refreshed++;
    if (refreshError != null) throw refreshError!;
    currentSession = session();
    events.add(
      supa.AuthState(supa.AuthChangeEvent.tokenRefreshed, currentSession),
    );
    return currentSession;
  }

  @override
  Future<String?> fetchUserId(supa.Session session) async {
    verified++;
    if (validationError != null) throw validationError!;
    return session.user.id;
  }

  @override
  Future<void> discardInvalidSession() async {
    currentSession = null;
    events.add(const supa.AuthState(supa.AuthChangeEvent.signedOut, null));
  }

  supa.AuthResponse _login() {
    currentSession = session();
    events.add(supa.AuthState(supa.AuthChangeEvent.signedIn, currentSession));
    return supa.AuthResponse(session: currentSession);
  }

  @override
  Future<supa.AuthResponse> signInWithEmailPassword({
    required String email,
    required String password,
  }) async => _login();
  @override
  Future<supa.AuthResponse> signUpWithEmailPassword({
    required String email,
    required String password,
    String? fullName,
  }) async => confirmEmail ? supa.AuthResponse() : _login();
  @override
  Future<supa.AuthResponse> signInWithGoogleTokens({
    required String accessToken,
    required String idToken,
  }) async => _login();
}

class _Profiles extends Fake implements ProfileRemoteDataSource {
  int writes = 0;
  @override
  Future<Map<String, dynamic>?> fetchProfileById(String id) async => null;
  @override
  Future<Map<String, dynamic>> upsertProfile(Map<String, dynamic> data) async {
    writes++;
    return data;
  }
}

class _Push extends Fake implements PushNotificationService {}

class _GoogleCredentials extends Fake implements GoogleSignInAuthentication {
  @override
  String get accessToken => 'test';
  @override
  String get idToken => 'test';
}

class _Google extends Fake implements GoogleSignInService {
  @override
  bool get supportsNativeSignIn => true;
  @override
  bool get hasNativeServerClientId => true;
  @override
  Future<GoogleNativeSignInResult?> signIn() async => (
    authentication: _GoogleCredentials(),
    fullName: 'Google',
  );
}

void main() {
  late _Supabase auth;
  late _Profiles profiles;
  late AuthCubit cubit;

  setUp(() {
    auth = _Supabase();
    profiles = _Profiles();
    cubit = AuthCubit(AuthRepoImpl(auth, profiles, _Google(), _Push()));
  });

  tearDown(() async {
    await cubit.close();
    await auth.events.close();
  });

  supa.Session expired() =>
      session().copyWith(refreshToken: 'fixture', accessToken: 'old')
        ..expiresAt = 1;

  test(
    'an expired session refreshes before verification and profile sync',
    () async {
      auth.currentSession = expired();
      final ready = cubit.stream.firstWhere((s) => s is AuthAuthenticated);
      await cubit.initialize();
      await ready;
      expect(auth.refreshed, 1);
      expect(auth.verified, 1);
      expect(profiles.writes, 1);
      expect(cubit.authenticatedUserId, 'first');
    },
  );

  test('server rejects a locally unexpired session', () async {
    auth.currentSession = session();
    auth.validationError = const supa.AuthException(
      'invalid',
      statusCode: '401',
    );
    await cubit.initialize();
    expect(cubit.state, isA<AuthUnauthenticated>());
    expect(auth.currentSession, isNull);
    expect(profiles.writes, 0);
  });

  test('a revoked refresh token returns to login', () async {
    auth.currentSession = expired();
    auth.refreshError = const supa.AuthException(
      'invalid',
      code: 'refresh_token_not_found',
    );
    await cubit.initialize();
    expect(cubit.state, isA<AuthUnauthenticated>());
    expect(auth.currentSession, isNull);
    expect(profiles.writes, 0);
  });

  test('temporary refresh failure keeps credentials for retry', () async {
    auth.currentSession = expired();
    auth.refreshError = supa.AuthRetryableFetchException(message: 'offline');
    await cubit.initialize();
    expect(cubit.state, const AuthCheckFailed(AppStrings.authNetworkError));
    expect(auth.currentSession, isNotNull);
    expect(cubit.authenticatedUserId, isNull);
    auth.refreshError = null;
    final ready = cubit.stream.firstWhere((s) => s is AuthAuthenticated);
    await cubit.retrySession();
    await ready;
    expect(cubit.authenticatedUserId, 'first');
  });

  test('existing installation validates a restored session', () async {
    auth.currentSession = session();
    await cubit.initialize();
    expect(auth.verified, 1);
    expect(auth.refreshed, 0);
    expect(cubit.authenticatedUserId, 'first');
  });

  test('email login verifies the session and syncs only once', () async {
    await cubit.initialize();
    await cubit.signInWithEmailPassword(
      email: 'test@example.invalid',
      password: 'fixture',
    );
    expect(cubit.authenticatedUserId, 'first');
    expect(profiles.writes, 1);
  });

  test('Google native sign-in keeps the display name', () async {
    await cubit.initialize();
    await cubit.signInWithGoogle();
    expect((cubit.state as AuthAuthenticated).profile.fullName, 'Google');
    expect(profiles.writes, 1);
  });

  test('sign-up creates a profile and authenticates', () async {
    await cubit.initialize();
    await cubit.signUpWithEmailPassword(
      email: 'test@example.invalid',
      password: 'fixture',
      fullName: 'Name',
    );
    expect((cubit.state as AuthAuthenticated).profile.fullName, 'Name');
    expect(profiles.writes, 1);
  });

  test('sign-up awaiting email confirmation stays signed out', () async {
    auth.confirmEmail = true;
    await cubit.initialize();
    await cubit.signUpWithEmailPassword(
      email: 'test@example.invalid',
      password: 'fixture',
    );
    expect(
      cubit.state,
      const AuthUnauthenticated(message: AppStrings.authSignUpConfirmMessage),
    );
    expect(profiles.writes, 0);
  });
}
