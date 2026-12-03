import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tpe_mobile/l10n/app_localizations.dart';
import 'package:tpe_mobile/providers/auth_provider.dart';
import 'package:tpe_mobile/screens/notification_screen.dart';
import 'package:tpe_mobile/screens/profile_screen.dart';
import 'package:tpe_mobile/screens/student_dashboard_screen.dart';
import 'package:tpe_mobile/screens/teacher_dashboard_screen.dart';
import 'package:tpe_mobile/theme/app_theme.dart';

class NavigationScreen extends StatefulWidget {
  const NavigationScreen({super.key});

  @override
  State<NavigationScreen> createState() => _NavigationScreenState();
}

class _NavigationScreenState extends State<NavigationScreen> {
  int _currentIndex = 0;

  final _screens = [
    const StudentDashboardScreen(),
    const TeacherDashboardScreen(),
    const NotificationScreen(),
    const ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    context.watch<AuthProvider>();

    final items = <BottomNavigationBarItem>[
      BottomNavigationBarItem(
          icon: const Icon(Icons.home), label: l10n.tr('home')),
      BottomNavigationBarItem(
          icon: const Icon(Icons.edit_document), label: l10n.tr('evaluations')),
      BottomNavigationBarItem(
          icon: const Icon(Icons.notifications_none),
          label: l10n.tr('notifications')),
      BottomNavigationBarItem(
          icon: const Icon(Icons.person), label: l10n.tr('profile')),
    ];

    return Scaffold(
      body: _screens[_currentIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (i) => setState(() => _currentIndex = i),
        items: items,
        selectedItemColor: AppTheme.primaryBlue,
        unselectedItemColor: AppTheme.textGray,
        type: BottomNavigationBarType.fixed,
      ),
    );
  }
}
