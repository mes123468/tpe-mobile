import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tpe_mobile/l10n/app_localizations.dart';
import 'package:tpe_mobile/models/evaluation_submission.dart';
import 'package:tpe_mobile/providers/auth_provider.dart';
import 'package:tpe_mobile/providers/evaluation_provider.dart';
import 'package:tpe_mobile/routes/app_routes.dart';
import 'package:tpe_mobile/theme/app_theme.dart';

class EvaluationSelectionScreen extends StatefulWidget {
  const EvaluationSelectionScreen({super.key});

  @override
  State<EvaluationSelectionScreen> createState() =>
      _EvaluationSelectionScreenState();
}

class _EvaluationSelectionScreenState extends State<EvaluationSelectionScreen> {
  bool _loadStarted = false;
  String? _selectedSemester;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loadStarted) return;
    _loadStarted = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final locale = Localizations.localeOf(context).languageCode;
      final provider = context.read<EvaluationProvider>();
      if (context.read<AuthProvider>().isLocalDemo) {
        provider.loadLocalDemoData(locale);
      } else {
        provider.loadEvaluationForm(locale);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final evalProv = context.watch<EvaluationProvider>();
    final evaluations = evalProv.evaluationTargets;
    final selectedSemester =
        _selectedSemester ?? evalProv.activePeriod?.semester;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tr('evaluations')), centerTitle: true),
      body: Column(
        children: [
          _semesterSelector(l10n, selectedSemester, evalProv.isLoading),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () =>
                  context.read<EvaluationProvider>().loadEvaluationForm(
                        Localizations.localeOf(context).languageCode,
                        semester: selectedSemester,
                      ),
              child: evalProv.isLoading && evaluations.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: const [
                        SizedBox(height: 180),
                        Center(child: CircularProgressIndicator()),
                      ],
                    )
                  : evalProv.error != null && evaluations.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            const SizedBox(height: 120),
                            Center(child: Text(evalProv.error!)),
                            Center(
                              child: TextButton(
                                onPressed: () => context
                                    .read<EvaluationProvider>()
                                    .loadEvaluationForm(
                                      Localizations.localeOf(context)
                                          .languageCode,
                                      semester: selectedSemester,
                                    ),
                                child: Text(l10n.tr('retry')),
                              ),
                            ),
                          ],
                        )
                      : evaluations.isEmpty
                          ? Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(Icons.assignment_turned_in,
                                      size: 64, color: AppTheme.textGray),
                                  const SizedBox(height: 16),
                                  Text(
                                      l10n.tr(evalProv.activePeriod == null
                                          ? 'no_active_period'
                                          : 'no_pending'),
                                      style: const TextStyle(
                                          fontSize: 16,
                                          color: AppTheme.textGray)),
                                ],
                              ),
                            )
                          : ListView.builder(
                              itemCount: evaluations.length,
                              itemBuilder: (context, index) {
                                final item = evaluations[index];
                                return _itemCard(l10n, item);
                              },
                            ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _semesterSelector(
      AppLocalizations l10n, String? selectedSemester, bool isLoading) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.tr('semester'),
              style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: Text(l10n.tr('first_semester')),
                selected: selectedSemester == 'First',
                onSelected: isLoading
                    ? null
                    : (selected) {
                        if (selected) _selectSemester('First');
                      },
              ),
              ChoiceChip(
                label: Text(l10n.tr('second_semester')),
                selected: selectedSemester == 'Second',
                onSelected: isLoading
                    ? null
                    : (selected) {
                        if (selected) _selectSemester('Second');
                      },
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _selectSemester(String semester) {
    final provider = context.read<EvaluationProvider>();
    setState(() => _selectedSemester = semester);
    if (provider.hasLoadedForm && provider.activePeriod?.semester == semester) {
      return;
    }
    provider.loadEvaluationForm(
      Localizations.localeOf(context).languageCode,
      semester: semester,
    );
  }

  Widget _itemCard(AppLocalizations l10n, EvaluationSubmission item) {
    final isPending = item.isPending;
    final canOpen = item.status == 'pending';
    final statusLabel = item.status == 'saved_offline'
        ? l10n.tr('saved_offline_status')
        : isPending
            ? l10n.tr('pending')
            : l10n.tr('completed');
    final collegeAndDepartment = [item.college, item.department]
        .where((value) => value != null && value.isNotEmpty)
        .join(' • ');
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
      child: ListTile(
        leading: const Icon(Icons.person, color: AppTheme.primaryBlue),
        title: Text(item.teacherName,
            style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text('${item.courseCode} - ${item.courseName}'),
            Text(
              '${collegeAndDepartment.isEmpty ? '-' : collegeAndDepartment}  |  ${item.semester ?? '-'}  |  ${item.evaluationType}',
              style: const TextStyle(fontSize: 12, color: AppTheme.textGray),
            ),
          ],
        ),
        trailing: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: isPending
                ? AppTheme.accentGold.withValues(alpha: 0.1)
                : AppTheme.successGreen.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            statusLabel,
            style: TextStyle(
              color: isPending ? AppTheme.accentGold : AppTheme.successGreen,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ),
        onTap: canOpen ? () => _openEvaluation(context, item) : null,
      ),
    );
  }

  void _openEvaluation(BuildContext context, EvaluationSubmission item) {
    if (item.teacherId == null || item.courseId == null) return;
    Navigator.pushNamed(context, AppRoutes.evaluationForm, arguments: item);
  }
}
