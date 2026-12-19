import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:makanak/core/deep_linking/deep_link_navigator.dart';
import 'package:makanak/core/deep_linking/deep_link_parser.dart';
import 'package:makanak/core/helper/print_helper.dart';

class DeepLinkService {
  DeepLinkService(
    this._deepLinkParser,
    this._deepLinkNavigator, {
    AppLinks? appLinks,
  }) : _appLinks = appLinks ?? AppLinks();

  final DeepLinkParser _deepLinkParser;
  final DeepLinkNavigator _deepLinkNavigator;
  final AppLinks _appLinks;

  StreamSubscription<Uri>? _linkSubscription;
  bool _isInitialized = false;
  Future<void> initialize() async {
    if (_isInitialized) return;
    _isInitialized = true;

    _linkSubscription = _appLinks.uriLinkStream.listen(
      (uri) => unawaited(_handle(uri)),
      onError: (Object error) {
        PrintHelper.warning(
          'Link stream failed (${error.runtimeType}).',
          tag: 'DeepLink',
        );
      },
    );
    try {
      final uri = await _appLinks.getInitialLink();
      if (uri != null && _isInitialized) await _handle(uri);
    } catch (error) {
      PrintHelper.warning(
        'Initial link failed (${error.runtimeType}).',
        tag: 'DeepLink',
      );
    }
  }

  Future<void> _handle(Uri uri) async {
    try {
      final link = _deepLinkParser.parse(uri);
      if (link != null) await _deepLinkNavigator.handle(link);
    } catch (error) {
      PrintHelper.warning(
        'Incoming link failed (${error.runtimeType}).',
        tag: 'DeepLink',
      );
    }
  }

  Future<void> dispose() async {
    _isInitialized = false;
    await _linkSubscription?.cancel();
    _linkSubscription = null;
  }
}
