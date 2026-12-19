import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:makanak/core/errors/failures.dart';
import 'package:makanak/core/utils/app_strings.dart';
import 'package:makanak/core/utils/bloc/safe_emit_mixin.dart';
import 'package:makanak/core/helper/print_helper.dart';
import 'package:makanak/features/auth/domain/repos/auth_repo.dart';
import 'package:makanak/features/auth/presentation/manager/auth_cubit/auth_state.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supa;

class AuthCubit extends Cubit<AuthState> with SafeEmitMixin<AuthState> {
  AuthCubit(this._authRepo) : super(const AuthLoading());

  final AuthRepo _authRepo;

  StreamSubscription<supa.AuthState>? _authStateSubscription;
  int _revision = 0;
  supa.Session? _verified;
  supa.Session? _checking;
  supa.Session? _duringSignIn;
  bool _signingIn = false;

  String? get authenticatedUserId {
    final session = _verified;
    if (state is! AuthAuthenticated ||
        session == null ||
        !session.matches(_authRepo.getCurrentSession()) ||
        !session.isUsable) {
      return null;
    }
    return session.user.id;
  }

  Future<void> initialize() async {
    if (_authStateSubscription != null || isClosed) return;

    PrintHelper.tag('Auth', 'Initializing session.');
    _authStateSubscription = _authRepo.authStateChanges().listen(
      _onAuthEvent,
      onError: _onAuthError,
    );
    await _checkSession();
  }

  Future<void> retrySession() => _checkSession();

  void _onAuthEvent(supa.AuthState event) {
    PrintHelper.tag('Auth', 'Session event ${event.event.name}.');
    if (event.event == supa.AuthChangeEvent.passwordRecovery) {
      _invalidate(
        const AuthUnauthenticated(
          message: AppStrings.authPasswordRecoveryMessage,
        ),
      );
      return;
    }

    final session = event.session;
    if (event.event == supa.AuthChangeEvent.signedOut || session == null) {
      _invalidate(const AuthUnauthenticated());
      return;
    }

    if (!session.matches(_authRepo.getCurrentSession())) return;
    if (state case AuthLoading(operation: AuthLoadingOperation.signOut)) {
      return;
    }
    if (_signingIn) {
      // Supabase may publish signedIn before the sign-in Future completes.
      _duringSignIn = session;
      return;
    }
    if (session.matches(_checking) || authenticatedUserId != null) return;

    // An in-flight refresh also publishes the session it is about to return.
    final checking = _checking;
    if (event.event == supa.AuthChangeEvent.tokenRefreshed &&
        checking != null &&
        !checking.isUsable &&
        checking.user.id == session.user.id) {
      return;
    }

    if (event.event == supa.AuthChangeEvent.tokenRefreshed &&
        state is AuthAuthenticated &&
        _verified?.user.id == session.user.id &&
        session.isUsable) {
      _verified = session;
      return;
    }
    unawaited(_checkSession());
  }

  void _onAuthError(Object error) {
    PrintHelper.warning(
      'Session stream failed (${error.runtimeType}).',
      tag: 'Auth',
    );
    if (_authRepo.getCurrentSession() == null) {
      _invalidate(const AuthUnauthenticated());
      return;
    }
    if (error is supa.AuthRetryableFetchException) {
      if (authenticatedUserId == null) {
        _invalidate(const AuthCheckFailed(AppStrings.authNetworkError));
      }
      return;
    }
    if (error is supa.AuthSessionMissingException ||
        (error is supa.AuthException &&
            const {'401', '403'}.contains(error.statusCode))) {
      _invalidate(const AuthUnauthenticated());
    } else {
      _invalidate(const AuthCheckFailed(AppStrings.authSessionStartError));
    }
  }

  void _invalidate(AuthState next) {
    _revision++;
    _verified = null;
    _checking = null;
    _signingIn = false;
    _duringSignIn = null;
    safeEmit(next);
  }

