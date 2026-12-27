import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:makanak/core/errors/failures.dart';
import 'package:makanak/core/services/service_locator.dart';
import 'package:makanak/core/services/services.dart';
import 'package:makanak/core/utils/app_responsive.dart';
import 'package:makanak/core/utils/app_spacing.dart';
import 'package:makanak/core/utils/app_strings.dart';
import 'package:makanak/features/notifications/data/models/app_notification_model.dart';
import 'package:makanak/features/notifications/presentation/notifications_strings.dart';
import 'package:makanak/features/notifications/presentation/widgets/notification_list_item.dart';
import 'package:makanak/shared/widgets/app_snack_bar.dart';
import 'package:makanak/shared/widgets/custom_loading_indicator.dart';
import 'package:makanak/shared/views/no_internet_view.dart';
import 'package:makanak/shared/widgets/state_message.dart';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:makanak/shared/widgets/pagination_footer.dart';
import 'package:makanak/shared/widgets/pagination_listener.dart';
import 'package:makanak/features/notifications/presentation/manager/notifications_history_cubit/notifications_history_cubit.dart';
import 'package:makanak/features/notifications/presentation/manager/notifications_history_cubit/notifications_history_state.dart';

class NotificationsHistoryViewBody extends StatefulWidget {
  const NotificationsHistoryViewBody({
    super.key,
    this.onFullScreenNetworkStateChanged,
  });

  final ValueChanged<bool>? onFullScreenNetworkStateChanged;

  @override
  State<NotificationsHistoryViewBody> createState() =>
      _NotificationsHistoryViewBodyState();
}

class _NotificationsHistoryViewBodyState
    extends State<NotificationsHistoryViewBody> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onResume: () {
        if (ModalRoute.isCurrentOf(context) == true) {
          unawaited(context.read<NotificationsHistoryCubit>().syncIncoming());
        }
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _handleNotificationTap(AppNotificationModel notification) async {
    final cubit = context.read<NotificationsHistoryCubit>();
    final generation = cubit.sessionGeneration;
    await cubit.markAsRead(notification);
    if (!mounted ||
        !cubit.isCurrentSession(generation) ||
        !notification.isOrderStatusNotification) {
      return;
    }
    await getIt<PushNotificationService>().openNotificationDestination(
      notification.data,
      resetStack: false,
    );
  }

  void _showRefreshError(Failure failure) {
    if (failure.isNetwork) {
      AppSnackBar.showNetwork(context: context, message: failure.message);
      return;
    }

    AppSnackBar.show(
      context: context,
      message: failure.message,
      badgeText: AppStrings.retry,
      onBadgeTap: () {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        unawaited(context.read<NotificationsHistoryCubit>().refresh());
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<NotificationsHistoryCubit>();
    return BlocConsumer<NotificationsHistoryCubit, NotificationsHistoryState>(
      listenWhen:
          (previous, current) =>
              previous.fullScreenNetworkError !=
                  current.fullScreenNetworkError ||
              (current.refreshFailure != null &&
                  previous.refreshFailureId != current.refreshFailureId),
      listener: (context, state) {
        widget.onFullScreenNetworkStateChanged?.call(
          state.fullScreenNetworkError,
        );
        final error = state.refreshFailure;
        if (error != null) _showRefreshError(error);
      },
      builder: (context, state) {
        if (state.loading) return const CustomLoadingIndicator();
        final failure = state.failure;
        if (failure != null) {
          return failure.isNetwork
              ? NoInternetView(onRetry: cubit.refresh)
              : StateMessage(message: failure.message, onRetry: cubit.refresh);
        }
        final items = state.notifications;
        if (items.isEmpty) {
          return _RefreshableState(
            onRefresh: cubit.refresh,
            child: const StateMessage(
              message: NotificationsStrings.noNotificationsYet,
            ),
          );
        }
        final status = state.pagination;
        final showFooter =
            status.isLoadingMore || status.loadMoreFailure != null;
        return RefreshIndicator(
          onRefresh: cubit.refresh,
          child: PaginationListener(
            enabled: status.canLoadMore,
            onLoadMore: cubit.loadMore,
            builder:
                (controller) => ListView.separated(
                  controller: controller,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: AppResponsive.all(context, AppSpacing.screenEdge),
                  itemCount: items.length + (showFooter ? 1 : 0),
                  separatorBuilder: (_, _) => const Gap(12),
                  itemBuilder: (context, index) {
                    if (index == items.length) {
                      return PaginationFooter(
                        status: status,
                        onRetry: cubit.retryLoadMore,
                      );
                    }
                    final notification = items[index];
                    return NotificationListItem(
                      key: ValueKey(notification.id),
                      notification: notification,
                      onTap:
                          () => unawaited(_handleNotificationTap(notification)),
                      onOrderActionTap:
                          () => unawaited(_handleNotificationTap(notification)),
                    );
                  },
                ),
          ),
        );
      },
    );
  }
}

class _RefreshableState extends StatelessWidget {
  const _RefreshableState({required this.onRefresh, required this.child});

  final Future<void> Function() onRefresh;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [SliverFillRemaining(hasScrollBody: false, child: child)],
      ),
    );
  }
}
