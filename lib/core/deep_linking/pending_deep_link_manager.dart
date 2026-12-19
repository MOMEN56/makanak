import 'dart:convert';

import 'package:makanak/core/deep_linking/app_deep_link.dart';
import 'package:makanak/core/deep_linking/deep_link_parser.dart';
import 'package:makanak/core/helper/print_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PendingDeepLinkManager {
  PendingDeepLinkManager({Future<SharedPreferences> Function()? preferences})
    : _preferences = preferences ?? SharedPreferences.getInstance;

  static const _key = 'pending_deep_links_v1';
  final Future<SharedPreferences> Function() _preferences;
  final List<AppDeepLink> _links = [];
  String? _processedInstall;
  bool _restored = false;
  late Future<void> _writes = Future.value();

  List<AppDeepLink> get pending => List.unmodifiable(_links);

  Future<void> restore() => _serialize(() async {
    if (_restored) return;
    final prefs = await _preferences();
    final raw = prefs.get(_key);
    if (raw is String) {
      try {
        final data = jsonDecode(raw);
        if (data is Map && data['links'] is List) {
          final saved = <AppDeepLink>{};
          for (final item in data['links'] as List) {
            if (item is! String) continue;
            final uri = Uri.tryParse(item);
            final link = uri == null ? null : const DeepLinkParser().parse(uri);
            if (link != null) saved.add(link);
          }
          saved.addAll(_links);
          _links
            ..clear()
            ..addAll(saved);
          if (data['install'] is String) _processedInstall = data['install'];
        }
      } on FormatException {
        PrintHelper.warning('Invalid pending link storage.', tag: 'DeepLink');
      }
    }
    _restored = true;
    PrintHelper.tag('DeepLink', 'Restored ${_links.length} pending links.');
  });

  Future<bool> processedInstall(String install) async {
    await restore();
    return _processedInstall == install;
  }

  Future<void> save(AppDeepLink link, {String? install}) async {
    await restore();
    await _serialize(() async {
      if (install != null && install == _processedInstall) return;
      if (!_links.contains(link)) _links.add(link);
      if (!_restored) return;
      if (await _persist(install ?? _processedInstall)) {
        _processedInstall = install ?? _processedInstall;
      }
    });
  }

  Future<void> complete(AppDeepLink link) => _serialize(() async {
    if (_links.remove(link) && _restored) await _persist(_processedInstall);
  });

  Future<bool> _persist(String? install) async {
    final prefs = await _preferences();
    // Write the destination and the install marker together, even across process death.
    final saved = await prefs.setString(
      _key,
      jsonEncode({
        'links': _links.map((link) => link.location).toList(),
        'install': install,
      }),
    );
    if (saved) {
      PrintHelper.tag('DeepLink', 'Saved ${_links.length} pending links.');
    } else {
      PrintHelper.warning('Could not persist pending links.', tag: 'DeepLink');
    }
    return saved;
  }

  Future<void> _serialize(Future<void> Function() operation) {
    return _writes = _writes.then((_) => operation()).catchError((
      Object error,
    ) {
      PrintHelper.warning(
        'Pending storage failed (${error.runtimeType}).',
        tag: 'DeepLink',
      );
    });
  }
}
