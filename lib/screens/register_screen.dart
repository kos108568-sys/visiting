import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import '../constants/app_colors.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final PageController _pageController = PageController();
  final _curatorFormKey = GlobalKey<FormState>();
  final _headFormKey = GlobalKey<FormState>();
  
  // Общие контроллеры
  final _fullNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  
  int _currentRole = 1; // 0 - куратор, 1 - заведующий
  String _selectedDepartment = 'Информационные технологии';
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _isLoading = false;

  final List<String> _departments = [
    'Информационные технологии',
    'Экономика и управление',
    'Инженерные технологии',
    'Гуманитарные науки',
    'Естественные науки',
    'Искусство и дизайн',
  ];

  @override
  void dispose() {
    _pageController.dispose();
    _fullNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _togglePasswordVisibility() {
    setState(() {
      _obscurePassword = !_obscurePassword;
    });
  }

  void _toggleConfirmPasswordVisibility() {
    setState(() {
      _obscureConfirmPassword = !_obscureConfirmPassword;
    });
  }

  void _switchToRole(int roleIndex) {
    setState(() {
      _currentRole = roleIndex;
    });
    _pageController.animateToPage(
      roleIndex,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  Future<void> _register() async {
    final currentFormKey = _currentRole == 0 ? _curatorFormKey : _headFormKey;
    
    if (currentFormKey.currentState?.validate() ?? false) {
      setState(() {
        _isLoading = true;
      });

      try {
        // Создаем пользователя в Firebase
        UserCredential userCredential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: _emailController.text,
          password: _passwordController.text,
        );

        // Обновляем профиль пользователя
        await userCredential.user?.updateProfile(
          displayName: _fullNameController.text,
        );

        // Сохраняем данные пользователя в Firestore с ролью
        await FirebaseFirestore.instance.collection('users').doc(userCredential.user!.uid).set({
          'fullName': _fullNameController.text,
          'email': _emailController.text,
          'role': _currentRole == 0 ? 'curator' : 'department_head',
          'department': _selectedDepartment,
          'departmentId': _currentRole == 1 ? 'dept_${_selectedDepartment.toLowerCase().replaceAll(' ', '_')}' : null,
          'createdAt': Timestamp.now(),
        });

        if (mounted) {
          Navigator.of(context).pushReplacementNamed('/login');
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(_currentRole == 0 
                  ? 'Регистрация куратора прошла успешно!' 
                  : 'Регистрация заведующего прошла успешно!'),
              backgroundColor: AppColors.success,
            ),
          );
        }
      } on FirebaseAuthException catch (e) {
        String errorMessage = 'Ошибка регистрации';
        if (e.code == 'weak-password') {
          errorMessage = 'Пароль слишком слабый';
        } else if (e.code == 'email-already-in-use') {
          errorMessage = 'Пользователь с таким email уже существует';
        } else if (e.code == 'invalid-email') {
          errorMessage = 'Неверный формат email';
        }
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(errorMessage), backgroundColor: Colors.red),
          );
        }
      } finally {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
    }
  }

  void _goToLogin() {
    Navigator.of(context).pushReplacementNamed('/login');
  }

  Widget _buildRoleSwitcher() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.input,
        borderRadius: BorderRadius.circular(AppColors.radiusLg),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => _switchToRole(0),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                decoration: BoxDecoration(
                  color: _currentRole == 0
                      ? AppColors.background
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(AppColors.radiusMd),
                  boxShadow: _currentRole == 0
                      ? [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 3,
                            offset: const Offset(0, 1),
                          ),
                        ]
                      : null,
                ),
                child: Text(
                  'Куратор группы',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: _currentRole == 0
                        ? FontWeight.w600
                        : FontWeight.w500,
                    color: _currentRole == 0
                        ? AppColors.foreground
                        : AppColors.mutedForeground,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () => _switchToRole(1),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                decoration: BoxDecoration(
                  color: _currentRole == 1
                      ? AppColors.background
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(AppColors.radiusMd),
                  boxShadow: _currentRole == 1
                      ? [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 3,
                            offset: const Offset(0, 1),
                          ),
                        ]
                      : null,
                ),
                child: Text(
                  'Заведующий отделением',
                  style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: _currentRole == 1
                        ? FontWeight.w600
                        : FontWeight.w500,
                    color: _currentRole == 1
                        ? AppColors.foreground
                        : AppColors.mutedForeground,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormField({
    required String label,
    required Widget child,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AppColors.foreground,
          ),
        ),
        const SizedBox(height: 6),
        child,
      ],
    );
  }

  Widget _buildCuratorForm() {
    return SingleChildScrollView(
      child: Form(
        key: _curatorFormKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildFormField(
              label: 'ФИО',
              child: TextFormField(
                controller: _fullNameController,
                decoration: _inputDecoration(),
                style: _inputStyle(),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Пожалуйста, введите ФИО';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(height: 20),
            _buildFormField(
              label: 'Email',
              child: TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: _inputDecoration(),
                style: _inputStyle(),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Пожалуйста, введите email';
                  }
                  if (!value.contains('@')) {
                    return 'Введите корректный email';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(height: 20),
            _buildFormField(
              label: 'Пароль',
              child: TextFormField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                decoration: _passwordInputDecoration(_togglePasswordVisibility),
                style: _inputStyle(),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Пожалуйста, введите пароль';
                  }
                  if (value.length < 6) {
                    return 'Пароль должен содержать минимум 6 символов';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(height: 20),
            _buildFormField(
              label: 'Подтверждение пароля',
              child: TextFormField(
                controller: _confirmPasswordController,
                obscureText: _obscureConfirmPassword,
                decoration: _passwordInputDecoration(_toggleConfirmPasswordVisibility),
                style: _inputStyle(),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Пожалуйста, подтвердите пароль';
                  }
                  if (value != _passwordController.text) {
                    return 'Пароли не совпадают';
                  }
                  return null;
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeadForm() {
    return SingleChildScrollView(
      child: Form(
        key: _headFormKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildFormField(
              label: 'ФИО',
              child: TextFormField(
                controller: _fullNameController,
                decoration: _inputDecoration(),
                style: _inputStyle(),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Пожалуйста, введите ФИО';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(height: 20),
            _buildFormField(
              label: 'Email',
              child: TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: _inputDecoration(),
                style: _inputStyle(),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Пожалуйста, введите email';
                  }
                  if (!value.contains('@')) {
                    return 'Введите корректный email';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(height: 20),
            _buildFormField(
              label: 'Отделение',
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: AppColors.input,
                  border: Border.all(color: AppColors.border),
                  borderRadius: BorderRadius.circular(AppColors.radiusMd),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedDepartment,
                    isExpanded: true,
                    icon: Icon(
                      Icons.keyboard_arrow_down,
                      color: AppColors.mutedForeground,
                      size: 20,
                    ),
                    style: _inputStyle(),
                    items: _departments.map((department) {
                      return DropdownMenuItem<String>(
                        value: department,
                        child: Text(department),
                      );
                    }).toList(),
                    onChanged: (value) {
                      setState(() {
                        _selectedDepartment = value!;
                      });
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            _buildFormField(
              label: 'Пароль',
              child: TextFormField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                decoration: _passwordInputDecoration(_togglePasswordVisibility),
                style: _inputStyle(),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Пожалуйста, введите пароль';
                  }
                  if (value.length < 6) {
                    return 'Пароль должен содержать минимум 6 символов';
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(height: 20),
            _buildFormField(
              label: 'Подтверждение пароля',
              child: TextFormField(
                controller: _confirmPasswordController,
                obscureText: _obscureConfirmPassword,
                decoration: _passwordInputDecoration(_toggleConfirmPasswordVisibility),
                style: _inputStyle(),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Пожалуйста, подтвердите пароль';
                  }
                  if (value != _passwordController.text) {
                    return 'Пароли не совпадают';
                  }
                  return null;
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _inputDecoration() {
    return InputDecoration(
      filled: true,
      fillColor: AppColors.input,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppColors.radiusMd),
        borderSide: BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppColors.radiusMd),
        borderSide: BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppColors.radiusMd),
        borderSide: BorderSide(color: AppColors.primary),
      ),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 14,
      ),
    );
  }

  InputDecoration _passwordInputDecoration(VoidCallback toggleVisibility) {
    return InputDecoration(
      filled: true,
      fillColor: AppColors.input,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppColors.radiusMd),
        borderSide: BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppColors.radiusMd),
        borderSide: BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppColors.radiusMd),
        borderSide: BorderSide(color: AppColors.primary),
      ),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 14,
      ),
      suffixIcon: IconButton(
        onPressed: toggleVisibility,
        icon: Icon(
          _obscurePassword ? Icons.visibility_off : Icons.visibility,
          color: AppColors.mutedForeground,
          size: 20,
        ),
      ),
    );
  }

  TextStyle _inputStyle() {
    return GoogleFonts.inter(
      fontSize: 15,
      color: AppColors.foreground,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Column(
            children: [
              const SizedBox(height: 32),
              // Заголовок
              Text(
                'Регистрация',
                style: GoogleFonts.inter(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Создайте учетную запись для доступа',
                style: GoogleFonts.inter(
                  fontSize: 15,
                  color: AppColors.mutedForeground,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              // Переключатель ролей
              _buildRoleSwitcher(),
              const SizedBox(height: 20),
              // Формы в PageView
              Expanded(
                child: PageView(
                  controller: _pageController,
                  onPageChanged: (index) {
                    setState(() {
                      _currentRole = index;
                    });
                  },
                  children: [
                    _buildCuratorForm(),
                    _buildHeadForm(),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              // Кнопка регистрации
              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _register,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: AppColors.primaryForeground,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppColors.radiusMd),
                    ),
                    elevation: 0,
                    disabledBackgroundColor: AppColors.muted,
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              AppColors.primaryForeground,
                            ),
                          ),
                        )
                      : Text(
                          'Зарегистрироваться',
                          style: GoogleFonts.inter(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 16),
              // Ссылка на вход
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Уже есть аккаунт?',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: AppColors.mutedForeground,
                    ),
                  ),
                  GestureDetector(
                    onTap: _goToLogin,
                    child: Text(
                      'Войти',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
