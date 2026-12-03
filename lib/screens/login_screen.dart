import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tpe_mobile/l10n/app_localizations.dart';
import 'package:tpe_mobile/providers/auth_provider.dart';
import 'package:tpe_mobile/providers/language_provider.dart';
import 'package:tpe_mobile/providers/theme_provider.dart';
import 'package:tpe_mobile/routes/app_routes.dart';
import 'package:tpe_mobile/services/api_service.dart';
import 'package:tpe_mobile/theme/app_theme.dart';
import 'package:tpe_mobile/widgets/app_logo.dart';
import 'package:tpe_mobile/widgets/custom_button.dart';
import 'package:tpe_mobile/widgets/custom_text_field.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscure = true;
  bool _rememberMe = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final auth = context.read<AuthProvider>();
    final ok = await auth.login(
        _emailController.text.trim(), _passwordController.text);
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(auth.error ?? 'Login failed'),
            backgroundColor: AppTheme.errorRed),
      );
      return;
    }

    final destination = auth.isAdministrator
        ? AppRoutes.adminDashboard
        : auth.isStudent
            ? AppRoutes.studentDashboard
            : auth.isTeacher
                ? AppRoutes.teacherDashboard
                : AppRoutes.login;
    Navigator.pushReplacementNamed(context, destination);
  }

  Future<void> _enterLocalDemo() async {
    await context.read<AuthProvider>().enterLocalDemo();
    if (!mounted) return;
    Navigator.pushReplacementNamed(context, AppRoutes.studentDashboard);
  }

  Future<void> _configureApiServer(AppLocalizations l10n) async {
    final controller = TextEditingController(text: ApiService.baseUrl);
    String? error;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(l10n.tr('api_server_settings')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.tr('api_base_url_help')),
              const SizedBox(height: 12),
              TextField(
                key: const Key('api-base-url-field'),
                controller: controller,
                keyboardType: TextInputType.url,
                decoration: InputDecoration(
                  labelText: l10n.tr('api_base_url'),
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 12),
                Text(error!, style: const TextStyle(color: AppTheme.errorRed)),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(l10n.tr('cancel')),
            ),
            ElevatedButton(
              onPressed: () async {
                try {
                  await ApiService.saveBaseUrl(controller.text);
                  if (dialogContext.mounted) {
                    Navigator.of(dialogContext).pop(true);
                  }
                } on FormatException {
                  setDialogState(() => error = l10n.tr('invalid_api_base_url'));
                } on PendingApiServerChangeException {
                  setDialogState(
                      () => error = l10n.tr('api_server_pending_sync'));
                } catch (_) {
                  setDialogState(() => error = l10n.tr('api_url_save_error'));
                }
              },
              child: Text(l10n.tr('save')),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.tr('api_url_saved'))),
      );
    }
  }

  Future<void> _forgotPassword(AppLocalizations l10n) async {
    final emailController =
        TextEditingController(text: _emailController.text.trim());
    var isSubmitting = false;
    String? error;
    final requestRoute = DialogRoute<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(l10n.tr('forgot_password')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: InputDecoration(labelText: l10n.tr('email')),
              ),
              if (error != null) ...[
                const SizedBox(height: 12),
                Text(error!, style: const TextStyle(color: AppTheme.errorRed)),
              ],
            ],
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
                      final email = emailController.text.trim();
                      if (!email.contains('@')) {
                        setDialogState(
                            () => error = 'Enter a valid email address.');
                        return;
                      }
                      setDialogState(() {
                        isSubmitting = true;
                        error = null;
                      });
                      final success = await dialogContext
                          .read<AuthProvider>()
                          .requestPasswordReset(email);
                      if (!dialogContext.mounted) return;
                      if (success) {
                        Navigator.of(dialogContext).pop(true);
                      } else {
                        setDialogState(() {
                          isSubmitting = false;
                          error = dialogContext.read<AuthProvider>().error ??
                              'Unable to send a reset link.';
                        });
                      }
                    },
              child: isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(l10n.tr('send_reset_link')),
            ),
          ],
        ),
      ),
    );
    final requested =
        await Navigator.of(context, rootNavigator: true).push(requestRoute);
    await requestRoute.completed;
    final email = emailController.text.trim();
    emailController.dispose();
    if (requested != true || !mounted) return;

    final reset = await _resetPasswordDialog(l10n, email);
    if (reset == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.tr('password_changed'))),
      );
    }
  }

  Future<bool?> _resetPasswordDialog(
      AppLocalizations l10n, String email) async {
    final tokenController = TextEditingController();
    final passwordController = TextEditingController();
    final confirmationController = TextEditingController();
    var isSubmitting = false;
    String? error;
    final resetRoute = DialogRoute<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(l10n.tr('reset_password')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(l10n.tr('reset_token_help')),
                TextField(
                  controller: tokenController,
                  decoration:
                      InputDecoration(labelText: l10n.tr('reset_token')),
                ),
                TextField(
                  controller: passwordController,
                  obscureText: true,
                  decoration:
                      InputDecoration(labelText: l10n.tr('new_password')),
                ),
                TextField(
                  controller: confirmationController,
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
                      if (tokenController.text.isEmpty ||
                          passwordController.text.length < 8) {
                        setDialogState(() => error =
                            'Enter the reset token and a password of at least 8 characters.');
                        return;
                      }
                      if (passwordController.text !=
                          confirmationController.text) {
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
                          .resetPassword(
                            email: email,
                            token: tokenController.text.trim(),
                            newPassword: passwordController.text,
                          );
                      if (!dialogContext.mounted) return;
                      if (success) {
                        Navigator.of(dialogContext).pop(true);
                      } else {
                        setDialogState(() {
                          isSubmitting = false;
                          error = dialogContext.read<AuthProvider>().error ??
                              'Unable to reset password.';
                        });
                      }
                    },
              child: isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(l10n.tr('reset_password')),
            ),
          ],
        ),
      ),
    );
    final reset =
        await Navigator.of(context, rootNavigator: true).push(resetRoute);
    await resetRoute.completed;
    tokenController.dispose();
    passwordController.dispose();
    confirmationController.dispose();
    return reset;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: AppTheme.surfaceWhite,
      appBar: AppBar(
        backgroundColor: AppTheme.surfaceWhite,
        elevation: 0,
        actions: [
          IconButton(
            key: const Key('api-server-settings'),
            tooltip: l10n.tr('api_server_settings'),
            icon: const Icon(Icons.dns_outlined),
            onPressed: () => _configureApiServer(l10n),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AppLogo(size: 96),
                const SizedBox(height: 20),
                Text(
                  l10n.tr('app_name'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textDark),
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.tr('institution'),
                  textAlign: TextAlign.center,
                  style:
                      const TextStyle(fontSize: 14, color: AppTheme.textGray),
                ),
                const SizedBox(height: 24),
                CustomTextField(
                  controller: _emailController,
                  label: l10n.tr('email'),
                  hint: 'name@wachemu.edu.et',
                  keyboardType: TextInputType.emailAddress,
                  prefixIcon: Icons.email_outlined,
                  validator: (v) =>
                      v == null || v.isEmpty ? 'Enter email' : null,
                ),
                const SizedBox(height: 16),
                CustomTextField(
                  controller: _passwordController,
                  label: l10n.tr('password'),
                  obscureText: _obscure,
                  prefixIcon: Icons.lock_outline,
                  suffixIcon: true,
                  onSuffixTap: () => setState(() => _obscure = !_obscure),
                  validator: (v) =>
                      v == null || v.isEmpty ? 'Enter password' : null,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Checkbox(
                        value: _rememberMe,
                        onChanged: (v) =>
                            setState(() => _rememberMe = v ?? false)),
                    Text(l10n.tr('remember_me'),
                        style: const TextStyle(fontSize: 14)),
                  ],
                ),
                Text(
                  l10n.tr('offline_login_help'),
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.textGray,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => _forgotPassword(l10n),
                    child: Text(l10n.tr('forgot_password'),
                        style: const TextStyle(color: AppTheme.secondaryBlue)),
                  ),
                ),
                const SizedBox(height: 24),
                Consumer<AuthProvider>(
                  builder: (context, auth, child) {
                    return CustomButton(
                      text: l10n.tr('login_button'),
                      onPressed: _login,
                      isLoading: auth.isLoading,
                    );
                  },
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _enterLocalDemo,
                  icon: const Icon(Icons.phone_android),
                  label: Text(l10n.tr('local_demo')),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(double.infinity, 52),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.tr('local_demo_description'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.textGray,
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TextButton.icon(
                      onPressed: () =>
                          context.read<LanguageProvider>().toggleLanguage(),
                      icon: const Icon(Icons.translate, size: 18),
                      label: Text(context.read<LanguageProvider>().isAmharic
                          ? 'English'
                          : 'Amharic'),
                    ),
                    const SizedBox(width: 16),
                    Consumer<ThemeProvider>(
                      builder: (context, theme, child) {
                        return IconButton(
                          icon: Icon(theme.isDarkMode
                              ? Icons.light_mode
                              : Icons.dark_mode),
                          onPressed: () => theme.toggleTheme(),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
