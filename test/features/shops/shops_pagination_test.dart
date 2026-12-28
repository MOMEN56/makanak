import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:makanak/features/shops/data/data_sources/shops_remote_data_source.dart';
import 'package:makanak/features/shops/data/repos/shops_repo_impl.dart';
import 'package:makanak/features/shops/presentation/manager/shops_cubit/shops_cubit.dart';
import 'package:makanak/features/shops/presentation/manager/shops_cubit/shops_state.dart';

class _Shops extends Fake implements ShopsRemoteDataSource {
  final calls = <(String, int, int)>[];
  bool fail = false;
  Completer<void>? wait;
  @override
  Future<List<Map<String, dynamic>>> fetchVisibleActiveShops({
    String query = '',
    required int offset,
    required int limit,
  }) async {
    calls.add((query, offset, limit));
    final pending = wait;
    wait = null;
    if (pending != null) await pending.future;
    if (fail) throw Exception();
    return List.generate(
      61,
      (index) => {'id': index.toString(), 'name': 'shop', 'category': 'Test'},
    ).skip(offset).take(limit).toList();
  }
}

void main() {
  testWidgets(
    'clearing a debounced Arabic search ignores a late matching shop page',
    (tester) async {
      final remote = _Shops();
      final cubit = ShopsCubit(ShopsRepoImpl(remote));
      addTearDown(cubit.close);
      await cubit.fetchShops();
      final latePage = remote.wait = Completer<void>();
      cubit.searchShops('اس');
      cubit.searchShops('اسكندرية');
      await tester.pump(const Duration(milliseconds: 399));
      expect(remote.calls, hasLength(1));
      await tester.pump(const Duration(milliseconds: 1));
      expect(remote.calls.last, ('اسكندرية', 0, 31));
      cubit.searchShops('');
      await tester.pump(const Duration(milliseconds: 400));
      await cubit.loadMore();
      latePage.complete();
      await tester.pump();
      expect(cubit.appliedQuery, isEmpty);
      expect((cubit.state as ShopsSuccess).shops, hasLength(60));
      expect(remote.calls, [
        ('', 0, 31),
        ('اسكندرية', 0, 31),
        ('', 0, 31),
        ('', 30, 31),
      ]);
    },
  );

  testWidgets(
    'shops preserve content on failure, debounce and discard stale pages',
    (tester) async {
      final remote = _Shops();
      final cubit = ShopsCubit(ShopsRepoImpl(remote));
      addTearDown(cubit.close);
      ShopsSuccess content() => cubit.state as ShopsSuccess;
      await cubit.fetchShops();
      remote.fail = true;
      await cubit.loadMore();
      await cubit.loadMore();
      expect(content().shops, hasLength(30));
      expect(remote.calls, hasLength(2));
      remote.fail = false;
      await cubit.retryLoadMore();
      expect(remote.calls.last, ('', 30, 31));
      final hold = remote.wait = Completer<void>();
      final old = cubit.loadMore();
      cubit.searchShops('a');
      cubit.searchShops('b');
      await tester.pump(const Duration(milliseconds: 400));
      hold.complete();
      await old;
      expect(remote.calls.last, ('b', 0, 31));
      expect(content().shops, hasLength(30));
      await cubit.loadMore();
      await cubit.loadMore();
      expect(content().shops.map((s) => s.id).toSet(), hasLength(61));
      expect(content().pagination.hasMore, isFalse);
    },
  );
}
