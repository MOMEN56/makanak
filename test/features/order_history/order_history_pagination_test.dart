import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:makanak/core/utils/app_spacing.dart';
import 'package:makanak/core/utils/app_strings.dart';
import 'package:makanak/features/order_history/presentation/views/widgets/order_history_view_body.dart';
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
  group('OrderHistoryCubit', () {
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
  });
  testWidgets(
    'order retry stays above the navigation bar and waits for an active tab',
    (tester) async {
      final auth = _Auth();
      final remote = _Orders();
      final cubit = OrderHistoryCubit(OrderHistoryRepositoryImpl(remote), auth);
      addTearDown(auth.changes.close);
      addTearDown(cubit.close);
      await cubit.fetchOrders();
      const inset = AppSpacing.buttonBottomExtraGapWithLiquidGlassNavigation;
      Widget screen(bool active) => MaterialApp(
        home: Scaffold(
          body: BlocProvider.value(
            value: cubit,
            child: OrderHistoryViewBody(
              isActive: active,
              bottomContentPadding: inset,
            ),
          ),
        ),
      );
      await tester.pumpWidget(screen(false));
      await tester.pumpAndSettle();
      final controller =
          tester.widget<ListView>(find.byType(ListView)).controller!;
      controller.jumpTo(controller.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(remote.calls, hasLength(1));
      remote.corrupt = true;
      await tester.pumpWidget(screen(true));
      await tester.pumpAndSettle();
      expect(remote.calls, hasLength(2));
      controller.jumpTo(controller.position.maxScrollExtent);
      await tester.pumpAndSettle();
      final retry = find.text(AppStrings.retry);
      expect(
        tester.getBottomLeft(retry).dy,
        lessThan(controller.position.viewportDimension - inset),
      );
      remote.corrupt = false;
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect((cubit.state as OrderHistorySuccess).orders, hasLength(40));
      expect(remote.calls.last, remote.calls[1]);
    },
  );
}