  Future<void> _checkSession({String? fallbackFullName}) async {
    final initial = _authRepo.getCurrentSession();
    if (initial == null) {
      _invalidate(const AuthUnauthenticated());
      return;
    }
    final revision = ++_revision;
    _verified = null;
    _checking = initial;
    if (state is! AuthLoading) safeEmit(const AuthLoading());

    try {
      final result = await _authRepo.validateSession();
      if (revision != _revision) return;
      final session = result.getOrElse(() => null);
      if (session == null) {
        _invalidate(
          result.fold(
            (failure) => AuthCheckFailed(failure.message),
            (_) => const AuthUnauthenticated(),
          ),
        );
        return;
      }
      if (!_stillValid(session)) return;

      _checking = session;
      final profileResult = await _authRepo.syncProfileForSession(
        session,
        fallbackFullName: fallbackFullName,
      );
      if (revision != _revision || !_stillValid(session)) return;
      final profile = profileResult.getOrElse(() => null);
      if (profile == null || profile.id != session.user.id) {
        _invalidate(
          AuthCheckFailed(
            profileResult.fold(
              (failure) => failure.message,
              (_) => AppStrings.authProfileSyncError,
            ),
          ),
        );
        return;
      }

      _checking = null;
      _verified = session;
      safeEmit(AuthAuthenticated(profile: profile));
    } catch (error) {
      PrintHelper.warning(
        'Session check failed (${error.runtimeType}).',
        tag: 'Auth',
      );
      if (revision == _revision) {
        _invalidate(const AuthCheckFailed(AppStrings.authSessionStartError));
      }
    }
  }

  bool _stillValid(supa.Session session) {
    final current = _authRepo.getCurrentSession();
    if (current == null) {
      _invalidate(const AuthUnauthenticated());
      return false;
    }
    if (!session.matches(current) || !current.isUsable) {
      _invalidate(const AuthCheckFailed(AppStrings.authSessionStartError));
      return false;
    }
    return true;
  }

  Future<void> signInWithEmailPassword({
    required String email,
    required String password,
  }) => _signIn(
    const AuthLoading(
      message: AppStrings.authSignInLoading,
      operation: AuthLoadingOperation.signIn,
    ),
    () => _authRepo.signInWithEmailPassword(email: email, password: password),
  );

  Future<void> signUpWithEmailPassword({
    required String email,
    required String password,
    String? fullName,
  }) => _signIn(
    const AuthLoading(
      message: AppStrings.authSignUpLoading,
      operation: AuthLoadingOperation.signUp,
    ),
    () => _authRepo.signUpWithEmailPassword(
      email: email,
      password: password,
      fullName: fullName,
    ),
  );

  Future<void> signInWithGoogle() => _signIn(
    const AuthLoading(
      message: AppStrings.authGoogleLoading,
      operation: AuthLoadingOperation.google,
    ),
    _authRepo.signInWithGoogle,
  );

  Future<void> _signIn(
    AuthLoading loading,
    Future<Either<Failure, AuthOperationResult>> Function() request,
  ) async {
    if (state is AuthLoading || isClosed) return;
    _invalidate(loading);
    final revision = _revision;
    _signingIn = true;
    final result = await request();
    if (revision != _revision) return;

    _signingIn = false;
    final event = _duringSignIn;
    _duringSignIn = null;
    final response = result.fold<AuthOperationResult?>(
      (_) => null,
      (data) => data,
    );
    final current = _authRepo.getCurrentSession();
    final responseMatches = response?.session?.matches(current) == true;
    if (responseMatches || event?.matches(current) == true) {
      await _checkSession(
        fallbackFullName: responseMatches ? response?.fallbackFullName : null,
      );
      return;
    }
    safeEmit(
      result.fold(
        (failure) =>
            AuthUnauthenticated(message: failure.message, isError: true),
        (data) => AuthUnauthenticated(message: data.message),
      ),
    );
  }

  Future<void> signOut() async {
    if (state is AuthLoading || isClosed) return;
    _invalidate(
      const AuthLoading(
        message: AppStrings.authSignOutLoading,
        operation: AuthLoadingOperation.signOut,
      ),
    );
    final revision = _revision;
    final result = await _authRepo.signOut();
    if (revision != _revision) return;
    safeEmit(
      result.fold(
        (failure) =>
            AuthUnauthenticated(message: failure.message, isError: true),
        (_) => const AuthUnauthenticated(),
      ),
    );
  }

  void clearMessage() {
    if (state case AuthUnauthenticated(hasMessage: true)) {
      emit(const AuthUnauthenticated());
    }
  }

  @override
  void onChange(Change<AuthState> change) {
    PrintHelper.tag(
      'Auth',
      '${change.currentState.runtimeType} -> ${change.nextState.runtimeType}',
    );
    super.onChange(change);
  }

  @override
  Future<void> close() async {
    _revision++;
    await _authStateSubscription?.cancel();
    return super.close();
  }
}
