import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:makanak/core/utils/bloc/safe_emit_mixin.dart';
import 'package:makanak/core/utils/debouncer.dart';
import 'package:makanak/core/pagination/pagination_status.dart';

import 'package:makanak/features/shops/data/repos/shops_repo.dart';
import 'package:makanak/features/shops/presentation/manager/shops_cubit/shops_state.dart';

class ShopsCubit extends Cubit<ShopsState> with SafeEmitMixin<ShopsState> {
  ShopsCubit(this._shopsRepo) : super(const ShopsInitial());

  final ShopsRepo _shopsRepo;
  final Debouncer _searchDebouncer = Debouncer(
    delay: const Duration(milliseconds: 400),
  );
  String _pendingQuery = '';
  int _requestId = 0;
  int _refreshFailureId = 0;
  int _offset = 0;
  bool _replacing = false;

  ShopsSuccess? get _content =>
      state is ShopsSuccess ? state as ShopsSuccess : null;
  String get appliedQuery => _content?.query ?? '';

  Future<void> fetchShops() {
    _pendingQuery = '';
    return refresh();
  }

  Future<void> retry() => refresh();

  void searchShops(String query) {
    if (query.trim() == _pendingQuery) return;
    _pendingQuery = query.trim();
    _invalidatePages();
    _searchDebouncer.run(refresh);
  }

  void _invalidatePages() {
    _requestId++;
    _replacing = true;
    final current = _content;
    if (current != null && current.pagination.isLoadingMore) {
      safeEmit(
        current.copyWith(
          pagination: current.pagination.copyWith(isLoadingMore: false),
        ),
      );
    }
  }

  Future<void> refresh() async {
    if (isClosed) return;
    _searchDebouncer.cancel();
    _invalidatePages();
    final request = _requestId;
    final current = _content;
    if (current == null) safeEmit(const ShopsLoading());
    final result = await _shopsRepo.fetchShops(query: _pendingQuery);
    if (isClosed || request != _requestId) return;
    _replacing = false;
    result.fold(
      (failure) {
        if (current == null) {
          safeEmit(ShopsFailure(failure));
          return;
        }
        _pendingQuery = current.query;
        safeEmit(
          current.copyWith(
            refreshFailure: failure,
            refreshFailureId: ++_refreshFailureId,
          ),
        );
      },
      (page) {
        _offset = page.consumedCount;
        safeEmit(
          ShopsSuccess(
            page.mergeInto(const [], (item) => item.id),
            query: _pendingQuery,
            pagination: PaginationStatus(hasMore: page.hasMore),
          ),
        );
      },
    );
  }

  Future<void> loadMore() => _loadMore(retry: false);
  Future<void> retryLoadMore() => _loadMore(retry: true);

  Future<void> _loadMore({required bool retry}) async {
    final current = _content;
    if (isClosed || current == null || _replacing) return;
    final status = current.pagination;
    if (!status.hasMore ||
        status.isLoadingMore ||
        retry != (status.loadMoreFailure != null)) {
      return;
    }
    final request = _requestId;
    safeEmit(
      current.copyWith(
        pagination: status.copyWith(isLoadingMore: true, clearFailure: true),
      ),
    );
    final result = await _shopsRepo.fetchShops(
      query: current.query,
      offset: _offset,
    );
    if (isClosed || request != _requestId) return;
    result.fold(
      (failure) {
        safeEmit(
          current.copyWith(
            pagination: status.copyWith(loadMoreFailure: failure),
          ),
        );
      },
      (page) {
        _offset += page.consumedCount;
        safeEmit(
          current.copyWith(
            shops: page.mergeInto(current.shops, (item) => item.id),
            pagination: PaginationStatus(hasMore: page.hasMore),
          ),
        );
      },
    );
  }

  @override
  Future<void> close() {
    _searchDebouncer.dispose();
    return super.close();
  }
}
