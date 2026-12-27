import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:makanak/core/services/notification_service/notification_event.dart';
import 'package:makanak/core/services/services.dart';
import 'package:makanak/features/notifications/data/repos/notifications_repository_impl.dart';
import '../../support/pagination_client.dart';
import '../../support/pagination_fixtures.dart';

class _Push extends Fake implements PushNotificationService {
  @override
  Stream<NotificationEvent> get notificationEvents => const Stream.empty();
}

void main() {
  late PaginationClient client;
  late SupabaseNotificationsRepository repo;
  setUp(() async {
    client = PaginationClient();
    await client.start();
    repo = SupabaseNotificationsRepository(client, _Push());
    addTearDown(client.dispose);
    addTearDown(repo.dispose);
  });
  test('history, latest and read updates are independent and scoped', () async {
    client.respond = (uri) {
      final params = uri.queryParameters;
      if (params['limit'] == null) return [];
      return historyRows(
        params.containsKey('or') ? 10 : 31,
        null,
        int.parse(params['limit']!),
      );
    };
    final latest = repo.fetchLatestNotification();
    final first = await repo.fetchNotificationsPage();
    expect((await latest)?.id, recordId(31));
    expect(first.items, hasLength(20));
    final next = await repo.fetchNotificationsPage(cursor: first.nextCursor);
    expect(next.items.first.id, recordId(10));
    expect(
      client.requests.map((e) => e.queryParameters['limit']),
      unorderedEquals(['1', '21', '21']),
    );
    final filters = client.requests.last.queryParameters;
    expect(filters['or'], '(${first.nextCursor!.olderThanFilter})');
    expect(filters['order'], 'created_at.desc.nullslast,id.desc.nullslast');
    expect((await repo.watchLatestNotification().first)?.id, recordId(31));
    await repo.markAsRead(recordId(31));
    await repo.markAllAsRead();
    expect(
      client.requests.every(
        (uri) => uri.queryParameters['user_id'] == 'eq.first',
      ),
      isTrue,
    );
  });
  test('late latest response cannot overwrite new account cache', () async {
    final started = Completer<void>();
    final stale = Completer<void>();
    client.respond = (uri) async {
      if (uri.queryParameters['user_id'] == 'eq.first') {
        started.complete();
        await stale.future;
        return historyRows(5, null, 1);
      }
      return historyRows(1, null, 1);
    };
    final pending = repo.fetchLatestNotification();
    await started.future;
    client.auth.switchTo('second');
    expect((await repo.fetchLatestNotification())?.id, recordId(1));
    stale.complete();
    expect(await pending, isNull);
    expect((await repo.watchLatestNotification().first)?.id, recordId(1));
    client.auth.switchTo(null);
    expect(await repo.fetchLatestNotification(), isNull);
  });
}
