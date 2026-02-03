import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import '../utils/theme_helper.dart';
import '../constants/app_colors.dart';
import '../services/department_service.dart';
import '../services/theme_service.dart';
import '../models/group.dart';
import '../widgets/department_bottom_navigation.dart';
import '../widgets/migration_widget.dart';

class DepartmentProfileScreen extends StatefulWidget {
  const DepartmentProfileScreen({super.key});

  @override
  State<DepartmentProfileScreen> createState() => _DepartmentProfileScreenState();
}

class _DepartmentProfileScreenState extends State<DepartmentProfileScreen> with WidgetsBindingObserver {
  final User? _user = FirebaseAuth.instance.currentUser;
  final DepartmentService _departmentService = DepartmentService();
  int _selectedIndex = 3;
  
  List<Group> _groups = [];
  bool _isLoading = true;
  int _totalStudents = 0;
  int _totalGroups = 0;
  int _totalCurators = 0;
  String _lastLogin = '';
  String _appVersion = '1.0.0';
  bool _notificationsEnabled = true;
  String? _profileImageUrl;
  final ImagePicker _imagePicker = ImagePicker();
  bool _isUploading = false;
  String _departmentName = '';
  String _userRole = 'Заведующий отделением';
  
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadUserData();
  }
  
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
  
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadUserData();
    }
  }

  Future<void> _loadUserData() async {
    if (_user == null) return;
    
    if (mounted) {
      setState(() {
        _isLoading = true;
      });
    }
    
    try {
      // Получаем информацию о пользователе
      final userDoc = await FirebaseFirestore.instance.collection('users').doc(_user!.uid).get();
      final userData = userDoc.data();
      final departmentId = userData?['departmentId'] as String?;
      final department = userData?['department'] as String?;
      
      _departmentName = department ?? 'Отделение';
      
      // Загружаем группы отдела
      if (departmentId != null) {
        _groups = await _departmentService.getDepartmentGroups(departmentId);
      }
      
      _totalGroups = _groups.length;
      _totalStudents = _groups.fold(0, (sum, group) => sum + group.studentCount);
      _totalCurators = _groups.map((group) => group.curatorId).toSet().length;
      
      // Получаем время последнего входа
      final now = DateTime.now();
      _lastLogin = '${now.day}.${now.month}.${now.year} в ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
      
      // Получаем версию приложения
      try {
        final packageInfo = await PackageInfo.fromPlatform();
        _appVersion = '${packageInfo.version} (${packageInfo.buildNumber})';
      } catch (e) {
        print('Error getting package info: $e');
      }
      
      // Загружаем фото профиля
      await _loadProfileImage();
      
    } catch (e) {
      print('Error loading user data: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadProfileImage() async {
    try {
      final ref = FirebaseStorage.instance.ref().child('profile_images/${_user!.uid}');
      final url = await ref.getDownloadURL();
      if (mounted) {
        setState(() {
          _profileImageUrl = url;
        });
      }
    } catch (e) {
      // Фото не найдено, это нормально
    }
  }

  void _showImagePickerOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: ThemeHelper.getCardColor(context),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: ThemeHelper.getMutedForeground(context).withOpacity(0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Text(
                      'Изменить фото',
                      style: GoogleFonts.inter(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: ThemeHelper.getForegroundColor(context),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: _buildImagePickerOption(
                            icon: Icons.camera_alt,
                            label: 'Камера',
                            onTap: () => _pickImage(ImageSource.camera),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _buildImagePickerOption(
                            icon: Icons.photo_library,
                            label: 'Галерея',
                            onTap: () => _pickImage(ImageSource.gallery),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildImagePickerOption({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: () {
        Navigator.pop(context);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          onTap();
        });
      },
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: ThemeHelper.getPrimaryColor(context).withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: ThemeHelper.getPrimaryColor(context).withOpacity(0.3)),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: ThemeHelper.getPrimaryColor(context),
              size: 32,
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: ThemeHelper.getPrimaryColor(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? image = await _imagePicker.pickImage(source: source);
      if (image != null) {
        if (mounted) {
          setState(() {
            _isUploading = true;
          });
        }
        
        final ref = FirebaseStorage.instance.ref().child('profile_images/${_user!.uid}');
        await ref.putFile(File(image.path));
        final url = await ref.getDownloadURL();
        
        if (mounted) {
          setState(() {
            _profileImageUrl = url;
            _isUploading = false;
          });
        }
      }
    } catch (e) {
      print('Error picking image: $e');
      if (mounted) {
        setState(() {
          _isUploading = false;
        });
      }
    }
  }

  void _onNavTap(int index) {
    if (mounted) {
      setState(() {
        _selectedIndex = index;
      });
    }
    switch (index) {
      case 0:
        Navigator.pushReplacementNamed(context, '/department_head');
        break;
      case 1:
        Navigator.pushReplacementNamed(context, '/department_analytics');
        break;
      case 2:
        Navigator.pushReplacementNamed(context, '/department_reports');
        break;
      case 3:
        // Already on profile
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ThemeHelper.getBackground(context),
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: ThemeHelper.getBackground(context),
                border: Border(bottom: BorderSide(color: ThemeHelper.getBorderColor(context))),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Профиль',
                      style: GoogleFonts.inter(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: ThemeHelper.getForegroundColor(context),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Main Content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildProfileHeader(),
                    const SizedBox(height: 32),
                    _buildStatsSection(),
                    const SizedBox(height: 32),
                    _buildDepartmentSection(),
                    const SizedBox(height: 32),
                    _buildSettingsSection(),
                    const SizedBox(height: 32),
                    _buildAboutSection(),
                    const SizedBox(height: 90), // Отступ для bottom nav
                  ],
                ),
              ),
            ),
            // Bottom Navigation
            DepartmentBottomNavigation(
              selectedIndex: _selectedIndex,
              onTap: _onNavTap,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            ThemeHelper.getPrimaryColor(context).withOpacity(0.1),
            ThemeHelper.getPrimaryColor(context).withOpacity(0.05),
          ],
        ),
        border: Border.all(color: ThemeHelper.getBorderColor(context).withOpacity(0.5)),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        children: [
          Stack(
            children: [
              GestureDetector(
                onTap: _showImagePickerOptions,
                child: Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: ThemeHelper.getPrimaryColor(context), width: 3),
                    gradient: LinearGradient(
                      colors: [ThemeHelper.getPrimaryColor(context), ThemeHelper.getPrimaryColor(context)],
                    ),
                  ),
                  child: Container(
                    margin: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: ThemeHelper.getBackground(context),
                    ),
                    child: _isUploading
                        ? Center(
                            child: CircularProgressIndicator(
                              color: ThemeHelper.getPrimaryColor(context),
                              strokeWidth: 2,
                            ),
                          )
                        : _profileImageUrl != null
                            ? ClipOval(
                                child: Image.network(
                                  _profileImageUrl!,
                                  width: 94,
                                  height: 94,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) {
                                    return Icon(
                                      Icons.person,
                                      color: ThemeHelper.getPrimaryColor(context),
                                      size: 50,
                                    );
                                  },
                                ),
                              )
                            : Icon(
                                Icons.person,
                                color: ThemeHelper.getPrimaryColor(context),
                                size: 50,
                              ),
                  ),
                ),
              ),
              Positioned(
                bottom: 0,
                right: 0,
                child: GestureDetector(
                  onTap: _showImagePickerOptions,
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: ThemeHelper.getPrimaryColor(context),
                      border: Border.all(color: ThemeHelper.getBackground(context), width: 2),
                    ),
                    child: Icon(
                      Icons.camera_alt,
                      color: Colors.white,
                      size: 16,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            _user?.displayName?.split(' ').first ?? 'Заведующий',
            style: GoogleFonts.inter(
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: ThemeHelper.getForegroundColor(context),
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _user?.email ?? '',
            style: GoogleFonts.inter(
              fontSize: 16,
              color: ThemeHelper.getMutedForeground(context),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.purple, Colors.purple.withOpacity(0.8)],
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.purple.withOpacity(0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.admin_panel_settings,
                  color: Colors.white,
                  size: 16,
                ),
                const SizedBox(width: 6),
                Text(
                  _userRole,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Статистика отдела',
          style: GoogleFonts.inter(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: ThemeHelper.getForegroundColor(context),
          ),
        ),
        const SizedBox(height: 20),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: ThemeHelper.getCardColor(context),
            border: Border.all(color: ThemeHelper.getBorderColor(context).withOpacity(0.5)),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: ThemeHelper.getCardColor(context).withOpacity(0.5),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _buildModernStatItem(
                      icon: Icons.groups,
                      label: 'Группы',
                      value: _totalGroups.toString(),
                      color: Colors.purple,
                      gradient: [Colors.purple, Colors.purple.withOpacity(0.7)],
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: _buildModernStatItem(
                      icon: Icons.people,
                      label: 'Студенты',
                      value: _totalStudents.toString(),
                      color: Colors.purple,
                      gradient: [Colors.purple, Colors.purple.withOpacity(0.7)],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: _buildModernStatItem(
                      icon: Icons.person_pin,
                      label: 'Кураторы',
                      value: _totalCurators.toString(),
                      color: Colors.purple,
                      gradient: [Colors.purple, Colors.purple.withOpacity(0.7)],
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            ThemeHelper.getMutedForeground(context).withOpacity(0.1),
                            ThemeHelper.getMutedForeground(context).withOpacity(0.05),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: ThemeHelper.getMutedForeground(context).withOpacity(0.2)),
                      ),
                      child: Column(
                        children: [
                          Icon(
                            Icons.schedule,
                            color: ThemeHelper.getMutedForeground(context),
                            size: 32,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Последний вход',
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              color: ThemeHelper.getMutedForeground(context),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _lastLogin,
                            style: GoogleFonts.inter(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: ThemeHelper.getForegroundColor(context),
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildModernStatItem({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
    required List<Color> gradient,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withOpacity(0.1),
            color.withOpacity(0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: gradient),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: color.withOpacity(0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(
              icon,
              color: Colors.white,
              size: 28,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            value,
            style: GoogleFonts.inter(
              fontSize: 32,
              fontWeight: FontWeight.w800,
              color: ThemeHelper.getForegroundColor(context),
              letterSpacing: -1,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 14,
              color: ThemeHelper.getMutedForeground(context),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDepartmentSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Отделение',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: ThemeHelper.getForegroundColor(context),
          ),
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: ThemeHelper.getCardColor(context),
            border: Border.all(color: ThemeHelper.getBorderColor(context).withOpacity(0.5)),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: ThemeHelper.getCardColor(context).withOpacity(0.3),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.purple, Colors.purple.withOpacity(0.7)],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.purple.withOpacity(0.3),
                      blurRadius: 12,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.business,
                  color: Colors.white,
                  size: 40,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                _departmentName,
                style: GoogleFonts.inter(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: ThemeHelper.getForegroundColor(context),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Под вашим управлением',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: ThemeHelper.getMutedForeground(context),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSettingsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Настройки',
          style: GoogleFonts.inter(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: ThemeHelper.getForegroundColor(context),
          ),
        ),
        const SizedBox(height: 20),
        Container(
          decoration: BoxDecoration(
            color: ThemeHelper.getCardColor(context),
            border: Border.all(color: ThemeHelper.getBorderColor(context).withOpacity(0.5)),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: ThemeHelper.getCardColor(context).withOpacity(0.3),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              _buildModernSettingsItem(
                icon: Icons.notifications,
                title: 'Уведомления',
                subtitle: 'Настроить оповещения',
                color: ThemeHelper.getPrimaryColor(context),
                onTap: _showNotificationsSettings,
              ),
              _buildModernDivider(),
              _buildModernSettingsItem(
                icon: Icons.dark_mode,
                title: 'Тема',
                subtitle: ThemeService.getThemeModeName(),
                color: ThemeHelper.getPrimaryColor(context),
                onTap: _showThemeSelector,
              ),
              _buildModernDivider(),
              _buildModernSettingsItem(
                icon: Icons.cloud_upload,
                title: 'Миграция БД',
                subtitle: 'Обновить архитектуру Firestore',
                color: Colors.blue,
                onTap: _showMigrationDialog,
              ),
              _buildModernDivider(),
              _buildModernSettingsItem(
                icon: Icons.security,
                title: 'Безопасность',
                subtitle: 'Изменить пароль',
                color: ThemeHelper.getPrimaryColor(context),
                onTap: _showSecuritySettings,
              ),
              _buildModernDivider(),
              _buildModernSettingsItem(
                icon: Icons.help,
                title: 'Помощь',
                subtitle: 'Частые вопросы',
                color: ThemeHelper.getMutedForeground(context),
                onTap: _showHelpDialog,
              ),
              _buildModernDivider(),
              _buildModernSettingsItem(
                icon: Icons.logout,
                title: 'Выйти',
                subtitle: 'Выйти из аккаунта',
                color: ThemeHelper.getDestructive(context),
                onTap: _showLogoutDialog,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildModernSettingsItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20), bottom: Radius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [color, color.withOpacity(0.7)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: color.withOpacity(0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Icon(
                  icon,
                  color: Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: GoogleFonts.inter(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: ThemeHelper.getForegroundColor(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: ThemeHelper.getMutedForeground(context),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: ThemeHelper.getInputColor(context),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.chevron_right,
                  color: ThemeHelper.getMutedForeground(context),
                  size: 18,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModernDivider() {
    return Container(
      height: 1,
      margin: const EdgeInsets.symmetric(horizontal: 20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.transparent,
            ThemeHelper.getBorderColor(context).withOpacity(0.5),
            ThemeHelper.getBorderColor(context).withOpacity(0.5),
            Colors.transparent,
          ],
        ),
      ),
    );
  }

  Widget _buildAboutSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'О приложении',
          style: GoogleFonts.inter(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: ThemeHelper.getForegroundColor(context),
          ),
        ),
        const SizedBox(height: 20),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                ThemeHelper.getPrimaryColor(context).withOpacity(0.05),
                ThemeHelper.getPrimaryColor(context).withOpacity(0.02),
              ],
            ),
            border: Border.all(color: ThemeHelper.getBorderColor(context).withOpacity(0.5)),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: ThemeHelper.getCardColor(context).withOpacity(0.3),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [ThemeHelper.getPrimaryColor(context), ThemeHelper.getPrimaryColor(context)],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: ThemeHelper.getPrimaryColor(context).withOpacity(0.3),
                      blurRadius: 12,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.school,
                  color: Colors.white,
                  size: 40,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Visiting',
                style: GoogleFonts.inter(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: ThemeHelper.getForegroundColor(context),
                  letterSpacing: -1,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Система учета посещаемости',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  color: ThemeHelper.getMutedForeground(context),
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: ThemeHelper.getPrimaryColor(context).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Версия $_appVersion',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: ThemeHelper.getPrimaryColor(context),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _showNotificationsSettings() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Уведомления'),
        content: Text('Настройки уведомлений будут доступны в следующем обновлении'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showThemeSelector() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Тема приложения'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RadioListTile(
              title: Text('Светлая'),
              value: ThemeMode.light,
              groupValue: ThemeService.getThemeMode(),
              onChanged: (value) {
                ThemeService.setThemeMode(value!);
                Navigator.pop(context);
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) setState(() {});
                });
              },
            ),
            RadioListTile(
              title: Text('Темная'),
              value: ThemeMode.dark,
              groupValue: ThemeService.getThemeMode(),
              onChanged: (value) {
                ThemeService.setThemeMode(value!);
                Navigator.pop(context);
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) setState(() {});
                });
              },
            ),
            RadioListTile(
              title: Text('Системная'),
              value: ThemeMode.system,
              groupValue: ThemeService.getThemeMode(),
              onChanged: (value) {
                ThemeService.setThemeMode(value!);
                Navigator.pop(context);
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) setState(() {});
                });
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Закрыть'),
          ),
        ],
      ),
    );
  }

  void _showSecuritySettings() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Безопасность'),
        content: Text('Функция смены пароля будет доступна в следующем обновлении'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showHelpDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Помощь'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('По вопросам работы приложения обращайтесь к администратору системы.'),
            SizedBox(height: 16),
            Text('Email: support@visiting.app'),
            Text('Телефон: +7 (XXX) XXX-XX-XX'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Закрыть'),
          ),
        ],
      ),
    );
  }

  void _showLogoutDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Выход'),
        content: Text('Вы уверены, что хотите выйти из аккаунта?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Отмена'),
          ),
          TextButton(
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
              Navigator.pushReplacementNamed(context, '/login');
            },
            child: Text('Выйти'),
          ),
        ],
      ),
    );
  }

  void _showMigrationDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.cloud_upload, color: Colors.blue),
            SizedBox(width: 12),
            Text('Миграция архитектуры'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Это обновит структуру базы данных для улучшения производительности.',
              style: GoogleFonts.inter(fontSize: 14),
            ),
            SizedBox(height: 12),
            Container(
              padding: EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.blue.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Что будет сделано:', style: GoogleFonts.inter(fontWeight: FontWeight.w600)),
                  SizedBox(height: 8),
                  Text('✅ Создание коллекций статистики', style: GoogleFonts.inter(fontSize: 12)),
                  Text('✅ Оптимизация запросов аналитики', style: GoogleFonts.inter(fontSize: 12)),
                  Text('✅ Сохранение всех существующих данных', style: GoogleFonts.inter(fontSize: 12)),
                ],
              ),
            ),
            SizedBox(height: 12),
            Text(
              'Процесс может занять несколько минут. Все данные будут сохранены.',
              style: GoogleFonts.inter(fontSize: 12, color: Colors.orange),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Отмена'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => MigrationWidget(),
                ),
              );
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.blue,
              foregroundColor: Colors.white,
            ),
            child: Text('Начать миграцию'),
          ),
        ],
      ),
    );
  }
}
