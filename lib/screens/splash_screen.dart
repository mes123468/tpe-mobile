import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tpe_mobile/providers/auth_provider.dart';
import 'package:tpe_mobile/routes/app_routes.dart';
import 'package:tpe_mobile/theme/app_theme.dart';
import 'package:tpe_mobile/widgets/app_logo.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;
  Timer? _sessionTimer;

  @override
  void initState() {
    super.initState();
    _controller =
        AnimationController(vsync: this, duration: const Duration(seconds: 2));
    _animation = CurvedAnimation(parent: _controller, curve: Curves.easeInOut);
    _controller.forward();

    _checkSession();
  }

  Future<void> _checkSession() async {
    _sessionTimer = Timer(const Duration(seconds: 2), () {
      if (!mounted) return;
      final auth = context.read<AuthProvider>();
      auth.initialize().then((_) {
        if (!mounted) return;
        if (auth.isAuthenticated) {
          if (auth.isAdministrator) {
            Navigator.pushReplacementNamed(context, AppRoutes.adminDashboard);
          } else if (auth.isStudent) {
            Navigator.pushReplacementNamed(context, AppRoutes.studentDashboard);
          } else if (auth.isTeacher) {
            Navigator.pushReplacementNamed(context, AppRoutes.teacherDashboard);
          } else {
            Navigator.pushReplacementNamed(context, AppRoutes.login);
          }
        } else {
          Navigator.pushReplacementNamed(context, AppRoutes.login);
        }
      });
    });
  }

  @override
  void dispose() {
    _sessionTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.primaryBlue,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const AppLogo(size: 92),
            const SizedBox(height: 24),
            const Text(
              'Teacher Performance Evaluation',
              style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Colors.white),
            ),
            const SizedBox(height: 8),
            const Text(
              'Wachemo University - Durame Campus',
              style: TextStyle(fontSize: 14, color: Color(0xFFCBD5E1)),
            ),
            const SizedBox(height: 40),
            FadeTransition(
              opacity: _animation,
              child: const SizedBox(
                width: 32,
                height: 32,
                child: CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation(Colors.white),
                  strokeWidth: 3,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
