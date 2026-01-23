import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../utils/theme_helper.dart';
import '../constants/app_colors.dart';
import '../services/group_service.dart';
import '../services/daily_attendance_service.dart';
import '../models/group.dart';
import '../models/student.dart';
import '../models/daily_attendance.dart';
import '../models/attendance.dart';
import '../widgets/bottom_navigation.dart';

class AttendanceRecord {
  final String studentId;
  final AttendanceStatus status;
  final DateTime date;
  final String? absenceReason;

  AttendanceRecord({
    required this.studentId,
    required this.status,
    required this.date,
    this.absenceReason,
  });
}

class AttendanceScreen extends StatefulWidget {
  final Group group;
  final DateTime? initialDate;

  const AttendanceScreen({
    super.key, 
    required this.group,
    this.initialDate,
  });

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  final GroupService _groupService = GroupService();
  final DailyAttendanceService _attendanceService = DailyAttendanceService();
  int _selectedIndex = 2; // Отчеты
  List<Student> _students = [];
  Map<String, AttendanceStatus> _attendanceStatus = {};
  Map<String, String?> _absenceReasons = {}; // Добавляем хранение причин отсутствия
  bool _isLoading = true;
  DateTime _selectedDate = DateTime(2026, 1, 22); // Начальная дата без времени

