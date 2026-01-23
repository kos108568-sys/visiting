import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import '../utils/theme_helper.dart';
import '../constants/app_colors.dart';
import '../services/group_service.dart';
import '../services/theme_service.dart';
import '../models/group.dart';
import '../widgets/bottom_navigation.dart';
import 'group_details_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> with WidgetsBindingObserver {
  final User? _user = FirebaseAuth.instance.currentUser;
  final GroupService _groupService = GroupService();
  int _selectedIndex = 3;
  
  List<Group> _groups = [];
  bool _isLoading = true;
  int _totalStudents = 0;
  int _totalGroups = 0;
  String _lastLogin = '';
  String _appVersion = '1.0.0';
  bool _notificationsEnabled = true;
  String? _profileImageUrl;
  final ImagePicker _imagePicker = ImagePicker();
  bool _isUploading = false;
  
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
    
    setState(() {
      _isLoading = true;
    });
    
    try {
      // Загружаем группы
      _groupService.getCuratorGroups().listen((groups) {
        setState(() {
          _groups = groups;
          _totalGroups = groups.length;
          _totalStudents = groups.fold(0, (sum, group) => sum + group.studentCount);
          _isLoading = false;
        });
      });
      
      // Получаем время последнего входа (имитация)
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
      setState(() {
        _isLoading = false;
      });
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
                    _buildGroupsSection(),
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
            BottomNavigation(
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
            _user?.displayName?.split(' ').first ?? 'Куратор',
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
                colors: [ThemeHelper.getPrimaryColor(context), ThemeHelper.getPrimaryColor(context).withOpacity(0.8)],
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: ThemeHelper.getPrimaryColor(context).withOpacity(0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.verified,
                  color: Colors.white,
                  size: 16,
                ),
                const SizedBox(width: 6),
                Text(
                  'Куратор',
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
          'Статистика',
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
                      color: ThemeHelper.getPrimaryColor(context),
                      gradient: [ThemeHelper.getPrimaryColor(context), ThemeHelper.getPrimaryColor(context).withOpacity(0.7)],
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: _buildModernStatItem(
                      icon: Icons.people,
                      label: 'Студенты',
                      value: _totalStudents.toString(),
                      color: ThemeHelper.getPrimaryColor(context),
                      gradient: [ThemeHelper.getPrimaryColor(context), ThemeHelper.getPrimaryColor(context).withOpacity(0.7)],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Container(
                width: double.infinity,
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
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: ThemeHelper.getForegroundColor(context),
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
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

  Widget _buildGroupsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Мои группы',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: ThemeHelper.getForegroundColor(context),
          ),
        ),
        const SizedBox(height: 16),
        if (_isLoading)
          Center(
            child: CircularProgressIndicator(color: ThemeHelper.getPrimaryColor(context)),
          )
        else if (_groups.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: ThemeHelper.getCardColor(context),
              border: Border.all(color: ThemeHelper.getBorderColor(context)),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              children: [
                Icon(
                  Icons.group_outlined,
                  size: 48,
                  color: ThemeHelper.getMutedForeground(context),
                ),
                const SizedBox(height: 12),
                Text(
                  'Пока нет групп',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: ThemeHelper.getMutedForeground(context),
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          )
        else
          Column(
            children: _groups.map((group) => _buildGroupItem(group)).toList(),
          ),
      ],
    );
  }

  Widget _buildGroupItem(Group group) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: ThemeHelper.getCardColor(context),
        border: Border.all(color: ThemeHelper.getBorderColor(context).withOpacity(0.5)),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: ThemeHelper.getCardColor(context).withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => GroupDetailsScreen(group: group),
              ),
            );
          },
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [ThemeHelper.getPrimaryColor(context), ThemeHelper.getPrimaryColor(context).withOpacity(0.7)],
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: ThemeHelper.getPrimaryColor(context).withOpacity(0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.groups,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        group.name,
                        style: GoogleFonts.inter(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: ThemeHelper.getForegroundColor(context),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        group.description,
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          color: ThemeHelper.getMutedForeground(context),
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [ThemeHelper.getPrimaryColor(context), ThemeHelper.getPrimaryColor(context).withOpacity(0.8)],
                    ),
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: ThemeHelper.getPrimaryColor(context).withOpacity(0.3),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.people,
                        color: Colors.white,
                        size: 14,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${group.studentCount}',
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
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
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: ThemeHelper.getPrimaryColor(context).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Версия $_appVersion',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: ThemeHelper.getPrimaryColor(context),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'Система учета посещаемости студентов для образовательных учреждений. Помогает кураторам отслеживать посещаемость и формировать отчеты.',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  color: ThemeHelper.getMutedForeground(context),
                  height: 1.6,
                  fontWeight: FontWeight.w500,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _buildModernActionButton(
                    icon: Icons.privacy_tip,
                    label: 'Политика',
                    color: ThemeHelper.getPrimaryColor(context),
                    onTap: () => _launchURL('https://example.com/privacy'),
                  ),
                  const SizedBox(width: 16),
                  _buildModernActionButton(
                    icon: Icons.description,
                    label: 'Условия',
                    color: ThemeHelper.getPrimaryColor(context),
                    onTap: () => _launchURL('https://example.com/terms'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildModernActionButton({
    required IconData icon,
    required String label,
    required Color color,
    VoidCallback? onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap ?? () {
          _showComingSoonDialog(label);
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [color, color.withOpacity(0.8)],
            ),
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: color.withOpacity(0.3),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                color: Colors.white,
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showLogoutDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Выход из аккаунта',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        content: Text(
          'Вы уверены, что хотите выйти из аккаунта?',
          style: GoogleFonts.inter(
            fontSize: 14,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'Отмена',
              style: GoogleFonts.inter(
                color: ThemeHelper.getMutedForeground(context),
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.of(context).pop();
              try {
                await FirebaseAuth.instance.signOut();
                if (mounted) {
                  Navigator.of(context).pushReplacementNamed('/login');
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Ошибка при выходе: ${e.toString()}'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: ThemeHelper.getDestructive(context),
              foregroundColor: ThemeHelper.getDestructive(context),
            ),
            child: Text(
              'Выйти',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _onNavTap(int index) {
    setState(() {
      _selectedIndex = index;
    });
    
    switch (index) {
      case 0: // Главная
        Navigator.of(context).pushReplacementNamed('/dashboard');
        break;
      case 1: // Группы
        Navigator.of(context).pushReplacementNamed('/groups');
        break;
      case 2: // Отчеты
        Navigator.of(context).pushReplacementNamed('/reports');
        break;
      case 3: // Профиль
        // Already on profile
        break;
    }
  }

  void _showNotificationsSettings() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Настройки уведомлений',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        content: StatefulBuilder(
          builder: (context, setState) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SwitchListTile(
                  title: Text(
                    'Push-уведомления',
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  subtitle: Text(
                    'Получать уведомления о посещаемости',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: ThemeHelper.getMutedForeground(context),
                    ),
                  ),
                  value: _notificationsEnabled,
                  onChanged: (value) {
                    setState(() {
                      _notificationsEnabled = value;
                    });
                    this.setState(() {});
                  },
                  activeColor: ThemeHelper.getPrimaryColor(context),
                ),
                const SizedBox(height: 16),
                SwitchListTile(
                  title: Text(
                    'Email-уведомления',
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  subtitle: Text(
                    'Получать отчеты на email',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: ThemeHelper.getMutedForeground(context),
                    ),
                  ),
                  value: false,
                  onChanged: (value) {
                    setState(() {});
                  },
                  activeColor: ThemeHelper.getPrimaryColor(context),
                ),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: ThemeHelper.getPrimaryColor(context).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.schedule,
                        color: ThemeHelper.getPrimaryColor(context),
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Напоминание о посещаемости',
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: ThemeHelper.getForegroundColor(context),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Ежедневно в 8:35',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                color: ThemeHelper.getMutedForeground(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.notifications_active,
                        color: ThemeHelper.getPrimaryColor(context),
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'Закрыть',
              style: GoogleFonts.inter(
                color: ThemeHelper.getMutedForeground(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showSecuritySettings() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Безопасность',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Email: ${_user?.email ?? ''}',
              style: GoogleFonts.inter(
                fontSize: 14,
                color: ThemeHelper.getMutedForeground(context),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Последний вход: $_lastLogin',
              style: GoogleFonts.inter(
                fontSize: 14,
                color: ThemeHelper.getMutedForeground(context),
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                _showPasswordResetDialog();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: ThemeHelper.getPrimaryColor(context),
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 48),
              ),
              child: Text(
                'Сменить пароль',
                style: GoogleFonts.inter(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'Закрыть',
              style: GoogleFonts.inter(
                color: ThemeHelper.getMutedForeground(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showPasswordResetDialog() {
    final emailController = TextEditingController(text: _user?.email ?? '');
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Сброс пароля',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Введите email для отправки ссылки сброса пароля:',
              style: GoogleFonts.inter(
                fontSize: 14,
                color: ThemeHelper.getMutedForeground(context),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: emailController,
              decoration: InputDecoration(
                labelText: 'Email',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'Отмена',
              style: GoogleFonts.inter(
                color: ThemeHelper.getMutedForeground(context),
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              try {
                await FirebaseAuth.instance.sendPasswordResetEmail(
                  email: emailController.text,
                );
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Ссылка для сброса пароля отправлена на email'),
                    backgroundColor: ThemeHelper.getSuccess(context),
                  ),
                );
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Ошибка: ${e.toString()}'),
                    backgroundColor: Colors.red,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: ThemeHelper.getPrimaryColor(context),
              foregroundColor: Colors.white,
            ),
            child: Text(
              'Отправить',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showHelpDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Помощь',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHelpItem(
                'Как добавить группу?',
                'Перейдите на вкладку "Группы" и нажмите кнопку "+" в правом нижнем углу.',
              ),
              _buildHelpItem(
                'Как отметить посещаемость?',
                'Выберите группу на вкладке "Группы", затем нажмите "Отметить посещаемость".',
              ),
              _buildHelpItem(
                'Как экспортировать отчет?',
                'На вкладке "Отчеты" выберите период и нажмите "Экспорт в Excel".',
              ),
              _buildHelpItem(
                'Как изменить данные студента?',
                'В группе нажмите на студента и выберите "Редактировать".',
              ),
              const SizedBox(height: 16),
              Text(
                'Поддержка:',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: ThemeHelper.getForegroundColor(context),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Email: support@visiting.app\nТелефон: +7 (999) 123-45-67',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: ThemeHelper.getMutedForeground(context),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'Закрыть',
              style: GoogleFonts.inter(
                color: ThemeHelper.getMutedForeground(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHelpItem(String question, String answer) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            question,
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: ThemeHelper.getForegroundColor(context),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            answer,
            style: GoogleFonts.inter(
              fontSize: 13,
              color: ThemeHelper.getMutedForeground(context),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _launchURL(String url) async {
    try {
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        throw Exception('Не удалось открыть ссылку: $url');
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Ошибка: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _showComingSoonDialog(String feature) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Скоро',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        content: Text(
          'Функция "$feature" будет доступна в следующих версиях приложения.',
          style: GoogleFonts.inter(
            fontSize: 14,
            color: ThemeHelper.getMutedForeground(context),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'Ок',
              style: GoogleFonts.inter(
                color: ThemeHelper.getPrimaryColor(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _loadProfileImage() async {
    if (_user == null) return;
    
    try {
      final storageRef = FirebaseStorage.instance
          .ref()
          .child('profile_images/${_user.uid}.jpg');
      
      final downloadUrl = await storageRef.getDownloadURL();
      
      if (mounted) {
        setState(() {
          _profileImageUrl = downloadUrl;
        });
      }
    } catch (e) {
      // Фото еще не загружено, это нормально
      print('Profile image not found: $e');
    }
  }

  void _showImagePickerOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: ThemeHelper.getCardColor(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Фото профиля',
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: ThemeHelper.getForegroundColor(context),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildImagePickerOption(
                  icon: Icons.camera_alt,
                  label: 'Камера',
                  onTap: () {
                    Navigator.of(context).pop();
                    _pickImage(ImageSource.camera);
                  },
                ),
                _buildImagePickerOption(
                  icon: Icons.photo_library,
                  label: 'Галерея',
                  onTap: () {
                    Navigator.of(context).pop();
                    _pickImage(ImageSource.gallery);
                  },
                ),
                if (_profileImageUrl != null)
                  _buildImagePickerOption(
                    icon: Icons.delete,
                    label: 'Удалить',
                    color: ThemeHelper.getDestructive(context),
                    onTap: () {
                      Navigator.of(context).pop();
                      _deleteProfileImage();
                    },
                  ),
              ],
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildImagePickerOption({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Color? color,
  }) {
    final optionColor = color ?? ThemeHelper.getPrimaryColor(context);
    
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [optionColor, optionColor.withOpacity(0.7)],
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: optionColor.withOpacity(0.3),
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
          const SizedBox(height: 8),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: ThemeHelper.getForegroundColor(context),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    if (_user == null) return;
    
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 85,
      );
      
      if (image != null) {
        await _uploadProfileImage(image);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Ошибка при выборе фото: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _uploadProfileImage(XFile image) async {
    if (_user == null) return;
    
    setState(() {
      _isUploading = true;
    });
    
    try {
      final storageRef = FirebaseStorage.instance
          .ref()
          .child('profile_images/${_user.uid}.jpg');
      
      final uploadTask = storageRef.putFile(File(image.path));
      
      uploadTask.snapshotEvents.listen((event) {
        // Можно добавить прогресс-бар здесь
      });
      
      await uploadTask;
      final downloadUrl = await storageRef.getDownloadURL();
      
      if (mounted) {
        setState(() {
          _profileImageUrl = downloadUrl;
          _isUploading = false;
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Фото профиля обновлено'),
            backgroundColor: ThemeHelper.getSuccess(context),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isUploading = false;
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Ошибка при загрузке фото: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _deleteProfileImage() async {
    if (_user == null) return;
    
    try {
      final storageRef = FirebaseStorage.instance
          .ref()
          .child('profile_images/${_user.uid}.jpg');
      
      await storageRef.delete();
      
      if (mounted) {
        setState(() {
          _profileImageUrl = null;
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Фото профиля удалено'),
            backgroundColor: ThemeHelper.getSuccess(context),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Ошибка при удалении фото: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _showThemeSelector() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Выберите тему',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildThemeOption(
              icon: Icons.light_mode,
              title: 'Светлая',
              subtitle: 'Яркая тема для дневного использования',
              themeMode: ThemeMode.light,
            ),
            _buildThemeOption(
              icon: Icons.dark_mode,
              title: 'Темная',
              subtitle: 'Темная тема для комфортного использования вечером',
              themeMode: ThemeMode.dark,
            ),
            _buildThemeOption(
              icon: Icons.brightness_auto,
              title: 'Системная',
              subtitle: 'Использовать системные настройки',
              themeMode: ThemeMode.system,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'Отмена',
              style: GoogleFonts.inter(
                color: ThemeHelper.getMutedForeground(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildThemeOption({
    required IconData icon,
    required String title,
    required String subtitle,
    required ThemeMode themeMode,
  }) {
    final currentTheme = ThemeService.getThemeMode();
    final isSelected = currentTheme == themeMode;
    
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () async {
          await ThemeService.setThemeMode(themeMode);
          Navigator.of(context).pop();
          setState(() {});
        },
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isSelected 
                        ? [ThemeHelper.getPrimaryColor(context), ThemeHelper.getPrimaryColor(context).withOpacity(0.7)]
                        : [Colors.grey.shade400, Colors.grey.shade300],
                  ),
                  borderRadius: BorderRadius.circular(16),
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
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                      ),
                    ),
                  ],
                ),
              ),
              if (isSelected)
                Icon(
                  Icons.check_circle,
                  color: ThemeHelper.getPrimaryColor(context),
                  size: 24,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
