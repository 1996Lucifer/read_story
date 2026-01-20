import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:googleapis_auth/auth_io.dart';
import 'package:shared_preferences/shared_preferences.dart';

class RemoteConfigAdminService {
  static const String _serviceAccountKey = 'service_account_json';
  static const String _projectIdKey = 'firebase_project_id';

  final SharedPreferences _prefs;
  AutoRefreshingAuthClient? _client;
  String? _projectId;
  String? _etag;

  RemoteConfigAdminService(this._prefs);

  static Future<RemoteConfigAdminService> init() async {
    final prefs = await SharedPreferences.getInstance();
    final service = RemoteConfigAdminService(prefs);
    await service._restoreSession();
    return service;
  }

  bool get isAuthenticated => _client != null;
  String? get projectId => _projectId;

  Future<void> _restoreSession() async {
    final jsonStr = _prefs.getString(_serviceAccountKey);
    if (jsonStr != null) {
      try {
        await authenticateWithJson(jsonStr);
      } catch (e) {
        debugPrint('Failed to restore session: $e');
        await logout();
      }
    }
  }

  Future<void> authenticateWithJson(String jsonStr) async {
    try {
      final jsonMap = jsonDecode(jsonStr);
      _projectId = jsonMap['project_id'];

      final accountCredentials = ServiceAccountCredentials.fromJson(jsonMap);
      _client = await clientViaServiceAccount(
        accountCredentials,
        ['https://www.googleapis.com/auth/firebase.remoteconfig'],
      );

      await _prefs.setString(_serviceAccountKey, jsonStr);
      if (_projectId != null) {
        await _prefs.setString(_projectIdKey, _projectId!);
      }
    } catch (e) {
      debugPrint('Authentication failed: $e');
      rethrow;
    }
  }

  Future<void> logout() async {
    _client?.close();
    _client = null;
    _projectId = null;
    await _prefs.remove(_serviceAccountKey);
    await _prefs.remove(_projectIdKey);
  }

  Future<Map<String, dynamic>> fetchConfig() async {
    if (_client == null || _projectId == null) {
      throw Exception('Not authenticated');
    }

    final url =
        'https://firebaseremoteconfig.googleapis.com/v1/projects/$_projectId/remoteConfig';
    final response = await _client!.get(Uri.parse(url));

    if (response.statusCode == 200) {
      _etag = response.headers['etag'];
      return jsonDecode(response.body) as Map<String, dynamic>;
    } else {
      throw Exception(
          'Failed to fetch config: ${response.statusCode} - ${response.body}');
    }
  }

  Future<void> updateParameter(String key, String value,
      {String? description}) async {
    if (_client == null || _projectId == null) {
      throw Exception('Not authenticated');
    }

    // 1. Fetch current config to get latest ETag
    final currentConfig = await fetchConfig();

    // 2. Prepare update
    final parameters =
        Map<String, dynamic>.from(currentConfig['parameters'] ?? {});

    parameters[key] = {
      'defaultValue': {'value': value},
      'description': description ?? parameters[key]?['description'] ?? '',
      'valueType': 'STRING', // Defaulting to STRING for simplicity
    };

    final updatedConfig = {
      'parameters': parameters,
      'conditions': currentConfig['conditions'] ?? [],
    };

    // 3. Publish update
    await _publishConfig(updatedConfig);
  }

  Future<void> deleteParameter(String key) async {
    if (_client == null || _projectId == null) {
      throw Exception('Not authenticated');
    }

    // 1. Fetch current config
    final currentConfig = await fetchConfig();

    // 2. Remove parameter
    final parameters =
        Map<String, dynamic>.from(currentConfig['parameters'] ?? {});
    if (!parameters.containsKey(key)) return; // Already deleted

    parameters.remove(key);

    final updatedConfig = {
      'parameters': parameters,
      'conditions': currentConfig['conditions'] ?? [],
    };

    // 3. Publish update
    await _publishConfig(updatedConfig);
  }

  Future<void> _publishConfig(Map<String, dynamic> config) async {
    final url =
        'https://firebaseremoteconfig.googleapis.com/v1/projects/$_projectId/remoteConfig';

    final response = await _client!.put(
      Uri.parse(url),
      headers: {
        'Content-Type': 'application/json',
        'If-Match':
            _etag ?? '*', // Use * if we strictly force, or _etag for safety
      },
      body: jsonEncode(config),
    );

    if (response.statusCode != 200) {
      throw Exception(
          'Failed to update config: ${response.statusCode} - ${response.body}');
    }

    // Update local ETag
    _etag = response.headers['etag'];
  }
}
