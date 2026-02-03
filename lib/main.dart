import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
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
import 'screens/department_head_screen.dart';
import 'screens/analytics_screen.dart';
import 'screens/department_analytics_screen.dart';
import 'screens/department_reports_screen.dart';
import 'screens/department_profile_screen.dart';
import 'widgets/migration_widget.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  try {
    print('Initializing Firebase...');
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    ).timeout(
      Duration(seconds: 10),
      onTimeout: () {
        print('Firebase initialization timeout - continuing without Firebase');
        throw TimeoutException('Firebase initialization timeout', Duration(seconds: 10));
      },
    );
    print('Firebase initialized successfully');
  } catch (e) {
    print('Error initializing Firebase: $e');
    // Продолжаем работу даже если Firebase не инициализировался
  }
  
  try {
    print('Initializing ThemeService...');
    await ThemeService.init().timeout(Duration(seconds: 5));
    print('ThemeService initialized');
  } catch (e) {
    print('Error initializing ThemeService: $e');
  }
  
  try {
    print('Initializing NotificationService...');
    await NotificationService().initialize().timeout(Duration(seconds: 5));
    print('NotificationService initialized');
  } catch (e) {
    print('Error initializing NotificationService: $e');
  }
  
  print('Starting app...');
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
          debugShowCheckedModeBanner: false,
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
            '/department_head': (context) => const DepartmentHeadScreen(),
            '/analytics': (context) => const AnalyticsScreen(),
            '/department_analytics': (context) => const DepartmentAnalyticsScreen(),
            '/department_reports': (context) => const DepartmentReportsScreen(),
            '/department_profile': (context) => const DepartmentProfileScreen(),
            '/migration': (context) => const MigrationWidget(),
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
      // Проверяем роль пользователя
      final userDoc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      final userData = userDoc.data();
      final role = userData?['role'] as String?;
      
      // Проверяем онбординг
      final prefs = await SharedPreferences.getInstance();
      final onboardingCompleted = prefs.getBool('onboarding_completed') ?? false;
      
      if (mounted) {
        if (!onboardingCompleted) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              Navigator.of(context).pushReplacementNamed('/onboarding');
            }
          });
        } else {
          // Навигация в зависимости от роли
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              switch (role) {
                case 'department_head':
                  Navigator.of(context).pushReplacementNamed('/department_head');
                  break;
                case 'curator':
                default:
                  Navigator.of(context).pushReplacementNamed('/dashboard');
                  break;
              }
            }
          });
        }
      }
    } else {
      // Пользователь не авторизован, перенаправляем на логин
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          Navigator.of(context).pushReplacementNamed('/login');
        }
      });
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
