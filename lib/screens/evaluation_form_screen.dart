import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tpe_mobile/l10n/app_localizations.dart';
import 'package:tpe_mobile/models/criteria_category.dart';
import 'package:tpe_mobile/models/criterion.dart';
import 'package:tpe_mobile/models/evaluation_submission.dart';
import 'package:tpe_mobile/providers/auth_provider.dart';
import 'package:tpe_mobile/providers/evaluation_provider.dart';
import 'package:tpe_mobile/theme/app_theme.dart';

class EvaluationFormScreen extends StatefulWidget {
  const EvaluationFormScreen({super.key});

  @override
  State<EvaluationFormScreen> createState() => _EvaluationFormScreenState();
}

class _EvaluationFormScreenState extends State<EvaluationFormScreen> {
  final Map<int, int> _ratings = {};
  final Map<int, String> _comments = {};
  bool _submitting = false;
  EvaluationSubmission? _submission;
  bool _formLoadStarted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final args = ModalRoute.of(context)?.settings.arguments;
    if (args is EvaluationSubmission) {
      _submission = args;
    }
    if (!_formLoadStarted &&
        !context.read<EvaluationProvider>().hasLoadedForm) {
      _formLoadStarted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final provider = context.read<EvaluationProvider>();
        final locale = Localizations.localeOf(context).languageCode;
        if (context.read<AuthProvider>().isLocalDemo) {
          provider.loadLocalDemoData(locale);
        } else {
          provider.loadEvaluationForm(locale);
        }
      });
    }
  }

  void _setRating(int criterionId, int score) {
    setState(() => _ratings[criterionId] = score);
  }

  void _setComment(int criterionId, String value) {
    setState(() => _comments[criterionId] = value);
  }

  List<EvaluationItem> _buildItems() {
    return _ratings.entries.map((e) {
      return EvaluationItem(
        criterionId: e.key,
        score: e.value,
        comment: _comments[e.key],
      );
    }).toList();
  }

  int get _answeredCount => _ratings.length;

  int get _totalCriteria {
    return context
        .read<EvaluationProvider>()
        .categories
        .fold(0, (sum, c) => sum + c.criteria.length);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final evalProv = context.watch<EvaluationProvider>();
    final pct = _totalCriteria > 0 ? _answeredCount / _totalCriteria : 0.0;

    return Scaffold(
      appBar:
          AppBar(title: Text(l10n.tr('evaluation_form')), centerTitle: true),
      body: _submission == null
          ? const Center(child: Text('No evaluation selected.'))
          : Column(
              children: [
                _headerBar(l10n, pct),
                if (evalProv.isLocalDemo)
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: Text(
                      l10n.tr('local_demo_banner'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                Expanded(
                  child: evalProv.categories.isEmpty
                      ? evalProv.isLoading
                          ? const Center(child: CircularProgressIndicator())
                          : Center(
                              child: Text(evalProv.error ??
                                  'No evaluation criteria are available.'),
                            )
                      : ListView.builder(
                          padding: const EdgeInsets.all(12),
                          itemCount: evalProv.categories.length,
                          itemBuilder: (context, ci) {
                            final category = evalProv.categories[ci];
                            return _categoryCard(l10n, category);
                          },
                        ),
                ),
                _submitBar(context, l10n, evalProv, pct),
              ],
            ),
    );
  }

  Widget _headerBar(AppLocalizations l10n, double pct) {
    return Container(
      padding: const EdgeInsets.all(12),
      color: AppTheme.primaryBlue,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_submission!.courseName,
              style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: Colors.white)),
          const SizedBox(height: 4),
          Text('${_submission!.teacherName}  |  ${_submission!.courseCode}',
              style: const TextStyle(fontSize: 13, color: Color(0xFFCBD5E1))),
          const SizedBox(height: 10),
          LinearProgressIndicator(
              value: pct,
              color: AppTheme.lightGold,
              backgroundColor: Colors.white24),
          const SizedBox(height: 6),
          Text('${(pct * 100).toInt()}% answered',
              style: const TextStyle(fontSize: 12, color: Colors.white70)),
        ],
      ),
    );
  }

  Widget _categoryCard(AppLocalizations l10n, CriteriaCategory category) {
    final catAnswered =
        category.criteria.where((c) => _ratings.containsKey(c.id)).length;
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(category.name,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                          color: AppTheme.primaryBlue)),
                ),
                Text('$catAnswered/${category.criteria.length}',
                    style: const TextStyle(
                        fontSize: 12, color: AppTheme.textGray)),
              ],
            ),
            const SizedBox(height: 10),
            ...category.criteria.map((c) => _criterionRow(l10n, c)),
          ],
        ),
      ),
    );
  }

  Widget _criterionRow(AppLocalizations l10n, Criterion criterion) {
    final selected = _ratings[criterion.id];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(criterion.statement,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: List.generate(5, (i) {
            final score = i + 1;
            return _ratingChip(l10n, score, selected == score,
                () => _setRating(criterion.id, score));
          }),
        ),
        const SizedBox(height: 8),
        TextField(
          onChanged: (v) => _setComment(criterion.id, v),
          maxLines: 1,
          decoration: InputDecoration(
            hintText: l10n.tr('optional_comment'),
            hintStyle: const TextStyle(fontSize: 12, color: AppTheme.textGray),
            isDense: true,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _ratingChip(
      AppLocalizations l10n, int score, bool selected, VoidCallback onTap) {
    final label = _scaleLabel(l10n, score);
    return ChoiceChip(
      label: Text('$score\n$label',
          textAlign: TextAlign.center, style: const TextStyle(fontSize: 10)),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: AppTheme.primaryBlue.withValues(alpha: 0.15),
      backgroundColor: Colors.white,
      side: BorderSide(
          color: selected ? AppTheme.primaryBlue : const Color(0xFFE5E7EB)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      padding: EdgeInsets.zero,
    );
  }

  String _scaleLabel(AppLocalizations l10n, int score) {
    switch (score) {
      case 1:
        return l10n.tr('very_poor');
      case 2:
        return l10n.tr('poor');
      case 3:
        return l10n.tr('average');
      case 4:
        return l10n.tr('good');
      case 5:
        return l10n.tr('excellent');
      default:
        return '$score';
    }
  }

  Widget _submitBar(BuildContext context, AppLocalizations l10n,
      EvaluationProvider evalProv, double pct) {
    final allRated = _totalCriteria > 0 && _answeredCount == _totalCriteria;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        border: const Border(top: BorderSide(color: Color(0xFFE5E7EB))),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!allRated)
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.accentGold.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.error_outline,
                      size: 16, color: AppTheme.accentGold),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('Please rate all criteria before submitting.',
                        style: TextStyle(
                            fontSize: 12, color: AppTheme.accentGold)),
                  ),
                ],
              ),
            ),
          if (!allRated) const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: (_submitting || !allRated)
                  ? null
                  : () => _confirmSubmit(context, l10n, evalProv),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              child: _submitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(l10n.tr('submit'),
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmSubmit(BuildContext context, AppLocalizations l10n,
      EvaluationProvider evalProv) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(l10n.tr('submit_confirm')),
        content: Text(l10n.tr(evalProv.isLocalDemo
            ? 'local_demo_confirm'
            : 'submit_confirm_msg')),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.tr('cancel'))),
          ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.tr('submit'))),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await _submitEvaluation(context, l10n, evalProv);
    }
  }

  Future<void> _submitEvaluation(BuildContext context, AppLocalizations l10n,
      EvaluationProvider evalProv) async {
    final items = _buildItems();
    if (items.isEmpty) return;
    final teacherId = _submission!.teacherId;
    final courseId = _submission!.courseId;
    final evaluationPeriodId = _submission!.evaluationPeriodId;
    if (teacherId == null || courseId == null || evaluationPeriodId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Evaluation target information is missing.')),
      );
      return;
    }
    setState(() => _submitting = true);

    final ok = await evalProv.submitEvaluation(
      clientUuid: _submission!.clientUuid,
      evaluationPeriodId: evaluationPeriodId,
      courseAssignmentId: _submission!.courseAssignmentId,
      teacherId: teacherId,
      courseId: courseId,
      teacherName: _submission!.teacherName,
      courseCode: _submission!.courseCode,
      courseName: _submission!.courseName,
      department: _submission!.department,
      semester: _submission!.semester,
      evaluatorType: _submission!.evaluationType,
      comments: null,
      items: items,
    );

    setState(() => _submitting = false);
    if (!context.mounted) return;
    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(evalProv.isLocalDemo
              ? l10n.tr('local_demo_saved')
              : evalProv.lastSubmissionSavedOffline
                  ? l10n.tr('offline_saved')
                  : l10n.tr('submission_success')),
          backgroundColor: AppTheme.successGreen,
        ),
      );
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(evalProv.error ?? l10n.tr('error')),
            backgroundColor: AppTheme.errorRed),
      );
    }
  }
}
