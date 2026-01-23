import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import '../utils/theme_helper.dart';
import '../constants/app_colors.dart';
import '../models/group.dart';
import '../models/student.dart';
import '../services/group_service.dart';
import '../widgets/bottom_navigation.dart';

class GroupDetailsScreen extends StatefulWidget {
  final Group group;

  const GroupDetailsScreen({super.key, required this.group});

  @override
  State<GroupDetailsScreen> createState() => _GroupDetailsScreenState();
}

class _GroupDetailsScreenState extends State<GroupDetailsScreen> {
  final GroupService _groupService = GroupService();
  int _selectedIndex = 1;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ThemeHelper.getBackground(context),
      body: SafeArea(
        child: Column(
          children: [
            // Основной контент
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeader(),
                    const SizedBox(height: 24),
                    _buildGroupInfo(),
                    const SizedBox(height: 24),
                    _buildStudentsSection(),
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

  Widget _buildHeader() {
    return Row(
      children: [
        GestureDetector(
          onTap: () => Navigator.of(context).pop(),
          child: Container(
            width: 24,
            height: 24,
            child: Icon(
              Icons.chevron_left,
              color: ThemeHelper.getMutedForeground(context),
              size: 24,
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Text(
            widget.group.name,
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: ThemeHelper.getForegroundColor(context),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGroupInfo() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: ThemeHelper.getCardColor(context),
        border: Border.all(color: ThemeHelper.getBorderColor(context)),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Информация о группе',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: ThemeHelper.getForegroundColor(context),
            ),
          ),
          const SizedBox(height: 16),
          _buildInfoRow('Отделение', widget.group.department),
          const SizedBox(height: 12),
          _buildInfoRow('Описание', widget.group.description),
          const SizedBox(height: 12),
          _buildInfoRow('Студентов', '${widget.group.studentCount}'),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 100,
          child: Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: ThemeHelper.getMutedForeground(context),
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: GoogleFonts.inter(
              fontSize: 14,
              color: ThemeHelper.getForegroundColor(context),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStudentsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Студенты группы',
          style: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: ThemeHelper.getForegroundColor(context),
          ),
        ),
        const SizedBox(height: 16),
        StreamBuilder<List<Student>>(
          stream: _groupService.getGroupStudents(widget.group.id),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(),
              );
            }

            if (snapshot.hasError) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  color: ThemeHelper.getCardColor(context),
                  border: Border.all(color: ThemeHelper.getBorderColor(context)),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.error_outline,
                      size: 48,
                      color: ThemeHelper.getDestructive(context),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Ошибка загрузки студентов',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: ThemeHelper.getMutedForeground(context),
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              );
            }

            final students = snapshot.data ?? [];

            if (students.isEmpty) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  color: ThemeHelper.getCardColor(context),
                  border: Border.all(color: ThemeHelper.getBorderColor(context)),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.people_outline,
                      size: 48,
                      color: ThemeHelper.getMutedForeground(context),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'В этой группе пока нет студентов',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: ThemeHelper.getMutedForeground(context),
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              );
            }

            return Column(
              children: students.map((student) => _buildStudentItem(student)).toList(),
            );
          },
        ),
      ],
    );
  }

  Widget _buildStudentItem(Student student) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ThemeHelper.getCardColor(context),
        border: Border.all(color: ThemeHelper.getBorderColor(context)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          // Фото студента
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: ThemeHelper.getInputColor(context),
            ),
            child: student.photoUrl != null && student.photoUrl!.isNotEmpty
                ? ClipOval(
                    child: Image.network(
                      student.photoUrl!,
                      width: 40,
                      height: 40,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Icon(
                          Icons.person,
                          color: ThemeHelper.getMutedForeground(context),
                          size: 20,
                        );
                      },
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return Center(
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(ThemeHelper.getPrimaryColor(context)),
                          ),
                        );
                      },
                    ),
                  )
                : Icon(
                    Icons.person,
                    color: ThemeHelper.getMutedForeground(context),
                    size: 20,
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  student.name,
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: ThemeHelper.getForegroundColor(context),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Добавлен: ${_formatDate(student.createdAt)}',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: ThemeHelper.getMutedForeground(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
  }

  void _onNavTap(int index) {
    setState(() {
      _selectedIndex = index;
    });
    
    // TODO: Navigate to respective screens
    switch (index) {
      case 0: // Главная
        Navigator.of(context).pushReplacementNamed('/home');
        break;
      case 1: // Группы
        Navigator.of(context).pushReplacementNamed('/groups');
        break;
      case 2: // Отчеты
        // TODO: Navigate to reports
        break;
      case 3: // Профиль
        // TODO: Navigate to profile
        break;
    }
  }
}
