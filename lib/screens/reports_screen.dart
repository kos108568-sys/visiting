import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:excel/excel.dart' as excel;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:io';
import '../constants/app_colors.dart';
import '../services/group_service.dart';
import '../services/daily_attendance_service.dart';
import '../models/group.dart';
import '../models/student.dart';
import '../models/daily_attendance.dart';
import '../widgets/bottom_navigation.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> with WidgetsBindingObserver {
  final GroupService _groupService = GroupService();
  final DailyAttendanceService _attendanceService = DailyAttendanceService();
  int _selectedIndex = 2;
  
  List<Group> _groups = [];
  Group? _selectedGroup;
  List<Map<String, dynamic>> _reportData = [];
  bool _isLoading = false;
  
  String _selectedPeriod = 'week'; // week, month, custom
  DateTime? _customStartDate;
  DateTime? _customEndDate;
  
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadGroups();
  }
  
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
  
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadGroups();
    }
  }

  Future<void> _loadGroups() async {
    _groupService.getCuratorGroups().listen((groups) {
      setState(() {
        _groups = groups;
        if (groups.isNotEmpty && _selectedGroup == null) {
          _selectedGroup = groups.first;
        }
      });
      if (_selectedGroup != null) {
        _generateReport();
      }
    });
  }

  Future<void> _generateReport() async {
    if (_selectedGroup == null) return;
    
    setState(() {
      _isLoading = true;
      _reportData = [];
    });
    
    try {
      DateTime startDate;
      DateTime endDate;
      final now = DateTime.now();
      
      switch (_selectedPeriod) {
        case 'week':
          startDate = DateTime(now.year, now.month, now.day - 6);
          endDate = now;
          break;
        case 'month':
          startDate = DateTime(now.year, now.month, now.day - 29);
          endDate = now;
          break;
        case 'custom':
          if (_customStartDate != null && _customEndDate != null) {
            startDate = _customStartDate!;
            endDate = _customEndDate!;
          } else {
            startDate = DateTime(now.year, now.month, now.day - 6);
            endDate = now;
          }
          break;
        default:
          startDate = DateTime(now.year, now.month, now.day - 6);
          endDate = now;
      }
      
      // Получаем всех студентов группы
      final students = await _groupService.getGroupStudents(_selectedGroup!.id).first;
      
      // Получаем все данные за период одним запросом
      final attendances = await _attendanceService.getAttendanceForDateRange(
        _selectedGroup!.id, 
        startDate, 
        endDate
      );
      
      // Создаем мапу для быстрого доступа
      final attendanceByDate = <String, DailyAttendance>{};
      for (var attendance in attendances) {
        attendanceByDate[attendance.date] = attendance;
      }
      
      final reportData = <Map<String, dynamic>>[];
      
      for (var student in students) {
        int totalAbsent = 0;
        int absentWithoutReason = 0;
        int absentWithReason = 0;
        int presentDays = 0;
        
        // Проверяем каждый день в периоде
        for (int i = 0; i <= endDate.difference(startDate).inDays; i++) {
          final date = DateTime(startDate.year, startDate.month, startDate.day + i);
          final dateString = '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
          
          final dailyAttendance = attendanceByDate[dateString];
          if (dailyAttendance != null) {
            final studentStatus = dailyAttendance.studentStatuses[student.id];
            if (studentStatus != null) {
              switch (studentStatus) {
                case 0: // Присутствует
                  presentDays++;
                  break;
                case 1: // Отсутствует без уважительной причины
                  totalAbsent++;
                  absentWithoutReason++;
                  break;
                case 2: // Отсутствует по уважительной причине
                  totalAbsent++;
                  absentWithReason++;
                  break;
              }
            }
          }
        }
        
        reportData.add({
          'student': student,
          'totalAbsent': totalAbsent,
          'absentWithoutReason': absentWithoutReason,
          'absentWithReason': absentWithReason,
          'presentDays': presentDays,
          'totalDays': endDate.difference(startDate).inDays + 1,
        });
      }
      
      // Сортируем по количеству пропусков без уважительной причины
      reportData.sort((a, b) => b['absentWithoutReason'].compareTo(a['absentWithoutReason']));
      
      setState(() {
        _reportData = reportData;
        _isLoading = false;
      });
      
    } catch (e) {
      print('Error generating report: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.background,
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Отчеты',
                      style: GoogleFonts.inter(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.foreground,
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
                    _buildGroupSelector(),
                    const SizedBox(height: 20),
                    _buildPeriodSelector(),
                    const SizedBox(height: 20),
                    if (_selectedPeriod == 'custom') _buildCustomDateSelector(),
                    if (_selectedPeriod == 'custom') const SizedBox(height: 20),
                    _buildGenerateButton(),
                    const SizedBox(height: 20),
                    _buildReport(),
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

  Widget _buildGroupSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Группа',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.foreground,
          ),
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppColors.primary.withOpacity(0.05),
                AppColors.primary.withOpacity(0.02),
              ],
            ),
            border: Border.all(color: AppColors.border.withOpacity(0.5)),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: AppColors.card.withOpacity(0.3),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _selectedGroup?.id,
              isExpanded: true,
              items: _groups.map((group) {
                return DropdownMenuItem<String>(
                  value: group.id,
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [AppColors.primary, AppColors.primary.withOpacity(0.7)],
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.groups,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              group.name,
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppColors.foreground,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              group.description,
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                color: AppColors.mutedForeground,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
              onChanged: (String? newGroupId) {
                setState(() {
                  _selectedGroup = _groups.firstWhere((group) => group.id == newGroupId);
                });
                if (newGroupId != null) {
                  _generateReport();
                }
              },
              dropdownColor: AppColors.card,
              borderRadius: BorderRadius.circular(16),
              underline: Container(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPeriodSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Период',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: AppColors.foreground,
          ),
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppColors.secondary.withOpacity(0.05),
                AppColors.secondary.withOpacity(0.02),
              ],
            ),
            border: Border.all(color: AppColors.border.withOpacity(0.5)),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: AppColors.card.withOpacity(0.3),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _selectedPeriod,
              isExpanded: true,
              items: const [
                DropdownMenuItem(
                  value: 'week',
                  child: Row(
                    children: [
                      Icon(Icons.date_range, color: AppColors.secondary, size: 20),
                      SizedBox(width: 12),
                      Expanded(child: Text('Последние 7 дней')),
                    ],
                  ),
                ),
                DropdownMenuItem(
                  value: 'month',
                  child: Row(
                    children: [
                      Icon(Icons.calendar_month, color: AppColors.secondary, size: 20),
                      SizedBox(width: 12),
                      Expanded(child: Text('Последние 30 дней')),
                    ],
                  ),
                ),
                DropdownMenuItem(
                  value: 'custom',
                  child: Row(
                    children: [
                      Icon(Icons.event, color: AppColors.secondary, size: 20),
                      SizedBox(width: 12),
                      Expanded(child: Text('Выбрать период')),
                    ],
                  ),
                ),
              ],
              onChanged: (String? newPeriod) {
                setState(() {
                  _selectedPeriod = newPeriod ?? 'week';
                });
                _generateReport();
              },
              dropdownColor: AppColors.card,
              borderRadius: BorderRadius.circular(16),
              underline: Container(),
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: AppColors.foreground,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCustomDateSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _buildModernDateField(
                label: 'Начальная дата',
                date: _customStartDate,
                onTap: () => _selectDate(true),
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _buildModernDateField(
                label: 'Конечная дата',
                date: _customEndDate,
                onTap: () => _selectDate(false),
                color: AppColors.secondary,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildModernDateField({
    required String label,
    required DateTime? date,
    required VoidCallback onTap,
    required Color color,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.mutedForeground,
          ),
        ),
        const SizedBox(height: 8),
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    color.withOpacity(0.05),
                    color.withOpacity(0.02),
                  ],
                ),
                border: Border.all(color: color.withOpacity(0.3)),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: color.withOpacity(0.2),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [color, color.withOpacity(0.7)],
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.calendar_today,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          date != null 
                              ? '${date.day}.${date.month}.${date.year}'
                              : 'Выберите дату',
                          style: GoogleFonts.inter(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: date != null ? AppColors.foreground : AppColors.mutedForeground,
                          ),
                        ),
                        if (date != null)
                          Text(
                            '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}',
                            style: GoogleFonts.inter(
                              fontSize: 12,
                              color: AppColors.mutedForeground,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right,
                    color: AppColors.mutedForeground,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _selectDate(bool isStartDate) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    
    if (picked != null) {
      setState(() {
        if (isStartDate) {
          _customStartDate = picked;
        } else {
          _customEndDate = picked;
        }
      });
      if (_customStartDate != null && _customEndDate != null) {
        _generateReport();
      }
    }
  }

  Widget _buildGenerateButton() {
    return Container(
      width: double.infinity,
      height: 56,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.primary, AppColors.primary.withOpacity(0.8)],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.3),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _isLoading ? null : _generateReport,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_isLoading)
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                else ...[
                  Icon(
                    Icons.assessment,
                    color: Colors.white,
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Сформировать отчет',
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildReport() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }
    
    if (_reportData.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: AppColors.card,
          border: Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(AppColors.radiusMd),
        ),
        child: Column(
          children: [
            Icon(
              Icons.assessment_outlined,
              size: 48,
              color: AppColors.mutedForeground,
            ),
            const SizedBox(height: 12),
            Text(
              'Нет данных для отчета',
              style: GoogleFonts.inter(
                fontSize: 14,
                color: AppColors.mutedForeground,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                AppColors.primary.withOpacity(0.1),
                AppColors.primary.withOpacity(0.05),
              ],
            ),
            border: Border.all(color: AppColors.border.withOpacity(0.5)),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppColors.primary, AppColors.primary.withOpacity(0.7)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primary.withOpacity(0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.assessment,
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
                      'Результаты отчета',
                      style: GoogleFonts.inter(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.foreground,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Найдено студентов: ${_reportData.length}',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: AppColors.mutedForeground,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              // Кнопка экспорта в Excel
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppColors.success, AppColors.success.withOpacity(0.7)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.success.withOpacity(0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: _exportToExcel,
                    child: Icon(
                      Icons.file_download,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        ..._reportData.map((data) => _buildStudentReportItem(data)).toList(),
      ],
    );
  }

  Widget _buildStudentReportItem(Map<String, dynamic> data) {
    final student = data['student'] as Student;
    final totalAbsent = data['totalAbsent'] as int;
    final absentWithoutReason = data['absentWithoutReason'] as int;
    final absentWithReason = data['absentWithReason'] as int;
    final presentDays = data['presentDays'] as int;
    final totalDays = data['totalDays'] as int;
    
    final isProblematic = absentWithoutReason >= 3;
    
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        gradient: isProblematic 
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColors.destructive.withOpacity(0.05),
                  AppColors.destructive.withOpacity(0.02),
                ],
              )
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColors.card,
                  AppColors.card.withOpacity(0.8),
                ],
              ),
        border: Border.all(
          color: isProblematic 
              ? AppColors.destructive.withOpacity(0.3)
              : AppColors.border.withOpacity(0.5),
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: isProblematic 
                ? AppColors.destructive.withOpacity(0.2)
                : AppColors.card.withOpacity(0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            // TODO: Navigate to student details
          },
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        gradient: isProblematic
                            ? LinearGradient(colors: [AppColors.destructive, AppColors.destructive.withOpacity(0.7)])
                            : LinearGradient(colors: [AppColors.primary, AppColors.primary.withOpacity(0.7)]),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: isProblematic 
                                ? AppColors.destructive.withOpacity(0.3)
                                : AppColors.primary.withOpacity(0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.person,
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
                            student.name,
                            style: GoogleFonts.inter(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppColors.foreground,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              if (isProblematic)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [AppColors.destructive, AppColors.destructive.withOpacity(0.8)],
                                    ),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    'Проблемный',
                                    style: GoogleFonts.inter(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              const Spacer(),
                              Text(
                                'Посещаемость: ${((presentDays / totalDays) * 100).toStringAsFixed(1)}%',
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  color: AppColors.mutedForeground,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.input.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _buildModernStatItem(
                              label: 'Всего пропусков',
                              value: totalAbsent.toString(),
                              color: AppColors.destructive,
                              icon: Icons.warning,
                            ),
                          ),
                          Expanded(
                            child: _buildModernStatItem(
                              label: 'Без причины',
                              value: absentWithoutReason.toString(),
                              color: AppColors.destructive,
                              icon: Icons.block,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _buildModernStatItem(
                              label: 'По причине',
                              value: absentWithReason.toString(),
                              color: AppColors.mutedForeground,
                              icon: Icons.check_circle,
                            ),
                          ),
                          Expanded(
                            child: _buildModernStatItem(
                              label: 'Присутствовал',
                              value: presentDays.toString(),
                              color: AppColors.success,
                              icon: Icons.check_circle,
                            ),
                          ),
                        ],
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

  Widget _buildModernStatItem({
    required String label,
    required String value,
    required Color color,
    required IconData icon,
  }) {
    return Column(
      children: [
        Icon(
          icon,
          color: color,
          size: 20,
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: GoogleFonts.inter(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
        Text(
          label,
          style: GoogleFonts.inter(
            fontSize: 10,
            color: AppColors.mutedForeground,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  void _onNavTap(int index) {
    setState(() {
      _selectedIndex = index;
    });
    
    switch (index) {
      case 0: // Главная
        Navigator.of(context).pushReplacementNamed('/home');
        break;
      case 1: // Группы
        Navigator.of(context).pushReplacementNamed('/groups');
        break;
      case 2: // Отчеты
        // Already on reports
        break;
      case 3: // Профиль
        // TODO: Navigate to profile
        break;
    }
  }

  Future<void> _exportToExcel() async {
    if (_reportData.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(Icons.warning, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Text('Нет данных для экспорта'),
            ],
          ),
          backgroundColor: Colors.orange,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
      return;
    }

    try {
      // Запрашиваем разрешения для Android 11+
      if (Platform.isAndroid) {
        // Для Android 11+ используем Manage External Storage
        var status = await Permission.manageExternalStorage.request();
        if (!status.isGranted) {
          // Если не получили manage_external_storage, пробуем storage
          status = await Permission.storage.request();
        }
        
        if (!status.isGranted) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  Icon(Icons.error, color: Colors.white, size: 20),
                  const SizedBox(width: 8),
                  Text('Необходимо разрешение на доступ к хранилищу'),
                ],
              ),
              backgroundColor: Colors.red,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          );
          return;
        }
      }

      // Показываем индикатор загрузки
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          backgroundColor: AppColors.card,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: AppColors.primary),
              const SizedBox(height: 16),
              Text(
                'Создание Excel файла...',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: AppColors.foreground,
                ),
              ),
            ],
          ),
        ),
      );

      // Создаем Excel файл
      final excelFile = excel.Excel.createExcel();
      final sheet = excelFile['Отчет по посещаемости'];

      // Заголовки
      final headers = ['ФИО студента', 'Всего пропущено дней'];
      final headerStyle = excel.CellStyle(bold: true);

      for (int i = 0; i < headers.length; i++) {
        final cell = sheet.cell(excel.CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0));
        cell.value = excel.TextCellValue(headers[i]);
        cell.cellStyle = headerStyle;
      }

      // Данные студентов
      for (int i = 0; i < _reportData.length; i++) {
        final data = _reportData[i];
        final student = data['student'] as Student;
        final totalAbsent = data['totalAbsent'] as int;

        // ФИО студента
        final nameCell = sheet.cell(excel.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: i + 1));
        nameCell.value = excel.TextCellValue(student.name);

        // Количество пропущенных дней
        final absentCell = sheet.cell(excel.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: i + 1));
        absentCell.value = excel.IntCellValue(totalAbsent);
      }

      // Получаем директорию для сохранения
      Directory? directory;
      
      if (Platform.isAndroid) {
        // Пробуем получить доступ к Downloads
        try {
          directory = await getExternalStorageDirectory();
          if (directory != null) {
            // Для Android 10+ используем Downloads
            final downloadsPath = Directory('/storage/emulated/0/Download');
            if (await downloadsPath.exists()) {
              directory = downloadsPath;
            } else {
              // Создаем Downloads папку
              final newDownloadsPath = Directory('${directory.path}/Download');
              if (!await newDownloadsPath.exists()) {
                await newDownloadsPath.create(recursive: true);
              }
              directory = newDownloadsPath;
            }
          }
        } catch (e) {
          print('Error getting external storage: $e');
          // Пробуем использовать внутреннюю память
          directory = await getApplicationDocumentsDirectory();
        }
      } else {
        directory = await getApplicationDocumentsDirectory();
      }
      
      if (directory == null) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(Icons.error, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Text('Не удалось получить доступ к хранилищу'),
              ],
            ),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
        return;
      }

      // Формируем имя файла
      final periodText = _getPeriodText();
      final fileName = 'Отчет_посещаемости_${_selectedGroup?.name}_$periodText.xlsx';
      final filePath = '${directory.path}/$fileName';

      // Сохраняем файл
      final file = File(filePath);
      await file.writeAsBytes(excelFile.save()!);

      Navigator.of(context).pop();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(Icons.check_circle, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Text('Отчет сохранен: $fileName'),
            ],
          ),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          duration: const Duration(seconds: 4),
        ),
      );

    } catch (e) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(Icons.error, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Text('Ошибка при создании отчета: ${e.toString()}'),
            ],
          ),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    }
  }

  String _getPeriodText() {
    switch (_selectedPeriod) {
      case 'week':
        final now = DateTime.now();
        final weekStart = now.subtract(Duration(days: now.weekday - 1));
        final weekEnd = weekStart.add(const Duration(days: 6));
        return '${weekStart.day}.${weekStart.month}-${weekEnd.day}.${weekEnd.month}';
      case 'month':
        final now = DateTime.now();
        return '${now.month}.${now.year}';
      case 'custom':
        if (_customStartDate != null && _customEndDate != null) {
          return '${_customStartDate!.day}.${_customStartDate!.month}-${_customEndDate!.day}.${_customEndDate!.month}';
        }
        return '';
      default:
        return '';
    }
  }
}
