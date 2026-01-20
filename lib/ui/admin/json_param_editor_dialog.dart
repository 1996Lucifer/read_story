import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:read_story/design_system.dart';

class JsonParamEditorDialog extends StatefulWidget {
  final String? initialKey;
  final String? initialValue;
  final String? initialDescription;
  final bool isNew;

  const JsonParamEditorDialog({
    super.key,
    this.initialKey,
    this.initialValue,
    this.initialDescription,
    this.isNew = false,
  });

  @override
  State<JsonParamEditorDialog> createState() => _JsonParamEditorDialogState();
}

class _JsonParamEditorDialogState extends State<JsonParamEditorDialog> {
  late TextEditingController _keyController;
  late TextEditingController _valueController;
  late TextEditingController _descController;
  bool _isRawMode = true;

  // Structured data
  Map<String, String> _mapData = {};
  List<String> _listData = [];
  bool _isLastParsedMap = true; // Track if we last parsed a Map or List
  bool _canSwitchToStructured = false;

  @override
  void initState() {
    super.initState();
    _keyController = TextEditingController(text: widget.initialKey);
    _valueController = TextEditingController(text: widget.initialValue);
    _descController = TextEditingController(text: widget.initialDescription);

    // Try to auto-detect if we should show structured view
    _tryParseJson();
    if (_canSwitchToStructured) {
      _isRawMode = false;
    }
  }

  @override
  void dispose() {
    _keyController.dispose();
    _valueController.dispose();
    _descController.dispose();
    super.dispose();
  }

  void _tryParseJson() {
    final text = _valueController.text.trim();
    if (text.isEmpty) {
      _canSwitchToStructured = true;
      _isLastParsedMap = true;
      _mapData = {};
      return;
    }

    try {
      final decoded = jsonDecode(text);
      if (decoded is Map) {
        _mapData = {};
        for (var entry in decoded.entries) {
          if (entry.value is Map || entry.value is List) {
            _mapData[entry.key.toString()] = jsonEncode(entry.value);
          } else {
            _mapData[entry.key.toString()] = entry.value.toString();
          }
        }
        _isLastParsedMap = true;
        _canSwitchToStructured = true;
      } else if (decoded is List) {
        _listData = decoded.map((e) {
          if (e is Map || e is List) {
            return jsonEncode(e);
          }
          return e.toString();
        }).toList();
        _isLastParsedMap = false;
        _canSwitchToStructured = true;
      } else {
        _canSwitchToStructured = false;
      }
    } catch (e) {
      _canSwitchToStructured = false;
    }
  }

  void _syncToRaw() {
    if (_isLastParsedMap) {
      // Convert map back to simplified JSON (strings only for this simple editor)
      // We try to keep numbers as numbers if possible, but for safety in this simple editor we might stringify
      // Let's try to infer types simply
      final Map<String, dynamic> exportMap = {};
      _mapData.forEach((key, value) {
        exportMap[key] = _tryInferType(value);
      });
      _valueController.text =
          const JsonEncoder.withIndent('  ').convert(exportMap);
    } else {
      final List<dynamic> exportList =
          _listData.map((e) => _tryInferType(e)).toList();
      _valueController.text =
          const JsonEncoder.withIndent('  ').convert(exportList);
    }
  }

  dynamic _tryInferType(String value) {
    if (value.toLowerCase() == 'true') return true;
    if (value.toLowerCase() == 'false') return false;
    final numVal = num.tryParse(value);
    if (numVal != null) return numVal;

    // Try to parse as JSON object/list to allow nested structures
    try {
      final trimmed = value.trim();
      if ((trimmed.startsWith('{') && trimmed.endsWith('}')) ||
          (trimmed.startsWith('[') && trimmed.endsWith(']'))) {
        return jsonDecode(value);
      }
    } catch (_) {}

    return value;
  }

