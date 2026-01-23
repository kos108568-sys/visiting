import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:async';
import 'firebase_options.dart';
import 'constants/app_colors.dart';
import 'services/theme_service.dart';
import 'services/notification_service.dart';
import 'screens/onboarding_screen.dart';
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';
import 'screens/home_screen.dart';
import 'screens/groups_screen.dart';
import 'screens/curator_dashboard_screen.dart';
import 'screens/reports_screen.dart';
import 'screens/profile_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  await ThemeService.init();
  await NotificationService().initialize();
  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  Brightness? _lastBrightness;
  Timer? _systemThemeTimer;

  @override
  void initState() {
    super.initState();
    _startSystemThemeListener();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _lastBrightness = MediaQuery.of(context).platformBrightness;
  }

  @override
  void dispose() {
    _systemThemeTimer?.cancel();
    super.dispose();
  }

  void _startSystemThemeListener() {
    _systemThemeTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      
      final currentBrightness = MediaQuery.of(context).platformBrightness;
      if (_lastBrightness != currentBrightness) {
        _lastBrightness = currentBrightness;
        final currentTheme = ThemeService.getThemeMode();
        
        if (currentTheme == ThemeMode.system) {
          // Если выбрана системная тема, обновляем notifier
          ThemeService.themeModeNotifier.value = ThemeMode.system;
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeService.themeModeNotifier,
      builder: (context, themeMode, child) {
        return MaterialApp(
          title: 'Visiting',
          theme: ThemeService.getLightTheme(),
          darkTheme: ThemeService.getDarkTheme(),
          themeMode: themeMode,
          home: const AuthWrapper(),
          routes: {
            '/onboarding': (context) => const OnboardingScreen(),
            '/login': (context) => const LoginScreen(),
            '/register': (context) => const RegisterScreen(),
            '/home': (context) => const HomeScreen(),
            '/groups': (context) => const GroupsScreen(),
            '/dashboard': (context) => const CuratorDashboardScreen(),
            '/reports': (context) => const ReportsScreen(),
            '/profile': (context) => const ProfileScreen(),
          },
        );
      },
    );
  }
}

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  @override
  void initState() {
    super.initState();
    _checkAuthStatus();
  }

  Future<void> _checkAuthStatus() async {
    final auth = FirebaseAuth.instance;
    final user = auth.currentUser;
    
    if (user != null) {
      // Пользователь авторизован, проверяем онбординг
      final prefs = await SharedPreferences.getInstance();
      final onboardingCompleted = prefs.getBool('onboarding_completed') ?? false;
      
      if (mounted) {
        Navigator.of(context).pushReplacementNamed(
          onboardingCompleted ? '/dashboard' : '/onboarding',
        );
      }
    } else {
      // Пользователь не авторизован, перенаправляем на логин
      if (mounted) {
        Navigator.of(context).pushReplacementNamed('/login');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: const Center(
        child: CircularProgressIndicator(
          color: AppColors.primary,
        ),
      ),
    );
  }
}
