import 'package:dartz/dartz.dart';
import 'package:makanak/core/errors/failures.dart';
import 'package:makanak/core/pagination/paginated_result.dart';

import 'package:makanak/features/shop/data/models/product_model.dart';

enum ProductPriceSort { none, lowToHigh, highToLow }

abstract class ProductsRepo {
  Future<Either<Failure, PaginatedResult<ProductModel>>> fetchProductsByShopId(
    String shopId, {
    int offset = 0,
    String query = '',
    ProductPriceSort priceSort = ProductPriceSort.none,
  });

  Future<Either<Failure, List<ProductModel>>> fetchProductsByIds({
    required String shopId,
    required List<String> productIds,
  });

  Future<Either<Failure, ProductModel?>> fetchProductByShopAndId({
    required String shopId,
    required String productId,
  });
}
