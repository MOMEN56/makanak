import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:makanak/core/deep_linking/app_deep_link.dart';
import 'package:makanak/core/deep_linking/deep_link_navigator.dart';
import 'package:makanak/core/deep_linking/pending_deep_link_manager.dart';
import 'package:makanak/core/utils/app_strings.dart';
import 'package:makanak/features/cart/presentation/views/widgets/cart_item_card.dart';
import 'package:makanak/features/shop/data/repos/products_repo.dart';
import 'package:makanak/features/shop/presentation/manager/products_cubit/products_state.dart';
import 'package:makanak/features/shop/presentation/views/product_details_view.dart';
import 'package:makanak/features/shop/presentation/views/widgets/add_button.dart';
import 'package:makanak/features/shop/presentation/views/widgets/products_list.dart';
import 'package:makanak/shared/widgets/custom_button.dart';
import 'package:makanak/shared/widgets/quantity_selector.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/product_quantity_fixture.dart';

void main() {
  late ShopFixture app;
  setUp(() => app = ShopFixture());
  ProductsSuccess catalog() => app.products.state as ProductsSuccess;
  int pending([String id = '0']) =>
      catalog().selectedProducts[id]?.quantity ?? 0;
  Finder card([String id = '0']) => find.byKey(ValueKey<String?>(id));
  Finder inCard(Finder child, [String id = '0']) =>
      find.descendant(of: card(id), matching: child);
  Finder inDetails(Finder child) =>
      find.descendant(of: find.byType(ProductDetailsView), matching: child);

  void expectCard(int quantity, [String id = '0']) {
    expect(pending(id), quantity);
    expect(
      inCard(
        quantity == 0 ? find.byType(AddButton) : find.text('$quantity'),
        id,
      ),
      findsOneWidget,
    );
  }

  void expectDetails(int quantity) {
    expect(
      find.descendant(
        of: inDetails(find.byType(QuantitySelector)),
        matching: find.text('$quantity'),
      ),
      findsOneWidget,
    );
  }

  Future<void> select(
    WidgetTester tester,
    int quantity, [
    String id = '0',
  ]) async {
    for (var i = 0; i < quantity; i++) {
      await tester.tap(inCard(find.byIcon(Icons.add), id));
      await tester.pumpAndSettle();
    }
    expectCard(quantity, id);
  }

  Future<void> open(WidgetTester tester, [String id = '0']) async {
    await tester.tap(inCard(find.text('Item $id'), id));
    await tester.pumpAndSettle();
    expect(find.byType(ProductDetailsView), findsOneWidget);
  }

  Future<void> change(WidgetTester tester, int delta) async {
    for (var i = 0; i < delta.abs(); i++) {
      await tester.tap(
        inDetails(find.byIcon(delta > 0 ? Icons.add : Icons.remove)),
      );
      await tester.pump();
    }
  }

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  Future<void> add(WidgetTester tester) async {
    await tester.tap(inDetails(find.text(AppStrings.addToCart)));
    await tester.pumpAndSettle();
  }

  Future<void> waitForSnackBar(WidgetTester tester) async {
    final bar = tester.widget<SnackBar>(find.byType(SnackBar));
    await tester.pump(bar.duration);
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
  }

  for (final (start, delta, expected) in [
    (3, 0, 3),
    (3, 2, 5),
    (5, -3, 2),
    (0, 0, 0),
    (0, 3, 4),
  ]) {
    testWidgets('catalog $start, details change $delta, back shows $expected', (
      tester,
    ) async {
      await app.mount(tester);
      await select(tester, start);
      await open(tester);
      expectDetails(start == 0 ? 1 : start);
      expect(pending(), start);
      await change(tester, delta);
      expect(pending(), expected);
      await back(tester);
      expectCard(expected);
      expect(app.cart.state.items, isEmpty);
      expect(app.remote.offsets, [0]);
    });
  }

  testWidgets('open details follows catalog changes without reloading', (
    tester,
  ) async {
    await app.mount(tester);
    await open(tester);
    final product = catalog().products.first;
    app.products.selectProduct(product, 4);
    await tester.pumpAndSettle();
    expectDetails(4);
    app.products.selectProduct(product, 0);
    await tester.pumpAndSettle();
    expectDetails(1);
    await back(tester);
    expectCard(0);
    expect(app.remote.offsets, [0]);
  });

  testWidgets(
    'success clears immediately, resets details and survives system back',
    (tester) async {
      await app.mount(tester);
      await select(tester, 3);
      await open(tester);
      await add(tester);
      expect(app.cart.state.itemCount, 3);
      expect(pending(), 0);
      expectDetails(1);
      await back(tester);
      expectCard(0);
    },
  );

  testWidgets('back during save still clears on success without resubmitting', (
    tester,
  ) async {
    await app.mount(tester);
    await select(tester, 3);
    await open(tester);
    final save = app.saving = Completer<void>();
    await add(tester);
    expect(app.writes, 1);
    await tester.tapAt(tester.getCenter(inDetails(find.byIcon(Icons.add))));
    await tester.pump();
    expectDetails(3);
    await back(tester);
    expectCard(3);
    expect(
      tester.widget<CustomButton>(find.byType(CustomButton)).onTap,
      isNull,
    );
    await tester.tap(find.byType(CustomButton));
    await tester.pump();
    save.complete();
    await tester.pumpAndSettle();
    expect(app.remote.checks, 1);
    expect(app.cart.state.itemCount, 3);
    expectCard(0);
  });

  testWidgets(
    'Cart opens with five, then Products keeps pages, scroll and other selections',
    (tester) async {
      await app.mount(tester);
      await select(tester, 3);
      await select(tester, 2, '1');
      final grid = find.descendant(
        of: find.byType(ProductsList),
        matching: find.byType(CustomScrollView),
      );
      final scroll = tester.widget<CustomScrollView>(grid).controller!;
      await tester.scrollUntilVisible(
        card('30'),
        450,
        scrollable: find.descendant(
          of: grid,
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pumpAndSettle();
      final offset = scroll.offset;
      expect(offset, greaterThan(0));
      expect(catalog().products, hasLength(60));
      final pages = catalog().products;
      final pagination = catalog().pagination;
      await select(tester, 3, '30');
      await open(tester, '30');
      await change(tester, 2);
      expect(pending('30'), 5);
      await add(tester);
      expect(pending('30'), 0);
      expectDetails(1);
      await tester.tap(find.text(AppStrings.cart));
      await tester.pumpAndSettle();
      final item = tester.widget<CartItemCard>(find.byType(CartItemCard));
      expect(item.product.id, '30');
      expect(item.quantity, 5);
      await tester.tap(find.byIcon(Icons.home_rounded));
      await tester.pumpAndSettle();
      expectCard(0, '30');
      expect(pending(), 3);
      expect(pending('1'), 2);
      expect(catalog().products, same(pages));
      expect(catalog().pagination, same(pagination));
      expect(scroll.offset, closeTo(offset, 1));
      expect(app.remote.offsets, [0, 30]);
      await app.products.loadMore();
      expect(app.remote.offsets, [0, 30, 60]);
      expect(pending('30'), 0);
    },
  );

  testWidgets('a later bulk add skips the product already saved from details', (
    tester,
  ) async {
    await app.mount(tester);
    await select(tester, 3);
    await select(tester, 5, '1');
    app.products.selectProduct(catalog().products[2], 2);
    await open(tester, '1');
    await add(tester);
    expect(app.cart.state.items.single.product.id, '1');
    expect(app.cart.state.itemCount, 5);
    await back(tester);
    expectCard(3);
    expectCard(0, '1');
    expect(pending('2'), 2);
    await waitForSnackBar(tester);
    await tester.tap(find.text(AppStrings.addToCart));
    await tester.pumpAndSettle();
    expect(
      {for (final item in app.cart.state.items) item.product.id: item.quantity},
      {'0': 3, '1': 5, '2': 2},
    );
    expect(catalog().selectedProducts, isEmpty);
  });

  testWidgets(
    'pending five stays separate from two already saved until confirmed',
    (tester) async {
      await app.mount(tester);
      await select(tester, 2);
      await tester.tap(find.text(AppStrings.addToCart));
      await tester.pumpAndSettle();
      expect(app.cart.state.itemCount, 2);
      await select(tester, 3);
      await open(tester);
      await change(tester, 2);
      final save = app.saving = Completer<void>();
      await add(tester);
      expect(pending(), 5);
      expect(app.cart.state.itemCount, 2);
      expect(app.saved?.quantity, 2);
      expectDetails(5);
      save.complete();
      await tester.pumpAndSettle();
      expect(app.cart.state.itemCount, 7);
      expect(app.saved?.quantity, 7);
      expect(pending(), 0);
      expectDetails(1);
      await change(tester, 1);
      expectDetails(2);
      expect(pending(), 2);
      expect(app.cart.state.itemCount, 7);
    },
  );

  for (final failure in ['out of stock', 'network', 'write']) {
    testWidgets('$failure failure keeps five for a single successful retry', (
      tester,
    ) async {
      await app.mount(tester);
      await select(tester, 3);
      await open(tester);
      await change(tester, 2);
      app.remote.inStock = failure != 'out of stock';
      app.remote.failCheck = failure == 'network';
      app.failSave = failure == 'write';
      await add(tester);
      expectDetails(5);
      expect(pending(), 5);
      expect(app.cart.state.items, isEmpty);
      expect(app.saved, isNull);
      await back(tester);
      expectCard(5);
      await waitForSnackBar(tester);
      app.remote.inStock = true;
      app.remote.failCheck = false;
      app.failSave = false;
      await open(tester);
      expectDetails(5);
      final button = inDetails(find.text(AppStrings.addToCart));
      await tester.tap(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(app.remote.checks, 2);
      expect(app.cart.state.itemCount, 5);
      expect(app.saved?.quantity, 5);
      expect(pending(), 0);
      expectDetails(1);
    });
  }

  testWidgets(
    'default one adds without selecting or clearing a different card',
    (tester) async {
      await app.mount(tester);
      await select(tester, 2, '1');
      await open(tester);
      await change(tester, -1);
      expect(pending(), 0);
      await add(tester);
      expect(app.cart.state.itemCount, 1);
      expect(app.cart.state.items.single.product.id, '0');
      expect(pending(), 0);
      expect(pending('1'), 2);
    },
  );

  testWidgets(
    'edits survive search, price sort and returning to the full grid',
    (tester) async {
      await app.mount(tester);
      await select(tester, 3);
      await open(tester);
      await change(tester, 2);
      await back(tester);
      app.products.searchProducts('a', 'Item 1');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(card(), findsNothing);
      await app.products.changePriceSort('a', ProductPriceSort.highToLow);
      expect(catalog().products.first.id, '19');
      expect(pending(), 5);
      await app.products.changePriceSort('a', ProductPriceSort.lowToHigh);
      app.products.searchProducts('a', '');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expectCard(5);
      await open(tester);
      expectDetails(5);
      await add(tester);
      await back(tester);
      expectCard(0);
      expect(catalog().priceSort, ProductPriceSort.lowToHigh);
      expect(app.remote.offsets, [0, 0, 0, 0, 0]);
    },
  );

  testWidgets(
    'a late save cannot clear a selection with the same ID in another shop',
    (tester) async {
      await app.mount(tester);
      await select(tester, 3);
      await open(tester);
      final save = app.saving = Completer<void>();
      await add(tester);
      await back(tester);
      await app.products.fetchProducts('b');
      app.products.selectProduct(catalog().products.first, 4);
      save.complete();
      await tester.pumpAndSettle();
      expect(app.cart.state.itemCount, 3);
      expect(pending(), 4);
      expect(catalog().selectedProducts['0']?.product.shopId, 'b');
    },
  );

  testWidgets('closing both routes during saving is safe', (tester) async {
    await app.mount(tester);
    await select(tester, 3);
    await open(tester);
    final save = app.saving = Completer<void>();
    await add(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(app.products.isClosed, isTrue);
    save.complete();
    await tester.pump();
    expect(app.cart.state.itemCount, 3);
    expect(tester.takeException(), isNull);
  });

  testWidgets('product deep link edits and saves without a catalog provider', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await app.mount(tester, deepLink: true);
    final links = DeepLinkNavigator(
      app.shops,
      app.repo,
      PendingDeepLinkManager(),
    );
    await links.openPendingAfterLogin(() => 'user');
    final opening = links.handle(
      const AppDeepLink.product(shopId: 'a', productId: '0'),
    );
    await tester.pumpAndSettle();
    await opening;
    expectDetails(1);
    await change(tester, 3);
    expectDetails(4);
    await add(tester);
    expect(app.cart.state.itemCount, 4);
    expectDetails(1);
    await back(tester);
    expectCard(0);
  });
}
