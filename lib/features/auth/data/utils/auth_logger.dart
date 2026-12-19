import 'package:makanak/core/helper/print_helper.dart';

abstract final class AuthLogger {
  static void logFailure(String operation, Object error) {
    PrintHelper.warning(
      '$operation failed (${error.runtimeType}).',
      tag: 'Auth',
    );
  }

  static void logAuthSetupIssue(String message) {
    PrintHelper.warning('Auth setup issue: $message', tag: 'Auth');
  }
}
