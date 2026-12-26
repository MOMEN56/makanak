import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:makanak/core/pagination/pagination_cursor.dart';
import 'package:makanak/core/pagination/pagination_status.dart';
import 'package:makanak/core/services/supabase_auth_service.dart';
import 'package:makanak/core/utils/bloc/safe_emit_mixin.dart';
import 'package:makanak/features/order_history/domain/repos/order_history_repository.dart';
import 'package:makanak/features/order_history/presentation/manager/order_history_cubit/order_history_state.dart';

class OrderHistoryCubit extends Cubit<OrderHistoryState>
    with SafeEmitMixin<OrderHistoryState> {
  OrderHistoryCubit(this._repository, this._auth)
    : super(const OrderHistoryInitial()) {
    _userId = _auth.currentSession?.user.id;
    _authChanges = _auth.onAuthStateChange
        .map((event) => event.session?.user.id)
        .listen(
          _onUserChanged,
          onError:
              (Object error) => _onUserChanged(_auth.currentSession?.user.id),
        );
  }

  final OrderHistoryRepository _repository;
  final SupabaseAuthService _auth;
  late final StreamSubscription<String?> _authChanges;
  String? _userId;
  int _refreshFailureId = 0;
  int _requestId = 0;
  bool _refreshing = false;
  PaginationCursor? _cursor;

  void _onUserChanged(String? userId) {
    if (userId == _userId || isClosed) return;
    _userId = userId;
    _requestId++;
    _cursor = null;
    _refreshing = false;
    safeEmit(const OrderHistoryInitial());
    if (userId != null) unawaited(refresh());
  }

  Future<void> fetchOrders() => refresh();
  Future<void> refresh() => _fetch(append: false);
  Future<void> loadMore() => _fetch(append: true);
  Future<void> retryLoadMore() => _fetch(append: true, retry: true);

  Future<void> _fetch({required bool append, bool retry = false}) async {
    if (isClosed || _userId == null) return;
    final current = state;
    final content = current is OrderHistorySuccess ? current : null;
    if (append) {
      if (content == null || _refreshing || _cursor == null) return;
      final status = content.pagination;
      if (!status.hasMore ||
          status.isLoadingMore ||
          retry != (status.loadMoreFailure != null)) {
        return;
      }
      safeEmit(
        content.copyWith(
          pagination: status.copyWith(isLoadingMore: true, clearFailure: true),
        ),
      );
    } else {
      _refreshing = true;
      if (content == null) {
        safeEmit(const OrderHistoryLoading());
      } else if (content.pagination.isLoadingMore) {
        safeEmit(
          content.copyWith(
            pagination: content.pagination.copyWith(isLoadingMore: false),
          ),
        );
      }
    }
    final request = ++_requestId;
    final result = await _repository.fetchOrders(
      cursor: append ? _cursor : null,
    );
    if (isClosed || request != _requestId) return;
    _refreshing = false;
    if (_userId != _auth.currentSession?.user.id) {
      _onUserChanged(_auth.currentSession?.user.id);
      return;
    }
    result.fold(
      (failure) {
        if (content == null) {
          safeEmit(OrderHistoryFailure(failure));
        } else if (append) {
          safeEmit(
            content.copyWith(
              pagination: content.pagination.copyWith(loadMoreFailure: failure),
            ),
          );
        } else {
          safeEmit(
            content.copyWith(
              pagination: content.pagination.copyWith(isLoadingMore: false),
              refreshFailure: failure,
              refreshFailureId: ++_refreshFailureId,
            ),
          );
        }
      },
      (page) {
        _cursor = page.nextCursor;
        final orders = page.mergeInto(
          append ? content!.orders : const [],
          (order) => order.id,
        );
        safeEmit(
          OrderHistorySuccess(
            orders,
            pagination: PaginationStatus(hasMore: page.hasMore),
          ),
        );
      },
    );
  }

  @override
  Future<void> close() {
    _requestId++;
    unawaited(_authChanges.cancel());
    return super.close();
  }
}
