import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:makanak/core/errors/database_exception.dart';
import 'package:makanak/core/errors/failure_mapper.dart';
import 'package:makanak/core/errors/failures.dart';
import 'package:makanak/core/pagination/pagination_cursor.dart';
import 'package:makanak/core/pagination/pagination_status.dart';
import 'package:makanak/core/utils/bloc/safe_emit_mixin.dart';
import 'package:makanak/features/notifications/data/models/app_notification_model.dart';
import 'package:makanak/features/notifications/data/repos/notifications_repository.dart';
import 'package:makanak/features/notifications/presentation/notifications_strings.dart';
import 'package:makanak/features/notifications/presentation/manager/notifications_history_cubit/notifications_history_state.dart';

class NotificationsHistoryCubit extends Cubit<NotificationsHistoryState>
    with SafeEmitMixin<NotificationsHistoryState> {
  NotificationsHistoryCubit(this._repository)
    : super(const NotificationsHistoryState(loading: true)) {
    _subscription = _repository.changes.listen(_onChange);
  }

  final NotificationsRepository _repository;
  late final StreamSubscription<NotificationChange> _subscription;
  PaginationCursor? _cursor;
  int _request = 0;
  bool _busy = false;
  bool _pendingSync = false;
  bool _loaded = false;

  int get sessionGeneration => _repository.sessionGeneration;
  bool isCurrentSession(int generation) =>
      !isClosed &&
      _repository.isAuthenticated &&
      generation == sessionGeneration;

  void _onChange(NotificationChange change) {
    if (isClosed) return;
    switch (change) {
      case NotificationSessionChanged():
        _request++;
        _busy = false;
        _loaded = false;
        _pendingSync = false;
        _cursor = null;
        safeEmit(
          NotificationsHistoryState(loading: _repository.isAuthenticated),
        );
        if (_repository.isAuthenticated) unawaited(refresh());
      case NotificationsReceived():
        unawaited(syncIncoming());
      case NotificationsRead(:final id, :final readAt):
        if (!_loaded) return;
        final updated = state.notifications.map(
          (item) =>
              !item.isRead && (id == null || item.id == id)
                  ? item.copyWith(readAt: readAt)
                  : item,
        );
        safeEmit(state.copyWith(notifications: List.unmodifiable(updated)));
    }
  }

  Future<void> fetchNotifications() => refresh();
  Future<void> refresh() => _fetch(append: false);
  Future<void> loadMore() => _fetch(append: true);
  Future<void> retryLoadMore() => _fetch(append: true, retry: true);

  Future<void> _fetch({required bool append, bool retry = false}) async {
    if (isClosed) return;
    if (!_repository.isAuthenticated) {
      safeEmit(const NotificationsHistoryState());
      return;
    }
    final status = state.pagination;
    if (append) {
      if (_busy ||
          _cursor == null ||
          !status.hasMore ||
          status.isLoadingMore ||
          retry != (status.loadMoreFailure != null)) {
        return;
      }
      safeEmit(
        state.copyWith(
          pagination: status.copyWith(isLoadingMore: true, clearFailure: true),
        ),
      );
    } else if (!_loaded) {
      safeEmit(const NotificationsHistoryState(loading: true));
    } else {
      safeEmit(
        state.copyWith(pagination: status.copyWith(isLoadingMore: false)),
      );
    }
    final request = ++_request;
    final generation = sessionGeneration;
    _busy = true;
    try {
      final page = await _repository.fetchNotificationsPage(
        cursor: append ? _cursor : null,
      );
      if (request != _request || !isCurrentSession(generation)) return;
      final items = page.mergeInto(
        append ? state.notifications : const [],
        (item) => item.id,
      );
      _cursor = page.nextCursor;
      _loaded = true;
      safeEmit(
        state.copyWith(
          notifications: items,
          pagination: PaginationStatus(hasMore: page.hasMore),
        ),
      );
    } catch (error) {
      if (request != _request || !isCurrentSession(generation)) return;
      final failure = _mapFailure(error);
      if (!_loaded) {
        safeEmit(NotificationsHistoryState(failure: failure));
      } else if (append) {
        safeEmit(
          state.copyWith(pagination: status.copyWith(loadMoreFailure: failure)),
        );
      } else {
        safeEmit(state.copyWith(refreshFailure: failure));
      }
    } finally {
      _finish(request);
    }
  }

  void _finish(int request) {
    if (request != _request || isClosed) return;
    _busy = false;
    if (_pendingSync) {
      _pendingSync = false;
      unawaited(syncIncoming());
    }
  }

  Future<void> syncIncoming() async {
    if (isClosed || !_repository.isAuthenticated) return;
    if (_busy) {
      _pendingSync = true;
      return;
    }
    if (state.notifications.isEmpty) return refresh();

    final generation = sessionGeneration;
    final request = ++_request;
    final newest = state.notifications.first;
    _busy = true;
    final incoming = <String, AppNotificationModel>{};
    PaginationCursor? before;
    try {
      // Walk the new prefix independently of the cursor for older history.
      do {
        final page = await _repository.fetchNotificationsPage(cursor: before);
        if (request != _request || !isCurrentSession(generation)) return;
        for (final item in page.items) {
          incoming[item.id] = item;
        }
        before = page.nextCursor;
        if (incoming.containsKey(newest.id) ||
            (before != null && before.createdAt.isBefore(newest.createdAt))) {
          break;
        }
      } while (before != null);
      for (final old in state.notifications) {
        final fresh = incoming[old.id];
        if (fresh == null || (old.isRead && !fresh.isRead)) {
          incoming[old.id] = old;
        }
      }
      safeEmit(
        state.copyWith(notifications: List.unmodifiable(incoming.values)),
      );
    } catch (error) {
      if (request == _request && isCurrentSession(generation)) {
        safeEmit(state.copyWith(refreshFailure: _mapFailure(error)));
      }
    } finally {
      _finish(request);
    }
  }

  Future<void> markAsRead(AppNotificationModel notification) async {
    final generation = sessionGeneration;
    if (notification.isRead || !isCurrentSession(generation)) return;
    try {
      await _repository.markAsRead(notification.id);
    } catch (error) {
      if (isCurrentSession(generation)) {
        safeEmit(state.copyWith(refreshFailure: _mapFailure(error)));
      }
    }
  }

  Failure _mapFailure(Object error) =>
      error is DatabaseException
          ? FailureMapper.fromDatabaseException(
            error,
            genericMessage: NotificationsStrings.loadError,
          )
          : const Failure(NotificationsStrings.loadError);

  @override
  Future<void> close() {
    _request++;
    unawaited(_subscription.cancel());
    return super.close();
  }
}