  bool _isJson(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return false;
    if ((trimmed.startsWith('{') && trimmed.endsWith('}')) ||
        (trimmed.startsWith('[') && trimmed.endsWith(']'))) {
      try {
        jsonDecode(value);
        return true;
      } catch (_) {}
    }
    return false;
  }

  Future<void> _editNestedJson(
      String startValue, Function(String) onSave) async {
    // If it's a raw string that happens to be JSON, pass it as initialValue
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (context) => JsonParamEditorDialog(
        initialValue: startValue,
        isNew: false,
        // We act as if we are editing a value, so key/desc might be irrelevant
        // or we can treat this dialog as purely a value editor.
        // For recursive usage, the key/desc fields in the child dialog
        // might be confusing if we just want to edit the VALUE.
        // But reusing the dialog is the easiest path.
        // We can just ignore the key/desc result.
      ),
    );

    if (result != null && result['value'] != null) {
      onSave(result['value']!);
    }
  }

  void _toggleMode() {
    setState(() {
      if (_isRawMode) {
        _tryParseJson();
        if (_canSwitchToStructured) {
          _isRawMode = false;
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content:
                    Text('Invalid or unsupported JSON for structured mode')),
          );
        }
      } else {
        _syncToRaw();
        _isRawMode = true;
      }
    });
  }

  InputDecoration _getInputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: AppDesign.textSecondary),
      hintStyle:
          TextStyle(color: AppDesign.textSecondary.withValues(alpha: 0.5)),
      enabledBorder: const OutlineInputBorder(
        borderSide: BorderSide(color: AppDesign.border),
      ),
      focusedBorder: const OutlineInputBorder(
        borderSide: BorderSide(color: AppDesign.primaryPurple),
      ),
      border: const OutlineInputBorder(),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      alignLabelWithHint: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      title: Row(
        children: [
          Expanded(
            child: Text(
              widget.isNew ? 'New Parameter' : 'Edit Parameter',
              style: AppDesign.titleSmall,
            ),
          ),
          if (_canSwitchToStructured || !_isRawMode)
            IconButton(
              icon: Icon(_isRawMode ? Icons.data_object : Icons.code),
              tooltip:
                  _isRawMode ? 'Switch to Form Editor' : 'Switch to Raw JSON',
              color: AppDesign.primaryPurple,
              onPressed: _toggleMode,
            ),
        ],
      ),
      content: SizedBox(
        width: 600, // Make it wider for the editor
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Key Field
              // Only show Key/Desc if we are at the top level (checking if generic widget.initialKey was passed might be a proxy,
              // but for now let's show them. The user can ignore them for nested calls or we can hide them
              // if we added a flag `isNested`).
              // For simplicity, we keep showing them.
              TextField(
                controller: _keyController,
                decoration: _getInputDecoration('Key'),
                style: const TextStyle(color: AppDesign.textPrimary),
                enabled: widget.isNew,
              ),
              const SizedBox(height: 16),

              // Description Field
              TextField(
                controller: _descController,
                decoration: _getInputDecoration('Description'),
                style: const TextStyle(color: AppDesign.textPrimary),
              ),
              const SizedBox(height: 16),

              // Value Editor Area
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: AppDesign.border),
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Value',
                          style: AppDesign.bodySmall
                              .copyWith(fontWeight: FontWeight.bold),
                        ),
                        if (!_isRawMode)
                          TextButton.icon(
                            onPressed: () {
                              setState(() {
                                if (_isLastParsedMap) {
                                  _mapData['new_key_${_mapData.length}'] = '';
                                } else {
                                  _listData.add('');
                                }
                              });
                            },
                            icon: const Icon(Icons.add, size: 16),
                            label: const Text('Add Field'),
                            style: TextButton.styleFrom(
                                foregroundColor: AppDesign.primaryPurple),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (_isRawMode) ...[
                      TextField(
                        controller: _valueController,
                        decoration: _getInputDecoration('Value (JSON/String)')
                            .copyWith(hintText: 'Enter value or valid JSON...'),
                        onChanged: (val) {
                          // Check if we can enable the toggle button dynamically
                          setState(() {
                            _tryParseJson();
                          });
                        },
                        maxLines: 10,
                        style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 13,
                            color: AppDesign.textPrimary),
                      ),
                    ] else ...[
                      // Structured View
                      if (_isLastParsedMap)
                        _buildMapEditor()
                      else
                        _buildListEditor(),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, null),
          child: const Text('Cancel',
              style: TextStyle(color: AppDesign.textSecondary)),
        ),
        FilledButton(
          onPressed: () {
            // If in structured mode, sync back to raw text first
            if (!_isRawMode) {
              _syncToRaw();
            }

            Navigator.pop(context, {
              'key': _keyController.text,
              'value': _valueController.text,
              'desc': _descController.text,
            });
          },
          style: FilledButton.styleFrom(
            backgroundColor: AppDesign.primaryPurple,
          ),
          child: const Text('Save'),
        ),
      ],
    );
  }

  Widget _buildMapEditor() {
    if (_mapData.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16.0),
        child: Center(child: Text('Empty Object. Add a field above.')),
      );
    }

    final keys = _mapData.keys.toList();
    return Column(
      children: [
        for (int i = 0; i < keys.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8.0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 2,
                  child: TextFormField(
                    initialValue: keys[i],
                    decoration: _getInputDecoration('Key'),
                    onChanged: (newKey) {
                      final oldKey = keys[i];
                      final val = _mapData[oldKey];
                      setState(() {
                        _mapData.remove(oldKey);
                        _mapData[newKey] = val!;
                      });
                    },
                    style: const TextStyle(color: AppDesign.textPrimary),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 3,
                  child: Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          key: ValueKey(
                              'val_${keys[i]}'), // Helper to preserve state if needed
                          initialValue: _mapData[keys[i]],
                          decoration: _getInputDecoration('Value'),
                          onChanged: (newVal) {
                            _mapData[keys[i]] = newVal;
                            // Trigger rebuild to update trailing icon if it becomes JSON
                            setState(() {});
                          },
                          style: const TextStyle(color: AppDesign.textPrimary),
                        ),
                      ),
                      if (_isJson(_mapData[keys[i]]!))
                        IconButton(
                          icon: const Icon(Icons.open_in_new,
                              color: AppDesign.primaryPurple),
                          tooltip: 'Edit Nested JSON',
                          onPressed: () =>
                              _editNestedJson(_mapData[keys[i]]!, (newJson) {
                            setState(() {
                              _mapData[keys[i]] = newJson;
                            });
                          }),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline,
                      color: AppDesign.accentRed),
                  onPressed: () {
                    setState(() {
                      _mapData.remove(keys[i]);
                    });
                  },
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildListEditor() {
    if (_listData.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16.0),
        child: Center(child: Text('Empty List. Add an item above.')),
      );
    }

    return Column(
      children: [
        for (int i = 0; i < _listData.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8.0),
            child: Row(
              children: [
                Text('${i + 1}.',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: AppDesign.textSecondary)),
                const SizedBox(width: 8),
                Expanded(
                  child: Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          key: ValueKey('list_val_$i'),
                          initialValue: _listData[i],
                          decoration: _getInputDecoration('Value'),
                          onChanged: (newVal) {
                            _listData[i] = newVal;
                            setState(() {});
                          },
                          style: const TextStyle(color: AppDesign.textPrimary),
                        ),
                      ),
                      if (_isJson(_listData[i]))
                        IconButton(
                          icon: const Icon(Icons.open_in_new,
                              color: AppDesign.primaryPurple),
                          tooltip: 'Edit Nested JSON',
                          onPressed: () =>
                              _editNestedJson(_listData[i], (newJson) {
                            setState(() {
                              _listData[i] = newJson;
                            });
                          }),
                        ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline,
                      color: AppDesign.accentRed),
                  onPressed: () {
                    setState(() {
                      _listData.removeAt(i);
                    });
                  },
                ),
              ],
            ),
          ),
      ],
    );
  }
}
