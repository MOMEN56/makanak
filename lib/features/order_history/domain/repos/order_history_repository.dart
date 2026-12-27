import 'package:dartz/dartz.dart';
import 'package:makanak/core/errors/failures.dart';
import 'package:makanak/core/pagination/paginated_result.dart';
import 'package:makanak/core/pagination/pagination_cursor.dart';

import 'package:makanak/features/order_history/data/models/order_model.dart';

abstract class OrderHistoryRepository {
  Future<Either<Failure, PaginatedResult<OrderModel>>> fetchOrders({
    PaginationCursor? cursor,
  });
  Future<Either<Failure, OrderModel?>> fetchOrderById(String orderId);
}
