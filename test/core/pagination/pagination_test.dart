import 'package:flutter_test/flutter_test.dart';
import 'package:makanak/core/errors/failures.dart';
import 'package:makanak/core/pagination/paginated_result.dart';
import 'package:makanak/core/pagination/pagination_cursor.dart';
import 'package:makanak/core/pagination/pagination_status.dart';

void main() {
  for (final size in [20, 30]) {
    for (final count in [0, 1, 19, 20, 21, 29, 30, 31, 60, 61, 117, 1000]) {
      test('$count rows at page size $size consume every row once', () {
        final rows = List.generate(count, (i) => {'id': '$i'});
        var offset = 0;
        var calls = 0;
        final ids = <String>[];
        while (true) {
          final result = PaginatedResult<String>.fromRows(
            rows.skip(offset).take(size + 1).toList(),
            pageSize: size,
            map: (row) => row['id'] as String,
          );
          calls++;
          ids.addAll(result.items);
          offset += result.consumedCount;
          if (!result.hasMore) break;
          expect(result.consumedCount, size);
        }
        expect(ids, rows.map((e) => e['id']));
        expect(calls, count == 0 ? 1 : (count / size).ceil());
      });
    }
  }

  test('cursor retains UTC microseconds and ignores lookahead', () {
    final rows =
        [3, 2, 1]
            .map(
              (n) => {
                'id': '00000000-0000-0000-0000-00000000000$n',
                'created_at': '2026-01-10T12:30:00.123456+02:00',
              },
            )
            .toList();
    final result = PaginatedResult<String>.fromRows(
      rows,
      pageSize: 2,
      useCursor: true,
      map: (row) => row['id'] as String,
    );
    expect(result.nextCursor!.id, rows[1]['id']);
    expect(result.nextCursor!.olderThanFilter, contains('10:30:00.123456Z'));
    expect(() => result.items.clear(), throwsUnsupportedError);
    expect(
      () => PaginationCursor.fromRow({...rows.first, 'created_at': null}),
      throwsFormatException,
    );
    expect(
      () => PaginationCursor.fromRow({...rows.first, 'id': 'bad'}),
      throwsFormatException,
    );
    expect(
      () => PaginatedResult<String>.fromRows(
        rows,
        pageSize: 2,
        useCursor: true,
        after: result.nextCursor,
        map: (row) => row['id'] as String,
      ),
      throwsFormatException,
    );
  });

  test('automatic retries are blocked until explicitly cleared', () {
    const failed = PaginationStatus(
      hasMore: true,
      loadMoreFailure: Failure('offline'),
    );
    expect(failed.canLoadMore, isFalse);
    expect(failed.copyWith().loadMoreFailure, isNotNull);
    expect(failed.copyWith(clearFailure: true).canLoadMore, isTrue);
  });
}
