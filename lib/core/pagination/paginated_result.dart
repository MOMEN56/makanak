import 'package:makanak/core/pagination/pagination_cursor.dart';

class PaginatedResult<T> {
  PaginatedResult._(
    Iterable<T> items,
    this.hasMore,
    this.consumedCount,
    this.nextCursor,
  ) : items = List.unmodifiable(items);

  final List<T> items;
  final bool hasMore;
  final int consumedCount;
  final PaginationCursor? nextCursor;

  factory PaginatedResult.fromRows(
    List<Map<String, dynamic>> rows, {
    required int pageSize,
    required T Function(Map<String, dynamic>) map,
    bool useCursor = false,
    PaginationCursor? after,
  }) {
    if (pageSize <= 0) throw ArgumentError.value(pageSize);
    final items = <T>[];
    var cursor = after;
    // The lookahead belongs to the next request, even when IDs repeat.
    for (final row in rows.take(pageSize)) {
      final id = row['id'];
      if (id is! String || id.trim().isEmpty) {
        throw const FormatException('Missing record ID');
      }
      if (useCursor) {
        final next = PaginationCursor.fromRow(row);
        if (cursor != null && !next.isOlderThan(cursor)) {
          throw const FormatException('History did not advance');
        }
        cursor = next;
      }
      items.add(map(row));
    }
    final more = rows.length > pageSize;
    return PaginatedResult._(items, more, items.length, more ? cursor : null);
  }

  List<T> mergeInto(List<T> existing, String? Function(T) idOf) {
    final byId = {for (final item in existing) idOf(item): item};
    for (final item in items) {
      byId[idOf(item)] = item;
    }
    return List.unmodifiable(byId.values);
  }
}
