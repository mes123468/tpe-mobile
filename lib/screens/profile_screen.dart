import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tpe_mobile/l10n/app_localizations.dart';
import 'package:tpe_mobile/providers/auth_provider.dart';
import 'package:tpe_mobile/providers/language_provider.dart';
import 'package:tpe_mobile/providers/theme_provider.dart';
import 'package:tpe_mobile/routes/app_routes.dart';
import 'package:tpe_mobile/theme/app_theme.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Future<void> _logout() async {
    await context.read<AuthProvider>().logout();
    if (!mounted) return;
    Navigator.pushNamedAndRemoveUntil(
        context, AppRoutes.login, (route) => false);
  }

  Future<void> _showChangePasswordDialog(AppLocalizations l10n) async {
    final currentPassword = TextEditingController();
    final newPassword = TextEditingController();
    final confirmation = TextEditingController();
    var isSubmitting = false;
    String? error;

    final dialogRoute = DialogRoute<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(l10n.tr('change_password')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: currentPassword,
                  obscureText: true,
                  decoration:
                      InputDecoration(labelText: l10n.tr('current_password')),
                ),
                TextField(
                  controller: newPassword,
                  obscureText: true,
                  decoration:
                      InputDecoration(labelText: l10n.tr('new_password')),
                ),
                TextField(
                  controller: confirmation,
                  obscureText: true,
                  decoration:
                      InputDecoration(labelText: l10n.tr('confirm_password')),
                ),
                if (error != null) ...[
                  const SizedBox(height: 12),
                  Text(error!,
                      style: const TextStyle(color: AppTheme.errorRed)),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSubmitting
                  ? null
                  : () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.tr('cancel')),
            ),
            ElevatedButton(
              onPressed: isSubmitting
                  ? null
                  : () async {
                      if (currentPassword.text.isEmpty ||
                          newPassword.text.isEmpty) {
                        setDialogState(() =>
                            error = 'Enter your current and new passwords.');
                        return;
                      }
                      if (newPassword.text.length < 8) {
                        setDialogState(() => error =
                            'The new password must be at least 8 characters.');
                        return;
                      }
                      if (newPassword.text != confirmation.text) {
                        setDialogState(
                            () => error = 'The passwords do not match.');
                        return;
                      }
                      setDialogState(() {
                        isSubmitting = true;
                        error = null;
                      });
                      final success = await dialogContext
                          .read<AuthProvider>()
                          .changePassword(
                            currentPassword.text,
                            newPassword.text,
                          );
                      if (!dialogContext.mounted) return;
                      if (success) {
                        Navigator.of(dialogContext).pop(true);
                      } else {
                        setDialogState(() {
                          isSubmitting = false;
                          error = dialogContext.read<AuthProvider>().error ??
                              'Unable to change password.';
                        });
                      }
                    },
              child: isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(l10n.tr('save')),
            ),
          ],
        ),
      ),
    );
    final changed =
        await Navigator.of(context, rootNavigator: true).push(dialogRoute);
    await dialogRoute.completed;

    currentPassword.dispose();
    newPassword.dispose();
    confirmation.dispose();
    if (changed == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.tr('password_changed'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final auth = context.watch<AuthProvider>();
    final user = auth.user;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.tr('profile')), centerTitle: true),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const CircleAvatar(radius: 40, child: Icon(Icons.person, size: 40)),
            const SizedBox(height: 12),
            Text(user?.name ?? '',
                style:
                    const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(user?.role.toUpperCase() ?? '',
                style:
                    const TextStyle(fontSize: 12, color: AppTheme.primaryBlue)),
            const SizedBox(height: 8),
            Text(user?.email ?? '',
                style: const TextStyle(color: AppTheme.textGray)),
            const SizedBox(height: 24),
            _field(l10n.tr('full_name'), user?.name ?? '', readOnly: true),
            _field(l10n.tr('email'), user?.email ?? '', readOnly: true),
            _field(l10n.tr('phone'), user?.phone ?? '', readOnly: true),
            _field(l10n.tr('user_id'), user?.employeeOrStudentId ?? '-',
                readOnly: true),
            _field(l10n.tr('department'), user?.department ?? '-',
                readOnly: true),
            _field(l10n.tr('role'), user?.role ?? '-', readOnly: true),
            if (auth.isLocalDemo) ...[
              const SizedBox(height: 4),
              Text(
                l10n.tr('local_demo_banner'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppTheme.textGray, fontSize: 12),
              ),
            ],
            const SizedBox(height: 12),
            if (!auth.isLocalDemo)
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () => _showChangePasswordDialog(l10n),
                  child: Text(l10n.tr('change_password')),
                ),
              ),
            const Divider(height: 32),
            Row(
              children: [
                Text(l10n.tr('dark_mode'),
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                const Spacer(),
                Switch(
                    value: context.watch<ThemeProvider>().isDarkMode,
                    onChanged: (_) =>
                        context.read<ThemeProvider>().toggleTheme()),
              ],
            ),
            const SizedBox(height: 16),
            InkWell(
              onTap: () => context.read<LanguageProvider>().toggleLanguage(),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Text(l10n.tr('language'),
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    const Spacer(),
                    Text(
                        context.watch<LanguageProvider>().isAmharic
                            ? l10n.tr('amharic')
                            : l10n.tr('english'),
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(width: 8),
                    const Icon(Icons.arrow_forward_ios, size: 16),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.errorRed),
                onPressed: _logout,
                child: Text(l10n.tr('logout'),
                    style: const TextStyle(color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(String label, String value, {bool readOnly = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        initialValue: value,
        readOnly: readOnly,
        decoration: InputDecoration(
          labelText: label,
          filled: true,
          fillColor: readOnly ? const Color(0xFFF3F4F6) : Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        ),
      ),
    );
  }
}
