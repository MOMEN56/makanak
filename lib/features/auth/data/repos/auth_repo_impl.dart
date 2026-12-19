import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/services.dart';
import 'package:makanak/core/errors/database_exception.dart';
import 'package:makanak/core/errors/failures.dart';
import 'package:makanak/core/helper/print_helper.dart';
import 'package:makanak/core/services/request_timeout.dart';
import 'package:makanak/core/utils/app_strings.dart';
import 'package:makanak/core/services/google_sign_in_service.dart';
import 'package:makanak/core/services/services.dart';
import 'package:makanak/core/services/supabase_auth_service.dart';
import 'package:makanak/features/auth/data/data_sources/profile_remote_data_source.dart';
import 'package:makanak/features/auth/data/models/profile_model.dart';
import 'package:makanak/features/auth/data/utils/auth_error_mapper.dart';
import 'package:makanak/features/auth/data/utils/auth_logger.dart';
import 'package:makanak/features/auth/domain/entities/profile_entity.dart';
import 'package:makanak/features/auth/domain/repos/auth_repo.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supa;

class AuthRepoImpl implements AuthRepo {
  const AuthRepoImpl(
    this._authService,
    this._profileRemoteDataSource,
    this._googleSignInService,
    this._pushNotificationService,
  );

  final SupabaseAuthService _authService;
  final ProfileRemoteDataSource _profileRemoteDataSource;
  final GoogleSignInService _googleSignInService;
  final PushNotificationService _pushNotificationService;

  @override
  Stream<supa.AuthState> authStateChanges() => _authService.onAuthStateChange;

  @override
  supa.Session? getCurrentSession() => _authService.currentSession;

  @override
  Future<Either<Failure, supa.Session?>> validateSession() async {
    final initial = getCurrentSession();
    if (initial == null) return right(null);
    supa.Session session = initial;

    try {
      if (!session.isUsable) {
        if (session.refreshToken?.isNotEmpty != true) {
          return _discardInvalid(session);
        }
        PrintHelper.tag('Auth', 'Refreshing expired or malformed session.');
        final refreshed = await _authService.refreshSession().timeout(
          RequestTimeout.normal,
        );
        if (refreshed == null ||
            !refreshed.isUsable ||
            refreshed.user.id != session.user.id) {
          return _discardInvalid(session);
        }
        session = refreshed;
        PrintHelper.tag('Auth', 'Session refreshed.');
      }

      if (!session.matches(getCurrentSession())) return right(null);
      final id = await _authService
          .fetchUserId(session)
          .timeout(RequestTimeout.normal);
      if (!session.matches(getCurrentSession())) return right(null);
      if (id != session.user.id) return _discardInvalid(session);
      PrintHelper.tag('Auth', 'Session verified.');
      return right(session);
    } on supa.AuthException catch (error) {
      AuthLogger.logFailure('Session validation', error);
      if (error is supa.AuthRetryableFetchException) {
        return left(const Failure.network(AppStrings.authNetworkError));
      }
      if (error is supa.AuthSessionMissingException ||
          const {'400', '401', '403'}.contains(error.statusCode) ||
          const {
            'bad_jwt',
            'session_not_found',
            'refresh_token_not_found',
            'refresh_token_already_used',
            'user_not_found',
            'session_expired',
          }.contains(error.code)) {
        return _discardInvalid(session);
      }
      return left(const Failure(AppStrings.authSessionStartError));
    } on TimeoutException catch (error) {
      AuthLogger.logFailure('Session validation', error);
      return left(const Failure.network(AppStrings.authNetworkError));
    } catch (error) {
      AuthLogger.logFailure('Session validation', error);
      return left(const Failure(AppStrings.authSessionStartError));
    }
  }

  Future<Either<Failure, supa.Session?>> _discardInvalid(
    supa.Session session,
  ) async {
    if (session.matches(getCurrentSession())) {
      PrintHelper.warning('Discarding rejected session.', tag: 'Auth');
      try {
        await _authService.discardInvalidSession().timeout(
          RequestTimeout.normal,
        );
      } catch (error) {
        AuthLogger.logFailure('Clearing rejected session', error);
      }
    }
    return right(null);
  }

