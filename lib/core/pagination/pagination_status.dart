import 'package:equatable/equatable.dart';
import 'package:makanak/core/errors/failures.dart';

class PaginationStatus extends Equatable {
  const PaginationStatus({
    required this.hasMore,
    this.isLoadingMore = false,
    this.loadMoreFailure,
  });

  final bool hasMore;
  final bool isLoadingMore;
  final Failure? loadMoreFailure;

  bool get canLoadMore => hasMore && !isLoadingMore && loadMoreFailure == null;

  PaginationStatus copyWith({
    bool? hasMore,
    bool? isLoadingMore,
    Failure? loadMoreFailure,
    bool clearFailure = false,
  }) => PaginationStatus(
    hasMore: hasMore ?? this.hasMore,
    isLoadingMore: isLoadingMore ?? this.isLoadingMore,
    loadMoreFailure:
        clearFailure ? null : loadMoreFailure ?? this.loadMoreFailure,
  );

  @override
  List<Object?> get props => [hasMore, isLoadingMore, loadMoreFailure];
}
