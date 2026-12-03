import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:tpe_mobile/l10n/app_localizations.dart';
import 'package:tpe_mobile/providers/auth_provider.dart';
import 'package:tpe_mobile/providers/evaluation_provider.dart';
import 'package:tpe_mobile/routes/app_routes.dart';
import 'package:tpe_mobile/theme/app_theme.dart';
import 'package:tpe_mobile/widgets/custom_button.dart';
import 'package:tpe_mobile/widgets/file_transfer_panel.dart';

class StudentDashboardScreen extends StatefulWidget {
  const StudentDashboardScreen({super.key});

  @override
  State<StudentDashboardScreen> createState() => _StudentDashboardScreenState();
}

class _StudentDashboardScreenState extends State<StudentDashboardScreen> {
  Future<void> _logout() async {
    await context.read<AuthProvider>().logout();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(
        context, AppRoutes.login, (route) => false);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadDashboardData();
    });
  }

  Future<void> _loadDashboardData() async {
    if (!mounted) return;
    final provider = context.read<EvaluationProvider>();
    final locale = Localizations.localeOf(context).languageCode;
    if (context.read<AuthProvider>().isLocalDemo) {
      await provider.loadLocalDemoData(locale);
      await provider.loadOfflineCount();
      return;
    }
    await Future.wait([
      provider.loadActivePeriod(),
      provider.loadEvaluationForm(locale),
      provider.loadOfflineCount(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    final evalProv = context.watch<EvaluationProvider>();

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.tr('dashboard')),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: l10n.tr('offline_saved'),
            onPressed: () async {
              await Navigator.pushNamed(context, AppRoutes.offlineEvaluation);
              if (!context.mounted) return;
              await context.read<EvaluationProvider>().loadOfflineCount();
            },
            icon: Badge(
              isLabelVisible: evalProv.offlineCount > 0,
              label: Text('${evalProv.offlineCount}'),
              child: const Icon(Icons.cloud_sync),
            ),
          ),
          IconButton(icon: const Icon(Icons.logout), onPressed: _logout),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadDashboardData,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${l10n.tr('welcome')}, ${user?.name ?? ''}',
                  style: Theme.of(context).textTheme.headlineMedium),
              if (auth.isLocalDemo) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.accentGold.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    l10n.tr('local_demo_banner'),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Text(l10n.tr('institution'),
                  style:
                      const TextStyle(color: AppTheme.textGray, fontSize: 13)),
              const SizedBox(height: 20),
              _statRow(l10n.tr('student_id'), user?.employeeOrStudentId ?? '-'),
              _statRow(l10n.tr('department'), user?.department ?? '-'),
              _statRow(
                  l10n.tr('semester'), evalProv.activePeriod?.semester ?? '-'),
              const SizedBox(height: 16),
              _periodCard(context, l10n, evalProv),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                      child: _statTile(
                          l10n.tr('total_courses'),
                          '${evalProv.evaluationTargets.length}',
                          Icons.menu_book)),
                  const SizedBox(width: 12),
                  Expanded(
                      child: _statTile(
                          l10n.tr('completed'),
                          '${evalProv.evaluationTargets.where((e) => e.isCompleted).length}',
                          Icons.check_circle,
                          AppTheme.successGreen)),
                  Expanded(
                      child: _statTile(
                          l10n.tr('pending'),
                          '${evalProv.evaluationTargets.where((e) => e.isPending).length}',
                          Icons.pending,
                          AppTheme.accentGold)),
                ],
              ),
              const SizedBox(height: 16),
              _progressSection(context, l10n, evalProv),
              if (!auth.isLocalDemo && auth.isStudent) ...[
                const SizedBox(height: 16),
                const FileTransferPanel(),
              ],
              const SizedBox(height: 24),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(l10n.tr('start_evaluation'),
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(height: 12),
              CustomButton(
                text: l10n.tr('start_evaluation'),
                onPressed: evalProv.activePeriod == null
                    ? null
                    : () => Navigator.pushNamed(
                        context, AppRoutes.evaluationSelection),
              ),
              if (!auth.isLocalDemo) ...[
                const SizedBox(height: 24),
                _notificationsSection(context, l10n),
              ],
            ],
          ),
        ),
      ),
      bottomNavigationBar: _buildBottomNav(auth, context),
    );
  }

  final NumberFormat _percent = NumberFormat.percentPattern();

  Widget _statRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
              width: 130,
              child: Text(label,
                  style:
                      const TextStyle(color: AppTheme.textGray, fontSize: 14))),
          const SizedBox(width: 12),
          Expanded(
              child: Text(value,
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, fontSize: 14))),
        ],
      ),
    );
  }

  Widget _periodCard(
      BuildContext context, AppLocalizations l10n, EvaluationProvider p) {
    final period = p.activePeriod;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.event, color: AppTheme.primaryBlue, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(l10n.tr('active_period'),
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 15)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
                period != null
                    ? '${period.academicYear} ${period.semester}'
                    : l10n.tr('no_active_period'),
                style: const TextStyle(fontSize: 16, color: AppTheme.textDark)),
            const SizedBox(height: 6),
            Text(
                period != null
                    ? '${DateFormat('MMM d, y').format(DateTime.tryParse(period.startDate) ?? DateTime.now())} - ${DateFormat('MMM d, y').format(DateTime.tryParse(period.endDate) ?? DateTime.now())}'
                    : '',
                style: const TextStyle(fontSize: 13, color: AppTheme.textGray)),
            if (period != null && !period.isOpen)
              const Text('Period is not open for evaluation.',
                  style: TextStyle(fontSize: 12, color: AppTheme.errorRed)),
          ],
        ),
      ),
    );
  }

  Widget _progressSection(
      BuildContext context, AppLocalizations l10n, EvaluationProvider p) {
    final total = p.evaluationTargets.length;
    final completed = p.evaluationTargets.where((e) => e.isCompleted).length;
    final pct = total > 0 ? completed / total : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(l10n.tr('completion_rate'),
                style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(_percent.format(pct),
                style: const TextStyle(
                    fontWeight: FontWeight.bold, color: AppTheme.primaryBlue)),
          ],
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(
            value: pct,
            color: AppTheme.primaryBlue,
            backgroundColor: const Color(0xFFE5E7EB)),
      ],
    );
  }

  Widget _notificationsSection(BuildContext context, AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.tr('notifications'),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.surfaceWhite,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFE5E7EB)),
          ),
          child: TextButton.icon(
            onPressed: () =>
                Navigator.pushNamed(context, AppRoutes.notifications),
            icon: const Icon(Icons.open_in_new),
            label: Text(l10n.tr('notifications')),
          ),
        ),
      ],
    );
  }

  Widget _statTile(String label, String value, IconData icon, [Color? color]) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color ?? AppTheme.primaryBlue, size: 28),
          const SizedBox(height: 8),
          Text(value,
              style:
                  const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(label, style: TextStyle(fontSize: 12, color: AppTheme.textGray)),
        ],
      ),
    );
  }

  Widget _buildBottomNav(AuthProvider auth, BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final items = <BottomNavigationBarItem>[
      BottomNavigationBarItem(
          icon: const Icon(Icons.home), label: l10n?.tr('home') ?? 'Home'),
      BottomNavigationBarItem(
          icon: const Icon(Icons.edit_document),
          label: l10n?.tr('evaluations') ?? 'Evaluations'),
      if (auth.isTeacher)
        BottomNavigationBarItem(
            icon: const Icon(Icons.assessment),
            label: l10n?.tr('results') ?? 'Results'),
      BottomNavigationBarItem(
          icon: const Icon(Icons.notifications_none),
          label: l10n?.tr('notifications') ?? 'Notifications'),
      BottomNavigationBarItem(
          icon: const Icon(Icons.person),
          label: l10n?.tr('profile') ?? 'Profile'),
    ];
    return BottomNavigationBar(
      currentIndex: 0,
      onTap: (i) {
        final routes = <String?>[null, AppRoutes.evaluationSelection];
        if (auth.isTeacher) routes.add(AppRoutes.results);
        routes.addAll([AppRoutes.notifications, AppRoutes.profile]);
        final route = routes[i];
        if (route != null) Navigator.pushNamed(context, route);
      },
      items: items,
      selectedItemColor: AppTheme.primaryBlue,
      unselectedItemColor: AppTheme.textGray,
      type: BottomNavigationBarType.fixed,
    );
  }
}
