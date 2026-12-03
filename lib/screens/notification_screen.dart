import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tpe_mobile/l10n/app_localizations.dart';
import 'package:tpe_mobile/models/notification.dart';
import 'package:tpe_mobile/providers/auth_provider.dart';
import 'package:tpe_mobile/services/api_service.dart';
import 'package:tpe_mobile/theme/app_theme.dart';

class NotificationScreen extends StatefulWidget {
  final ApiService? api;

  const NotificationScreen({super.key, this.api});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  late final ApiService _api = widget.api ?? ApiService();
  List<AppNotification> _notifications = [];
  String? _localeCode;
  String? _error;
  bool _isLoading = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final localeCode = Localizations.localeOf(context).languageCode;
    if (_localeCode == localeCode) return;
    _localeCode = localeCode;
    if (context.read<AuthProvider>().isLocalDemo) {
      _notifications = [];
      _error = null;
      _isLoading = false;
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadNotifications();
    });
  }

  Future<void> _loadNotifications() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final notifications = await _api.getNotifications(_localeCode ?? 'en');
      if (mounted) setState(() => _notifications = notifications);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _markRead(AppNotification notification) async {
    if (notification.isRead) return;
    try {
      await _api.markNotificationRead(notification.id);
      if (!mounted) return;
      setState(() {
        _notifications = _notifications
            .map((item) =>
                item.id == notification.id ? item.copyWith(isRead: true) : item)
            .toList();
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString()),
          backgroundColor: AppTheme.errorRed,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (context.watch<AuthProvider>().isLocalDemo) {
      return Scaffold(
        appBar:
            AppBar(title: Text(l10n.tr('notifications')), centerTitle: true),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              l10n.tr('local_demo_no_notifications'),
              textAlign: TextAlign.center,
            ),
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(l10n.tr('notifications')), centerTitle: true),
      body: RefreshIndicator(
        onRefresh: _loadNotifications,
        child: _isLoading && _notifications.isEmpty
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 180),
                  Center(child: CircularProgressIndicator()),
                ],
              )
            : _error != null && _notifications.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      const SizedBox(height: 120),
                      Center(child: Text(_error!)),
                      Center(
                        child: TextButton(
                          onPressed: _loadNotifications,
                          child: Text(l10n.tr('retry')),
                        ),
                      ),
                    ],
                  )
                : _notifications.isEmpty
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          const SizedBox(height: 180),
                          Center(child: Text(l10n.tr('notifications_empty'))),
                        ],
                      )
                    : ListView.builder(
                        physics: const AlwaysScrollableScrollPhysics(),
                        itemCount: _notifications.length,
                        itemBuilder: (context, index) {
                          final notification = _notifications[index];
                          return Card(
                            margin: const EdgeInsets.symmetric(
                                vertical: 6, horizontal: 16),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor:
                                    AppTheme.primaryBlue.withValues(alpha: 0.1),
                                child: const Icon(Icons.notifications,
                                    color: AppTheme.primaryBlue),
                              ),
                              title: Text(notification.title,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600)),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: 4),
                                  Text(notification.body,
                                      style: const TextStyle(fontSize: 13)),
                                  if (notification.createdAt != null) ...[
                                    const SizedBox(height: 4),
                                    Text(notification.createdAt!,
                                        style: const TextStyle(
                                            fontSize: 11,
                                            color: AppTheme.textGray)),
                                  ],
                                ],
                              ),
                              trailing: Icon(
                                notification.isRead
                                    ? Icons.mark_email_read
                                    : Icons.mark_email_unread,
                                size: 18,
                                color: notification.isRead
                                    ? AppTheme.textGray
                                    : AppTheme.primaryBlue,
                              ),
                              onTap: notification.isRead
                                  ? null
                                  : () => _markRead(notification),
                            ),
                          );
                        },
                      ),
      ),
    );
  }
}
