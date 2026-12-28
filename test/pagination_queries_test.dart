import 'package:flutter_test/flutter_test.dart';
import 'package:makanak/core/pagination/pagination_cursor.dart';
import 'package:makanak/features/order_history/data/data_sources/orders_remote_data_source.dart';
import 'package:makanak/features/shop/data/data_sources/products_remote_data_source.dart';
import 'package:makanak/features/shop/data/repos/products_repo_impl.dart';
import 'package:makanak/features/shops/data/data_sources/shops_remote_data_source.dart';
import 'package:makanak/features/shops/data/repos/shops_repo_impl.dart';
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
    'empty searches use direct table queries and preserve filters and sorting',
    () async {
      final remote = ProductsRemoteDataSource(client);
      await remote.fetchVisibleProductsByShopId(
        'shop',
        query: '   ',
        offset: 30,
        limit: 31,
      );
      final params = client.requests.single.queryParameters;
      expect(client.requests.single.path, '/rest/v1/products');
      expect(params['name'], isNull);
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
      ).fetchVisibleActiveShops(offset: 60, limit: 31);
      final shops = client.requests.last.queryParameters;
      expect(shops['order'], params['order']);
      expect(shops['is_active'], 'eq.true');
      expect(shops['is_visible'], 'eq.true');
      expect(client.requests.last.path, '/rest/v1/shops');
      expect(shops['name'], isNull);
      expect(client.rpcBodies, isEmpty);
      expect(shops['offset'], '60');
      expect(shops['limit'], '31');
    },
  );

  test(
    'RPCs send literal terms, original columns and stable ordering in one request',
    () async {
      const term = r'أَرْز  10%_x\';
      final products = ProductsRemoteDataSource(client);
      for (final ascending in [null, true, false]) {
        await products.fetchVisibleProductsByShopId(
          'shop',
          query: '  $term  ',
          priceAscending: ascending,
          offset: 30,
          limit: 31,
        );
        final request = client.requests.last;
        expect(request.path, '/rest/v1/rpc/makanak_search_products_v1');
        expect(client.rpcBodies.last, {'p_shop_id': 'shop', 'p_query': term});
        final order = switch (ascending) {
          true => 'price.asc',
          false => 'price.desc',
          null => 'name.desc',
        };
        expect(request.queryParameters, {
          'select':
              'id,shop_id,name,description,image_url,price,in_stock,stock_quantity,is_visible',
          'order': '$order.nullslast,id.asc.nullslast',
          'offset': '30',
          'limit': '31',
        });
      }
      await ShopsRemoteDataSource(
        client,
      ).fetchVisibleActiveShops(query: ' $term ', offset: 60, limit: 31);
      expect(client.requests.last.path, '/rest/v1/rpc/makanak_search_shops_v1');
      expect(client.rpcBodies.last, {'p_query': term});
      expect(client.requests.last.queryParameters, {
        'select': '*',
        'order': 'name.desc.nullslast,id.asc.nullslast',
        'offset': '60',
        'limit': '31',
      });
      expect(client.requests, hasLength(4));
      expect(client.rpcBodies, hasLength(4));
    },
  );

  test(
    'Arabic search keeps original names and requests one extra row per page',
    () async {
      final products = ProductsRepoImpl(ProductsRemoteDataSource(client));
      final shops = ShopsRepoImpl(ShopsRemoteDataSource(client));
      client.respond = (uri) {
        final params = uri.queryParameters;
        return List.generate(
              61,
              (i) => {
                'id': recordId(i),
                'name': 'أَرْز $i',
                'shop_id': 'shop',
                'category': 'Food',
                'price': i,
              },
            )
            .skip(int.parse(params['offset']!))
            .take(int.parse(params['limit']!))
            .toList();
      };
      for (final offset in [0, 30, 60]) {
        final productPage = (await products.fetchProductsByShopId(
          'shop',
          query: 'ارز',
          offset: offset,
        )).fold((failure) => fail(failure.message), (page) => page);
        final shopPage = (await shops.fetchShops(
          query: 'ارز',
          offset: offset,
        )).fold((failure) => fail(failure.message), (page) => page);
        for (final page in [productPage, shopPage]) {
          expect(page.consumedCount, offset == 60 ? 1 : 30);
          expect(page.hasMore, offset < 60);
        }
        expect(productPage.items.first.name, 'أَرْز $offset');
        expect(shopPage.items.first.name, 'أَرْز $offset');
      }
      expect(client.requests.map((uri) => uri.queryParameters['offset']), [
        '0',
        '0',
        '30',
        '30',
        '60',
        '60',
      ]);
      expect(
        client.requests.every((uri) => uri.queryParameters['limit'] == '31'),
        isTrue,
      );
      expect(
        client.rpcBodies.map((body) => body['p_query']),
        List.filled(6, 'ارز'),
      );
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
