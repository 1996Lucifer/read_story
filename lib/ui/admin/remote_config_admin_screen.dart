import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:read_story/design_system.dart';
import 'package:read_story/services/remote_config_admin_service.dart';
import 'package:read_story/ui/admin/json_param_editor_dialog.dart';
import 'package:read_story/widgets/corner_blob.dart';

class RemoteConfigAdminScreen extends StatefulWidget {
  const RemoteConfigAdminScreen({super.key});

  @override
  State<RemoteConfigAdminScreen> createState() =>
      _RemoteConfigAdminScreenState();
}

class _RemoteConfigAdminScreenState extends State<RemoteConfigAdminScreen> {
  RemoteConfigAdminService? _adminService;
  bool _isLoading = true;
  String? _errorMessage;
  Map<String, dynamic>? _currentConfig;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _initService();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _initService() async {
    try {
      _adminService = await RemoteConfigAdminService.init();
      if (_adminService!.isAuthenticated) {
        await _refreshConfig();
      }
    } catch (e) {
      _showError('Failed to initialize service: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _refreshConfig() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final config = await _adminService!.fetchConfig();
      setState(() {
        _currentConfig = config;
      });
    } catch (e) {
      _showError('Failed to fetch config: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _authenticate() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
        withData: true,
      );

      if (result != null) {
        Uint8List? fileBytes = result.files.first.bytes;
        if (fileBytes != null) {
          String jsonStr = utf8.decode(fileBytes);
          await _adminService!.authenticateWithJson(jsonStr);
          await _refreshConfig();
        }
      }
    } catch (e) {
      _showError('Authentication failed: $e');
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    setState(() => _errorMessage = message);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: AppDesign.accentRed),
    );
  }

  Future<void> _logout() async {
    await _adminService?.logout();
    setState(() {
      _currentConfig = null;
    });
  }

  Future<void> _editParameter(String key,
      {String? initialValue, String? initialDesc}) async {
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (context) => JsonParamEditorDialog(
        initialKey: key,
        initialValue: initialValue,
        initialDescription: initialDesc,
        isNew: initialValue == null,
      ),
    );

