import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import '../constants/app_colors.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _togglePasswordVisibility() {
    setState(() {
      _obscurePassword = !_obscurePassword;
    });
  }

  Future<void> _login() async {
    if (_formKey.currentState?.validate() ?? false) {
      setState(() { _isLoading = true; });
      
      try {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: _emailController.text,
          password: _passwordController.text,
        );
        
        if (mounted) {
          Navigator.of(context).pushReplacementNamed('/home');
        }
      } on FirebaseAuthException catch (e) {
        String errorMessage = 'Ошибка входа';
        if (e.code == 'user-not-found') {
          errorMessage = 'Пользователь не найден';
        } else if (e.code == 'wrong-password') {
          errorMessage = 'Неверный пароль';
        } else if (e.code == 'invalid-email') {
          errorMessage = 'Неверный email';
        }
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(errorMessage), backgroundColor: Colors.red),
          );
        }
      } finally {
        if (mounted) {
          setState(() { _isLoading = false; });
        }
      }
    }
  }

  void _goToRegister() {
    Navigator.of(context).pushNamed('/register');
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
              const SizedBox(height: 80),
              // Иконка
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(
                  Icons.school,
                  size: 40,
                  color: AppColors.primaryForeground,
                ),
              ),
              const SizedBox(height: 32),
              // Заголовок
              Text(
                'Вход в систему',
                style: GoogleFonts.inter(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: AppColors.foreground,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              // Описание
              Text(
                'Введите ваши данные для доступа к панели управления посещаемостью',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  color: AppColors.mutedForeground,
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 40),
              // Форма
              Expanded(
                child: Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      // Поле Email или Логин
                      TextFormField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          labelText: 'Email или Логин',
                          hintText: 'curator@college.edu',
                          filled: true,
                          fillColor: AppColors.input,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppColors.radiusXl),
                            borderSide: BorderSide(color: AppColors.border),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppColors.radiusXl),
                            borderSide: BorderSide(color: AppColors.border),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppColors.radiusXl),
                            borderSide: BorderSide(color: AppColors.primary),
                          ),
                          labelStyle: GoogleFonts.inter(
                            color: AppColors.mutedForeground,
                            fontSize: 16,
                          ),
                          hintStyle: GoogleFonts.inter(
                            color: AppColors.muted,
                            fontSize: 16,
                          ),
                        ),
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          color: AppColors.foreground,
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Пожалуйста, введите email или логин';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),
                      // Поле Пароль
                      TextFormField(
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        decoration: InputDecoration(
                          labelText: 'Пароль',
                          filled: true,
                          fillColor: AppColors.input,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppColors.radiusXl),
                            borderSide: BorderSide(color: AppColors.border),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppColors.radiusXl),
                            borderSide: BorderSide(color: AppColors.border),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppColors.radiusXl),
                            borderSide: BorderSide(color: AppColors.primary),
                          ),
                          labelStyle: GoogleFonts.inter(
                            color: AppColors.mutedForeground,
                            fontSize: 16,
                          ),
                          suffixIcon: IconButton(
                            onPressed: _togglePasswordVisibility,
                            icon: Icon(
                              _obscurePassword ? Icons.visibility_off : Icons.visibility,
                              color: AppColors.mutedForeground,
                            ),
                          ),
                        ),
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          color: AppColors.foreground,
                        ),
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
                      const SizedBox(height: 32),
                      // Кнопка входа
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: ElevatedButton(
                          onPressed: _isLoading ? null : _login,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: AppColors.primaryForeground,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(AppColors.radiusXl),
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
                                  'Войти',
                                  style: GoogleFonts.inter(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      // Ссылка на регистрацию
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'Нет аккаунта? ',
                            style: GoogleFonts.inter(
                              fontSize: 16,
                              color: AppColors.mutedForeground,
                            ),
                          ),
                          GestureDetector(
                            onTap: _goToRegister,
                            child: Text(
                              'Регистрация',
                              style: GoogleFonts.inter(
                                fontSize: 16,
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
            ],
          ),
        ),
      ),
    );
  }
}
