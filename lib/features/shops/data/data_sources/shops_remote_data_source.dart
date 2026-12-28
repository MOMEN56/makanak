import 'package:makanak/core/services/supabase_remote_data_source.dart';

class ShopsRemoteDataSource extends SupabaseRemoteDataSource {
  const ShopsRemoteDataSource(super.client);

  Future<List<Map<String, dynamic>>> fetchVisibleActiveShops({
    String query = '',
    required int offset,
    required int limit,
  }) async {
    final term = query.trim();
    final request =
        term.isEmpty
            ? client
                .from('shops')
                .select()
                .eq('is_visible', true)
                .eq('is_active', true)
            : client
                .rpc('makanak_search_shops_v1', params: {'p_query': term})
                .select();

    final data = await guardedRequest(
      () => request
          .order('name', ascending: false)
          .order('id', ascending: true)
          .range(offset, offset + limit - 1),
      operation: 'fetchVisibleActiveShops',
    );
    return List<Map<String, dynamic>>.from(data);
  }

  Future<Map<String, dynamic>?> fetchShopById(String shopId) async {
    final normalizedShopId = shopId.trim();
    if (normalizedShopId.isEmpty) {
      return null;
    }

    final data = await guardedRequest(
      () =>
          client
              .from('shops')
              .select("*")
              .eq('id', normalizedShopId)
              .eq('is_visible', true)
              .eq('is_active', true)
              .maybeSingle(),
      operation: 'fetchShopById',
    );

    if (data == null) {
      return null;
    }

    return Map<String, dynamic>.from(data);
  }
}
