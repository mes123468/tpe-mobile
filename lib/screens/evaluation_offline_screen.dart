import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tpe_mobile/l10n/app_localizations.dart';
import 'package:tpe_mobile/providers/auth_provider.dart';
import 'package:tpe_mobile/providers/evaluation_provider.dart';
import 'package:tpe_mobile/services/database_helper.dart';
import 'package:tpe_mobile/theme/app_theme.dart';

class EvaluationOfflineScreen extends StatefulWidget {
  final DatabaseHelper? database;

  const EvaluationOfflineScreen({super.key, this.database});

  @override
  State<EvaluationOfflineScreen> createState() =>
      _EvaluationOfflineScreenState();
}

class _EvaluationOfflineScreenState extends State<EvaluationOfflineScreen> {
  List<Map<String, dynamic>> _items = [];
  bool _syncing = false;
  late final DatabaseHelper _database = widget.database ?? DatabaseHelper();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final isLocalDemo = context.read<AuthProvider>().isLocalDemo;
      final list = isLocalDemo
          ? <Map<String, dynamic>>[]
          : await _database.getPendingOfflineEvaluations();
      final localDemos = await _database.getLocalDemoEvaluations();
      if (mounted) setState(() => _items = [...list, ...localDemos]);
    } catch (_) {
      if (mounted) setState(() => _items = []);
    }
  }

  Future<void> _sync() async {
    if (context.read<AuthProvider>().isLocalDemo) return;
    setState(() => _syncing = true);
    try {
      final result = await context.read<EvaluationProvider>().syncPending();
      final data = result['data'];
      final processed = data is List ? data.length : 0;
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Sync complete: $processed processed.'),
          backgroundColor: const Color(0xFF10B981),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Sync failed: $error'),
          backgroundColor: AppTheme.errorRed,
        ),
      );
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'saved_offline':
        return 'Saved Offline';
      case 'synchronizing':
        return 'Synchronizing';
      case 'submitted':
        return 'Submitted';
      case 'duplicate':
        return 'Duplicate';
      case 'rejected':
        return 'Rejected';
      case 'local_demo':
        return 'Local demo — device only';
      default:
        return status;
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'submitted':
        return const Color(0xFF10B981);
      case 'duplicate':
        return const Color(0xFFF59E0B);
      case 'rejected':
        return const Color(0xFFEF4444);
      case 'local_demo':
        return const Color(0xFF6B7280);
      default:
        return const Color(0xFF6B7280);
    }
  }

  Future<void> _showSavedEvaluation(Map<String, dynamic> row) async {
    final storedItems = row['items_json'];
    final decodedItems = storedItems is String ? jsonDecode(storedItems) : null;
    final items = decodedItems is List
        ? decodedItems.whereType<Map>().map(Map<String, dynamic>.from).toList()
        : <Map<String, dynamic>>[];
    final isLocalDemo = row['status'] == 'local_demo';
    final l10n = AppLocalizations.of(context)!;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${row['course_code']} - ${row['course_name']}'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(row['teacher_name'] as String? ?? ''),
              if (isLocalDemo) ...[
                const SizedBox(height: 8),
                Text(l10n.tr('local_demo_banner')),
              ],
              const Divider(height: 24),
              ...items.map((item) {
                final comment = item['comment'] as String?;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          '${l10n.tr('criterion_label')} ${item['criterion_id']}'),
                      Text('${l10n.tr('rating_label')}: ${item['score']} / 5'),
                      if (comment != null && comment.trim().isNotEmpty)
                        Text('${l10n.tr('comment_label')}: $comment'),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(l10n.tr('close')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isLocalDemo = context.watch<AuthProvider>().isLocalDemo;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.tr('offline_saved')), centerTitle: true),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _syncing || isLocalDemo ? null : _sync,
                icon: _syncing
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.cloud_sync),
                label: Text(isLocalDemo
                    ? l10n.tr('local_demo_no_sync')
                    : _syncing
                        ? 'Synchronizing...'
                        : 'Synchronize Now'),
              ),
            ),
          ),
          Expanded(
            child: _items.isEmpty
                ? const Center(child: Text('No offline evaluations.'))
                : ListView.builder(
                    itemCount: _items.length,
                    itemBuilder: (context, index) {
                      final row = _items[index];
                      final items =
                          (jsonDecode(row['items_json'] as String) as List)
                              .length;
                      return Card(
                        margin: const EdgeInsets.symmetric(
                            vertical: 6, horizontal: 16),
                        child: ListTile(
                          title: Text(
                              '${row['course_code']} - ${row['course_name']}'),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 4),
                              Text(
                                  '${row['teacher_name']}  |  $items criteria'),
                              Text(_statusLabel(row['status']),
                                  style: TextStyle(
                                      color: _statusColor(row['status']),
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold)),
                            ],
                          ),
                          trailing: Icon(
                            row['status'] == 'local_demo'
                                ? Icons.phone_android
                                : Icons.sync,
                            size: 18,
                          ),
                          onTap: () => _showSavedEvaluation(row),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