  @override
  Future<Either<Failure, AuthOperationResult>> signInWithEmailPassword({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _authService.signInWithEmailPassword(
        email: email,
        password: password,
      );
      final session = response.session;
      if (session == null) {
        return left(const Failure(AppStrings.authSessionStartError));
      }

      return right(AuthOperationResult(session: session));
    } on supa.AuthException catch (error) {
      AuthLogger.logFailure('Email sign-in', error);
      return left(Failure(AuthErrorMapper.mapAuthError(error)));
    } catch (error) {
      AuthLogger.logFailure('Authentication request', error);
      return left(const Failure(AppStrings.authSignInError));
    }
  }

  @override
  Future<Either<Failure, AuthOperationResult>> signUpWithEmailPassword({
    required String email,
    required String password,
    String? fullName,
  }) async {
    try {
      final response = await _authService.signUpWithEmailPassword(
        email: email,
        password: password,
        fullName: fullName,
      );
      final session = response.session;
      if (session == null) {
        return right(
          const AuthOperationResult(
            message: AppStrings.authSignUpConfirmMessage,
          ),
        );
      }

      return right(
        AuthOperationResult(session: session, fallbackFullName: fullName),
      );
    } on supa.AuthException catch (error) {
      AuthLogger.logFailure('Email sign-up', error);
      return left(Failure(AuthErrorMapper.mapAuthError(error, isSignUp: true)));
    } catch (error) {
      AuthLogger.logFailure('Authentication request', error);
      return left(const Failure(AppStrings.authSignUpError));
    }
  }

  @override
  Future<Either<Failure, AuthOperationResult>> signInWithGoogle() async {
    if (_googleSignInService.supportsNativeSignIn &&
        _googleSignInService.hasNativeServerClientId) {
      return _signInWithGoogleNative();
    }

    if (_googleSignInService.supportsNativeSignIn) {
      AuthLogger.logAuthSetupIssue(
        'Google native sign-in is missing GOOGLE_WEB_CLIENT_ID; using OAuth fallback.',
      );
    }

    final fallbackResult = await _launchGoogleOAuthFallback();
    if (fallbackResult != null) return fallbackResult;

    return left(const Failure(AppStrings.googleSignInStartError));
  }

  Future<Either<Failure, AuthOperationResult>> _signInWithGoogleNative() async {
    if (!_googleSignInService.hasNativeServerClientId) {
      AuthLogger.logAuthSetupIssue(
        'Google native sign-in cannot start without GOOGLE_WEB_CLIENT_ID.',
      );
      return left(const Failure(AppStrings.googleSignInStartError));
    }

    try {
      final nativeSignIn = await _googleSignInService.signIn();
      if (nativeSignIn == null) {
        return right(
          const AuthOperationResult(message: AppStrings.googleSignInCancelled),
        );
      }

      final accessToken = nativeSignIn.authentication.accessToken;
      final idToken = nativeSignIn.authentication.idToken;
      if (accessToken == null || idToken == null) {
        AuthLogger.logAuthSetupIssue(
          'Google native sign-in did not return accessToken/idToken.',
        );
        return left(const Failure(AppStrings.googleSignInCompleteError));
      }

      final response = await _authService.signInWithGoogleTokens(
        accessToken: accessToken,
        idToken: idToken,
      );
      final session = response.session;
      if (session == null) {
        return left(const Failure(AppStrings.googleSignInCompleteError));
      }

      return right(
        AuthOperationResult(
          session: session,
          fallbackFullName: nativeSignIn.fullName,
        ),
      );
    } on PlatformException catch (error) {
      AuthLogger.logFailure('Google platform sign-in', error);
      if (_isGoogleCancellation(error)) {
        return right(
          const AuthOperationResult(message: AppStrings.googleSignInCancelled),
        );
      }
      return left(Failure(AuthErrorMapper.mapGooglePlatformError(error)));
    } on supa.AuthException catch (error) {
      return left(Failure(AuthErrorMapper.mapAuthError(error)));
    } catch (error) {
      AuthLogger.logFailure('Google sign-in', error);
      return left(const Failure(AppStrings.googleSignInError));
    }
  }

