import 'package:makanak/core/pagination/paginated_result.dart';
import 'package:makanak/core/pagination/pagination_cursor.dart';
import 'package:makanak/features/notifications/data/models/app_notification_model.dart';

sealed class NotificationChange {
  const NotificationChange();
}

class NotificationSessionChanged extends NotificationChange {
  const NotificationSessionChanged();
}

class NotificationsReceived extends NotificationChange {
  const NotificationsReceived();
}

class NotificationsRead extends NotificationChange {
  const NotificationsRead(this.readAt, {this.id});
  final String? id;
  final DateTime readAt;
}

abstract class NotificationsRepository {
  Stream<NotificationChange> get changes;
  bool get isAuthenticated;
  int get sessionGeneration;
  Future<AppNotificationModel?> fetchLatestNotification();
  Stream<AppNotificationModel?> watchLatestNotification();
  Future<PaginatedResult<AppNotificationModel>> fetchNotificationsPage({
    PaginationCursor? cursor,
  });
  Future<List<AppNotificationModel>> fetchNotifications({int limit = 50});
  Future<void> markAsRead(String notificationId);
  Future<void> markAllAsRead();
  Future<void> dispose();
}
