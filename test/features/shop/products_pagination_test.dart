import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:makanak/features/shop/presentation/views/widgets/products_view_body.dart';
import 'package:makanak/features/shop/presentation/views/widgets/add_button.dart';
import 'package:makanak/features/shops/data/models/shop_model.dart';
import 'package:makanak/shared/widgets/quantity_selector.dart';
import 'package:makanak/features/shop/data/data_sources/products_remote_data_source.dart';
import 'package:makanak/features/shop/data/repos/products_repo.dart';
import 'package:makanak/features/shop/data/repos/products_repo_impl.dart';
import 'package:makanak/features/shop/presentation/manager/products_cubit/products_cubit.dart';
import 'package:makanak/features/shop/presentation/manager/products_cubit/products_state.dart';

class _Products extends Fake implements ProductsRemoteDataSource {
  final calls = <(String, String, bool?, int, int)>[];
  Completer<void>? wait;
  bool fail = false;
  bool duplicate = false;

  @override
  Future<List<Map<String, dynamic>>> fetchVisibleProductsByShopId(
    String shopId, {
    String query = '',
    bool? priceAscending,
    required int offset,
    required int limit,
  }) async {
    calls.add((shopId, query, priceAscending, offset, limit));
    final delay = wait;
    wait = null;
    if (delay != null) await delay.future;
    if (fail) throw Exception();
    return List.generate(
      117,
      (i) => {
        'id': '$shopId-${duplicate && i == 30 ? 29 : i}',
        'name': query,
        'shop_id': shopId,
        'price': 7,
      },
    ).skip(offset).take(limit).toList();
  }
}

