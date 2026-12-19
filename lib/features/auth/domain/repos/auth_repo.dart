import 'package:dartz/dartz.dart';
import 'package:makanak/core/errors/failures.dart';
import 'package:makanak/features/auth/domain/entities/profile_entity.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supa;

class AuthOperationResult {
  const AuthOperationResult({
    this.message,
    this.fallbackFullName,
    this.session,
  });

  final String? message;
  final String? fallbackFullName;
  final supa.Session? session;
}

extension SessionValidity on supa.Session {
  bool get isUsable =>
      user.id.trim().isNotEmpty &&
      accessToken.isNotEmpty &&
      expiresAt != null &&
      !isExpired;

  bool matches(supa.Session? other) =>
      user.id == other?.user.id && accessToken == other?.accessToken;
}

abstract class AuthRepo {
  Stream<supa.AuthState> authStateChanges();

  supa.Session? getCurrentSession();

  Future<Either<Failure, supa.Session?>> validateSession();

  Future<Either<Failure, AuthOperationResult>> signInWithEmailPassword({
    required String email,
    required String password,
  });

  Future<Either<Failure, AuthOperationResult>> signUpWithEmailPassword({
    required String email,
    required String password,
    String? fullName,
  });

  Future<Either<Failure, AuthOperationResult>> signInWithGoogle();

  Future<Either<Failure, ProfileEntity?>> syncProfileForSession(
    supa.Session session, {
    String? fallbackFullName,
  });

  Future<Either<Failure, void>> signOut();
}
