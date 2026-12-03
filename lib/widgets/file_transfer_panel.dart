import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:tpe_mobile/providers/auth_provider.dart';
import 'package:tpe_mobile/services/api_service.dart';

class FileTransferPanel extends StatefulWidget {
  const FileTransferPanel({super.key, this.api});

  final ApiService? api;

  @override
  State<FileTransferPanel> createState() => _FileTransferPanelState();
}

class _FileTransferPanelState extends State<FileTransferPanel> {
  static const _allowedExtensions = [
    'pdf',
    'doc',
    'docx',
    'xls',
    'xlsx',
    'jpg',
    'png',
    'zip',
  ];

  late final ApiService _api;
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  List<Map<String, dynamic>> _inbox = [];
  List<Map<String, dynamic>> _sent = [];
  List<Map<String, dynamic>> _students = [];
  List<Map<String, dynamic>> _departments = [];
  PlatformFile? _selectedFile;
  Uint8List? _selectedBytes;
  String _recipientType = 'all_students';
  int? _recipientId;
  bool _showSent = false;
  bool _loading = true;
  bool _uploading = false;
  String? _error;

  bool get _isAdmin => context.read<AuthProvider>().isAdministrator;

  @override
  void initState() {
    super.initState();
    _api = widget.api ?? ApiService();
    _loadFiles();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _loadFiles() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final results = await Future.wait([
        _api.getSharedFiles(),
        _api.getSharedFiles(sent: true),
      ]);
      List<Map<String, dynamic>> students = [];
      List<Map<String, dynamic>> departments = [];
      if (_isAdmin) {
        final recipients = await Future.wait([
          _api.getAdminUsers(role: 'student'),
          _api.getAdminDepartments(),
        ]);
        students = _records(recipients[0]);
        departments = _records(recipients[1]);
      }
      if (!mounted) return;
      setState(() {
        _inbox = results[0];
        _sent = results[1];
        _students = students;
        _departments = departments;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error =
            error is ApiException ? error.message : 'Unable to load files.';
        _loading = false;
      });
    }
  }

  Future<void> _chooseFile() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: _allowedExtensions,
    );
    if (!mounted || files.isEmpty) return;
    final file = files.first;
    final reportedSize = await file.length();
    if (reportedSize != null && reportedSize > 20 * 1024 * 1024) {
      _showMessage('Files must be 20 MB or smaller.');
      return;
    }
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    if (bytes.lengthInBytes > 20 * 1024 * 1024) {
      _showMessage('Files must be 20 MB or smaller.');
      return;
    }
    setState(() {
      _selectedFile = file;
      _selectedBytes = bytes;
    });
  }

  Future<void> _upload() async {
    final selected = _selectedFile;
    final bytes = _selectedBytes;
    if (selected == null || bytes == null) {
      _showMessage('Choose a file to upload.');
      return;
    }
    if (_isAdmin && _recipientType != 'all_students' && _recipientId == null) {
      _showMessage('Choose a recipient first.');
      return;
    }
    setState(() => _uploading = true);
    try {
      await _api.uploadSharedFile(
        filename: selected.name,
        bytes: bytes,
        title: _titleController.text,
        description: _descriptionController.text,
        recipientType: _isAdmin ? _recipientType : null,
        recipientId: _isAdmin ? _recipientId : null,
      );
      if (!mounted) return;
      _titleController.clear();
      _descriptionController.clear();
      setState(() {
        _selectedFile = null;
        _selectedBytes = null;
        _showSent = true;
        _uploading = false;
      });
      await _loadFiles();
      _showMessage('File uploaded successfully.');
    } catch (error) {
      if (!mounted) return;
      setState(() => _uploading = false);
      _showMessage(
        error is ApiException ? error.message : 'File upload failed.',
      );
    }
  }

  Future<void> _download(Map<String, dynamic> item) async {
    final id = _asInt(item['id']);
    if (id == null) return;
    try {
      final result = await _api.downloadSharedFile(
        id,
        item['original_name']?.toString() ?? 'shared_file_$id',
      );
      final directory = await getApplicationDocumentsDirectory();
      final safeName = path.basename(result.filename).replaceAll(
            RegExp(r'[^A-Za-z0-9._-]'),
            '_',
          );
      final destination = File(path.join(directory.path, safeName));
      await destination.writeAsBytes(result.bytes, flush: true);
      if (mounted) _showMessage('Saved ${path.basename(destination.path)}');
    } catch (error) {
      if (mounted) {
        _showMessage(
          error is ApiException ? error.message : 'Download failed.',
        );
      }
    }
  }

  Future<void> _delete(Map<String, dynamic> item) async {
    final id = _asInt(item['id']);
    if (id == null) return;
    try {
      await _api.deleteSharedFile(id);
      await _loadFiles();
      if (mounted) _showMessage('File deleted.');
    } catch (error) {
      if (mounted) {
        _showMessage(
          error is ApiException ? error.message : 'Delete failed.',
        );
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final userId = context.watch<AuthProvider>().user?.id;
    final files = _showSent ? _sent : _inbox;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Shared files',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              _isAdmin
                  ? 'Receive student documents and send files to students.'
                  : 'Send documents to the administration and receive shared files.',
            ),
            const SizedBox(height: 12),
            if (_isAdmin) ...[
              DropdownButtonFormField<String>(
                initialValue: _recipientType,
                decoration: const InputDecoration(labelText: 'Send to'),
                items: const [
                  DropdownMenuItem(
                    value: 'all_students',
                    child: Text('All students'),
                  ),
                  DropdownMenuItem(
                    value: 'student',
                    child: Text('One student'),
                  ),
                  DropdownMenuItem(
                    value: 'department',
                    child: Text('Department'),
                  ),
                ],
                onChanged: (value) => setState(() {
                  _recipientType = value ?? 'all_students';
                  _recipientId = null;
                }),
              ),
              if (_recipientType == 'student')
                DropdownButtonFormField<int>(
                  initialValue: _recipientId,
                  decoration: const InputDecoration(labelText: 'Student'),
                  items: _students
                      .map((student) {
                        final id = _asInt(student['id']);
                        return DropdownMenuItem<int>(
                          value: id,
                          child: Text('${student['name']} (#$id)'),
                        );
                      })
                      .where((item) => item.value != null)
                      .toList(),
                  onChanged: (value) => setState(() => _recipientId = value),
                ),
              if (_recipientType == 'department')
                DropdownButtonFormField<int>(
                  initialValue: _recipientId,
                  decoration: const InputDecoration(labelText: 'Department'),
                  items: _departments
                      .map((department) {
                        final id = _asInt(department['id']);
                        return DropdownMenuItem<int>(
                          value: id,
                          child: Text(
                            '${department['name']} (${department['code']})',
                          ),
                        );
                      })
                      .where((item) => item.value != null)
                      .toList(),
                  onChanged: (value) => setState(() => _recipientId = value),
                ),
            ],
            TextField(
              controller: _titleController,
              maxLength: 200,
              decoration: const InputDecoration(labelText: 'Title (optional)'),
            ),
            TextField(
              controller: _descriptionController,
              maxLength: 1000,
              decoration: const InputDecoration(
                labelText: 'Description (optional)',
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _uploading ? null : _chooseFile,
                    icon: const Icon(Icons.attach_file),
                    label: Text(_selectedFile?.name ?? 'Choose document'),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: _uploading ? null : _upload,
                  icon: _uploading
                      ? const SizedBox.square(
                          dimension: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.upload),
                  label: const Text('Upload'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(
                  value: false,
                  label: Text('Inbox'),
                  icon: Icon(Icons.inbox_outlined),
                ),
                ButtonSegment(
                  value: true,
                  label: Text('Sent'),
                  icon: Icon(Icons.outbox_outlined),
                ),
              ],
              selected: {_showSent},
              onSelectionChanged: (selection) =>
                  setState(() => _showSent = selection.first),
            ),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_error != null)
              ListTile(
                title: Text(_error!),
                trailing: IconButton(
                  tooltip: 'Retry',
                  onPressed: _loadFiles,
                  icon: const Icon(Icons.refresh),
                ),
              )
            else if (files.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text('No shared files yet.'),
              )
            else
              ...files.map((item) {
                final fileId = _asInt(item['id']);
                final senderId = _asInt(item['sender_id']);
                final canDelete = _isAdmin || senderId == userId;
                final size = _asInt(item['file_size']) ?? 0;
                final direction = _showSent
                    ? 'To ${item['recipient_type'] ?? 'recipient'}'
                    : 'From ${item['sender_name'] ?? 'sender'}';
                return ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.insert_drive_file_outlined),
                  title: Text(
                    item['title']?.toString() ??
                        item['original_name']?.toString() ??
                        'File',
                  ),
                  subtitle: Text(
                    '${item['original_name'] ?? ''} • '
                    '${item['file_type'] ?? ''} • ${_formatSize(size)}\n'
                    '$direction',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  isThreeLine: true,
                  trailing: Wrap(
                    spacing: 0,
                    children: [
                      IconButton(
                        tooltip: 'Download',
                        onPressed:
                            fileId == null ? null : () => _download(item),
                        icon: const Icon(Icons.download_outlined),
                      ),
                      if (canDelete)
                        IconButton(
                          tooltip: 'Delete',
                          onPressed:
                              fileId == null ? null : () => _delete(item),
                          icon: const Icon(Icons.delete_outline),
                        ),
                    ],
                  ),
                );
              }),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _loading ? null : _loadFiles,
                icon: const Icon(Icons.refresh),
                label: const Text('Refresh files'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

List<Map<String, dynamic>> _records(Map<String, dynamic> response) {
  final value = response['data'];
  if (value is! List) return [];
  return value
      .whereType<Map>()
      .map((item) => Map<String, dynamic>.from(item))
      .toList();
}

int? _asInt(dynamic value) =>
    value is num ? value.toInt() : int.tryParse('$value');

String _formatSize(int size) {
  if (size < 1024) return '$size B';
  if (size < 1024 * 1024) return '${(size / 1024).toStringAsFixed(1)} KB';
  return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
}