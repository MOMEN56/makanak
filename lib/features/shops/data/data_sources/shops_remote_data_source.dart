import 'package:makanak/core/services/supabase_remote_data_source.dart';

class ShopsRemoteDataSource extends SupabaseRemoteDataSource {
  const ShopsRemoteDataSource(super.client);

  Future<List<Map<String, dynamic>>> fetchVisibleActiveShops({
    String query = '',
    required int offset,
    required int limit,
  }) async {
    final normalizedQuery = query.trim();
    var request = client
        .from('shops')
        .select("*")
        .eq('is_visible', true)
        .eq('is_active', true);

    if (normalizedQuery.isNotEmpty) {
      request = request.ilike('name', '%$normalizedQuery%');
    }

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
