import 'package:material_ui/material_ui.dart';
import 'package:tpe_mobile/screens/evaluation_form_screen.dart';
import 'package:tpe_mobile/screens/evaluation_offline_screen.dart';
import 'package:tpe_mobile/screens/evaluation_selection_screen.dart';
import 'package:tpe_mobile/screens/admin_dashboard_screen.dart';
import 'package:tpe_mobile/screens/admin_management_screen.dart';
import 'package:tpe_mobile/screens/login_screen.dart';
import 'package:tpe_mobile/screens/notification_screen.dart';
import 'package:tpe_mobile/screens/results_screen.dart';
import 'package:tpe_mobile/screens/splash_screen.dart';
import 'package:tpe_mobile/screens/student_dashboard_screen.dart';
import 'package:tpe_mobile/screens/teacher_dashboard_screen.dart';
import 'package:tpe_mobile/screens/profile_screen.dart';

class AppRoutes {
  static const String splash = '/';
  static const String login = '/login';
  static const String studentDashboard = '/student-dashboard';
  static const String teacherDashboard = '/teacher-dashboard';
  static const String evaluationSelection = '/evaluations';
  static const String evaluationForm = '/evaluation-form';
  static const String offlineEvaluation = '/offline-evaluation';
  static const String results = '/results';
  static const String notifications = '/notifications';
  static const String profile = '/profile';
  static const String adminDashboard = '/admin-dashboard';
  static const String adminManagement = '/admin-management';

  static Route<dynamic>? onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case splash:
        return MaterialPageRoute(builder: (_) => const SplashScreen());
      case login:
        return MaterialPageRoute(builder: (_) => const LoginScreen());
      case adminDashboard:
        return MaterialPageRoute(builder: (_) => const AdminDashboardScreen());
      case adminManagement:
        return MaterialPageRoute(builder: (_) => const AdminManagementScreen());
      case studentDashboard:
        return MaterialPageRoute(
            builder: (_) => const StudentDashboardScreen());
      case teacherDashboard:
        return MaterialPageRoute(
            builder: (_) => const TeacherDashboardScreen());
      case evaluationSelection:
        return MaterialPageRoute(
            builder: (_) => const EvaluationSelectionScreen());
      case evaluationForm:
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => const EvaluationFormScreen(),
        );
      case offlineEvaluation:
        return MaterialPageRoute(
            builder: (_) => const EvaluationOfflineScreen());
      case results:
        return MaterialPageRoute(builder: (_) => const ResultsScreen());
      case notifications:
        return MaterialPageRoute(builder: (_) => const NotificationScreen());
      case profile:
        return MaterialPageRoute(builder: (_) => const ProfileScreen());
      default:
        return MaterialPageRoute(builder: (_) => const SplashScreen());
    }
  }
}
