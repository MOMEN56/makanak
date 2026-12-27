import 'package:dartz/dartz.dart';
import 'package:makanak/core/errors/database_exception.dart';
import 'package:makanak/core/errors/failure_mapper.dart';
import 'package:makanak/core/errors/failures.dart';
import 'package:makanak/core/pagination/paginated_result.dart';
import 'package:makanak/core/pagination/pagination_config.dart';

import 'package:makanak/core/utils/app_strings.dart';
import 'package:makanak/features/shop/data/data_sources/products_remote_data_source.dart';
import 'package:makanak/features/shop/data/models/product_model.dart';
import 'package:makanak/features/shop/data/repos/products_repo.dart';

class ProductsRepoImpl implements ProductsRepo {
  const ProductsRepoImpl(this._remoteDataSource);

  final ProductsRemoteDataSource _remoteDataSource;

  @override
  Future<Either<Failure, PaginatedResult<ProductModel>>> fetchProductsByShopId(
    String shopId, {
    int offset = 0,
    String query = '',
    ProductPriceSort priceSort = ProductPriceSort.none,
  }) async {
    try {
      final productsData = await _remoteDataSource.fetchVisibleProductsByShopId(
        shopId,
        offset: offset,
        limit: PaginationConfig.productsPageSize + 1,
        query: query,
        priceAscending: switch (priceSort) {
          ProductPriceSort.none => null,
          ProductPriceSort.lowToHigh => true,
          ProductPriceSort.highToLow => false,
        },
      );
      return right(
        PaginatedResult.fromRows(
          productsData,
          pageSize: PaginationConfig.productsPageSize,
          map: ProductModel.fromJson,
        ),
      );
    } on DatabaseException catch (error) {
      return left(
        FailureMapper.fromDatabaseException(
          error,
          genericMessage: AppStrings.productsLoadError,
        ),
      );
    } catch (_) {
      return left(const Failure(AppStrings.productsLoadError));
    }
  }

  @override
  Future<Either<Failure, List<ProductModel>>> fetchProductsByIds({
    required String shopId,
    required List<String> productIds,
  }) async {
    try {
      final productsData = await _remoteDataSource.fetchProductsByIds(
        shopId: shopId,
        productIds: productIds,
      );
      final products = productsData.map(ProductModel.fromJson).toList();
      return right(products);
    } on DatabaseException catch (error) {
      return left(
        FailureMapper.fromDatabaseException(
          error,
          genericMessage: AppStrings.productsLoadError,
        ),
      );
    } catch (_) {
      return left(const Failure(AppStrings.productsLoadError));
    }
  }

  @override
  Future<Either<Failure, ProductModel?>> fetchProductByShopAndId({
    required String shopId,
    required String productId,
  }) async {
    try {
      final productData = await _remoteDataSource.fetchProductByShopAndId(
        shopId: shopId,
        productId: productId,
      );

      if (productData == null) {
        return right(null);
      }

      return right(ProductModel.fromJson(productData));
    } on DatabaseException catch (error) {
      if (error.code == '22P02') return right(null);
      return left(
        FailureMapper.fromDatabaseException(
          error,
          genericMessage: AppStrings.productAvailabilityCheckFailed,
        ),
      );
    } catch (_) {
      return left(const Failure(AppStrings.productAvailabilityCheckFailed));
    }
  }
}
