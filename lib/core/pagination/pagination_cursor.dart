import 'package:equatable/equatable.dart';

class PaginationCursor extends Equatable {
  const PaginationCursor._(this.createdAt, this.id);

  final DateTime createdAt;
  final String id;

  static final _uuid = RegExp(
    r'^[0-9a-fA-F]{8}-(?:[0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}$',
  );
  static final _timestamp = RegExp(
    r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,6})?(?:Z|[+-]\d{2}:\d{2})$',
  );

  factory PaginationCursor.fromRow(Map<String, dynamic> row) {
    final id = row['id'];
    final raw = row['created_at'];
    if (id is! String ||
        !_uuid.hasMatch(id) ||
        raw is! String ||
        !_timestamp.hasMatch(raw)) {
      throw const FormatException('Invalid pagination boundary');
    }
    final time = DateTime.parse(raw).toUtc();
    return PaginationCursor._(time, id.toLowerCase());
  }

  String get olderThanFilter {
    final time = createdAt.toIso8601String();
    return 'created_at.lt.$time,and(created_at.eq.$time,id.lt.$id)';
  }

  bool isOlderThan(PaginationCursor other) =>
      createdAt.isBefore(other.createdAt) ||
      (createdAt == other.createdAt && id.compareTo(other.id) < 0);

  @override
  List<Object> get props => [createdAt, id];
}
