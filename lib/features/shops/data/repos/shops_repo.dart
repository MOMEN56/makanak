import 'package:dartz/dartz.dart';
import 'package:makanak/core/errors/failures.dart';
import 'package:makanak/core/pagination/paginated_result.dart';

import 'package:makanak/features/shops/data/models/shop_model.dart';

abstract class ShopsRepo {
  Future<Either<Failure, PaginatedResult<ShopModel>>> fetchShops({
    int offset = 0,
    String query = '',
  });

  Future<Either<Failure, ShopModel?>> fetchShopById(String shopId);
}
