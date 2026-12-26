import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:makanak/core/pagination/pagination_cursor.dart';
import 'package:makanak/core/services/supabase_auth_service.dart';
import 'package:makanak/features/order_history/data/data_sources/orders_remote_data_source.dart';
import 'package:makanak/features/order_history/data/repos/order_history_repository_impl.dart';
import 'package:makanak/features/order_history/presentation/manager/order_history_cubit/order_history_cubit.dart';
import 'package:makanak/features/order_history/presentation/manager/order_history_cubit/order_history_state.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../support/fake_auth_repo.dart';
import '../../support/pagination_fixtures.dart';

class _Auth extends Fake implements SupabaseAuthService {
  final changes = StreamController<AuthState>.broadcast(sync: true);
  @override
  Session? currentSession = session();
  @override
  Stream<AuthState> get onAuthStateChange => changes.stream;
}

class _Orders extends Fake implements OrdersRemoteDataSource {
  final calls = <PaginationCursor?>[];
  bool corrupt = false;
  Completer<void>? wait;
  @override
  Future<List<Map<String, dynamic>>> fetchUserOrders({
    PaginationCursor? cursor,
    required int limit,
  }) async {
    calls.add(cursor);
    final hold = wait;
    wait = null;
    if (hold != null) await hold.future;
    final rows = historyRows(41, cursor, limit);
    if (corrupt) rows.first['created_at'] = null;
    return rows;
  }
}

void main() {
  late _Auth auth;
  late _Orders remote;
  late OrderHistoryCubit cubit;
  OrderHistorySuccess content() => cubit.state as OrderHistorySuccess;
  setUp(() {
    auth = _Auth();
    remote = _Orders();
    cubit = OrderHistoryCubit(OrderHistoryRepositoryImpl(remote), auth);
    addTearDown(auth.changes.close);
    addTearDown(cubit.close);
  });
  test(
    'timestamp ties, failed cursor validation, retry and last page',
    () async {
      await cubit.fetchOrders();
      expect(content().orders, hasLength(20));
      remote.corrupt = true;
      await cubit.loadMore();
      expect(content().pagination.loadMoreFailure, isNotNull);
      expect(remote.calls.last?.id, recordId(22));
      remote.corrupt = false;
      await cubit.retryLoadMore();
      expect(remote.calls.last, remote.calls[1]);
      await cubit.loadMore();
      expect(
        content().orders.map((e) => e.id),
        List.generate(41, (i) => recordId(41 - i)),
      );
      expect(content().pagination.hasMore, isFalse);
    },
  );
  test('refresh invalidates append, logout invalidates refresh', () async {
    await cubit.fetchOrders();
    final hold = remote.wait = Completer<void>();
    final stale = cubit.loadMore();
    await cubit.refresh();
    hold.complete();
    await stale;
    expect(content().orders, hasLength(20));
    final pending = remote.wait = Completer<void>();
    final old = cubit.refresh();
    auth.currentSession = null;
    auth.changes.add(const AuthState(AuthChangeEvent.signedOut, null));
    pending.complete();
    await old;
    expect(cubit.state, isA<OrderHistoryInitial>());
  });
}
