import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:dartz/dartz.dart' show Either, right;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:makanak/core/deep_linking/deep_link_navigator.dart';
import 'package:makanak/core/deep_linking/deep_link_parser.dart';
import 'package:makanak/core/deep_linking/deep_link_service.dart';
import 'package:makanak/core/deep_linking/install_referrer_service.dart';
import 'package:makanak/core/deep_linking/pending_deep_link_manager.dart';
import 'package:makanak/core/errors/failures.dart';
import 'package:makanak/core/pagination/paginated_result.dart';

import 'package:makanak/core/services/notification_service/push_notification_service.dart';
import 'package:makanak/core/services/service_locator.dart';
import 'package:makanak/core/utils/app_strings.dart';
import 'package:makanak/features/app_remote_config/domain/entities/app_access_result.dart';
import 'package:makanak/features/app_remote_config/domain/repos/app_remote_config_repo.dart';
import 'package:makanak/features/app_remote_config/presentation/manager/app_remote_config_cubit/app_remote_config_cubit.dart';
import 'package:makanak/features/auth/domain/repos/auth_repo.dart';
import 'package:makanak/features/auth/presentation/manager/auth_cubit/auth_cubit.dart';
import 'package:makanak/features/auth/presentation/views/sign_in_view.dart';
import 'package:makanak/features/shop/data/repos/products_repo.dart';
import 'package:makanak/features/shops/data/models/shop_model.dart';
import 'package:makanak/features/shops/data/repos/shops_repo.dart';
import 'package:makanak/features/shops/presentation/manager/shops_cubit/shops_cubit.dart';
import 'package:makanak/makanak_app.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/fake_auth_repo.dart';

class _Links extends Fake implements AppLinks {
  final uri = Uri.parse(
    'https://momen56.github.io/shops/example/products/item',
  );

  @override
  Future<Uri?> getInitialLink() async => uri;

  @override
  Stream<Uri> get uriLinkStream => Stream.value(uri);
}

class _Config implements AppRemoteConfigRepo {
  final result = Completer<AppAccessResult>();
  @override
  Future<AppAccessResult> checkAppAccess() => result.future;
}

class _Referrer extends Fake implements InstallReferrerService {
  @override
  Future<void> initialize() async {}
}

class _Push extends Fake implements PushNotificationService {
  bool ready = false;
  @override
  Future<void> markNavigationReady() async => ready = true;
  @override
  void resetNavigationReadiness() => ready = false;
}

class _Shops extends Fake implements ShopsRepo {
  final opened = <String>[];
  @override
  Future<Either<Failure, PaginatedResult<ShopModel>>> fetchShops({
    int offset = 0,
    String query = '',
  }) async => right(
    PaginatedResult.fromRows(const [], pageSize: 1, map: ShopModel.fromJson),
  );
  @override
  Future<Either<Failure, ShopModel?>> fetchShopById(String shopId) async {
    opened.add(shopId);
    return right(null);
  }
}

class _Products extends Fake implements ProductsRepo {}

void main() {
  for (final flow in ['email', 'registration', 'google']) {
    testWidgets(
      'Makanak gates duplicate cold links through $flow and remote config',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final repo = FakeAuthRepo();
        final auth = AuthCubit(repo);
        final config = _Config();
        final shops = _Shops();
        final pending = PendingDeepLinkManager();
        final navigator = DeepLinkNavigator(shops, _Products(), pending);
        final push = _Push();
        getIt.registerSingleton<AuthCubit>(auth);
        getIt.registerSingleton<AppRemoteConfigCubit>(
          AppRemoteConfigCubit(config),
        );
        getIt.registerSingleton<DeepLinkNavigator>(navigator);
        getIt.registerSingleton<DeepLinkService>(
          DeepLinkService(
            const DeepLinkParser(),
            navigator,
            appLinks: _Links(),
          ),
        );
        getIt.registerSingleton<InstallReferrerService>(_Referrer());
        getIt.registerSingleton<PushNotificationService>(push);
        getIt.registerFactory<ShopsCubit>(() => ShopsCubit(shops));
        addTearDown(() async {
          await repo.events.close();
          await getIt.reset();
        });
        await tester.pumpWidget(const MakanakApp());
        await tester.pumpAndSettle();
        expect(find.byType(SignInView), findsOneWidget);
        expect(pending.pending.single.productId, 'item');
        expect(shops.opened, isEmpty);

        final signingIn = switch (flow) {
          'email' => auth.signInWithEmailPassword(
            email: 'test@example.invalid',
            password: 'fixture',
          ),
          'registration' => auth.signUpWithEmailPassword(
            email: 'test@example.invalid',
            password: 'fixture',
          ),
          _ => auth.signInWithGoogle(),
        };
        await tester.pump();
        expect(pending.pending, hasLength(1));
        repo.current = session('second');
        repo.login.complete(right(AuthOperationResult(session: repo.current)));
        await signingIn;
        await tester.pumpAndSettle();
        expect(shops.opened, isEmpty);
        expect(push.ready, isFalse);
        config.result.complete(const AppAccessResult.allowed());
        await tester.pumpAndSettle();
        expect(shops.opened, ['example']);
        expect(find.text(AppStrings.shopDataUnavailable), findsOneWidget);
        expect(push.ready, isTrue);
        expect(pending.pending, isEmpty);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
