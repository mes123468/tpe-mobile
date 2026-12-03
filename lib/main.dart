import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:tpe_mobile/l10n/app_localizations.dart';
import 'package:tpe_mobile/providers/auth_provider.dart';
import 'package:tpe_mobile/providers/evaluation_provider.dart';
import 'package:tpe_mobile/providers/language_provider.dart';
import 'package:tpe_mobile/providers/theme_provider.dart';
import 'package:tpe_mobile/routes/app_routes.dart';
import 'package:tpe_mobile/services/api_service.dart';
import 'package:tpe_mobile/services/firebase_messaging_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await ApiService.loadConfiguredBaseUrl();
  } catch (error) {
    debugPrint('Unable to load saved API server settings: $error');
  }
  unawaited(FirebaseMessagingService.initialize());
  runApp(const TpeApp());
}

class TpeApp extends StatelessWidget {
  const TpeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => EvaluationProvider()),
        ChangeNotifierProvider(create: (_) => LanguageProvider()),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
      ],
      child: _OfflineSyncWatcher(
        child: Consumer2<LanguageProvider, ThemeProvider>(
          builder: (context, languageProvider, themeProvider, child) {
            return MaterialApp(
              navigatorKey: FirebaseMessagingService.navigatorKey,
              title: 'Teacher Performance Evaluation',
              debugShowCheckedModeBanner: false,
              theme: themeProvider.lightTheme,
              darkTheme: themeProvider.darkTheme,
              themeMode: themeProvider.themeMode,
              locale: languageProvider.locale,
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: [
                AppLocalizations.delegate,
                ...GlobalMaterialLocalizations.delegates,
              ],
              initialRoute: AppRoutes.splash,
              onGenerateRoute: AppRoutes.onGenerateRoute,
              builder: (context, child) {
                return ScrollConfiguration(
                  behavior: const ScrollBehavior().copyWith(overscroll: false),
                  child: child!,
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _OfflineSyncWatcher extends StatefulWidget {
  const _OfflineSyncWatcher({required this.child});

  final Widget child;

  @override
  State<_OfflineSyncWatcher> createState() => _OfflineSyncWatcherState();
}

class _OfflineSyncWatcherState extends State<_OfflineSyncWatcher>
    with WidgetsBindingObserver {
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  bool _isAuthenticated = false;
  bool _wasLocalDemo = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _connectivitySubscription = Connectivity().onConnectivityChanged.listen(
      (results) {
        if (results.any((result) => result != ConnectivityResult.none)) {
          unawaited(_syncPending());
        }
      },
      onError: (Object error) {
        debugPrint('Unable to monitor network connectivity: $error');
      },
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_syncPending());
    }
  }

  Future<void> _syncPending() async {
    if (!mounted ||
        !_isAuthenticated ||
        context.read<AuthProvider>().isLocalDemo) {
      return;
    }
    try {
      await context.read<EvaluationProvider>().syncPending();
    } catch (error) {
      debugPrint('Unable to synchronize offline evaluations: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, auth, child) {
        if (auth.isLocalDemo) {
          _wasLocalDemo = true;
          _isAuthenticated = false;
        } else {
          if (_wasLocalDemo) {
            _wasLocalDemo = false;
            _isAuthenticated = false;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                context.read<EvaluationProvider>().clearLocalDemoMode();
              }
            });
          }
          if (auth.isAuthenticated && !_isAuthenticated) {
            _isAuthenticated = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              unawaited(_syncPending());
            });
          } else if (!auth.isAuthenticated) {
            _isAuthenticated = false;
          }
        }
        return child!;
      },
      child: widget.child,
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _connectivitySubscription?.cancel();
    super.dispose();
  }
}
