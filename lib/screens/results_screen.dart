import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tpe_mobile/l10n/app_localizations.dart';
import 'package:tpe_mobile/providers/auth_provider.dart';
import 'package:tpe_mobile/providers/evaluation_provider.dart';
import 'package:tpe_mobile/theme/app_theme.dart';

class ResultsScreen extends StatefulWidget {
  const ResultsScreen({super.key});

  @override
  State<ResultsScreen> createState() => _ResultsScreenState();
}

class _ResultsScreenState extends State<ResultsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.read<AuthProvider>().isLocalDemo) return;
      context.read<EvaluationProvider>().loadMyResults();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final auth = context.watch<AuthProvider>();
    final evalProv = context.watch<EvaluationProvider>();

    if (!auth.isTeacher) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.tr('results')), centerTitle: true),
        body: Center(
            child: Text(l10n.tr(auth.isLocalDemo
                ? 'local_demo_no_results'
                : 'results_teacher_only'))),
      );
    }

    final periods = evalProv.myResults;
    final latest = periods.isEmpty ? null : periods.first;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tr('results')), centerTitle: true),
      body: RefreshIndicator(
        onRefresh: () => context.read<EvaluationProvider>().loadMyResults(),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          children: [
            if (evalProv.isLoading && latest == null)
              const Padding(
                padding: EdgeInsets.only(top: 120),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (evalProv.error != null && latest == null)
              Center(child: Text(evalProv.error!))
            else if (latest == null)
              Center(child: Text(l10n.tr('results_empty')))
            else ...[
              Text(l10n.tr('overall_score'),
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 18)),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.assessment,
                              color: AppTheme.primaryBlue, size: 24),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${latest.overallScore.toStringAsFixed(1)}%',
                                  style: const TextStyle(
                                      fontSize: 30,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.primaryBlue),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${latest.academicYear} ${latest.semester}',
                                  style: const TextStyle(
                                      fontSize: 14, color: AppTheme.textGray),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(l10n.tr('category_scores'),
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 8),
                      ...latest.categories.map((category) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(category.categoryName ?? 'Category',
                                    style: const TextStyle(fontSize: 14)),
                                Text(
                                    '${category.averagePercentage.toStringAsFixed(0)}%',
                                    style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold)),
                              ],
                            ),
                          )),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(l10n.tr('performance_trend'),
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 18)),
              const SizedBox(height: 8),
              ...periods.map((period) => Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                  child: Text(
                                      '${period.academicYear} ${period.semester}')),
                              Text(
                                  '${period.overallScore.toStringAsFixed(1)}%'),
                            ],
                          ),
                          const SizedBox(height: 8),
                          LinearProgressIndicator(
                            value: (period.overallScore / 100)
                                .clamp(0.0, 1.0)
                                .toDouble(),
                          ),
                        ],
                      ),
                    ),
                  )),
            ],
          ],
        ),
      ),
    );
  }
}
