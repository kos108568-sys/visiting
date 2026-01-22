import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../constants/app_colors.dart';
import '../models/group.dart';
import '../models/student.dart';
import '../models/attendance.dart';
import '../services/group_service.dart';
import '../services/daily_attendance_service.dart';
import '../widgets/bottom_navigation.dart';

class AttendanceRecord {
  final String studentId;
  final AttendanceStatus status;
  final DateTime date;

  AttendanceRecord({
    required this.studentId,
    required this.status,
    required this.date,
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
        setState(() {
          // Конвертируем Map<String, int> в Map<String, AttendanceStatus>
          _attendanceStatus = dailyAttendance.studentStatuses.map(
            (key, value) => MapEntry(key, _parseStatus(value)),
          );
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
      backgroundColor: AppColors.background,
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
        border: Border.all(color: AppColors.border.withOpacity(0.5)),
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
                    color: AppColors.foreground,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [AppColors.primary, AppColors.primaryDark],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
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
                      colors: [AppColors.primary, AppColors.primaryDark],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primary.withOpacity(0.3),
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
                          color: AppColors.foreground,
                        ),
                      ),
                      Text(
                        '${_students.length} студентов',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          color: AppColors.mutedForeground,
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
                colors: [AppColors.primary, AppColors.primaryDark],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withOpacity(0.3),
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
    return const Center(
      child: CircularProgressIndicator(
        color: AppColors.primary,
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
              color: AppColors.mutedForeground,
            ),
            const SizedBox(height: 12),
            Text(
              'В этой группе нет студентов',
              style: GoogleFonts.inter(
                fontSize: 14,
                color: AppColors.mutedForeground,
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
            AppColors.card,
            AppColors.card.withOpacity(0.8),
          ],
        ),
        border: Border.all(color: AppColors.border.withOpacity(0.5)),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.card.withOpacity(0.2),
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
                  child: Icon(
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
                          color: AppColors.foreground,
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
          colors: [AppColors.success, AppColors.successDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      case AttendanceStatus.absent:
        return LinearGradient(
          colors: [AppColors.destructive, AppColors.destructiveDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
      case AttendanceStatus.validReason:
        return LinearGradient(
          colors: [AppColors.secondary, AppColors.secondaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        );
    }
  }

  Color _getStatusColor(AttendanceStatus status) {
    switch (status) {
      case AttendanceStatus.present:
        return AppColors.success;
      case AttendanceStatus.absent:
        return AppColors.destructive;
      case AttendanceStatus.validReason:
        return AppColors.secondary;
    }
  }

  Widget _buildModernAttendanceControls(String studentId, AttendanceStatus currentStatus) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.input, AppColors.input.withOpacity(0.8)],
        ),
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: AppColors.card.withOpacity(0.2),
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
            color: AppColors.destructive,
            onTap: () => _updateAttendance(studentId, AttendanceStatus.absent),
          ),
          const SizedBox(width: 3),
          _buildModernControlButton(
            text: 'У',
            isActive: currentStatus == AttendanceStatus.validReason,
            color: AppColors.secondary,
            onTap: () => _updateAttendance(studentId, AttendanceStatus.validReason),
          ),
          const SizedBox(width: 3),
          _buildModernControlButton(
            icon: Icons.check,
            isActive: currentStatus == AttendanceStatus.present,
            color: AppColors.success,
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
                    colors: [color, color == AppColors.success ? AppColors.successDark : 
                                  color == AppColors.destructive ? AppColors.destructiveDark : 
                                  color == AppColors.secondary ? AppColors.secondaryDark : color],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : LinearGradient(
                    colors: [AppColors.input, AppColors.input.withOpacity(0.8)],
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
                    color: isActive ? color : AppColors.mutedForeground,
                  ),
                )
              : Icon(
                  icon,
                  color: isActive ? color : AppColors.mutedForeground,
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
        color: AppColors.background,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Center(
        child: Container(
          width: double.infinity,
          height: 52,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [AppColors.primary, AppColors.primaryDark],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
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
    setState(() {
      _attendanceStatus[studentId] = status;
    });
  }

  void _markAllPresent() {
    setState(() {
      for (var student in _students) {
        _attendanceStatus[student.id] = AttendanceStatus.present;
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
      );
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Посещаемость сохранена для ${_students.length} студентов'),
          backgroundColor: AppColors.success,
        ),
      );
      Navigator.of(context).pop();
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Ошибка сохранения: ${e.toString()}'),
          backgroundColor: Colors.red,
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
        return 'Уважительная';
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
