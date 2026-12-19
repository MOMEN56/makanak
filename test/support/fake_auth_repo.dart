import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:makanak/core/errors/failures.dart';
import 'package:makanak/features/auth/domain/entities/profile_entity.dart';
import 'package:makanak/features/auth/domain/repos/auth_repo.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supa;

supa.Session session([String id = 'first']) => supa.Session(
  accessToken: 'test-$id',
  tokenType: 'bearer',
  user: supa.User(
    id: id,
    appMetadata: const {},
    userMetadata: const {},
    aud: '',
    createdAt: '',
  ),
)..expiresAt = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600;

class FakeAuthRepo extends Fake implements AuthRepo {
  final events = StreamController<supa.AuthState>.broadcast(sync: true);
  supa.Session? current;
  final syncing = Completer<void>();
  final login = Completer<Either<Failure, AuthOperationResult>>();
  int validations = 0;
  int syncCount = 0;
  final profile = Completer<Either<Failure, ProfileEntity?>>();

  @override
  Stream<supa.AuthState> authStateChanges() => events.stream;

  @override
  supa.Session? getCurrentSession() => current;

  @override
  Future<Either<Failure, supa.Session?>> validateSession() async {
    validations++;
    return right(current);
  }

  @override
  Future<Either<Failure, AuthOperationResult>> signInWithEmailPassword({
    required String email,
    required String password,
  }) => login.future;

  @override
  Future<Either<Failure, AuthOperationResult>> signUpWithEmailPassword({
    required String email,
    required String password,
    String? fullName,
  }) => login.future;

  @override
  Future<Either<Failure, AuthOperationResult>> signInWithGoogle() =>
      login.future;

  @override
  Future<Either<Failure, ProfileEntity?>> syncProfileForSession(
    supa.Session session, {
    String? fallbackFullName,
  }) {
    syncCount++;
    if (session.user.id != 'first') {
      return Future.value(right(ProfileEntity(id: session.user.id)));
    }
    if (!syncing.isCompleted) syncing.complete();
    return profile.future;
  }
}
