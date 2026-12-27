import 'package:flutter_test/flutter_test.dart';
import 'package:makanak/core/pagination/pagination_cursor.dart';
import 'package:makanak/features/order_history/data/data_sources/orders_remote_data_source.dart';
import 'package:makanak/features/shop/data/data_sources/products_remote_data_source.dart';
import 'package:makanak/features/shop/data/repos/products_repo_impl.dart';
import 'package:makanak/features/shops/data/data_sources/shops_remote_data_source.dart';
import 'support/pagination_client.dart';
import 'support/pagination_fixtures.dart';

void main() {
  late PaginationClient client;
  setUp(() async {
    client = PaginationClient();
    await client.start();
    addTearDown(client.dispose);
  });
  test(
    'catalog SDK queries preserve filters, name order and price directions',
    () async {
      final remote = ProductsRemoteDataSource(client);
      await remote.fetchVisibleProductsByShopId(
        'shop',
        query: '10%_x',
        offset: 30,
        limit: 31,
      );
      final params = client.requests.single.queryParameters;
      expect(params['name'], r'ilike.%10\%\_x%');
      expect(params['shop_id'], 'eq.shop');
      expect(params['is_visible'], 'eq.true');
      expect(params['offset'], '30');
      expect(params['limit'], '31');
      expect(params['order'], 'name.desc.nullslast,id.asc.nullslast');
      for (final ascending in [true, false]) {
        await remote.fetchVisibleProductsByShopId(
          'shop',
          priceAscending: ascending,
          offset: 0,
          limit: 31,
        );
        final order = client.requests.last.queryParameters['order'];
        expect(
          order,
          ascending
              ? 'price.asc.nullslast,id.asc.nullslast'
              : 'price.desc.nullslast,id.asc.nullslast',
        );
      }
      await ShopsRemoteDataSource(
        client,
      ).fetchVisibleActiveShops(query: 'abc', offset: 60, limit: 31);
      final shops = client.requests.last.queryParameters;
      expect(shops['order'], params['order']);
      expect(shops['is_active'], 'eq.true');
      expect(shops['is_visible'], 'eq.true');
      expect(shops['name'], 'ilike.%abc%');
      expect(shops['offset'], '60');
      expect(shops['limit'], '31');
    },
  );

  test('four SDK requests consume all 117 products in order', () async {
    final repo = ProductsRepoImpl(ProductsRemoteDataSource(client));
    final rows = List.generate(
      117,
      (i) => {'id': recordId(i), 'name': 'same', 'price': 2, 'shop_id': 'shop'},
    );
    client.respond = (uri) {
      final params = uri.queryParameters;
      return rows
          .skip(int.parse(params['offset']!))
          .take(int.parse(params['limit']!))
          .toList();
    };
    final ids = <String?>[];
    final lengths = <int>[];
    var offset = 0;
    while (true) {
      final result = await repo.fetchProductsByShopId('shop', offset: offset);
      final page = result.fold(
        (failure) => fail(failure.message),
        (page) => page,
      );
      ids.addAll(page.items.map((p) => p.id));
      lengths.add(page.items.length);
      offset += page.consumedCount;
      if (!page.hasMore) break;
      expect(client.requests.length, lessThan(5));
    }
    expect(ids, List.generate(117, recordId));
    expect(lengths, [30, 30, 30, 27]);
    expect(client.requests, hasLength(4));
  });
  test(
    'orders query preserves owner and relationships before cursor filter',
    () async {
      final cursor = PaginationCursor.fromRow(historyRows(20, null, 1).first);
      await OrdersRemoteDataSource(
        client,
      ).fetchUserOrders(cursor: cursor, limit: 21);
      final params = client.requests.single.queryParameters;
      expect(params['user_id'], 'eq.first');
      expect(params['or'], '(${cursor.olderThanFilter})');
      expect(params['order'], 'created_at.desc.nullslast,id.desc.nullslast');
      expect(params['limit'], '21');
      expect(params['select'], contains('product:products('));
      expect(params['select'], contains('user_address:user_addresses('));
    },
  );
}