    if (result != null) {
      setState(() => _isLoading = true);
      try {
        await _adminService!.updateParameter(
          result['key']!,
          result['value']!,
          description: result['desc'],
        );
        await _refreshConfig();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Saved successfully'),
              backgroundColor: AppDesign.primaryGreen,
            ),
          );
        }
      } catch (e) {
        _showError('Failed to save: $e');
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _deleteParameter(String key) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: const Text('Confirm Delete', style: AppDesign.titleSmall),
        content: Text('Are you sure you want to delete "$key"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel',
                style: TextStyle(color: AppDesign.textSecondary)),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: AppDesign.accentRed),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      setState(() => _isLoading = true);
      try {
        await _adminService!.deleteParameter(key);
        await _refreshConfig();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Deleted successfully'),
              backgroundColor: AppDesign.primaryGreen,
            ),
          );
        }
      } catch (e) {
        _showError('Failed to delete: $e');
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: ScreenBackground(
          color: AppDesign.primaryPurple,
          child: Center(
            child: CircularProgressIndicator(
              valueColor:
                  AlwaysStoppedAnimation<Color>(AppDesign.primaryPurple),
            ),
          ),
        ),
      );
    }

    // Auth Screen
    if (_adminService == null || !_adminService!.isAuthenticated) {
      return _buildAuthScreen();
    }

    // Dashboard
    return _buildDashboard();
  }

  Widget _buildAuthScreen() {
    return Scaffold(
      body: ScreenBackground(
        color: AppDesign.primaryPurple,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AppDesign.buildModernHeader(
                  title: 'Admin Portal',
                  subtitle: 'Remote Config Manager',
                  accentColor: AppDesign.primaryPurple,
                  icon: Icons.admin_panel_settings_rounded,
                ),
                const SizedBox(height: 32),
                AppDesign.buildCard(
                  child: SizedBox(
                    width: 400,
                    child: Column(
                      children: [
                        const Icon(
                          Icons.security_rounded,
                          size: 48,
                          color: AppDesign.textSecondary,
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Authentication Required',
                          style: AppDesign.titleSmall,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Upload your Firebase Service Account JSON to access the configuration.',
                          style: AppDesign.bodySmall,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 24),
                        AppDesign.buildButton(
                          text: 'Upload Service Account',
                          icon: Icons.upload_file_rounded,
                          color: AppDesign.primaryPurple,
                          expanded: true,
                          onPressed: _uploadJson,
                        ),
                        if (_errorMessage != null) ...[
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppDesign.accentRed.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color:
                                    AppDesign.accentRed.withValues(alpha: 0.2),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.error_outline,
                                    color: AppDesign.accentRed, size: 20),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(_errorMessage!,
                                      style: const TextStyle(
                                          color: AppDesign.accentRed,
                                          fontSize: 12)),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Helper method calling logical method with correct casing
  Future<void> _uploadJson() async {
    await _authenticate();
  }

  Widget _buildDashboard() {
    final parameters =
        _currentConfig?['parameters'] as Map<String, dynamic>? ?? {};

    // Filter logic
    final filteredKeys = parameters.keys.where((key) {
      if (_searchQuery.isEmpty) return true;
      return key.toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();

    return Scaffold(
      backgroundColor: Colors.white,
      body: ScreenBackground(
        color: AppDesign.primaryPurple,
        // Less intrusive background for dashboard
        showCornerBlob: false,
        showFloatingCircles: false,
        child: Column(
          children: [
            // Custom Header
            Container(
              padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.9),
                border: const Border(
                  bottom: BorderSide(color: AppDesign.border),
                ),
                boxShadow: AppDesign.softShadow,
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Remote Config',
                              style: AppDesign.titleMedium),
                          const SizedBox(height: 4),
                          Text(
                            _adminService?.projectId ?? 'Unknown Project',
                            style: AppDesign.bodySmall.copyWith(
                                color: AppDesign.primaryPurple,
                                fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.refresh_rounded),
                            tooltip: 'Refresh',
                            onPressed: _refreshConfig,
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            icon: const Icon(Icons.logout_rounded,
                                color: AppDesign.accentRed),
                            tooltip: 'Logout',
                            onPressed: _logout,
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  // Search Bar
                  TextField(
                    controller: _searchController,
                    style: const TextStyle(color: AppDesign.textPrimary),
                    onChanged: (value) => setState(() => _searchQuery = value),
                    decoration: InputDecoration(
                      hintText: 'Search parameters...',
                      prefixIcon: const Icon(Icons.search_rounded,
                          color: AppDesign.textSecondary),
                      filled: true,
                      fillColor: AppDesign.bgGray,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 16),
                    ),
                  ),
                ],
              ),
            ),

            // Content
            Expanded(
              child: _errorMessage != null
                  ? Center(
                      child: Text(_errorMessage!,
                          style: const TextStyle(color: AppDesign.accentRed)))
                  : ListView.builder(
                      padding: const EdgeInsets.all(24),
                      itemCount: filteredKeys.length,
                      itemBuilder: (context, index) {
                        final key = filteredKeys[index];
                        final valueMap =
                            parameters[key] as Map<String, dynamic>;
                        final value = valueMap['defaultValue']?['value'] ?? '';
                        final desc = valueMap['description'] ?? '';

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: AppDesign.buildCard(
                            padding: const EdgeInsets.all(0),
                            child: Theme(
                              data: Theme.of(context)
                                  .copyWith(dividerColor: Colors.transparent),
                              child: ExpansionTile(
                                tilePadding: const EdgeInsets.all(16),
                                title: Text(key, style: AppDesign.titleSmall),
                                subtitle: desc.isNotEmpty
                                    ? Padding(
                                        padding: const EdgeInsets.only(top: 4),
                                        child: Text(desc,
                                            style: AppDesign.bodySmall),
                                      )
                                    : null,
                                childrenPadding:
                                    const EdgeInsets.fromLTRB(16, 0, 16, 16),
                                children: [
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: AppDesign.bgSlate,
                                      borderRadius: BorderRadius.circular(8),
                                      border:
                                          Border.all(color: AppDesign.border),
                                    ),
                                    child: Text(
                                      value,
                                      style: const TextStyle(
                                        fontFamily: 'monospace',
                                        fontSize: 13,
                                        color: AppDesign.textPrimary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      TextButton.icon(
                                        onPressed: () => _deleteParameter(key),
                                        icon: const Icon(Icons.delete_outline,
                                            size: 18),
                                        label: const Text('Delete'),
                                        style: TextButton.styleFrom(
                                          foregroundColor: AppDesign.accentRed,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      FilledButton.icon(
                                        onPressed: () => _editParameter(key,
                                            initialValue: value,
                                            initialDesc: desc),
                                        icon: const Icon(Icons.edit_outlined,
                                            size: 18),
                                        label: const Text('Edit'),
                                        style: FilledButton.styleFrom(
                                          backgroundColor:
                                              AppDesign.primaryPurple,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _editParameter(''),
        backgroundColor: AppDesign.primaryPurple,
        icon: const Icon(Icons.add_rounded, color: Colors.white),
        label:
            const Text('Add Parameter', style: TextStyle(color: Colors.white)),
      ),
    );
  }
}
