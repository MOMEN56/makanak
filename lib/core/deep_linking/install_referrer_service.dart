import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:makanak/core/deep_linking/deep_link_navigator.dart';
import 'package:makanak/core/deep_linking/install_referrer_parser.dart';
import 'package:makanak/core/deep_linking/pending_deep_link_manager.dart';
import 'package:makanak/core/helper/print_helper.dart';
import 'package:package_info_plus/package_info_plus.dart';

class InstallReferrerService {
  InstallReferrerService(
    this._parser,
    this._navigator,
    this._pending, {
    MethodChannel methodChannel = const MethodChannel(
      'makanak/install_referrer',
    ),
    Future<String> Function()? installationId,
  }) : _channel = methodChannel,
       _installationId = installationId ?? _readInstallationId;

  final InstallReferrerParser _parser;
  final DeepLinkNavigator _navigator;
  final PendingDeepLinkManager _pending;
  final MethodChannel _channel;
  final Future<String> Function() _installationId;
  Future<void>? _initializing;

  static Future<String> _readInstallationId() async {
    try {
      final info = await PackageInfo.fromPlatform();
      return info.installTime?.millisecondsSinceEpoch.toString() ?? 'local';
    } catch (error) {
      PrintHelper.warning(
        'Install time unavailable (${error.runtimeType}). Using local marker.',
        tag: 'InstallReferrer',
      );
      return 'local';
    }
  }

  Future<void> initialize() => _initializing ??= _initialize();

  Future<void> _initialize() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final install = await _installationId();
      if (await _pending.processedInstall(install)) {
        PrintHelper.tag(
          'InstallReferrer',
          'Already saved for this installation.',
        );
        return;
      }
      final raw = await _channel.invokeMethod<String>('getInstallReferrer');
      final link = _parser.parse(raw ?? '');
      if (link == null) {
        PrintHelper.tag('InstallReferrer', 'No supported destination.');
        return;
      }
      PrintHelper.tag(
        'InstallReferrer',
        'Received ${link.type.name} destination.',
      );
      await _navigator.handle(link, install: install);
    } catch (error) {
      PrintHelper.warning(
        'Referrer unavailable (${error.runtimeType}).',
        tag: 'InstallReferrer',
      );
    }
  }
}
