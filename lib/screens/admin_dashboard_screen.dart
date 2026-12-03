import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tpe_mobile/l10n/app_localizations.dart';
import 'package:tpe_mobile/providers/auth_provider.dart';
import 'package:tpe_mobile/routes/app_routes.dart';
import 'package:tpe_mobile/services/api_service.dart';
import 'package:tpe_mobile/theme/app_theme.dart';
import 'package:tpe_mobile/widgets/file_transfer_panel.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key, this.api});

  final ApiService? api;

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  late final ApiService _api;
  bool _loading = true;
  bool _loadStarted = false;
  bool _periodActionInProgress = false;
  String? _error;
  _AdminDashboardData? _data;

  @override
  void initState() {
    super.initState();
    _api = widget.api ?? ApiService();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loadStarted && context.read<AuthProvider>().isAdministrator) {
      _loadStarted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadDashboard();
      });
    }
  }

  Future<void> _loadDashboard() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final responses = await Future.wait([
        _api.getAdminUsers(),
        _api.getAdminDepartments(),
        _api.getAdminCourses(),
        _api.getAdminPeriods(),
        _api.getAdminAuditLogs(),
      ]);

      Map<String, dynamic>? participation;
      try {
        participation = await _api.getAdminParticipation();
      } on ApiException catch (error) {
        if (error.statusCode != 404) rethrow;
      }

      if (!mounted) return;
      final periods = _records(responses[3]);
      final openPeriod = periods.cast<Map<String, dynamic>?>().firstWhere(
            (period) => period?['status'] == 'open',
            orElse: () => null,
          );
      setState(() {
        _data = _AdminDashboardData(
          userCount: _total(responses[0]),
          departmentCount: _total(responses[1]),
          courseCount: _total(responses[2]),
          periodCount: _total(responses[3]),
          openPeriod: openPeriod,
          periods: periods,
          participation: _mapValue(participation?['data']),
          recentActivity: _records(responses[4]).take(5).toList(),
        );
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is ApiException ? error.message : error.toString();
        _loading = false;
      });
    }
  }

  Future<void> _logout() async {
    await context.read<AuthProvider>().logout();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(
        context, AppRoutes.login, (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isAdministrator = context.watch<AuthProvider>().isAdministrator;
    final isLocalDemo = context.watch<AuthProvider>().isLocalDemo;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.tr('admin_dashboard')),
        actions: [
          IconButton(
            tooltip: l10n.tr('refresh'),
            onPressed: _loading ? null : _loadDashboard,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: l10n.tr('logout'),
            onPressed: _logout,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: !isAdministrator
          ? Center(child: Text(l10n.tr('administrator_access_required')))
          : _buildBody(l10n, isLocalDemo),
    );
  }

  Widget _buildBody(AppLocalizations l10n, bool isLocalDemo) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.tr('dashboard_load_error')),
              const SizedBox(height: 8),
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _loadDashboard,
                icon: const Icon(Icons.refresh),
                label: Text(l10n.tr('retry')),
              ),
            ],
          ),
        ),
      );
    }

    final data = _data!;
    final columns = MediaQuery.sizeOf(context).width > 650 ? 4 : 2;
    return RefreshIndicator(
      onRefresh: _loadDashboard,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          GridView.count(
            crossAxisCount: columns,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: columns == 2 ? 1.75 : 1.45,
            children: [
              _MetricCard(
                label: l10n.tr('users'),
                value: data.userCount,
                icon: Icons.people_outline,
              ),
              _MetricCard(
                label: l10n.tr('departments'),
                value: data.departmentCount,
                icon: Icons.account_tree_outlined,
              ),
              _MetricCard(
                label: l10n.tr('courses'),
                value: data.courseCount,
                icon: Icons.menu_book_outlined,
              ),
              _MetricCard(
                label: l10n.tr('evaluation_periods'),
                value: data.periodCount,
                icon: Icons.event_note_outlined,
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildActivePeriodCard(data.openPeriod, l10n),
          const SizedBox(height: 16),
          _buildPeriodManagementCard(data.periods, l10n),
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              key: const Key('open-admin-management'),
              leading: const Icon(Icons.admin_panel_settings_outlined),
              title: Text(l10n.tr('admin_management')),
              subtitle: Text(l10n.tr('admin_management_description')),
              trailing: const Icon(Icons.chevron_right),
              onTap: () =>
                  Navigator.pushNamed(context, AppRoutes.adminManagement),
            ),
          ),
          const SizedBox(height: 16),
          _buildParticipationCard(data.participation, l10n),
          const SizedBox(height: 20),
          Text(l10n.tr('recent_activity'),
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          if (data.recentActivity.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(l10n.tr('no_recent_activity')),
              ),
            )
          else
            ...data.recentActivity.map((activity) => Card(
                  child: ListTile(
                    leading:
                        const Icon(Icons.history, color: AppTheme.primaryBlue),
                    title: Text(activity['action']?.toString() ?? ''),
                    subtitle: Text(activity['user']?.toString() ?? ''),
                  ),
                )),
          if (!isLocalDemo) ...[
            const SizedBox(height: 16),
            FileTransferPanel(api: _api),
          ],
        ],
      ),
    );
  }

  Widget _buildActivePeriodCard(
      Map<String, dynamic>? period, AppLocalizations l10n) {
    final periodName = period == null
        ? l10n.tr('no_open_period')
        : '${period['academic_year'] ?? ''} · ${period['semester'] ?? ''}';
    return Card(
      child: ListTile(
        leading: const Icon(Icons.calendar_month, color: AppTheme.primaryBlue),
        title: Text(l10n.tr('active_period')),
        subtitle: Text(periodName),
      ),
    );
  }

  Widget _buildPeriodManagementCard(
      List<Map<String, dynamic>> periods, AppLocalizations l10n) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(l10n.tr('manage_evaluation_periods'),
                      style: Theme.of(context).textTheme.titleMedium),
                ),
                IconButton(
                  key: const Key('create-period'),
                  tooltip: l10n.tr('create_period'),
                  onPressed: _periodActionInProgress
                      ? null
                      : () => _createPeriod(l10n),
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            if (periods.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(l10n.tr('no_evaluation_periods')),
              )
            else
              ...periods.asMap().entries.map((entry) => _buildPeriodTile(
                    entry.value,
                    entry.key < periods.length - 1,
                    l10n,
                  )),
          ],
        ),
      ),
    );
  }

  Widget _buildPeriodTile(
      Map<String, dynamic> period, bool showDivider, AppLocalizations l10n) {
    final id = _intValue(period['id']);
    final status = period['status']?.toString() ?? 'draft';
    final academicYear = period['academic_year']?.toString() ?? '';
    final semester = period['semester']?.toString() ?? '';
    final statusKey = switch (status) {
      'open' => 'period_status_open',
      'closed' => 'period_status_closed',
      'published' => 'period_status_published',
      _ => 'period_status_draft',
    };

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('$academicYear · $semester',
                    style: Theme.of(context).textTheme.titleSmall),
              ),
              Chip(label: Text(l10n.tr(statusKey))),
            ],
          ),
          Text(
            '${_displayDate(period['start_date'])} – ${_displayDate(period['end_date'])}',
          ),
          Text(l10n.tr('minimum_responses', [
            '${_intValue(period['min_response_threshold'])}',
          ])),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              if (period['can_open'] == true)
                _periodActionButton(
                  id,
                  'open',
                  l10n.tr('open_period_action'),
                  Icons.play_arrow,
                  l10n,
                ),
              if (period['can_close'] == true)
                _periodActionButton(
                  id,
                  'close',
                  l10n.tr('close_period_action'),
                  Icons.stop,
                  l10n,
                ),
              if (period['can_publish'] == true)
                _periodActionButton(
                  id,
                  'publish',
                  l10n.tr('publish_period_action'),
                  Icons.publish,
                  l10n,
                ),
            ],
          ),
          if (showDivider) const Divider(height: 24),
        ],
      ),
    );
  }

  Widget _periodActionButton(int periodId, String action, String label,
      IconData icon, AppLocalizations l10n) {
    return OutlinedButton.icon(
      key: Key('$action-period-$periodId'),
      onPressed: _periodActionInProgress
          ? null
          : () => _confirmPeriodAction(periodId, action, l10n),
      icon: Icon(icon, size: 18),
      label: Text(label),
    );
  }

  Future<void> _confirmPeriodAction(
      int periodId, String action, AppLocalizations l10n) async {
    final actionKey = switch (action) {
      'open' => 'open_period_action',
      'close' => 'close_period_action',
      _ => 'publish_period_action',
    };
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.tr(actionKey)),
        content: Text(l10n.tr('confirm_period_action', [
          l10n.tr(actionKey),
        ])),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.tr('cancel')),
          ),
          ElevatedButton(
            key: const Key('confirm-period-action'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.tr('yes')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _periodActionInProgress = true);
    try {
      if (action == 'open') {
        await _api.openAdminPeriod(periodId);
      } else if (action == 'close') {
        await _api.closeAdminPeriod(periodId);
      } else {
        await _api.publishAdminPeriod(periodId);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.tr('period_action_success'))),
      );
      await _loadDashboard();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error is ApiException
              ? error.message
              : l10n.tr('period_action_failed')),
        ),
      );
    } finally {
      if (mounted) setState(() => _periodActionInProgress = false);
    }
  }

  Future<void> _createPeriod(AppLocalizations l10n) async {
    final formKey = GlobalKey<FormState>();
    final academicYearController = TextEditingController();
    final semesterController = TextEditingController();
    final startDateController = TextEditingController();
    final endDateController = TextEditingController();
    final thresholdController = TextEditingController(text: '5');
    String? startDate;
    String? endDate;

    final period = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(l10n.tr('create_period')),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: academicYearController,
                    decoration:
                        InputDecoration(labelText: l10n.tr('academic_year')),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? l10n.tr('field_required')
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: semesterController,
                    decoration: InputDecoration(labelText: l10n.tr('semester')),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? l10n.tr('field_required')
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: startDateController,
                    readOnly: true,
                    decoration: InputDecoration(
                      labelText: l10n.tr('start_date'),
                      suffixIcon: const Icon(Icons.calendar_today),
                    ),
                    validator: (_) =>
                        startDate == null ? l10n.tr('field_required') : null,
                    onTap: () async {
                      final selected = await showDatePicker(
                        context: dialogContext,
                        initialDate: DateTime.tryParse(startDate ?? '') ??
                            DateTime.now(),
                        firstDate: DateTime(2000),
                        lastDate: DateTime(2100),
                      );
                      if (selected == null) return;
                      setDialogState(() {
                        startDate = _dateText(selected);
                        startDateController.text = startDate!;
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: endDateController,
                    readOnly: true,
                    decoration: InputDecoration(
                      labelText: l10n.tr('end_date'),
                      suffixIcon: const Icon(Icons.calendar_today),
                    ),
                    validator: (_) {
                      if (endDate == null) return l10n.tr('field_required');
                      if (startDate == null ||
                          !DateTime.parse(endDate!)
                              .isAfter(DateTime.parse(startDate!))) {
                        return l10n.tr('period_end_after_start');
                      }
                      return null;
                    },
                    onTap: () async {
                      final selected = await showDatePicker(
                        context: dialogContext,
                        initialDate: DateTime.tryParse(endDate ?? '') ??
                            DateTime.tryParse(startDate ?? '') ??
                            DateTime.now(),
                        firstDate: DateTime(2000),
                        lastDate: DateTime(2100),
                      );
                      if (selected == null) return;
                      setDialogState(() {
                        endDate = _dateText(selected);
                        endDateController.text = endDate!;
                      });
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: thresholdController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: l10n.tr('minimum_response_threshold'),
                    ),
                    validator: (value) {
                      final threshold = int.tryParse(value ?? '');
                      return threshold == null || threshold < 1
                          ? l10n.tr('invalid_threshold')
                          : null;
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(l10n.tr('cancel')),
            ),
            ElevatedButton(
              key: const Key('submit-create-period'),
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                Navigator.pop(dialogContext, {
                  'academic_year': academicYearController.text.trim(),
                  'semester': semesterController.text.trim(),
                  'start_date': startDate!,
                  'end_date': endDate!,
                  'min_response_threshold': int.parse(thresholdController.text),
                });
              },
              child: Text(l10n.tr('create')),
            ),
          ],
        ),
      ),
    );

    academicYearController.dispose();
    semesterController.dispose();
    startDateController.dispose();
    endDateController.dispose();
    thresholdController.dispose();
    if (period == null || !mounted) return;

    setState(() => _periodActionInProgress = true);
    try {
      await _api.createAdminPeriod(
        academicYear: period['academic_year'] as String,
        semester: period['semester'] as String,
        startDate: period['start_date'] as String,
        endDate: period['end_date'] as String,
        minResponseThreshold: period['min_response_threshold'] as int,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.tr('period_created'))),
      );
      await _loadDashboard();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error is ApiException
              ? error.message
              : l10n.tr('period_action_failed')),
        ),
      );
    } finally {
      if (mounted) setState(() => _periodActionInProgress = false);
    }
  }

  Widget _buildParticipationCard(
      Map<String, dynamic>? participation, AppLocalizations l10n) {
    final summary = _mapValue(participation?['summary']);
    if (summary.isEmpty) {
      return Card(
        child: ListTile(
          leading: const Icon(Icons.groups_outlined),
          title: Text(l10n.tr('participation')),
          subtitle: Text(l10n.tr('no_open_period')),
        ),
      );
    }

    final completed = _intValue(summary['completed']);
    final expected = _intValue(summary['total_expected']);
    final pending = _intValue(summary['pending']);
    final percentage = _doubleValue(summary['participation_rate']);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.tr('participation'),
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text('${percentage.toStringAsFixed(1)}%'),
            const SizedBox(height: 8),
            LinearProgressIndicator(
                value: (percentage / 100).clamp(0, 1).toDouble()),
            const SizedBox(height: 8),
            Text('${l10n.tr('completed')}: $completed / $expected'),
            Text('${l10n.tr('pending')}: $pending'),
          ],
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final int value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            Icon(icon, color: AppTheme.primaryBlue),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('$value', style: Theme.of(context).textTheme.titleLarge),
                  Text(label, maxLines: 2, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AdminDashboardData {
  const _AdminDashboardData({
    required this.userCount,
    required this.departmentCount,
    required this.courseCount,
    required this.periodCount,
    required this.openPeriod,
    required this.periods,
    required this.participation,
    required this.recentActivity,
  });

  final int userCount;
  final int departmentCount;
  final int courseCount;
  final int periodCount;
  final Map<String, dynamic>? openPeriod;
  final List<Map<String, dynamic>> periods;
  final Map<String, dynamic>? participation;
  final List<Map<String, dynamic>> recentActivity;
}

List<Map<String, dynamic>> _records(Map<String, dynamic>? response) {
  final value = response?['data'];
  if (value is! List) return [];
  return value
      .whereType<Map>()
      .map((record) => Map<String, dynamic>.from(record))
      .toList();
}

Map<String, dynamic> _mapValue(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  return {};
}

int _total(Map<String, dynamic>? response) {
  final meta = _mapValue(response?['meta']);
  final total = meta['total'];
  if (total is num) return total.toInt();
  return int.tryParse('$total') ?? _records(response).length;
}

int _intValue(dynamic value) =>
    value is num ? value.toInt() : int.tryParse('$value') ?? 0;

double _doubleValue(dynamic value) =>
    value is num ? value.toDouble() : double.tryParse('$value') ?? 0;

String _dateText(DateTime date) => [
      date.year.toString().padLeft(4, '0'),
      date.month.toString().padLeft(2, '0'),
      date.day.toString().padLeft(2, '0'),
    ].join('-');

String _displayDate(dynamic value) =>
    value == null ? '—' : value.toString().split('T').first;
