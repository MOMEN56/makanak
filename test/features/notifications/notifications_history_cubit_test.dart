import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:makanak/core/utils/app_strings.dart';
import 'package:makanak/features/notifications/presentation/views/widgets/notifications_history_view_body.dart';
import 'package:makanak/features/notifications/presentation/widgets/notification_list_item.dart';
import 'package:makanak/core/pagination/paginated_result.dart';
import 'package:makanak/core/pagination/pagination_cursor.dart';
import 'package:makanak/features/notifications/data/models/app_notification_model.dart';
import 'package:makanak/features/notifications/data/repos/notifications_repository.dart';
import 'package:makanak/features/notifications/presentation/manager/notifications_history_cubit/notifications_history_cubit.dart';
import '../../support/pagination_fixtures.dart';

class _History extends Fake implements NotificationsRepository {
  final events = StreamController<NotificationChange>.broadcast(sync: true);
  final calls = <PaginationCursor?>[];
  int total = 63;
  bool fail = false;
  Completer<void>? hold;
  @override
  int sessionGeneration = 0;
  @override
  bool isAuthenticated = true;
  @override
  Stream<NotificationChange> get changes => events.stream;

  @override
  Future<PaginatedResult<AppNotificationModel>> fetchNotificationsPage({
    PaginationCursor? cursor,
  }) async {
    calls.add(cursor);
    final rows = historyRows(total, cursor, 21);
    final pending = hold;
    hold = null;
    if (pending != null) await pending.future;
    if (fail) throw Exception();
    return PaginatedResult.fromRows(
      rows,
      pageSize: 20,
      after: cursor,
      useCursor: true,
      map: AppNotificationModel.fromJson,
    );
  }

  @override
  Future<void> markAsRead(String id) async {
    events.add(NotificationsRead(DateTime.utc(2026), id: id));
  }

  void switchAccount(bool loggedIn) {
    isAuthenticated = loggedIn;
    sessionGeneration++;
    events.add(const NotificationSessionChanged());
  }
}

void main() {
  group('NotificationsHistoryCubit', () {
    late _History repo;
    late NotificationsHistoryCubit cubit;
    setUp(() {
      repo = _History();
      cubit = NotificationsHistoryCubit(repo);
      addTearDown(repo.events.close);
      addTearDown(cubit.close);
    });
    test(
      'multiple missed pages during append keep read status and older cursor',
      () async {
        await cubit.fetchNotifications();
        await cubit.markAsRead(cubit.state.notifications.first);
        final hold = repo.hold = Completer<void>();
        final older = cubit.loadMore();
        repo.total = 108;
        final synced = cubit.stream.firstWhere(
          (s) => s.notifications.length == 85,
        );
        repo.events.add(const NotificationsReceived());
        repo.events.add(const NotificationsReceived());
        hold.complete();
        await older;
        await synced;
        expect(cubit.state.notifications.first.id, recordId(108));
        expect(
          cubit.state.notifications
              .singleWhere((n) => n.id == recordId(63))
              .isRead,
          isTrue,
        );
        await cubit.loadMore();
        expect(repo.calls.last?.id, recordId(24));
        expect(
          cubit.state.notifications.map((n) => n.id),
          List.generate(105, (i) => recordId(108 - i)),
        );
        repo.events.add(NotificationsRead(DateTime.utc(2026)));
        expect(cubit.state.notifications.every((n) => n.isRead), isTrue);
      },
    );

    test('error waits for retry with the identical cursor', () async {
      await cubit.fetchNotifications();
      repo.fail = true;
      await cubit.loadMore();
      await cubit.loadMore();
      expect(repo.calls, hasLength(2));
      expect(cubit.state.pagination.loadMoreFailure, isNotNull);
      repo.fail = false;
      await cubit.retryLoadMore();
      expect(repo.calls[1], repo.calls[2]);
      expect(cubit.state.notifications, hasLength(40));
    });

    test(
      'old account response is discarded after logout and sign-in',
      () async {
        final hold = repo.hold = Completer<void>();
        final stale = cubit.fetchNotifications();
        repo.switchAccount(false);
        expect(cubit.state.notifications, isEmpty);
        repo.total = 1;
        final synced = cubit.stream.firstWhere(
          (state) => state.notifications.isNotEmpty,
        );
        repo.switchAccount(true);
        await synced;
        hold.complete();
        await stale;
        expect(cubit.state.notifications.single.id, recordId(1));
      },
    );
    test(
      'closing while loading cancels subscription and ignores result',
      () async {
        final hold = repo.hold = Completer<void>();
        final future = cubit.refresh();
        await cubit.close();
        hold.complete();
        await future;
        expect(repo.events.hasListener, isFalse);
      },
    );
  });
  testWidgets(
    'notifications preserve content on page failure and retry in place',
    (tester) async {
      final repo = _History();
      final cubit = NotificationsHistoryCubit(repo);
      addTearDown(repo.events.close);
      addTearDown(cubit.close);
      await cubit.fetchNotifications();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BlocProvider.value(
              value: cubit,
              child: const NotificationsHistoryViewBody(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(NotificationListItem), findsWidgets);
      await tester.tap(find.byType(NotificationListItem).first);
      await tester.pumpAndSettle();
      expect(cubit.state.notifications.first.isRead, isTrue);
      repo.fail = true;
      final controller =
          tester.widget<ListView>(find.byType(ListView)).controller!;
      controller.jumpTo(controller.position.maxScrollExtent);
      await tester.pumpAndSettle();
      expect(cubit.state.notifications, hasLength(20));
      expect(cubit.state.pagination.loadMoreFailure, isNotNull);
      await tester.ensureVisible(find.text(AppStrings.retry));
      await tester.pumpAndSettle();
      repo.fail = false;
      await tester.tap(find.text(AppStrings.retry));
      await tester.pumpAndSettle();
      expect(cubit.state.notifications, hasLength(40));
      expect(cubit.state.notifications.first.isRead, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
}
