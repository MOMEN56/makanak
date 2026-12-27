import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:makanak/core/errors/failures.dart';
import 'package:makanak/core/pagination/pagination_status.dart';
import 'package:makanak/core/utils/app_strings.dart';
import 'package:makanak/shared/widgets/pagination_footer.dart';
import 'package:makanak/shared/widgets/pagination_listener.dart';

void main() {
  testWidgets('checks short content, inactive tabs, resize and disposal', (
    tester,
  ) async {
    var calls = 0;
    Widget screen(bool enabled, double height) => MaterialApp(
      home: Scaffold(
        body: PaginationListener(
          enabled: enabled,
          onLoadMore: () => calls++,
          builder:
              (controller) => ListView(
                controller: controller,
                children: [SizedBox(height: height)],
              ),
        ),
      ),
    );
    await tester.pumpWidget(screen(false, 100));
    await tester.pumpAndSettle();
    expect(calls, 0);
    await tester.pumpWidget(screen(true, 100));
    await tester.pumpAndSettle();
    expect(calls, 1);
    await tester.pumpWidget(screen(true, 1800));
    await tester.pumpAndSettle();
    expect(calls, 1);
    await tester.binding.setSurfaceSize(const Size(1000, 1500));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpAndSettle();
    expect(calls, 2);
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });
  testWidgets('footer renders loading, manual retry and end states', (
    tester,
  ) async {
    var retries = 0;
    Widget footer(PaginationStatus status) => MaterialApp(
      home: Scaffold(
        body: PaginationFooter(status: status, onRetry: () => retries++),
      ),
    );
    await tester.pumpWidget(
      footer(const PaginationStatus(hasMore: true, isLoadingMore: true)),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pumpWidget(
      footer(
        const PaginationStatus(
          hasMore: true,
          loadMoreFailure: Failure('offline'),
        ),
      ),
    );
    await tester.tap(find.text(AppStrings.retry));
    expect(retries, 1);
    await tester.pumpWidget(footer(const PaginationStatus(hasMore: false)));
    expect(find.byType(TextButton), findsNothing);
  });
}
