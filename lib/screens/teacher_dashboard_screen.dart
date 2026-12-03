import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tpe_mobile/l10n/app_localizations.dart';
import 'package:tpe_mobile/providers/auth_provider.dart';
import 'package:tpe_mobile/providers/evaluation_provider.dart';
import 'package:tpe_mobile/routes/app_routes.dart';
import 'package:tpe_mobile/theme/app_theme.dart';
import 'package:tpe_mobile/widgets/custom_button.dart';

class TeacherDashboardScreen extends StatefulWidget {
  const TeacherDashboardScreen({super.key});

  @override
  State<TeacherDashboardScreen> createState() => _TeacherDashboardScreenState();
}

class _TeacherDashboardScreenState extends State<TeacherDashboardScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<EvaluationProvider>().loadActivePeriod();
      context.read<EvaluationProvider>().loadMyResults();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final auth = context.watch<AuthProvider>();
    final evalProv = context.watch<EvaluationProvider>();
    final user = auth.user;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.tr('dashboard')),
        centerTitle: true,
        actions: [
          IconButton(
              icon: const Icon(Icons.logout), onPressed: () => auth.logout()),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${l10n.tr('welcome')}, ${user?.name ?? ''}',
                style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 8),
            Text(l10n.tr('institution'),
                style: const TextStyle(color: AppTheme.textGray, fontSize: 13)),
            const SizedBox(height: 20),
            _statRow(l10n.tr('teacher_id'), user?.employeeOrStudentId ?? '-'),
            _statRow(l10n.tr('department'), user?.department ?? '-'),
            const SizedBox(height: 16),
            _resultsCard(context, l10n, evalProv),
            const SizedBox(height: 16),
            _activePeriodCard(context, l10n, evalProv),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomNav(context),
    );
  }

  Widget _statRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
              width: 150,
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

  Widget _resultsCard(BuildContext context, AppLocalizations l10n,
      EvaluationProvider evalProv) {
    final latestResult =
        evalProv.myResults.isEmpty ? null : evalProv.myResults.first;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.assessment,
                    color: AppTheme.primaryBlue, size: 20),
                const SizedBox(width: 10),
                Expanded(
                    child: Text(l10n.tr('overall_score'),
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 15))),
              ],
            ),
            const SizedBox(height: 10),
            Text(
                latestResult == null
                    ? '--'
                    : '${latestResult.overallScore.toStringAsFixed(1)}%',
                style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryBlue)),
            const SizedBox(height: 6),
            Text(
                latestResult == null
                    ? l10n.tr('results_empty')
                    : '${latestResult.academicYear} ${latestResult.semester}',
                style: const TextStyle(fontSize: 13, color: AppTheme.textGray)),
          ],
        ),
      ),
    );
  }

  Widget _activePeriodCard(BuildContext context, AppLocalizations l10n,
      EvaluationProvider evalProv) {
    final period = evalProv.activePeriod;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.event, color: AppTheme.accentGold, size: 20),
                const SizedBox(width: 10),
                Expanded(
                    child: Text(l10n.tr('active_period'),
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 15))),
              ],
            ),
            const SizedBox(height: 10),
            Text(
                period == null
                    ? l10n.tr('no_active_period')
                    : '${period.academicYear} ${period.semester}',
                style: const TextStyle(fontSize: 16, color: AppTheme.textDark)),
            const SizedBox(height: 10),
            CustomButton(
              text: l10n.tr('results'),
              onPressed: () => Navigator.pushNamed(context, AppRoutes.results),
              outlined: true,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomNav(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final items = <BottomNavigationBarItem>[
      BottomNavigationBarItem(
          icon: const Icon(Icons.home), label: l10n?.tr('home') ?? 'Home'),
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
        final routes = <String?>[
          null,
          AppRoutes.results,
          AppRoutes.notifications,
          AppRoutes.profile,
        ];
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