void main() {
  late _Products remote;
  late ProductsCubit cubit;
  ProductsSuccess content() => cubit.state as ProductsSuccess;
  setUp(() {
    remote = _Products();
    cubit = ProductsCubit(ProductsRepoImpl(remote));
    addTearDown(cubit.close);
  });

  test(
    '117 unique products in 30 + 30 + 30 + 27 with exactly four requests',
    () async {
      await cubit.fetchProducts('a');
      for (final length in [30, 60, 90, 117]) {
        expect(content().products, hasLength(length));
        await Future.wait([cubit.loadMore(), cubit.loadMore()]);
      }
      expect(remote.calls.map((c) => c.$4), [0, 30, 60, 90]);
      expect(remote.calls.every((c) => c.$5 == 31), isTrue);
      expect(
        content().products.map((p) => p.id),
        List.generate(117, (i) => 'a-$i'),
      );
      expect(content().pagination.hasMore, isFalse);
    },
  );

  test('offset counts consumed records despite duplicates', () async {
    remote.duplicate = true;
    await cubit.fetchProducts('a');
    await cubit.loadMore();
    expect(content().products, hasLength(59));
    await cubit.loadMore();
    expect(remote.calls.last.$4, 60);
  });
  test('failure requires manual retry at same offset', () async {
    await cubit.fetchProducts('a');
    remote.fail = true;
    await cubit.loadMore();
    await cubit.loadMore();
    expect(remote.calls, hasLength(2));
    expect(content().pagination.loadMoreFailure, isNotNull);
    remote.fail = false;
    await cubit.retryLoadMore();
    expect(remote.calls.last.$4, 30);
    expect(content().products, hasLength(60));
  });
  test(
    'sort and shop switch invalidate pages and preserve current shop',
    () async {
      await cubit.fetchProducts('a');
      final hold = remote.wait = Completer<void>();
      final old = cubit.loadMore();
      await cubit.changePriceSort('a', ProductPriceSort.highToLow);
      expect(remote.calls.last, ('a', '', false, 0, 31));
      await cubit.fetchProducts('b');
      hold.complete();
      await old;
      expect(content().products.every((e) => e.shopId == 'b'), isTrue);
      expect(content().pagination.canLoadMore, isTrue);
    },
  );

  testWidgets(
    'pending search blocks old pages and preserves offset after failed refresh',
    (tester) async {
      await cubit.fetchProducts('a');
      final hold = remote.wait = Completer<void>();
      final old = cubit.loadMore();
      cubit.searchProducts('a', 'one');
      cubit.searchProducts('a', 'two');
      await cubit.loadMore();
      await tester.pump(const Duration(milliseconds: 399));
      expect(remote.calls, hasLength(2));
      await tester.pump(const Duration(milliseconds: 1));
      hold.complete();
      await old;
      expect(content().query, 'two');
      expect(content().products, hasLength(30));
      remote.fail = true;
      await cubit.refresh();
      remote.fail = false;
      await cubit.loadMore();
      expect(remote.calls.last, ('a', 'two', null, 30, 31));
    },
  );

  testWidgets(
    'quantities survive pages, search, sort and refresh, then clear on shop change',
    (tester) async {
      await cubit.fetchProducts('a');
      cubit.selectProduct(content().products.first, 2);
      await cubit.loadMore();
      cubit.selectProduct(content().products.last, 3);
      cubit.searchProducts('a', 'test');
      await tester.pump(const Duration(milliseconds: 400));
      await cubit.changePriceSort('a', ProductPriceSort.lowToHigh);
      await cubit.refresh();
      expect(content().selectedProducts['a-59']?.quantity, 3);
      cubit.searchProducts('a', '');
      await tester.pump(const Duration(milliseconds: 400));
      expect(content().selectedProducts['a-0']?.quantity, 2);
      await cubit.fetchProducts('b');
      expect(content().selectedProducts, isEmpty);
    },
  );
  testWidgets(
    'Arabic search debounces, ignores late matches and resets offsets on clear',
    (tester) async {
      await cubit.fetchProducts('a');
      cubit.searchProducts('a', 'ا');
      cubit.searchProducts('a', 'ار');
      await tester.pump(const Duration(milliseconds: 399));
      expect(remote.calls, hasLength(1));
      final latePage = remote.wait = Completer<void>();
      await tester.pump(const Duration(milliseconds: 1));
      expect(remote.calls.last, ('a', 'ار', null, 0, 31));
      cubit.searchProducts('a', 'ارز');
      await tester.pump(const Duration(milliseconds: 400));
      await cubit.loadMore();
      latePage.complete();
      await tester.pump();
      expect(content().query, 'ارز');
      expect(content().products, hasLength(60));
      expect(remote.calls.last, ('a', 'ارز', null, 30, 31));
      await cubit.changePriceSort('a', ProductPriceSort.highToLow);
      expect(remote.calls.last, ('a', 'ارز', false, 0, 31));
      cubit.searchProducts('a', '  ');
      await tester.pump(const Duration(milliseconds: 400));
      expect(content().hasActiveSearch, isFalse);
      expect(remote.calls.last, ('a', '', false, 0, 31));
    },
  );

  test(
    'successful additions are never submitted twice on partial failure',
    () async {
      await cubit.fetchProducts('a');
      for (final product in content().products.take(5)) {
        cubit.selectProduct(product, 2);
      }
      final attempts = <String?>[];
      await cubit.addSelectedProducts((p, q) async {
        attempts.add(p.id);
        return p.id != 'a-3';
      });
      expect(content().selectedProducts.keys, ['a-3', 'a-4']);
      await cubit.addSelectedProducts((p, q) async {
        attempts.add(p.id);
        return true;
      });
      expect(attempts, ['a-0', 'a-1', 'a-2', 'a-3', 'a-3', 'a-4']);
      expect(content().selectedProducts, isEmpty);
    },
  );

  testWidgets(
    'RTL grid keeps selection and scroll position and only pages on an active tab',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await cubit.fetchProducts('a');
      Widget view(bool active) => MaterialApp(
        home: Scaffold(
          body: Directionality(
            textDirection: TextDirection.rtl,
            child: BlocProvider.value(
              value: cubit,
              child: ProductsViewBody(
                isActive: active,
                shopModel: const ShopModel(
                  id: 'a',
                  name: 'Shop',
                  category: 'Test',
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpWidget(view(false));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(AddButton).first);
      await tester.pumpAndSettle();
      expect(content().selectedProducts['a-0']?.quantity, 1);
      final controller =
          tester
              .widget<CustomScrollView>(find.byType(CustomScrollView))
              .controller!;
      final end = controller.position.maxScrollExtent;
      controller.jumpTo(end);
      await tester.pumpAndSettle();
      expect(remote.calls, hasLength(1));
      await tester.pumpWidget(view(true));
      await tester.pumpAndSettle();
      expect(content().products, hasLength(60));
      expect(controller.offset, closeTo(end, 1));
      controller.jumpTo(0);
      await tester.pumpAndSettle();
      expect(
        tester.widget<QuantitySelector>(find.byType(QuantitySelector)).value,
        1,
      );
      controller.jumpTo(600);
      await cubit.changePriceSort('a', ProductPriceSort.highToLow);
      await tester.pumpAndSettle();
      expect(controller.offset, 0);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'disposing ignores in-flight page and cancels debounced search',
    () async {
      await cubit.fetchProducts('a');
      final hold = remote.wait = Completer<void>();
      final old = cubit.loadMore();
      cubit.searchProducts('a', 'later');
      await cubit.close();
      hold.complete();
      await old;
      expect(remote.calls, hasLength(2));
    },
  );
}
