import 'package:flutter/material.dart';
import 'package:makanak/core/pagination/pagination_status.dart';
import 'package:makanak/core/utils/app_strings.dart';
import 'package:makanak/shared/widgets/custom_loading_indicator.dart';

class PaginationFooter extends StatelessWidget {
  const PaginationFooter({
    super.key,
    required this.status,
    required this.onRetry,
  });
  final PaginationStatus status;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (!status.hasMore) return const SizedBox.shrink();
    if (status.isLoadingMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: CustomLoadingIndicator(size: 22, strokeWidth: 2),
      );
    }
    final failure = status.loadMoreFailure;
    if (failure == null) return const SizedBox.shrink();
    return Column(
      children: [
        Text(failure.message, textAlign: TextAlign.center),
        TextButton(onPressed: onRetry, child: const Text(AppStrings.retry)),
      ],
    );
  }
}