  @override
  Future<Either<Failure, ProfileEntity?>> syncProfileForSession(
    supa.Session session, {
    String? fallbackFullName,
  }) async {
    try {
      final user = session.user;
      final existingProfileData = await _profileRemoteDataSource
          .fetchProfileById(user.id);
      if (!session.matches(getCurrentSession()) || !session.isUsable) {
        return left(const Failure(AppStrings.authSessionStartError));
      }
      final existingProfile =
          existingProfileData == null
              ? null
              : ProfileModel.fromJson(existingProfileData);

      final profile = ProfileModel(
        id: user.id,
        fullName:
            _resolveFullName(user, fallbackFullName) ??
            existingProfile?.fullName,
        role: existingProfile?.role ?? 'customer',
      );

      final upsertedProfileData = await _profileRemoteDataSource.upsertProfile(
        profile.toJson(),
      );
      final persistedProfile = ProfileModel.fromJson(upsertedProfileData);
      return right(
        ProfileModel(
          id: persistedProfile.id,
          fullName: persistedProfile.fullName,
          email: user.email,
          avatarUrl: _resolveAvatarUrl(user),
          role: persistedProfile.role,
        ),
      );
    } on DatabaseException catch (e) {
      AuthLogger.logFailure('Profile sync', e);
      if (e.isNetwork) {
        return left(const Failure.network(AppStrings.authNetworkError));
      }
      return left(const Failure(AppStrings.authProfileSyncError));
    } catch (error) {
      AuthLogger.logFailure('Profile sync', error);
      return left(const Failure(AppStrings.authProfileSyncError));
    }
  }

  @override
  Future<Either<Failure, void>> signOut() async {
    try {
      try {
        await _pushNotificationService.detachCurrentDevice();
      } catch (error) {
        AuthLogger.logFailure('Detach device', error);
      }

      await _authService.signOut();
      await _googleSignInService.signOut();
      return right(null);
    } catch (error) {
      AuthLogger.logFailure('Sign out', error);
      return left(const Failure(AppStrings.authSignOutError));
    }
  }

  Future<Either<Failure, AuthOperationResult>?>
  _launchGoogleOAuthFallback() async {
    try {
      final launched = await _authService.signInWithGoogleOAuthFallback();
      if (!launched) {
        return left(const Failure(AppStrings.googleSignInLaunchError));
      }

      return right(
        const AuthOperationResult(
          message: AppStrings.googleOAuthContinueMessage,
        ),
      );
    } on supa.AuthException catch (error) {
      return left(Failure(AuthErrorMapper.mapAuthError(error)));
    } catch (error) {
      AuthLogger.logFailure('Authentication request', error);
      return null;
    }
  }

  bool _isGoogleCancellation(PlatformException error) {
    final code = error.code.toLowerCase();
    final message = (error.message ?? '').toLowerCase();
    return code.contains('cancel') || message.contains('cancel');
  }

  String? _resolveFullName(supa.User user, String? fallbackFullName) {
    final metadata = user.userMetadata;
    final fullName = metadata?['full_name']?.toString().trim();
    final name = metadata?['name']?.toString().trim();
    final displayName = metadata?['display_name']?.toString().trim();
    final fallback = fallbackFullName?.trim();

    for (final candidate in [fullName, name, displayName, fallback]) {
      if (candidate != null && candidate.isNotEmpty) {
        return candidate;
      }
    }

    return null;
  }

  String? _resolveAvatarUrl(supa.User user) {
    final metadata = user.userMetadata;
    final avatarUrl = metadata?['avatar_url']?.toString().trim();
    final picture = metadata?['picture']?.toString().trim();

    for (final candidate in [avatarUrl, picture]) {
      if (candidate != null && candidate.isNotEmpty) {
        return candidate;
      }
    }

    return null;
  }
}
