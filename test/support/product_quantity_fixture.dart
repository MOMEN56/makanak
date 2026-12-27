import 'dart:async';

import 'package:dartz/dartz.dart' show Either, right;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:makanak/core/domain/repos/address_repository.dart';
import 'package:makanak/core/errors/failures.dart';
import 'package:makanak/core/models/user_address_model.dart';
import 'package:makanak/core/pagination/pagination_cursor.dart';
import 'package:makanak/core/presentation/manager/address_cubit/address_cubit.dart';
import 'package:makanak/core/routing/app_router.dart';
import 'package:makanak/core/services/service_locator.dart';
import 'package:makanak/core/services/supabase_auth_service.dart';
import 'package:makanak/core/utils/app_navigator_key.dart';
import 'package:makanak/core/utils/app_route_tracker.dart';
import 'package:makanak/features/auth/presentation/manager/auth_cubit/auth_cubit.dart';
import 'package:makanak/features/cart/data/services/cart_local_storage.dart';
import 'package:makanak/features/cart/domain/repos/cart_repository.dart';
import 'package:makanak/features/cart/presentation/manager/cart_cubit/cart_cubit.dart';
import 'package:makanak/features/cart/presentation/manager/cart_cubit/cart_cubit_registry.dart';
import 'package:makanak/features/cart/presentation/manager/checkout_cubit/checkout_cubit.dart';
import 'package:makanak/features/cart/services/cart_availability_service.dart';
import 'package:makanak/features/notifications/data/repos/notifications_repository.dart';
import 'package:makanak/features/order_history/data/data_sources/orders_remote_data_source.dart';
import 'package:makanak/features/order_history/data/repos/order_history_repository_impl.dart';
import 'package:makanak/features/order_history/presentation/manager/order_history_cubit/order_history_cubit.dart';
import 'package:makanak/features/shop/data/data_sources/products_remote_data_source.dart';
import 'package:makanak/features/shop/data/repos/products_repo_impl.dart';
import 'package:makanak/features/shop/presentation/manager/products_cubit/products_cubit.dart';
import 'package:makanak/features/shop/presentation/views/shop_navigation_view.dart';
import 'package:makanak/features/shops/data/models/shop_model.dart';
import 'package:makanak/features/shops/data/repos/shops_repo.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supa;

import 'fake_auth_repo.dart';

const shop = ShopModel(id: 'a', name: 'Shop', category: 'Food');

class ShopFixture {
  final remote = TestProductsSource();
  final ShopsRepo shops = _Shops();
  late final repo = ProductsRepoImpl(remote);
  late final availability = CartAvailabilityService(repo, shops);
  late final products = ProductsCubit(repo);
  late final CartCubit cart = _Cart(repo, availability, _save);
  CartLocalData? saved;
  Completer<void>? saving;
  bool failSave = false;
  int writes = 0;

  Future<void> _save(String user, CartLocalData item) async {
    writes++;
    await saving?.future;
    if (failSave) throw StateError('Write failed');
    saved = item;
  }

  Future<void> mount(WidgetTester tester, {bool deepLink = false}) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final authRepo = FakeAuthRepo()..current = session('user');
    final auth = AuthCubit(authRepo);
    await auth.initialize();
    final registry = CartCubitRegistry((_) => cart);
    getIt
      ..registerSingleton(registry)
      ..registerFactory(() => products)
      ..registerFactory(() => AddressCubit(_Addresses(), _Auth(session())))
      ..registerFactory(() => CheckoutCubit(_Checkout(), availability, shops))
      ..registerFactory(
        () => OrderHistoryCubit(
          OrderHistoryRepositoryImpl(_Orders()),
          _Auth(session()),
        ),
      )
      ..registerSingleton<NotificationsRepository>(_Notifications());

    addTearDown(() async {
      await auth.close();
      await authRepo.events.close();
      await registry.disposeAll();
      await getIt.reset();
      AppRouteTracker.currentSettings = null;
    });

    await tester.pumpWidget(
      BlocProvider.value(
        value: auth,
        child: MaterialApp(
          navigatorKey: appNavigatorKey,
          navigatorObservers: [appRouteObserver],
          onGenerateRoute: onGenerateRoute,
          builder:
              (_, child) => Directionality(
                textDirection: TextDirection.rtl,
                child: child!,
              ),
          home:
              deepLink
                  ? const Scaffold()
                  : const ShopNavigationView(shopModel: shop),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }
}

class TestProductsSource extends Fake implements ProductsRemoteDataSource {
  final offsets = <int>[];
  int checks = 0;
  bool inStock = true;
  bool failCheck = false;

  Map<String, dynamic> _row(String shopId, String id) => {
    'id': id,
    'shop_id': shopId,
    'name': 'Item $id',
    'price': int.parse(id) + 1,
    'in_stock': inStock,
  };

  @override
  Future<List<Map<String, dynamic>>> fetchVisibleProductsByShopId(
    String shopId, {
    String query = '',
    bool? priceAscending,
    required int offset,
    required int limit,
  }) async {
    offsets.add(offset);
    final rows = List.generate(90, (i) => _row(shopId, '$i'));
    return (priceAscending == false ? rows.reversed : rows)
        .where((row) => row['name'].toString().contains(query))
        .skip(offset)
        .take(limit)
        .toList();
  }

  @override
  Future<Map<String, dynamic>?> fetchProductByShopAndId({
    required String shopId,
    required String productId,
  }) async {
    checks++;
    if (failCheck) throw TimeoutException('Product check');
    return _row(shopId, productId);
  }
}

// Keep disk operations out of the widget tests. Validation and additions use CartCubit.
class _Cart extends CartCubit {
  _Cart(
    super.repo,
    super.availability,
    Future<void> Function(String, CartLocalData) save,
  ) : super(userId: 'user', saveItem: save);

  @override
  Future<void> restoreSavedCart({String? shopId}) async {}

  @override
  Future<void> refreshCartAvailability({String? shopId}) async {}
}

class _Shops extends Fake implements ShopsRepo {
  @override
  Future<Either<Failure, ShopModel?>> fetchShopById(String shopId) async =>
      right(shop);
}

class _Auth extends Fake implements SupabaseAuthService {
  _Auth(this.currentSession);
  @override
  final supa.Session currentSession;
  @override
  Stream<supa.AuthState> get onAuthStateChange => const Stream.empty();
}

class _Orders extends Fake implements OrdersRemoteDataSource {
  @override
  Future<List<Map<String, dynamic>>> fetchUserOrders({
    PaginationCursor? cursor,
    required int limit,
  }) async => [];
}

class _Notifications extends Fake implements NotificationsRepository {
  @override
  Stream<Never> watchLatestNotification() => const Stream.empty();
}

class _Addresses extends Fake implements AddressRepository {
  @override
  Future<List<UserAddressModel>> loadStoredAddresses() async => [
    UserAddressModel.fromJson({'id': 'home'}),
  ];
  @override
  Future<Either<Failure, List<UserAddressModel>>> fetchUserAddresses() async =>
      right(await loadStoredAddresses());
}

class _Checkout extends Fake implements CartRepository {}
