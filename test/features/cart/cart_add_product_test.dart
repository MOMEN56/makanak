import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:makanak/core/errors/failures.dart';
import 'package:makanak/features/cart/data/models/cart_view_arguments.dart';
import 'package:makanak/features/cart/data/services/cart_local_storage.dart';
import 'package:makanak/features/cart/presentation/manager/cart_cubit/cart_cubit.dart';
import 'package:makanak/features/cart/services/cart_availability_service.dart';
import 'package:makanak/features/shop/data/models/product_model.dart';
import 'package:makanak/features/shop/data/repos/products_repo.dart';
import 'package:shared_preferences/shared_preferences.dart';

const product = ProductModel(
  id: 'item',
  shopId: 'a',
  name: 'x',
  price: 10,
  stockQuantity: 1,
);

class _Products extends Fake implements ProductsRepo {
  int calls = 0;
  ProductModel? latest = product;
  @override
  Future<Either<Failure, ProductModel?>> fetchProductByShopAndId({
    required String shopId,
    required String productId,
  }) async {
    calls++;
    return right(latest);
  }
}

class _Availability extends Fake implements CartAvailabilityService {
  @override
  String? resolveShopId({required List<CartLocalData> items, String? shopId}) =>
      shopId;

  final pendingSync = Completer<void>();

  @override
  Future<CartAvailabilitySyncResult> syncItems({
    required List<CartLocalData> sourceItems,
    String? shopId,
  }) async {
    await pendingSync.future;
    return CartAvailabilitySyncResult(
      shopId: shopId,
      availableItems: sourceItems,
      removedItems: const [],
      didFetchLatestProducts: true,
    );
  }

  @override
  Future<CartShopValidationResult> validateShop(
    String shopId, {
    required String fetchFailureMessage,
  }) async => const CartShopValidationResult.valid(shippingPrice: 1);
}

void main() {
  test(
    'positive quantities, unavailable products, persistence failure and retry',
    () async {
      SharedPreferences.setMockInitialValues({});
      final repo = _Products();
      var fail = false;
      final cubit = CartCubit(
        repo,
        _Availability(),
        userId: 'user',
        saveItem: (id, item) async {
          if (fail) throw StateError('write failed');
          await CartLocalStorage.saveItem(id, item);
        },
      );
      addTearDown(cubit.close);
      Future<AddProductToCartResult> add(int n) => cubit.addProductSafely(
        CartViewArguments(
          product: product,
          quantity: n,
          primaryColor: Colors.blue,
        ),
      );
      expect((await add(0)).wasAdded, isFalse);
      expect(repo.calls, 0);
      expect((await add(2)).wasAdded, isTrue);
      fail = true;
      expect((await add(3)).wasAdded, isFalse);
      expect(cubit.state.itemCount, 2);
      fail = false;
      expect((await add(3)).wasAdded, isTrue);
      expect(cubit.state.itemCount, 5);
      expect(
        (await CartLocalStorage.loadProducts(userId: 'user')).single.quantity,
        5,
      );
      repo.latest = null;
      expect((await add(1)).wasAdded, isFalse);
      expect(cubit.state.itemCount, 5);
      expect(repo.calls, 4);
    },
  );
  test(
    'a late availability response cannot undo a confirmed addition',
    () async {
      SharedPreferences.setMockInitialValues({});
      final availability = _Availability();
      final cubit = CartCubit(_Products(), availability, userId: 'user');
      addTearDown(cubit.close);
      Future<AddProductToCartResult> add() => cubit.addProductSafely(
        CartViewArguments(
          product: product,
          quantity: 1,
          primaryColor: Colors.blue,
        ),
      );
      expect((await add()).wasAdded, isTrue);
      final refresh = cubit.refreshCartAvailability(shopId: 'a');
      expect((await add()).wasAdded, isTrue);
      availability.pendingSync.complete();
      await refresh;
      expect(cubit.state.itemCount, 2);
      expect(
        (await CartLocalStorage.loadProducts(userId: 'user')).single.quantity,
        2,
      );
    },
  );
}
