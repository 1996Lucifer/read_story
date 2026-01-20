import 'dart:convert';

import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../util/platform_helper_stub.dart'
    if (dart.library.io) '../util/platform_helper_io.dart' as ph;

/// Result of an app version check.
class AppVersionInfo {
  final bool forceUpdate;
  final bool optionalUpdate;
  final String storeUrl;
  final String currentVersion;
  final String latestVersion;

  const AppVersionInfo({
    required this.forceUpdate,
    required this.optionalUpdate,
    required this.storeUrl,
    required this.currentVersion,
    required this.latestVersion,
  });

  bool get hasUpdate => forceUpdate || optionalUpdate;
}

/// Service to check app version against Firebase Remote Config and open the store.
/// Remote Config key: [app_version_config] — a JSON object with root + optional
/// "android" and "ios" overrides. See assets/remote_config/app_version_config.json.
class AppVersionService {
  static const String _keyAppVersionConfig = 'app_version_config';

  /// When non-null, an optional update is available; consumed by HomeScreen.
  static AppVersionInfo? pendingOptionalUpdateInfo;

  /// Compares two semantic versions (e.g. "1.0.0" vs "1.2.3").
  /// Returns: <0 if a < b, 0 if a == b, >0 if a > b
  static int _compareVersions(String a, String b) {
    final pa = _parseVersion(a);
    final pb = _parseVersion(b);
    for (int i = 0; i < 3; i++) {
      final va = i < pa.length ? pa[i] : 0;
      final vb = i < pb.length ? pb[i] : 0;
      if (va != vb) return va.compareTo(vb);
    }
    return 0;
  }

  static List<int> _parseVersion(String v) {
    return v
        .split('.')
        .map((s) => int.tryParse(s.trim()) ?? 0)
        .toList();
  }

  /// Picks platform block from [root] (android/ios) and merges with root. Missing
  /// keys in the platform block fall back to root. Returns a map with
  /// min_required_version, latest_version, force_update, store_url.
  static Map<String, dynamic> _mergedConfig(Map<String, dynamic> root) {
    Map<String, dynamic> platform = {};
    if (ph.isAndroid && root['android'] is Map) {
      platform = Map<String, dynamic>.from(root['android'] as Map);
    } else if (ph.isIOS && root['ios'] is Map) {
      platform = Map<String, dynamic>.from(root['ios'] as Map);
    }
    return {
      'min_required_version': platform['min_required_version'] ?? root['min_required_version'],
      'latest_version': platform['latest_version'] ?? root['latest_version'],
      'force_update': platform['force_update'] ?? root['force_update'],
      'store_url': platform['store_url'] ?? root['store_url'],
    };
  }

  static bool _parseForceUpdate(dynamic v) {
    if (v == null) return false;
    if (v is bool) return v;
    final s = v.toString().trim().toLowerCase();
    return s == 'true' || s == '1';
  }

  /// Performs version check. Call after Remote Config has been fetched (e.g. after StoryService.preloadStories).
  static Future<AppVersionInfo> check() async {
    final info = await PackageInfo.fromPlatform();
    final current = info.version;

    final rc = FirebaseRemoteConfig.instance;
    final jsonStr = rc.getString(_keyAppVersionConfig).trim();
    Map<String, dynamic> root = {};
    if (jsonStr.isNotEmpty) {
      try {
        final decoded = jsonDecode(jsonStr);
        if (decoded is Map) root = Map<String, dynamic>.from(decoded);
      } catch (_) { /* use empty root */ }
    }
    final c = _mergedConfig(root);

    final minRequired = (c['min_required_version']?.toString() ?? '').trim();
    final latest = (c['latest_version']?.toString() ?? '').trim();
    final forceUpdate = _parseForceUpdate(c['force_update']);
    final storeUrl = (c['store_url']?.toString() ?? '').trim();

    final optionalUpdate = !forceUpdate &&
        latest.isNotEmpty &&
        _compareVersions(current, latest) < 0;

    bool needForce = false;
    if (minRequired.isNotEmpty && _compareVersions(current, minRequired) < 0) {
      needForce = forceUpdate;
    }

    return AppVersionInfo(
      forceUpdate: needForce,
      optionalUpdate: needForce ? false : optionalUpdate,
      storeUrl: storeUrl.isNotEmpty ? storeUrl : _defaultStoreUrl(info.packageName),
      currentVersion: current,
      latestVersion: latest.isNotEmpty ? latest : current,
    );
  }

  static String _defaultStoreUrl(String packageName) {
    if (ph.isAndroid) {
      return 'https://play.google.com/store/apps/details?id=$packageName';
    }
    // iOS: we cannot build App Store URL without the Apple app ID; must come from Remote Config
    return '';
  }

  /// Opens the app store. Uses [info.storeUrl] if non-empty, otherwise builds default for Android.
  static Future<bool> openStore(String storeUrl) async {
    if (storeUrl.isEmpty) return false;
    final uri = Uri.tryParse(storeUrl);
    if (uri == null) return false;
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
