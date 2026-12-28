import 'package:makanak/core/services/supabase_remote_data_source.dart';

class ProductsRemoteDataSource extends SupabaseRemoteDataSource {
  const ProductsRemoteDataSource(super.client);

  static const String _productSelectColumns =
      'id, shop_id, name, description, image_url, price, in_stock, stock_quantity, is_visible';

  Future<List<Map<String, dynamic>>> fetchVisibleProductsByShopId(
    String shopId, {
    String query = '',
    bool? priceAscending,
    required int offset,
    required int limit,
  }) async {
    final term = query.trim();
    final request =
        term.isEmpty
            ? client
                .from('products')
                .select(_productSelectColumns)
                .eq('shop_id', shopId)
                .eq('is_visible', true)
            : client
                .rpc(
                  'makanak_search_products_v1',
                  params: {'p_shop_id': shopId, 'p_query': term},
                )
                .select(_productSelectColumns);

    final orderedRequest =
        priceAscending == null
            ? request.order('name', ascending: false)
            : request.order('price', ascending: priceAscending);
    final data = await guardedRequest(
      () => orderedRequest
          .order('id', ascending: true)
          .range(offset, offset + limit - 1),
      operation: 'fetchVisibleProductsByShopId',
      log: true,
    );

    return List<Map<String, dynamic>>.from(data);
  }

  Future<List<Map<String, dynamic>>> fetchProductsByIds({
    required String shopId,
    required List<String> productIds,
  }) async {
    final normalizedShopId = shopId.trim();
    if (normalizedShopId.isEmpty) {
      throw ArgumentError.value(shopId, 'shopId', 'Shop id cannot be empty.');
    }

    final normalizedIds =
        productIds.map((id) => id.trim()).where((id) => id.isNotEmpty).toSet();
    if (normalizedIds.isEmpty) {
      return const [];
    }

    final data = await guardedRequest(
      () => client
          .from('products')
          .select(_productSelectColumns)
          .eq('shop_id', normalizedShopId)
          .inFilter('id', normalizedIds.toList(growable: false)),
      operation: 'fetchProductsByIds',
      log: true,
    );

    return List<Map<String, dynamic>>.from(data);
  }

  Future<Map<String, dynamic>?> fetchProductByShopAndId({
    required String shopId,
    required String productId,
  }) async {
    final normalizedShopId = shopId.trim();
    final normalizedProductId = productId.trim();

    if (normalizedShopId.isEmpty || normalizedProductId.isEmpty) {
      return null;
    }

    final data = await guardedRequest(
      () =>
          client
              .from('products')
              .select(_productSelectColumns)
              .eq('shop_id', normalizedShopId)
              .eq('id', normalizedProductId)
              .eq('is_visible', true)
              .maybeSingle(),
      operation: 'fetchProductByShopAndId',
    );

    if (data == null) {
      return null;
    }

    return Map<String, dynamic>.from(data);
  }
}
