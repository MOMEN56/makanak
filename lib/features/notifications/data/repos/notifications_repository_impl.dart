import 'dart:async';

import 'package:makanak/core/errors/database_exception.dart';
import 'package:makanak/core/helper/print_helper.dart';
import 'package:makanak/core/services/supabase_request_guard.dart';
import 'package:makanak/core/services/notification_service/notification_event.dart';
import 'package:makanak/core/services/services.dart';
import 'package:makanak/features/notifications/data/models/app_notification_model.dart';
import 'package:makanak/features/notifications/data/repos/notifications_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:makanak/core/pagination/paginated_result.dart';
import 'package:makanak/core/pagination/pagination_cursor.dart';
import 'package:makanak/core/pagination/pagination_config.dart';

class SupabaseNotificationsRepository implements NotificationsRepository {
  SupabaseNotificationsRepository(this._client, PushNotificationService push) {
    _userId = _currentUser;
    _pushSubscription = push.notificationEvents.listen((_) {
      if (!isAuthenticated) return;
      _changes.add(const NotificationsReceived());
      if (!_latestEvents.hasListener) _hasLatest = false;
      _refreshLatest();
    });
    _authSubscription = _client.auth.onAuthStateChange.listen(
      (event) {
        _syncAccount(force: event.event == AuthChangeEvent.signedOut);
      },
      onError: (Object error) {
        PrintHelper.warning(
          'Notification auth stream interrupted.',
          tag: 'Notifications',
        );
        _syncAccount();
      },
    );
  }

  static const _columns = 'id, title, body, type, data, read_at, created_at';
  final SupabaseClient _client;
  final _changes = StreamController<NotificationChange>.broadcast(sync: true);
  final _latestEvents = StreamController<AppNotificationModel?>.broadcast();
  late final StreamSubscription<NotificationEvent> _pushSubscription;
  late final StreamSubscription<AuthState> _authSubscription;
  String? _userId;
  int _generation = 0;
  int _readRevision = 0;
  int _latestRequest = 0;
  bool _disposed = false;
  AppNotificationModel? _latest;
  bool _hasLatest = false;
  Future<AppNotificationModel?>? _fetchingLatest;
  bool _refreshAgain = false;

  String? get _currentUser => _client.auth.currentSession?.user.id;
  @override
  int get sessionGeneration => _generation;
  @override
  bool get isAuthenticated =>
      !_disposed && _userId != null && _userId == _currentUser;
  @override
  Stream<NotificationChange> get changes => _changes.stream;

  bool _valid(int generation) => isAuthenticated && generation == _generation;

  void _syncAccount({bool force = false}) {
    if (_disposed || (!force && _userId == _currentUser)) return;
    _userId = _currentUser;
    _generation++;
    _latestRequest++;
    _latest = null;
    _hasLatest = false;
    _fetchingLatest = null;
    _refreshAgain = false;
    _latestEvents.add(null);
    _changes.add(const NotificationSessionChanged());
    _refreshLatest();
  }

  @override
  Stream<AppNotificationModel?> watchLatestNotification() =>
      Stream.multi((sink) {
        final subscription = _latestEvents.stream.listen(
          sink.add,
          onError: sink.addError,
          onDone: sink.close,
        );
        sink.onCancel = subscription.cancel;
        if (_hasLatest && isAuthenticated) sink.add(_latest);
        if (!isAuthenticated) sink.add(null);
        if (!_hasLatest && isAuthenticated && _fetchingLatest == null) {
          _refreshLatest();
        }
      });

  void _refreshLatest() {
    if (!_latestEvents.hasListener || !isAuthenticated) return;
    if (_fetchingLatest != null) {
      _refreshAgain = true;
      return;
    }
    final generation = _generation;
    unawaited(
      fetchLatestNotification().then<void>(
        (_) {},
        onError: (Object error) {
          if (!_valid(generation)) return;
          if (!_hasLatest) {
            _latestEvents.addError(
              const DatabaseException('Unable to load notifications'),
            );
          }
          PrintHelper.warning(
            'Latest notification refresh failed.',
            tag: 'Notifications',
          );
        },
      ),
    );
  }

