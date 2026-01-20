import 'dart:convert';

import 'package:firebase_remote_config/firebase_remote_config.dart';

import '../util/platform_helper_stub.dart'
    if (dart.library.io) '../util/platform_helper_io.dart' as ph;

/// Reads [content_sync_config] from Remote Config (JSON with root + optional
/// "android" and "ios" overrides). See assets/remote_config/content_sync_config.json.
class ContentSyncConfigService {
  static const String _keyContentSyncConfig = 'content_sync_config';

  /// Merges platform block (android/ios) with root. Missing keys in the
  /// platform block fall back to root.
  static Map<String, dynamic> _mergedConfig(Map<String, dynamic> root) {
    Map<String, dynamic> platform = {};
    if (ph.isAndroid && root['android'] is Map) {
      platform = Map<String, dynamic>.from(root['android'] as Map);
    } else if (ph.isIOS && root['ios'] is Map) {
      platform = Map<String, dynamic>.from(root['ios'] as Map);
    }
    return {
      'show_sync_popup': platform['show_sync_popup'] ?? root['show_sync_popup'],
    };
  }

  static bool _parseBool(dynamic v, {bool defaultValue = true}) {
    if (v == null) return defaultValue;
    if (v is bool) return v;
    final s = v.toString().trim().toLowerCase();
    if (s == 'true' || s == '1') return true;
    if (s == 'false' || s == '0') return false;
    return defaultValue;
  }

  /// Whether the "new stories and game words synced" popup is enabled by
  /// Remote Config for the current platform. User preference is checked separately.
  static bool getShowSyncPopupFromRemoteConfig() {
    final rc = FirebaseRemoteConfig.instance;
    final jsonStr = rc.getString(_keyContentSyncConfig).trim();
    Map<String, dynamic> root = {};
    if (jsonStr.isNotEmpty) {
      try {
        final decoded = jsonDecode(jsonStr);
        if (decoded is Map) root = Map<String, dynamic>.from(decoded);
      } catch (_) { /* use empty root, defaults to true */ }
    }
    final c = _mergedConfig(root);
    return _parseBool(c['show_sync_popup'], defaultValue: true);
  }
}
