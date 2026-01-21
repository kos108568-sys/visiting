import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../constants/app_colors.dart';
import '../models/onboarding_page.dart';
import '../widgets/onboarding_page_widget.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  final List<OnboardingPage> _pages = [
    OnboardingPage(
      title: 'Цифровой учет посещаемости',
      description: 'Забудьте о бумажных журналах. Отмечайте студентов быстро, минимизируйте ошибки и получайте точную статистику в реальном времени.',
      imageUrl: 'https://storage.googleapis.com/banani-generated-images/generated-images/885a85d6-1602-4f32-be78-8bd50ccae196.jpg',
      buttonText: 'Начать работу',
    ),
    OnboardingPage(
      title: 'Автоматические отчеты',
      description: 'Получайте детальную аналитику посещаемости и автоматически генерируйте отчеты для преподавателей и администрации.',
      imageUrl: 'https://storage.googleapis.com/banani-generated-images/generated-images/885a85d6-1602-4f32-be78-8bd50ccae196.jpg',
      buttonText: 'Далее',
    ),
    OnboardingPage(
      title: 'Уведомления в реальном времени',
      description: 'Мгновенно информируйте родителей о пропусках занятий и получайте уведомления о важных событиях.',
      imageUrl: 'https://storage.googleapis.com/banani-generated-images/generated-images/885a85d6-1602-4f32-be78-8bd50ccae196.jpg',
      buttonText: 'Завершить',
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _nextPage() {
    if (_currentPage < _pages.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      _completeOnboarding();
    }
  }

  void _skipOnboarding() {
    _completeOnboarding();
  }

  void _completeOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_completed', true);
    
    if (mounted) {
      Navigator.of(context).pushReplacementNamed('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          PageView.builder(
            controller: _pageController,
            onPageChanged: (index) {
              setState(() {
                _currentPage = index;
              });
            },
            itemCount: _pages.length,
            itemBuilder: (context, index) {
              return OnboardingPageWidget(
                page: _pages[index],
                onNext: _nextPage,
                onSkip: _skipOnboarding,
                isLastPage: index == _pages.length - 1,
              );
            },
          ),
          Positioned(
            bottom: 120,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: _pages.asMap().entries.map((entry) {
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  width: _currentPage == entry.key ? 24 : 8,
                  height: 8,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(_currentPage == entry.key ? 4 : 4),
                    color: _currentPage == entry.key
                        ? AppColors.primary
                        : AppColors.muted,
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}
