import 'package:equatable/equatable.dart';
import 'package:makanak/core/errors/failures.dart';
import 'package:makanak/core/pagination/pagination_status.dart';
import 'package:makanak/features/notifications/data/models/app_notification_model.dart';

class NotificationsHistoryState extends Equatable {
  const NotificationsHistoryState({
    this.notifications = const [],
    this.loading = false,
    this.failure,
    this.pagination = const PaginationStatus(hasMore: false),
    this.refreshFailure,
    this.refreshFailureId = 0,
  });

  final List<AppNotificationModel> notifications;
  final bool loading;
  final Failure? failure;
  final PaginationStatus pagination;
  final Failure? refreshFailure;
  final int refreshFailureId;
  bool get fullScreenNetworkError => failure?.isNetwork ?? false;

  NotificationsHistoryState copyWith({
    List<AppNotificationModel>? notifications,
    PaginationStatus? pagination,
    Failure? refreshFailure,
  }) => NotificationsHistoryState(
    notifications: notifications ?? this.notifications,
    pagination: pagination ?? this.pagination,
    refreshFailure: refreshFailure,
    refreshFailureId:
        refreshFailure == null ? refreshFailureId : refreshFailureId + 1,
  );

  @override
  List<Object?> get props => [
    notifications,
    loading,
    failure,
    pagination,
    refreshFailure,
    refreshFailureId,
  ];
}