  @override
  Future<AppNotificationModel?> fetchLatestNotification() {
    if (!isAuthenticated) return Future.value();
    final active = _fetchingLatest;
    if (active != null) return active;
    final request = ++_latestRequest;
    final generation = _generation;
    return _fetchingLatest = _rows(limit: 1)
        .then((rows) {
          if (!_valid(generation)) return null;
          _latest =
              rows.isEmpty ? null : AppNotificationModel.fromJson(rows.single);
          _hasLatest = true;
          _latestEvents.add(_latest);
          return _latest;
        })
        .whenComplete(() {
          if (request != _latestRequest) return;
          _fetchingLatest = null;
          if (_refreshAgain) {
            _refreshAgain = false;
            _refreshLatest();
          }
        });
  }

  @override
  Future<List<AppNotificationModel>> fetchNotifications({
    int limit = 50,
  }) async {
    final rows = await _rows(limit: limit);
    return List.unmodifiable(rows.map(AppNotificationModel.fromJson));
  }

  @override
  Future<PaginatedResult<AppNotificationModel>> fetchNotificationsPage({
    PaginationCursor? cursor,
  }) async {
    const size = PaginationConfig.notificationsPageSize;
    final rows = await _rows(limit: size + 1, cursor: cursor);
    return PaginatedResult.fromRows(
      rows,
      pageSize: size,
      useCursor: true,
      after: cursor,
      map: AppNotificationModel.fromJson,
    );
  }

  Future<List<Map<String, dynamic>>> _rows({
    required int limit,
    PaginationCursor? cursor,
  }) async {
    final generation = _generation;
    final user = _userId;
    if (user == null || !isAuthenticated) return const [];
    while (_valid(generation)) {
      final revision = _readRevision;
      var query = _client
          .from('notifications')
          .select(_columns)
          .eq('user_id', user);
      if (cursor != null) query = query.or(cursor.olderThanFilter);
      final rows = await _guardedRequest(
        () => query
            .order('created_at', ascending: false)
            .order('id', ascending: false)
            .limit(limit),
      );
      if (!_valid(generation)) return const [];
      // A read update may have committed while this older snapshot was in flight.
      if (revision == _readRevision) return rows;
    }
    return const [];
  }

  @override
  Future<void> markAsRead(String notificationId) async {
    final id = notificationId.trim();
    if (id.isEmpty || (_latest?.id == id && _latest!.isRead)) return;
    await _markRead(id);
  }

  @override
  Future<void> markAllAsRead() => _markRead(null);

  Future<void> _markRead(String? id) async {
    final generation = _generation;
    final user = _userId;
    if (user == null || !isAuthenticated) return;
    final readAt = DateTime.now().toUtc();
    await _guardedRequest(() {
      final update = _client
          .from('notifications')
          .update({'read_at': readAt.toIso8601String()})
          .eq('user_id', user)
          .isFilter('read_at', null);
      return id == null ? update : update.eq('id', id);
    });
    if (!_valid(generation)) return;
    _readRevision++;
    final latest = _latest;
    if (latest != null && !latest.isRead && (id == null || latest.id == id)) {
      _latest = latest.copyWith(readAt: readAt);
      _latestEvents.add(_latest);
    }
    _changes.add(NotificationsRead(readAt, id: id));
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    _generation++;
    await _pushSubscription.cancel();
    await _authSubscription.cancel();
    await _latestEvents.close();
    await _changes.close();
  }

  Future<T> _guardedRequest<T>(Future<T> Function() request) async {
    try {
      return await SupabaseRequestGuard.run(request);
    } on PostgrestException catch (error) {
      throw DatabaseException(error.message, code: error.code);
    } on DatabaseException {
      rethrow;
    } catch (_) {
      throw const DatabaseException('Unexpected database error');
    }
  }
}