  @override
  void initState() {
    super.initState();
    // Используем переданную дату или сегодняшнюю
    if (widget.initialDate != null) {
      _selectedDate = DateTime(widget.initialDate!.year, widget.initialDate!.month, widget.initialDate!.day);
    } else {
      _selectedDate = DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day);
    }
    print('Initial _selectedDate in initState: $_selectedDate');
    print('widget.initialDate: ${widget.initialDate}');
    // НЕ перезаписываем _selectedDate - оставляем начальное значение
    _loadStudents();
    // Загружаем посещаемость после загрузки студентов
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadExistingAttendance();
    });
  }

  Future<void> _loadStudents() async {
    final students = await _groupService.getGroupStudents(widget.group.id).first;
    setState(() {
      _students = students;
      _isLoading = false;
      // Инициализируем статусы по умолчанию
      for (var student in students) {
        _attendanceStatus[student.id] = AttendanceStatus.present;
      }
    });
  }

  Future<void> _loadExistingAttendance() async {
    try {
      print('Loading existing attendance for _selectedDate: $_selectedDate');
      final dailyAttendance = await _attendanceService.getAttendanceForGroup(widget.group.id, _selectedDate);
      if (dailyAttendance != null) {
        print('Found existing attendance: ${dailyAttendance.studentStatuses}');
        print('Found absence reasons: ${dailyAttendance.absenceReasons}');
        setState(() {
          // Конвертируем Map<String, int> в Map<String, AttendanceStatus>
          _attendanceStatus = dailyAttendance.studentStatuses.map(
            (key, value) => MapEntry(key, _parseStatus(value)),
          );
          // Загружаем причины отсутствия
          _absenceReasons = Map<String, String?>.from(dailyAttendance.absenceReasons);
        });
      } else {
        print('No existing attendance found for date: $_selectedDate');
      }
    } catch (e) {
      print('Error loading existing attendance: $e');
    }
  }

  AttendanceStatus _parseStatus(int statusValue) {
    switch (statusValue) {
      case 0:
        return AttendanceStatus.present;
      case 1:
        return AttendanceStatus.absent;
      case 2:
        return AttendanceStatus.validReason;
      default:
        return AttendanceStatus.present;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ThemeHelper.getBackground(context),
      body: SafeArea(
        child: Column(
          children: [
            // Основной контент
            Expanded(
              child: Column(
                children: [
                  _buildHeader(),
                  _buildToolbar(),
                  Expanded(
                    child: _isLoading ? _buildLoadingState() : _buildStudentList(),
                  ),
                  _buildFooter(),
                ],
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
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.gradientStart.withOpacity(0.1),
            AppColors.gradientEnd.withOpacity(0.05),
          ],
        ),
        border: Border.all(color: ThemeHelper.getBorderColor(context).withOpacity(0.5)),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.shadowColor,
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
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
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => Navigator.of(context).pop(),
                child: Icon(
                  Icons.chevron_left,
                  color: Colors.white,
                  size: 24,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.group.name,
                  style: GoogleFonts.inter(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: ThemeHelper.getForegroundColor(context),
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [ThemeHelper.getPrimaryColor(context), ThemeHelper.getPrimaryColor(context)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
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
                  child: Text(
                    _formatDate(_selectedDate),
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 48,
            height: 48,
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
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: _showDatePicker,
                child: Icon(
                  Icons.calendar_today,
                  color: Colors.white,
                  size: 24,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildToolbar() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),
      padding: const EdgeInsets.all(20),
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
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: ThemeHelper.getCardColor(context).withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [ThemeHelper.getPrimaryColor(context), ThemeHelper.getPrimaryColor(context)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: ThemeHelper.getPrimaryColor(context).withOpacity(0.3),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.people,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Список студентов',
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: ThemeHelper.getForegroundColor(context),
                        ),
                      ),
                      Text(
                        '${_students.length} студентов',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: ThemeHelper.getMutedForeground(context),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [ThemeHelper.getPrimaryColor(context), ThemeHelper.getPrimaryColor(context)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: ThemeHelper.getPrimaryColor(context).withOpacity(0.3),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: _markAllPresent,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.check_circle,
                      color: Colors.white,
                      size: 16,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Отметить всех',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: CircularProgressIndicator(
        color: ThemeHelper.getPrimaryColor(context),
      ),
    );
  }

  Widget _buildStudentList() {
    if (_students.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.people_outline,
              size: 48,
              color: ThemeHelper.getMutedForeground(context),
            ),
            const SizedBox(height: 12),
            Text(
              'В этой группе нет студентов',
              style: GoogleFonts.inter(
                fontSize: 14,
                color: ThemeHelper.getMutedForeground(context),
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: EdgeInsets.zero,
      itemCount: _students.length,
      itemBuilder: (context, index) {
        final student = _students[index];
        final status = _attendanceStatus[student.id] ?? AttendanceStatus.present;
        
        return _buildStudentRow(student, status);
      },
    );
  }

  Widget _buildStudentRow(Student student, AttendanceStatus status) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            ThemeHelper.getCardColor(context),
            ThemeHelper.getCardColor(context).withOpacity(0.8),
          ],
        ),
        border: Border.all(color: ThemeHelper.getBorderColor(context).withOpacity(0.5)),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: ThemeHelper.getCardColor(context).withOpacity(0.2),
            blurRadius: 6,
            offset: const Offset(0, 2),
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
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: _getStatusGradient(status),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: _getStatusColor(status).withOpacity(0.3),
                        blurRadius: 6,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: student.photoUrl != null && student.photoUrl!.isNotEmpty
                      ? ClipOval(
                          child: Image.network(
                            student.photoUrl!,
                            width: 48,
                            height: 48,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return Icon(
                                Icons.person,
                                color: Colors.white,
                                size: 24,
                              );
                            },
                            loadingBuilder: (context, child, loadingProgress) {
                              if (loadingProgress == null) return child;
                              return Center(
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                ),
                              );
                            },
                          ),
                        )
                      : Icon(
                          Icons.person,
                          color: Colors.white,
                          size: 24,
                        ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        student.name,
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: ThemeHelper.getForegroundColor(context),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: _getStatusColor(status).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _getStatusText(status),
                          style: GoogleFonts.inter(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _getStatusColor(status),
                          ),
                        ),
                      ),
                      // Отображение причины отсутствия
                      if (status == AttendanceStatus.absent && _absenceReasons[student.id] != null)
                        Container(
                          margin: const EdgeInsets.only(top: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [ThemeHelper.getDestructive(context).withOpacity(0.1), ThemeHelper.getDestructive(context).withOpacity(0.05)],
                            ),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: ThemeHelper.getDestructive(context).withOpacity(0.2)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.info_outline,
                                size: 10,
                                color: ThemeHelper.getDestructive(context),
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  _absenceReasons[student.id]!,
                                  style: GoogleFonts.inter(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: ThemeHelper.getDestructive(context),
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                _buildModernAttendanceControls(student.id, status),
              ],
            ),
          ),
        ),
      ),
    );
  }

  LinearGradient _getStatusGradient(AttendanceStatus status) {
    switch (status) {
      case AttendanceStatus.present:
        return LinearGradient(
          colors: [ThemeHelper.getSuccess(context), ThemeHelper.getSuccess(context)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      case AttendanceStatus.absent:
        return LinearGradient(
          colors: [ThemeHelper.getDestructive(context), ThemeHelper.getDestructive(context)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      case AttendanceStatus.validReason:
        return LinearGradient(
          colors: [ThemeHelper.getDestructive(context), ThemeHelper.getDestructive(context)], // Используем тот же цвет что и для отсутствует
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
    }
  }

  Color _getStatusColor(AttendanceStatus status) {
    switch (status) {
      case AttendanceStatus.present:
        return ThemeHelper.getSuccess(context);
      case AttendanceStatus.absent:
        return ThemeHelper.getDestructive(context);
      case AttendanceStatus.validReason:
        return ThemeHelper.getDestructive(context); // Используем тот же цвет что и для отсутствует
    }
  }

  Widget _buildModernAttendanceControls(String studentId, AttendanceStatus currentStatus) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [ThemeHelper.getInputColor(context), ThemeHelper.getInputColor(context).withOpacity(0.8)],
        ),
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: ThemeHelper.getCardColor(context).withOpacity(0.2),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildModernControlButton(
            text: 'Н',
            isActive: currentStatus == AttendanceStatus.absent,
            color: ThemeHelper.getDestructive(context),
            onTap: () => _updateAttendance(studentId, AttendanceStatus.absent),
          ),
          const SizedBox(width: 3),
          _buildModernControlButton(
            icon: Icons.check,
            isActive: currentStatus == AttendanceStatus.present,
            color: ThemeHelper.getSuccess(context),
            onTap: () => _updateAttendance(studentId, AttendanceStatus.present),
          ),
        ],
      ),
    );
  }

  Widget _buildModernControlButton({
    String? text,
    IconData? icon,
    required bool isActive,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(7),
        onTap: onTap,
        child: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            gradient: isActive 
                ? LinearGradient(
                    colors: [color, color == ThemeHelper.getSuccess(context) ? ThemeHelper.getSuccess(context) : 
                                  color == ThemeHelper.getDestructive(context) ? ThemeHelper.getDestructive(context) : 
                                  color == ThemeHelper.getPrimaryColor(context) ? ThemeHelper.getPrimaryColor(context) : color],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : LinearGradient(
                    colors: [ThemeHelper.getInputColor(context), ThemeHelper.getInputColor(context).withOpacity(0.8)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
            borderRadius: BorderRadius.circular(7),
            boxShadow: isActive
                ? [
                    BoxShadow(
                      color: color.withOpacity(0.3),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Center(
            child: text != null
              ? Text(
                  text,
                  style: GoogleFonts.inter(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isActive ? color : ThemeHelper.getMutedForeground(context),
                  ),
                )
              : Icon(
                  icon,
                  color: isActive ? color : ThemeHelper.getMutedForeground(context),
                  size: 14,
                ),
          ),
        ),
      ),
    );
  }

  Widget _buildFooter() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: ThemeHelper.getBackground(context),
        border: Border(top: BorderSide(color: ThemeHelper.getBorderColor(context))),
      ),
      child: Center(
        child: Container(
          width: double.infinity,
          height: 52,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [ThemeHelper.getPrimaryColor(context), ThemeHelper.getPrimaryColor(context)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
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
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: _saveAttendance,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.save,
                    color: Colors.white,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Сохранить',
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _updateAttendance(String studentId, AttendanceStatus status) {
    if (status == AttendanceStatus.absent) {
      _showAbsenceReasonDialog(studentId);
    } else {
      setState(() {
        _attendanceStatus[studentId] = status;
        // Если статус не "отсутствует", очищаем причину
        _absenceReasons[studentId] = null;
      });
    }
  }

  void _showAbsenceReasonDialog(String studentId) {
    final student = _students.firstWhere((s) => s.id == studentId);
    final TextEditingController reasonController = TextEditingController();
    String selectedReason = '';
    
    final List<String> commonReasons = [
      'Болезнь',
      'Семейные обстоятельства',
      'Медицинский осмотр',
      'Участие в соревнованиях',
      'Другое',
    ];

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: ThemeHelper.getCardColor(context),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [ThemeHelper.getDestructive(context).withOpacity(0.1), ThemeHelper.getDestructive(context).withOpacity(0.05)],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: ThemeHelper.getDestructive(context).withOpacity(0.2)),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [ThemeHelper.getDestructive(context), ThemeHelper.getDestructive(context).withOpacity(0.8)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: ThemeHelper.getDestructive(context).withOpacity(0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.info_outline,
                  color: Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  'Причина отсутствия',
                  style: GoogleFonts.inter(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: ThemeHelper.getForegroundColor(context),
                  ),
                ),
              ),
            ],
          ),
        ),
        content: Container(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Студент: ${student.name}',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: ThemeHelper.getForegroundColor(context),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Выберите причину:',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: ThemeHelper.getMutedForeground(context),
                ),
              ),
              const SizedBox(height: 12),
              // Быстрые причины
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: commonReasons.map((reason) {
                  final isSelected = selectedReason == reason;
                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        selectedReason = reason;
                        reasonController.text = reason;
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        gradient: isSelected 
                          ? LinearGradient(
                              colors: [ThemeHelper.getDestructive(context), ThemeHelper.getDestructive(context).withOpacity(0.8)],
                            )
                          : LinearGradient(
                              colors: [ThemeHelper.getInputColor(context), ThemeHelper.getInputColor(context).withOpacity(0.8)],
                            ),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected 
                            ? ThemeHelper.getDestructive(context).withOpacity(0.3)
                            : ThemeHelper.getBorderColor(context).withOpacity(0.3),
                        ),
                      ),
                      child: Text(
                        reason,
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isSelected ? Colors.white : ThemeHelper.getForegroundColor(context),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              // Поле для ввода自定义 причины
              TextField(
                controller: reasonController,
                decoration: InputDecoration(
                  hintText: 'Введите причину отсутствия...',
                  hintStyle: GoogleFonts.inter(
                    color: ThemeHelper.getMutedForeground(context),
                    fontWeight: FontWeight.w500,
                  ),
                  filled: true,
                  fillColor: ThemeHelper.getInputColor(context),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: ThemeHelper.getForegroundColor(context),
                ),
                maxLines: 3,
                onChanged: (value) {
                  selectedReason = value;
                },
              ),
            ],
          ),
        ),
        actions: [
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [ThemeHelper.getInputColor(context), ThemeHelper.getInputColor(context).withOpacity(0.8)],
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => Navigator.of(context).pop(),
                      child: Center(
                        child: Text(
                          'Отмена',
                          style: GoogleFonts.inter(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: ThemeHelper.getMutedForeground(context),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [ThemeHelper.getDestructive(context), ThemeHelper.getDestructive(context).withOpacity(0.8)],
                    ),
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: ThemeHelper.getDestructive(context).withOpacity(0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        if (reasonController.text.trim().isNotEmpty) {
                          setState(() {
                            _attendanceStatus[studentId] = AttendanceStatus.absent;
                            _absenceReasons[studentId] = reasonController.text.trim();
                          });
                          Navigator.of(context).pop();
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Row(
                                children: [
                                  Icon(Icons.warning, color: Colors.white, size: 20),
                                  const SizedBox(width: 8),
                                  Text('Пожалуйста, укажите причину отсутствия'),
                                ],
                              ),
                              backgroundColor: Colors.orange,
                              behavior: SnackBarBehavior.floating,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          );
                        }
                      },
                      child: Center(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.check,
                              color: Colors.white,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Подтвердить',
                              style: GoogleFonts.inter(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _markAllPresent() {
    setState(() {
      for (var student in _students) {
        _attendanceStatus[student.id] = AttendanceStatus.present;
        // Очищаем причины отсутствия при отметке всех присутствующих
        _absenceReasons[student.id] = null;
      }
    });
  }

  void _showDatePicker() {
    showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    ).then((date) {
      if (date != null) {
        // Создаем новую дату без времени (только год, месяц, день)
        final newDate = DateTime(date.year, date.month, date.day);
        print('Selected date in UI: $date');
        print('Clean date without time: $newDate');
        
        setState(() {
          _selectedDate = newDate;
          // Сбрасываем статусы на значения по умолчанию
          for (var student in _students) {
            _attendanceStatus[student.id] = AttendanceStatus.present;
          }
        });
        print('Updated _selectedDate to: $_selectedDate');
        // Загружаем посещаемость для новой даты
        _loadExistingAttendance();
      }
    });
  }

  Future<void> _saveAttendance() async {
    try {
      print('Saving attendance for _selectedDate: $_selectedDate');
      await _attendanceService.saveAttendanceForGroup(
        widget.group.id,
        _attendanceStatus,
        _selectedDate,
        absenceReasons: _absenceReasons,
      );
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(Icons.check_circle, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Text('Посещаемость сохранена для ${_students.length} студентов'),
            ],
          ),
          backgroundColor: ThemeHelper.getSuccess(context),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
      Navigator.of(context).pop();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(Icons.error, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Text('Ошибка сохранения: ${e.toString()}'),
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

  String _formatDate(DateTime date) {
    final months = [
      'января', 'февраля', 'марта', 'апреля', 'мая', 'июня',
      'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря'
    ];
    
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  String _getStatusText(AttendanceStatus status) {
    switch (status) {
      case AttendanceStatus.present:
        return 'Присутствует';
      case AttendanceStatus.absent:
        return 'Отсутствует';
      case AttendanceStatus.validReason:
        return 'Отсутствует'; // Временно для совместимости, но больше не используется
    }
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
        // Уже на экране отчетов
        break;
      case 3: // Профиль
        // TODO: Navigate to profile
        break;
    }
  }
}
