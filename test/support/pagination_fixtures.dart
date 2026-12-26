import 'package:makanak/core/pagination/pagination_cursor.dart';

String recordId(int number) =>
    '00000000-0000-0000-0000-${number.toString().padLeft(12, '0')}';

List<Map<String, dynamic>> historyRows(
  int total,
  PaginationCursor? cursor,
  int limit,
) {
  final end = cursor == null ? total : int.parse(cursor.id.split('-').last) - 1;
  return List.generate(
    end.clamp(0, limit),
    (i) => {
      'id': recordId(end - i),
      'created_at': '2026-01-10T09:40:20.234567+00:00',
      'title': 'entry ${end - i}',
    },
  );
}
