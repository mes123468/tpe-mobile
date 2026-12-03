import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:tpe_mobile/l10n/app_localizations.dart';
import 'package:tpe_mobile/providers/auth_provider.dart';
import 'package:tpe_mobile/services/api_service.dart';

class AdminManagementScreen extends StatefulWidget {
  const AdminManagementScreen({super.key, this.api});

  final ApiService? api;

  @override
  State<AdminManagementScreen> createState() => _AdminManagementScreenState();
}

class _AdminManagementScreenState extends State<AdminManagementScreen>
    with SingleTickerProviderStateMixin {
  late final ApiService _api;
  late final TabController _tabs;
  final _userSearchController = TextEditingController();
  final _auditSearchController = TextEditingController();
  bool _loading = true;
  bool _loadStarted = false;
  bool _busy = false;
  String? _error;
  List<Map<String, dynamic>> _users = [];
  int _userPage = 1;
  int _userLastPage = 1;
  int _userTotal = 0;
  bool _userLoading = false;
  List<Map<String, dynamic>> _colleges = [];
  List<Map<String, dynamic>> _departments = [];
  int _departmentPage = 1;
  int _departmentLastPage = 1;
  int _departmentTotal = 0;
  bool _departmentLoading = false;
  List<Map<String, dynamic>> _courses = [];
  int _coursePage = 1;
  int _courseLastPage = 1;
  int _courseTotal = 0;
  bool _courseLoading = false;
  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _periods = [];
  List<Map<String, dynamic>> _evaluationRatings = [];
  int _ratingPage = 1;
  int _ratingLastPage = 1;
  int _ratingTotal = 0;
  bool _ratingLoading = false;
  String? _ratingError;
  List<Map<String, dynamic>> _auditLogs = [];
  bool _auditLoading = false;
  int _auditPage = 1;
  int _auditLastPage = 1;
  int _auditTotal = 0;
  String? _auditError;
  String _userRoleFilter = '';
  String _reportType = 'teacher';
  int? _reportPeriodId;
  int? _reportDepartmentId;
  int? _reportTeacherId;
  int? _reportCourseId;

  @override
  void initState() {
    super.initState();
    _api = widget.api ?? ApiService();
    _tabs = TabController(length: 6, vsync: this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loadStarted && context.read<AuthProvider>().isAdministrator) {
      _loadStarted = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadData();
      });
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    _userSearchController.dispose();
    _auditSearchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final responses = await Future.wait([
        _api.getAdminUsers(page: _userPage),
        _api.getAdminDepartments(page: _departmentPage),
        _api.getAdminCourses(page: _coursePage),
        _api.getAdminCriteriaCategories(),
        _api.getAdminPeriods(),
        _api.getAdminAuditLogs(page: _auditPage),
        _api.getAdminColleges(),
        _api.getAdminEvaluationRatings(page: _ratingPage),
      ]);
      if (!mounted) return;
      setState(() {
        _users = _records(responses[0]);
        _userPage = _metaInt(responses[0], 'current_page', 1);
        _userLastPage = _metaInt(responses[0], 'last_page', 1);
        _userTotal = _metaInt(responses[0], 'total', _users.length);
        _departments = _records(responses[1]);
        _departmentPage = _metaInt(responses[1], 'current_page', 1);
        _departmentLastPage = _metaInt(responses[1], 'last_page', 1);
        _departmentTotal = _metaInt(responses[1], 'total', _departments.length);
        _courses = _records(responses[2]);
        _coursePage = _metaInt(responses[2], 'current_page', 1);
        _courseLastPage = _metaInt(responses[2], 'last_page', 1);
        _courseTotal = _metaInt(responses[2], 'total', _courses.length);
        _categories = _records(responses[3]);
        _periods = _records(responses[4]);
        _auditLogs = _records(responses[5]);
        _auditPage = _metaInt(responses[5], 'current_page', 1);
        _auditLastPage = _metaInt(responses[5], 'last_page', 1);
        _auditTotal = _metaInt(responses[5], 'total', _auditLogs.length);
        _colleges = _records(responses[6]);
        _evaluationRatings = _records(responses[7]);
        _ratingPage = _metaInt(responses[7], 'current_page', 1);
        _ratingLastPage = _metaInt(responses[7], 'last_page', 1);
        _ratingTotal =
            _metaInt(responses[7], 'total', _evaluationRatings.length);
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

  Future<void> _runAdminAction(Future<void> Function() action,
      [String? successMessage]) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      if (successMessage != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(successMessage)));
      }
      await _loadData();
    } catch (error) {
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error is ApiException
              ? error.message
              : l10n.tr('admin_operation_failed')),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isAdministrator = context.watch<AuthProvider>().isAdministrator;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.tr('admin_management')),
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabs: [
            Tab(text: l10n.tr('users')),
            Tab(text: l10n.tr('academic_setup')),
            Tab(text: l10n.tr('criteria_setup')),
            Tab(text: l10n.tr('reports')),
            Tab(text: l10n.tr('individual_ratings')),
            Tab(text: l10n.tr('audit_logs')),
          ],
        ),
        actions: [
          IconButton(
            tooltip: l10n.tr('refresh'),
            onPressed: _loading || _busy ? null : _loadData,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: !isAdministrator
          ? Center(child: Text(l10n.tr('administrator_access_required')))
          : _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? _buildLoadError(l10n)
                  : TabBarView(
                      controller: _tabs,
                      children: [
                        _buildUsersTab(l10n),
                        _buildAcademicTab(l10n),
                        _buildCriteriaTab(l10n),
                        _buildReportsTab(l10n),
                        _buildEvaluationRatingsTab(l10n),
                        _buildAuditTab(l10n),
                      ],
                    ),
    );
  }

  Widget _buildLoadError(AppLocalizations l10n) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: _loadData,
                icon: const Icon(Icons.refresh),
                label: Text(l10n.tr('retry')),
              ),
            ],
          ),
        ),
      );

  Widget _buildUsersTab(AppLocalizations l10n) => RefreshIndicator(
        onRefresh: _loadData,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(l10n.tr('manage_users'),
                      style: Theme.of(context).textTheme.titleLarge),
                ),
                IconButton(
                  key: const Key('create-admin-user'),
                  tooltip: l10n.tr('create_user'),
                  onPressed: _busy ? null : () => _editUser(l10n),
                  icon: const Icon(Icons.person_add_alt_1),
                ),
              ],
            ),
            TextField(
              controller: _userSearchController,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                labelText: l10n.tr('search_users'),
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  tooltip: l10n.tr('search'),
                  onPressed: () => _searchUsers(l10n),
                  icon: const Icon(Icons.arrow_forward),
                ),
              ),
              onSubmitted: (_) => _searchUsers(l10n),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              initialValue: _userRoleFilter,
              decoration: InputDecoration(labelText: l10n.tr('filter_by_role')),
              items: [
                DropdownMenuItem<String>(
                    value: '', child: Text(l10n.tr('all_roles'))),
                ..._roles.map((role) => DropdownMenuItem<String>(
                      value: role,
                      child: Text(l10n.tr('role_$role')),
                    )),
              ],
              onChanged: (value) {
                setState(() => _userRoleFilter = value ?? '');
                _searchUsers(l10n);
              },
            ),
            const SizedBox(height: 8),
            if (_userLoading) const LinearProgressIndicator(),
            if (_users.isEmpty)
              _emptyCard(l10n.tr('no_users_found'))
            else
              ..._users.map((user) => Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        child: Text(_initials(user['name']?.toString() ?? '')),
                      ),
                      title: Text(user['name']?.toString() ?? ''),
                      subtitle: Text(
                        '${user['email'] ?? ''}\n${user['role'] ?? ''} · ${user['department'] ?? l10n.tr('no_department')}',
                      ),
                      isThreeLine: true,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (user['is_active'] != false &&
                              _intValue(user['id']) !=
                                  context.read<AuthProvider>().user?.id)
                            IconButton(
                              key: Key('deactivate-admin-user-${user['id']}'),
                              tooltip: l10n.tr('deactivate_user'),
                              onPressed: _busy
                                  ? null
                                  : () => _deactivateUser(l10n, user),
                              icon: const Icon(Icons.person_off_outlined),
                            ),
                          IconButton(
                            key: Key('edit-admin-user-${user['id']}'),
                            tooltip: l10n.tr('edit'),
                            onPressed:
                                _busy ? null : () => _editUser(l10n, user),
                            icon: const Icon(Icons.edit_outlined),
                          ),
                        ],
                      ),
                    ),
                  )),
            if (_userTotal > 0)
              _paginationControls(
                l10n: l10n,
                keyPrefix: 'users',
                page: _userPage,
                lastPage: _userLastPage,
                total: _userTotal,
                loading: _userLoading,
                onPageChanged: _loadUsersPage,
              ),
          ],
        ),
      );

  Future<void> _searchUsers(AppLocalizations l10n) async {
    setState(() => _userLoading = true);
    try {
      final result = await _api.getAdminUsers(
        search: _userSearchController.text.trim(),
        role: _userRoleFilter,
        page: 1,
      );
      if (mounted) {
        setState(() {
          _users = _records(result);
          _userPage = _metaInt(result, 'current_page', 1);
          _userLastPage = _metaInt(result, 'last_page', 1);
          _userTotal = _metaInt(result, 'total', _users.length);
        });
      }
    } catch (error) {
      _showRequestError(error, l10n);
    } finally {
      if (mounted) setState(() => _userLoading = false);
    }
  }

  Future<void> _loadUsersPage(int page) async {
    setState(() => _userLoading = true);
    try {
      final response = await _api.getAdminUsers(
        search: _userSearchController.text.trim(),
        role: _userRoleFilter,
        page: page,
      );
      if (mounted) {
        setState(() {
          _users = _records(response);
          _userPage = _metaInt(response, 'current_page', page);
          _userLastPage = _metaInt(response, 'last_page', 1);
          _userTotal = _metaInt(response, 'total', _users.length);
        });
      }
    } catch (error) {
      if (mounted) _showRequestError(error, AppLocalizations.of(context)!);
    } finally {
      if (mounted) setState(() => _userLoading = false);
    }
  }

  Future<void> _editUser(AppLocalizations l10n,
      [Map<String, dynamic>? user]) async {
    final formKey = GlobalKey<FormState>();
    final firstName = TextEditingController(
        text: user?['name']?.toString().split(' ').first ?? '');
    final lastName = TextEditingController(
      text: user?['name']?.toString().split(' ').skip(1).join(' ') ?? '',
    );
    final email = TextEditingController(text: user?['email']?.toString() ?? '');
    final password = TextEditingController();
    final phone = TextEditingController(text: user?['phone']?.toString() ?? '');
    final externalId = TextEditingController(
        text: user?['employee_or_student_id']?.toString() ?? '');
    var role = user?['role']?.toString() ?? 'student';
    int? departmentId = _intValue(user?['department_id']);
    var isActive = user?['is_active'] != false;

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(l10n.tr(user == null ? 'create_user' : 'edit_user')),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _textInput(firstName, l10n.tr('first_name'),
                        required: true),
                    _textInput(lastName, l10n.tr('last_name'), required: true),
                    _textInput(email, l10n.tr('email'),
                        required: true,
                        keyboardType: TextInputType.emailAddress),
                    _textInput(
                        password,
                        l10n.tr(user == null
                            ? 'temporary_password'
                            : 'new_password'),
                        required: user == null,
                        obscureText: true,
                        validator: user == null
                            ? _passwordValidator(l10n)
                            : (value) => value != null &&
                                    value.isNotEmpty &&
                                    value.length < 8
                                ? l10n.tr('password_minimum')
                                : null),
                    _textInput(phone, l10n.tr('phone'),
                        keyboardType: TextInputType.phone),
                    _textInput(externalId, l10n.tr('institutional_id')),
                    DropdownButtonFormField<String>(
                      initialValue: role,
                      decoration: InputDecoration(labelText: l10n.tr('role')),
                      items: _roles
                          .map((item) => DropdownMenuItem(
                                value: item,
                                child: Text(l10n.tr('role_$item')),
                              ))
                          .toList(),
                      onChanged: (value) =>
                          setDialogState(() => role = value ?? role),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<int?>(
                      initialValue: departmentId,
                      decoration:
                          InputDecoration(labelText: l10n.tr('department')),
                      items: [
                        DropdownMenuItem<int?>(
                            value: null, child: Text(l10n.tr('no_department'))),
                        ..._departments.map((department) =>
                            DropdownMenuItem<int?>(
                              value: _intValue(department['id']),
                              child: Text(department['name']?.toString() ?? ''),
                            )),
                      ],
                      onChanged: (value) =>
                          setDialogState(() => departmentId = value),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.tr('active_account')),
                      value: isActive,
                      onChanged: (value) =>
                          setDialogState(() => isActive = value),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(l10n.tr('cancel')),
            ),
            ElevatedButton(
              key: const Key('save-admin-user'),
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                final values = <String, dynamic>{
                  'first_name': firstName.text.trim(),
                  'last_name': lastName.text.trim(),
                  'email': email.text.trim(),
                  'phone': phone.text.trim().isEmpty ? null : phone.text.trim(),
                  'role': role,
                  'is_active': isActive,
                };
                if (externalId.text.trim().isNotEmpty || user == null) {
                  values['employee_or_student_id'] =
                      externalId.text.trim().isEmpty
                          ? null
                          : externalId.text.trim();
                }
                if (departmentId != null) {
                  values['department_id'] = departmentId;
                } else if (user == null) {
                  values['department_id'] = null;
                }
                if (user == null || password.text.isNotEmpty) {
                  values['password'] = password.text;
                }
                Navigator.pop(dialogContext, values);
              },
              child: Text(l10n.tr('save')),
            ),
          ],
        ),
      ),
    );

    firstName.dispose();
    lastName.dispose();
    email.dispose();
    password.dispose();
    phone.dispose();
    externalId.dispose();
    if (result == null || !mounted) return;
    await _runAdminAction(() async {
      if (user == null) {
        await _api.createAdminUser(result);
      } else {
        await _api.updateAdminUser(_intValue(user['id'])!, result);
      }
    }, l10n.tr(user == null ? 'user_created' : 'changes_saved'));
  }

  Future<void> _deactivateUser(
      AppLocalizations l10n, Map<String, dynamic> user) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.tr('deactivate_user')),
        content: Text(l10n.tr('confirm_deactivate_user')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.tr('cancel')),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.tr('yes')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _runAdminAction(() async {
      await _api.deactivateAdminUser(_intValue(user['id'])!);
    }, l10n.tr('user_deactivated'));
  }

  Widget _buildAcademicTab(AppLocalizations l10n) => RefreshIndicator(
        onRefresh: _loadData,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(l10n.tr('departments'),
                style: Theme.of(context).textTheme.titleLarge),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                key: const Key('create-admin-department'),
                onPressed: _busy || _collegeOptions().isEmpty
                    ? null
                    : () => _editDepartment(l10n),
                icon: const Icon(Icons.add),
                label: Text(l10n.tr('create_department')),
              ),
            ),
            if (_collegeOptions().isEmpty)
              _emptyCard(l10n.tr('college_list_unavailable'))
            else if (_departments.isEmpty)
              _emptyCard(l10n.tr('no_departments'))
            else
              ..._departments.map((department) => Card(
                    child: ListTile(
                      leading: const Icon(Icons.account_tree_outlined),
                      title: Text(department['name']?.toString() ?? ''),
                      subtitle: Text(
                        '${department['code'] ?? ''} · ${_mapValue(department['college'])['name'] ?? ''} · ${department['head_name'] ?? l10n.tr('no_department_head')}',
                      ),
                      trailing: IconButton(
                        tooltip: l10n.tr('edit'),
                        onPressed: _busy
                            ? null
                            : () => _editDepartment(l10n, department),
                        icon: const Icon(Icons.edit_outlined),
                      ),
                    ),
                  )),
            if (_departmentLoading) const LinearProgressIndicator(),
            if (_departmentTotal > 0)
              _paginationControls(
                l10n: l10n,
                keyPrefix: 'departments',
                page: _departmentPage,
                lastPage: _departmentLastPage,
                total: _departmentTotal,
                loading: _departmentLoading,
                onPageChanged: _loadDepartmentsPage,
              ),
            const Divider(height: 32),
            Text(l10n.tr('courses'),
                style: Theme.of(context).textTheme.titleLarge),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                key: const Key('create-admin-course'),
                onPressed: _busy || _departments.isEmpty
                    ? null
                    : () => _editCourse(l10n),
                icon: const Icon(Icons.add),
                label: Text(l10n.tr('create_course')),
              ),
            ),
            if (_courses.isEmpty)
              _emptyCard(l10n.tr('no_courses'))
            else
              ..._courses.map((course) => Card(
                    child: ListTile(
                      leading: const Icon(Icons.menu_book_outlined),
                      title: Text(course['name']?.toString() ?? ''),
                      subtitle: Text(
                          '${course['code'] ?? ''} · ${course['department'] ?? ''}'),
                      trailing: IconButton(
                        tooltip: l10n.tr('edit'),
                        onPressed:
                            _busy ? null : () => _editCourse(l10n, course),
                        icon: const Icon(Icons.edit_outlined),
                      ),
                    ),
                  )),
            if (_courseLoading) const LinearProgressIndicator(),
            if (_courseTotal > 0)
              _paginationControls(
                l10n: l10n,
                keyPrefix: 'courses',
                page: _coursePage,
                lastPage: _courseLastPage,
                total: _courseTotal,
                loading: _courseLoading,
                onPageChanged: _loadCoursesPage,
              ),
          ],
        ),
      );

  Future<void> _loadDepartmentsPage(int page) async {
    setState(() => _departmentLoading = true);
    try {
      final response = await _api.getAdminDepartments(page: page);
      if (mounted) {
        setState(() {
          _departments = _records(response);
          _departmentPage = _metaInt(response, 'current_page', page);
          _departmentLastPage = _metaInt(response, 'last_page', 1);
          _departmentTotal = _metaInt(response, 'total', _departments.length);
        });
      }
    } catch (error) {
      if (mounted) _showRequestError(error, AppLocalizations.of(context)!);
    } finally {
      if (mounted) setState(() => _departmentLoading = false);
    }
  }

  Future<void> _loadCoursesPage(int page) async {
    setState(() => _courseLoading = true);
    try {
      final response = await _api.getAdminCourses(page: page);
      if (mounted) {
        setState(() {
          _courses = _records(response);
          _coursePage = _metaInt(response, 'current_page', page);
          _courseLastPage = _metaInt(response, 'last_page', 1);
          _courseTotal = _metaInt(response, 'total', _courses.length);
        });
      }
    } catch (error) {
      if (mounted) _showRequestError(error, AppLocalizations.of(context)!);
    } finally {
      if (mounted) setState(() => _courseLoading = false);
    }
  }

  List<Map<String, dynamic>> _collegeOptions() {
    return _colleges;
  }

  Future<void> _editDepartment(AppLocalizations l10n,
      [Map<String, dynamic>? department]) async {
    final formKey = GlobalKey<FormState>();
    final name =
        TextEditingController(text: department?['name']?.toString() ?? '');
    final code =
        TextEditingController(text: department?['code']?.toString() ?? '');
    final nameAm =
        TextEditingController(text: department?['name_am']?.toString() ?? '');
    final description = TextEditingController(
        text: department?['description']?.toString() ?? '');
    final colleges = _collegeOptions();
    var collegeId = _intValue(department?['college_id']);
    var headId = _intValue(department?['head_id']);

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(l10n.tr(
              department == null ? 'create_department' : 'edit_department')),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<int>(
                    initialValue: collegeId,
                    decoration: InputDecoration(labelText: l10n.tr('college')),
                    items: colleges
                        .map((college) => DropdownMenuItem(
                              value: _intValue(college['id']),
                              child: Text(college['name'].toString()),
                            ))
                        .toList(),
                    validator: (value) =>
                        value == null ? l10n.tr('field_required') : null,
                    onChanged: (value) =>
                        setDialogState(() => collegeId = value),
                  ),
                  DropdownButtonFormField<int?>(
                    initialValue: headId,
                    decoration: InputDecoration(
                        labelText: l10n.tr('role_department_head')),
                    items: [
                      DropdownMenuItem<int?>(
                          value: null,
                          child: Text(l10n.tr('no_department_head'))),
                      ..._users
                          .where((user) => user['role'] == 'department_head')
                          .map((user) => DropdownMenuItem<int?>(
                                value: _intValue(user['id']),
                                child: Text(user['name']?.toString() ?? ''),
                              )),
                    ],
                    onChanged: (value) => setDialogState(() => headId = value),
                  ),
                  _textInput(name, l10n.tr('department_name'), required: true),
                  _textInput(code, l10n.tr('code'), required: true),
                  _textInput(nameAm, l10n.tr('name_amharic')),
                  _textInput(description, l10n.tr('description'), maxLines: 3),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(l10n.tr('cancel'))),
            ElevatedButton(
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                Navigator.pop(dialogContext, {
                  'college_id': collegeId,
                  'head_id': headId,
                  'name': name.text.trim(),
                  'code': code.text.trim(),
                  'name_am':
                      nameAm.text.trim().isEmpty ? null : nameAm.text.trim(),
                  'description': description.text.trim().isEmpty
                      ? null
                      : description.text.trim(),
                });
              },
              child: Text(l10n.tr('save')),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    code.dispose();
    nameAm.dispose();
    description.dispose();
    if (result == null || !mounted) return;
    await _runAdminAction(() async {
      if (department == null) {
        await _api.createAdminDepartment(result);
      } else {
        await _api.updateAdminDepartment(_intValue(department['id'])!, result);
      }
    }, l10n.tr('changes_saved'));
  }

  Future<void> _editCourse(AppLocalizations l10n,
      [Map<String, dynamic>? course]) async {
    final formKey = GlobalKey<FormState>();
    final code = TextEditingController(text: course?['code']?.toString() ?? '');
    final name = TextEditingController(text: course?['name']?.toString() ?? '');
    final nameAm =
        TextEditingController(text: course?['name_am']?.toString() ?? '');
    final credits = TextEditingController(text: '${course?['credits'] ?? 3}');
    int? departmentId = _intValue(course?['department_id']);
    var isActive = course?['is_active'] != false;

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title:
              Text(l10n.tr(course == null ? 'create_course' : 'edit_course')),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<int>(
                    initialValue: departmentId,
                    decoration:
                        InputDecoration(labelText: l10n.tr('department')),
                    items: _departments
                        .map((item) => DropdownMenuItem(
                              value: _intValue(item['id']),
                              child: Text(item['name']?.toString() ?? ''),
                            ))
                        .toList(),
                    validator: (value) =>
                        value == null ? l10n.tr('field_required') : null,
                    onChanged: (value) =>
                        setDialogState(() => departmentId = value),
                  ),
                  _textInput(code, l10n.tr('code'), required: true),
                  _textInput(name, l10n.tr('course_name'), required: true),
                  _textInput(nameAm, l10n.tr('name_amharic')),
                  _textInput(credits, l10n.tr('credits'),
                      required: true,
                      keyboardType: TextInputType.number, validator: (value) {
                    final number = int.tryParse(value ?? '');
                    return number == null || number < 1 || number > 10
                        ? l10n.tr('credits_range')
                        : null;
                  }),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.tr('active_course')),
                    value: isActive,
                    onChanged: (value) =>
                        setDialogState(() => isActive = value),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(l10n.tr('cancel'))),
            ElevatedButton(
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                Navigator.pop(dialogContext, {
                  'code': code.text.trim(),
                  'name': name.text.trim(),
                  'name_am':
                      nameAm.text.trim().isEmpty ? null : nameAm.text.trim(),
                  'department_id': departmentId,
                  'credits': int.parse(credits.text),
                  'is_active': isActive,
                });
              },
              child: Text(l10n.tr('save')),
            ),
          ],
        ),
      ),
    );
    code.dispose();
    name.dispose();
    nameAm.dispose();
    credits.dispose();
    if (result == null || !mounted) return;
    await _runAdminAction(() async {
      if (course == null) {
        await _api.createAdminCourse(result);
      } else {
        await _api.updateAdminCourse(_intValue(course['id'])!, result);
      }
    }, l10n.tr('changes_saved'));
  }

  Widget _buildCriteriaTab(AppLocalizations l10n) => RefreshIndicator(
        onRefresh: _loadData,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(l10n.tr('criteria_setup'),
                      style: Theme.of(context).textTheme.titleLarge),
                ),
                IconButton(
                  key: const Key('create-criteria-category'),
                  tooltip: l10n.tr('create_category'),
                  onPressed: _busy ? null : () => _editCategory(l10n),
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            if (_categories.isEmpty)
              _emptyCard(l10n.tr('no_criteria_categories'))
            else
              ..._categories.map((category) {
                final criteria = _records({'data': category['criteria']});
                return Card(
                  child: ExpansionTile(
                    key: PageStorageKey('category-${category['id']}'),
                    title: Text(category['name']?.toString() ?? ''),
                    subtitle: Text(
                      '${l10n.tr('weight')}: ${category['weight'] ?? 0}% · ${category['is_active'] == false ? l10n.tr('inactive') : l10n.tr('active')}',
                    ),
                    trailing: IconButton(
                      tooltip: l10n.tr('edit'),
                      onPressed:
                          _busy ? null : () => _editCategory(l10n, category),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                    children: [
                      if (criteria.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(l10n.tr('no_criteria_items')),
                        ),
                      ...criteria.map((criterion) => ListTile(
                            title:
                                Text(criterion['statement']?.toString() ?? ''),
                            subtitle: Text(
                                '${l10n.tr('maximum_score')}: ${criterion['max_score'] ?? 0} · ${criterion['is_active'] == false ? l10n.tr('inactive') : l10n.tr('active')}'),
                            trailing: IconButton(
                              tooltip: l10n.tr('edit'),
                              onPressed: _busy
                                  ? null
                                  : () =>
                                      _editCriterion(l10n, category, criterion),
                              icon: const Icon(Icons.edit_outlined),
                            ),
                          )),
                      TextButton.icon(
                        key: Key('create-criterion-${category['id']}'),
                        onPressed:
                            _busy ? null : () => _editCriterion(l10n, category),
                        icon: const Icon(Icons.add),
                        label: Text(l10n.tr('add_criterion')),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      );

  Future<void> _editCategory(AppLocalizations l10n,
      [Map<String, dynamic>? category]) async {
    final formKey = GlobalKey<FormState>();
    final name =
        TextEditingController(text: category?['name']?.toString() ?? '');
    final nameAm =
        TextEditingController(text: category?['name_am']?.toString() ?? '');
    final description =
        TextEditingController(text: category?['description']?.toString() ?? '');
    final weight = TextEditingController(text: '${category?['weight'] ?? 0}');
    final maxScore =
        TextEditingController(text: '${category?['max_score'] ?? 5}');
    final sortOrder =
        TextEditingController(text: '${category?['sort_order'] ?? 0}');
    var isActive = category?['is_active'] != false;

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(
              l10n.tr(category == null ? 'create_category' : 'edit_category')),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _textInput(name, l10n.tr('category_name'), required: true),
                  _textInput(nameAm, l10n.tr('name_amharic')),
                  _textInput(description, l10n.tr('description')),
                  _textInput(weight, l10n.tr('weight_percent'),
                      required: true,
                      keyboardType: TextInputType.number,
                      validator: _rangeValidator(l10n, 0, 100)),
                  _textInput(maxScore, l10n.tr('maximum_score'),
                      required: true,
                      keyboardType: TextInputType.number,
                      validator: _rangeValidator(l10n, 1, 10)),
                  _textInput(sortOrder, l10n.tr('sort_order'),
                      keyboardType: TextInputType.number,
                      validator: _rangeValidator(l10n, 0, 10000)),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.tr('active_category')),
                    value: isActive,
                    onChanged: (value) =>
                        setDialogState(() => isActive = value),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(l10n.tr('cancel'))),
            ElevatedButton(
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                Navigator.pop(dialogContext, {
                  'name': name.text.trim(),
                  'name_am':
                      nameAm.text.trim().isEmpty ? null : nameAm.text.trim(),
                  'description': description.text.trim().isEmpty
                      ? null
                      : description.text.trim(),
                  'weight': int.parse(weight.text),
                  'max_score': int.parse(maxScore.text),
                  'sort_order': int.tryParse(sortOrder.text) ?? 0,
                  'is_active': isActive,
                });
              },
              child: Text(l10n.tr('save')),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    nameAm.dispose();
    description.dispose();
    weight.dispose();
    maxScore.dispose();
    sortOrder.dispose();
    if (result == null || !mounted) return;
    await _runAdminAction(() async {
      if (category == null) {
        await _api.createAdminCriteriaCategory(result);
      } else {
        await _api.updateAdminCriteriaCategory(
            _intValue(category['id'])!, result);
      }
    }, l10n.tr('changes_saved'));
  }

  Future<void> _editCriterion(
      AppLocalizations l10n, Map<String, dynamic> category,
      [Map<String, dynamic>? criterion]) async {
    final formKey = GlobalKey<FormState>();
    final statement =
        TextEditingController(text: criterion?['statement']?.toString() ?? '');
    final statementAm = TextEditingController(
        text: criterion?['statement_am']?.toString() ?? '');
    final maxScore =
        TextEditingController(text: '${criterion?['max_score'] ?? 5}');
    final sortOrder =
        TextEditingController(text: '${criterion?['sort_order'] ?? 0}');
    var categoryId =
        _intValue(criterion?['category_id']) ?? _intValue(category['id']);
    var isRequired = criterion?['is_required'] != false;
    var isActive = criterion?['is_active'] != false;

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(
              l10n.tr(criterion == null ? 'add_criterion' : 'edit_criterion')),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<int>(
                    initialValue: categoryId,
                    decoration: InputDecoration(labelText: l10n.tr('category')),
                    items: _categories
                        .map((item) => DropdownMenuItem(
                              value: _intValue(item['id']),
                              child: Text(item['name']?.toString() ?? ''),
                            ))
                        .toList(),
                    validator: (value) =>
                        value == null ? l10n.tr('field_required') : null,
                    onChanged: (value) =>
                        setDialogState(() => categoryId = value),
                  ),
                  _textInput(statement, l10n.tr('criterion_statement'),
                      required: true, maxLines: 3),
                  _textInput(statementAm, l10n.tr('statement_amharic'),
                      maxLines: 3),
                  _textInput(maxScore, l10n.tr('maximum_score'),
                      required: true,
                      keyboardType: TextInputType.number,
                      validator: _rangeValidator(l10n, 1, 10)),
                  _textInput(sortOrder, l10n.tr('sort_order'),
                      keyboardType: TextInputType.number,
                      validator: _rangeValidator(l10n, 0, 10000)),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.tr('required_criterion')),
                    value: isRequired,
                    onChanged: (value) =>
                        setDialogState(() => isRequired = value),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.tr('active_criterion')),
                    value: isActive,
                    onChanged: (value) =>
                        setDialogState(() => isActive = value),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(l10n.tr('cancel'))),
            ElevatedButton(
              onPressed: () {
                if (!formKey.currentState!.validate()) return;
                Navigator.pop(dialogContext, {
                  'category_id': categoryId,
                  'statement': statement.text.trim(),
                  'statement_am': statementAm.text.trim().isEmpty
                      ? null
                      : statementAm.text.trim(),
                  'max_score': int.parse(maxScore.text),
                  'sort_order': int.tryParse(sortOrder.text) ?? 0,
                  'is_required': isRequired,
                  'is_active': isActive,
                });
              },
              child: Text(l10n.tr('save')),
            ),
          ],
        ),
      ),
    );
    statement.dispose();
    statementAm.dispose();
    maxScore.dispose();
    sortOrder.dispose();
    if (result == null || !mounted) return;
    await _runAdminAction(() async {
      if (criterion == null) {
        await _api.createAdminCriterion(result);
      } else {
        await _api.updateAdminCriterion(_intValue(criterion['id'])!, result);
      }
    }, l10n.tr('changes_saved'));
  }

  Widget _buildReportsTab(AppLocalizations l10n) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(l10n.tr('export_reports'),
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _reportType,
            decoration: InputDecoration(labelText: l10n.tr('report_type')),
            items: _reportTypes
                .map((type) => DropdownMenuItem(
                      value: type,
                      child: Text(l10n.tr('report_$type')),
                    ))
                .toList(),
            onChanged: (value) =>
                setState(() => _reportType = value ?? 'teacher'),
          ),
          const SizedBox(height: 12),
          InputDecorator(
            decoration: InputDecoration(labelText: l10n.tr('report_format')),
            child: const Text('CSV'),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int?>(
            initialValue: _reportPeriodId,
            decoration:
                InputDecoration(labelText: l10n.tr('evaluation_period')),
            items: [
              DropdownMenuItem<int?>(
                  value: null, child: Text(l10n.tr('all_periods'))),
              ..._periods.map((period) => DropdownMenuItem<int?>(
                    value: _intValue(period['id']),
                    child: Text(
                        '${period['academic_year'] ?? ''} · ${period['semester'] ?? ''}'),
                  )),
            ],
            onChanged: (value) => setState(() => _reportPeriodId = value),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int?>(
            initialValue: _reportDepartmentId,
            decoration:
                InputDecoration(labelText: l10n.tr('department_filter')),
            items: [
              DropdownMenuItem<int?>(
                  value: null, child: Text(l10n.tr('all_departments'))),
              ..._departments.map((department) => DropdownMenuItem<int?>(
                    value: _intValue(department['id']),
                    child: Text(department['name']?.toString() ?? ''),
                  )),
            ],
            onChanged: (value) => setState(() => _reportDepartmentId = value),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int?>(
            initialValue: _reportTeacherId,
            decoration: InputDecoration(labelText: l10n.tr('teacher_filter')),
            items: [
              DropdownMenuItem<int?>(
                  value: null, child: Text(l10n.tr('all_teachers'))),
              ..._users
                  .where((user) => user['role'] == 'teacher')
                  .map((user) => DropdownMenuItem<int?>(
                        value: _intValue(user['id']),
                        child: Text(user['name']?.toString() ?? ''),
                      )),
            ],
            onChanged: (value) => setState(() => _reportTeacherId = value),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<int?>(
            initialValue: _reportCourseId,
            decoration: InputDecoration(labelText: l10n.tr('course_filter')),
            items: [
              DropdownMenuItem<int?>(
                  value: null, child: Text(l10n.tr('all_courses'))),
              ..._courses.map((course) => DropdownMenuItem<int?>(
                    value: _intValue(course['id']),
                    child: Text(course['name']?.toString() ?? ''),
                  )),
            ],
            onChanged: (value) => setState(() => _reportCourseId = value),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(l10n.tr('report_save_info')),
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            key: const Key('export-admin-report'),
            onPressed: _busy ? null : () => _exportReport(l10n),
            icon: const Icon(Icons.download_outlined),
            label: Text(l10n.tr('export_report')),
          ),
        ],
      );

  Future<void> _exportReport(AppLocalizations l10n) async {
    await _runAdminAction(() async {
      final report = await _api.exportAdminReport(
        type: _reportType,
        format: 'csv',
        periodId: _reportPeriodId,
        departmentId: _reportDepartmentId,
        teacherId: _reportTeacherId,
        courseId: _reportCourseId,
      );
      final directory = await getApplicationDocumentsDirectory();
      final safeFilename = path.basename(report.filename).replaceAll(
            RegExp(r'[\\/:*?"<>|]'),
            '_',
          );
      final file = File(path.join(directory.path, safeFilename));
      await file.writeAsBytes(report.bytes, flush: true);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.tr('report_saved', [file.path]))),
      );
    });
  }

  Widget _buildEvaluationRatingsTab(AppLocalizations l10n) => RefreshIndicator(
        onRefresh: () => _loadEvaluationRatings(1),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(l10n.tr('individual_ratings'),
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(l10n.tr('individual_ratings_anonymous')),
              ),
            ),
            if (_ratingLoading) const LinearProgressIndicator(),
            if (_ratingError != null) ...[
              Text(_ratingError!),
              TextButton.icon(
                onPressed: () => _loadEvaluationRatings(_ratingPage),
                icon: const Icon(Icons.refresh),
                label: Text(l10n.tr('retry')),
              ),
            ] else if (_evaluationRatings.isEmpty && !_ratingLoading)
              _emptyCard(l10n.tr('no_individual_ratings'))
            else
              ..._evaluationRatings.map((entry) {
                final teacher = _mapValue(entry['teacher']);
                final course = _mapValue(entry['course']);
                final period = [
                  entry['academic_year']?.toString(),
                  entry['semester']?.toString(),
                ]
                    .where((value) => value != null && value.isNotEmpty)
                    .join(' · ');
                final details = <String>[
                  '${course['code'] ?? ''} · ${course['name'] ?? ''}',
                  if (entry['department'] != null)
                    entry['department'].toString(),
                  if (period.isNotEmpty) period,
                  if (entry['submitted_at'] != null)
                    entry['submitted_at'].toString(),
                ].where((value) => value.trim().isNotEmpty).join('\n');
                final ratings = entry['ratings'] is List
                    ? (entry['ratings'] as List)
                        .whereType<Map>()
                        .map((item) => Map<String, dynamic>.from(item))
                        .toList()
                    : <Map<String, dynamic>>[];
                final comments = entry['comments']?.toString() ?? '';

                return Card(
                  child: ExpansionTile(
                    key: Key('admin-evaluation-rating-${entry['id']}'),
                    leading: const Icon(Icons.rate_review_outlined),
                    title: Text(teacher['name']?.toString() ?? ''),
                    subtitle: Text(details),
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    children: [
                      if (comments.isNotEmpty)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Text(
                              '${l10n.tr('overall_comment')}: $comments',
                            ),
                          ),
                        ),
                      ...ratings.map((rating) {
                        final category = rating['category']?.toString() ?? '';
                        final comment = rating['comment']?.toString() ?? '';
                        final subtitle = [
                          if (category.isNotEmpty) category,
                          if (comment.isNotEmpty)
                            '${l10n.tr('rating_comment')}: $comment',
                        ].join('\n');

                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            child: Text(
                              '${rating['score'] ?? '—'}/${rating['max_score'] ?? '—'}',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                          title: Text(rating['criterion']?.toString() ?? ''),
                          subtitle: subtitle.isEmpty ? null : Text(subtitle),
                        );
                      }),
                    ],
                  ),
                );
              }),
            if (_ratingTotal > 0)
              _paginationControls(
                l10n: l10n,
                keyPrefix: 'ratings',
                page: _ratingPage,
                lastPage: _ratingLastPage,
                total: _ratingTotal,
                loading: _ratingLoading,
                onPageChanged: _loadEvaluationRatings,
              ),
          ],
        ),
      );

  Future<void> _loadEvaluationRatings(int page) async {
    setState(() {
      _ratingLoading = true;
      _ratingError = null;
    });
    try {
      final response = await _api.getAdminEvaluationRatings(page: page);
      if (mounted) {
        setState(() {
          _evaluationRatings = _records(response);
          _ratingPage = _metaInt(response, 'current_page', page);
          _ratingLastPage = _metaInt(response, 'last_page', 1);
          _ratingTotal = _metaInt(response, 'total', _evaluationRatings.length);
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() => _ratingError =
            error is ApiException ? error.message : error.toString());
      }
    } finally {
      if (mounted) setState(() => _ratingLoading = false);
    }
  }

  Widget _buildAuditTab(AppLocalizations l10n) => RefreshIndicator(
        onRefresh: () => _filterAudit(l10n),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(l10n.tr('audit_logs'),
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            TextField(
              controller: _auditSearchController,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                labelText: l10n.tr('filter_audit_action'),
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  tooltip: l10n.tr('search'),
                  onPressed: () => _filterAudit(l10n),
                  icon: const Icon(Icons.arrow_forward),
                ),
              ),
              onSubmitted: (_) => _filterAudit(l10n),
            ),
            const SizedBox(height: 8),
            if (_auditLoading)
              const Center(child: CircularProgressIndicator())
            else if (_auditError != null)
              Text(_auditError!)
            else if (_auditLogs.isEmpty)
              _emptyCard(l10n.tr('no_audit_logs'))
            else
              ..._auditLogs.map((log) => Card(
                    child: ListTile(
                      leading: const Icon(Icons.history),
                      title: Text(log['action']?.toString() ?? ''),
                      subtitle: Text(
                        '${log['user'] ?? l10n.tr('unknown_user')} · ${log['table_name'] ?? ''} · ${log['created_at'] ?? ''}',
                      ),
                      isThreeLine: true,
                    ),
                  )),
            if (_auditTotal > 0)
              _paginationControls(
                l10n: l10n,
                keyPrefix: 'audit',
                page: _auditPage,
                lastPage: _auditLastPage,
                total: _auditTotal,
                loading: _auditLoading,
                onPageChanged: _loadAuditPage,
              ),
          ],
        ),
      );

  Future<void> _filterAudit(AppLocalizations l10n) async {
    setState(() {
      _auditLoading = true;
      _auditError = null;
      _auditPage = 1;
    });
    try {
      final response = await _api.getAdminAuditLogs(
        action: _auditSearchController.text.trim(),
        page: 1,
      );
      if (mounted) {
        setState(() {
          _auditLogs = _records(response);
          _auditPage = _metaInt(response, 'current_page', 1);
          _auditLastPage = _metaInt(response, 'last_page', 1);
          _auditTotal = _metaInt(response, 'total', _auditLogs.length);
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() => _auditError =
            error is ApiException ? error.message : error.toString());
      }
    } finally {
      if (mounted) setState(() => _auditLoading = false);
    }
  }

  Future<void> _loadAuditPage(int page) async {
    setState(() {
      _auditLoading = true;
      _auditError = null;
    });
    try {
      final response = await _api.getAdminAuditLogs(
        action: _auditSearchController.text.trim(),
        page: page,
      );
      if (mounted) {
        setState(() {
          _auditLogs = _records(response);
          _auditPage = _metaInt(response, 'current_page', page);
          _auditLastPage = _metaInt(response, 'last_page', 1);
          _auditTotal = _metaInt(response, 'total', _auditLogs.length);
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() => _auditError =
            error is ApiException ? error.message : error.toString());
      }
    } finally {
      if (mounted) setState(() => _auditLoading = false);
    }
  }

  void _showRequestError(Object error, AppLocalizations l10n) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(error is ApiException
            ? error.message
            : l10n.tr('admin_operation_failed')),
      ),
    );
  }

  Widget _emptyCard(String message) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(message),
        ),
      );

  Widget _paginationControls({
    required AppLocalizations l10n,
    required String keyPrefix,
    required int page,
    required int lastPage,
    required int total,
    required bool loading,
    required Future<void> Function(int page) onPageChanged,
  }) =>
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
            key: Key('previous-$keyPrefix-page'),
            tooltip: l10n.tr('previous_page'),
            onPressed:
                loading || page <= 1 ? null : () => onPageChanged(page - 1),
            icon: const Icon(Icons.chevron_left),
          ),
          Flexible(
            child: Text(
              l10n.tr('page_status', ['$page', '$lastPage', '$total']),
              textAlign: TextAlign.center,
            ),
          ),
          IconButton(
            key: Key('next-$keyPrefix-page'),
            tooltip: l10n.tr('next_page'),
            onPressed: loading || page >= lastPage
                ? null
                : () => onPageChanged(page + 1),
            icon: const Icon(Icons.chevron_right),
          ),
        ],
      );

  Widget _textInput(
    TextEditingController controller,
    String label, {
    bool required = false,
    bool obscureText = false,
    int maxLines = 1,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) =>
      Padding(
        padding: const EdgeInsets.only(top: 10),
        child: TextFormField(
          controller: controller,
          obscureText: obscureText,
          maxLines: obscureText ? 1 : maxLines,
          keyboardType: keyboardType,
          decoration: InputDecoration(labelText: label),
          validator: validator ??
              (required
                  ? (value) => value == null || value.trim().isEmpty
                      ? AppLocalizations.of(context)!.tr('field_required')
                      : null
                  : null),
        ),
      );

  String? Function(String?) _passwordValidator(AppLocalizations l10n) =>
      (value) => value == null || value.length < 8
          ? l10n.tr('password_minimum')
          : null;

  String? Function(String?) _rangeValidator(
          AppLocalizations l10n, int minimum, int maximum) =>
      (value) {
        final number = int.tryParse(value ?? '');
        return number == null || number < minimum || number > maximum
            ? l10n.tr('number_range', ['$minimum', '$maximum'])
            : null;
      };

  static const _roles = [
    'student',
    'teacher',
    'department_head',
    'dean',
    'administrator',
  ];

  static const _reportTypes = [
    'teacher',
    'course',
    'department',
    'college',
    'participation',
  ];

  static List<Map<String, dynamic>> _records(Map<String, dynamic> response) {
    final data = response['data'];
    final rows = data is List
        ? data
        : data is Map
            ? data['data']
            : null;
    if (rows is! List) return [];
    return rows
        .whereType<Map>()
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }

  static Map<String, dynamic> _mapValue(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

  static int? _intValue(dynamic value) =>
      value is num ? value.toInt() : int.tryParse('$value');

  static int _metaInt(
          Map<String, dynamic> response, String key, int fallback) =>
      _intValue(_mapValue(response['meta'])[key]) ?? fallback;

  static String _initials(String value) {
    final parts = value.trim().split(RegExp(r'\s+'));
    return parts
        .take(2)
        .map((part) => part.isEmpty ? '' : part[0].toUpperCase())
        .join();
  }
}
