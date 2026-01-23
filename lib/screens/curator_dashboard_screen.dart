import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../constants/app_colors.dart';
import '../utils/theme_helper.dart';
import '../services/group_service.dart';
import '../services/daily_attendance_service.dart';
import '../models/group.dart';
import '../models/daily_attendance.dart';
import '../screens/attendance_screen.dart';
import '../widgets/dashboard_widgets.dart';

class CuratorDashboardScreen extends StatefulWidget {
  const CuratorDashboardScreen({super.key});

  @override
  State<CuratorDashboardScreen> createState() => _CuratorDashboardScreenState();
}

class _CuratorDashboardScreenState extends State<CuratorDashboardScreen> with WidgetsBindingObserver {
  final User? _user = FirebaseAuth.instance.currentUser;
  final GroupService _groupService = GroupService();
  final DailyAttendanceService _attendanceService = DailyAttendanceService();
  int _selectedIndex = 0;
  List<Group> _groups = [];
  List<Map<String, dynamic>> _recentAttendance = [];
  List<Map<String, dynamic>> _problematicStudents = [];
  bool _isLoading = true;
  
  // Данные для SummaryCard
  int _presentToday = 0;
  int _absentToday = 0;
  double _weeklyAttendancePercentage = 0.0;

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
      // Обновляем данные когда приложение возвращается на передний план
      _refreshDashboardData();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Обновляем данные при возвращении на экран
    _refreshDashboardData();
  }

  @override
  void didUpdateWidget(CuratorDashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Обновляем данные при обновлении виджета
    _refreshDashboardData();
  }

  Future<void> _refreshDashboardData() async {
  if (_groups.isNotEmpty) {
    // Показываем индикатор загрузки только если это не первоначальная загрузка
    if (!_isLoading) {
      setState(() {
        _isLoading = true;
      });
    }
    
    await _loadDashboardData();
    
    setState(() {
      _isLoading = false;
    });
  }
}

  Future<void> _loadGroups() async {
    _groupService.getCuratorGroups().listen((groups) {
      setState(() {
        _groups = groups;
        _isLoading = false;
      });
      if (groups.isNotEmpty) {
        _loadDashboardData();
      }
    });
  }

  Future<void> _loadDashboardData() async {
    if (_groups.isEmpty) return;
    
    try {
      final groupId = _groups.first.id;
      
      // Загружаем данные за сегодня
      await _loadTodayAttendance(groupId);
      
      // Загружаем данные за неделю для процента
      await _loadWeeklyAttendancePercentage(groupId);
      
      // Загружаем проблемных студентов
      await _loadProblematicStudents(groupId);
      
      // Загружаем расписание
      _loadRecentAttendance();
      
    } catch (e) {
      print('Error loading dashboard data: $e');
    }
  }

  Future<void> _loadTodayAttendance(String groupId) async {
    try {
      final today = DateTime.now();
      final dailyAttendance = await _attendanceService.getAttendanceForGroup(groupId, today);
      
      if (dailyAttendance != null) {
        setState(() {
          _presentToday = dailyAttendance.presentCount;
          _absentToday = dailyAttendance.absentCount;
        });
      } else {
        setState(() {
          _presentToday = 0;
          _absentToday = 0;
        });
      }
    } catch (e) {
      print('Error loading today attendance: $e');
      setState(() {
        _presentToday = 0;
        _absentToday = 0;
      });
    }
  }

  Future<void> _loadWeeklyAttendancePercentage(String groupId) async {
    try {
      final now = DateTime.now();
      final startDate = DateTime(now.year, now.month, now.day - 6); // 7 дней назад
      final endDate = now;
      
      // Получаем все данные за неделю одним запросом
      final weeklyAttendances = await _attendanceService.getAttendanceForDateRange(groupId, startDate, endDate);
      
      int totalPresent = 0;
      int totalStudents = 0;
      
      for (var attendance in weeklyAttendances) {
        totalPresent += attendance.presentCount;
        totalStudents += attendance.totalStudents;
      }
      
      final percentage = totalStudents > 0 ? (totalPresent / totalStudents) * 100 : 0.0;
      setState(() {
        _weeklyAttendancePercentage = percentage;
      });
      
      print('Weekly attendance calculated: $totalPresent/$totalStudents = ${percentage.toStringAsFixed(1)}%');
    } catch (e) {
      print('Error loading weekly attendance percentage: $e');
      setState(() {
        _weeklyAttendancePercentage = 0.0;
      });
    }
  }

  Future<void> _loadProblematicStudents(String groupId) async {
    try {
      final now = DateTime.now();
      final startDate = DateTime(now.year, now.month, now.day - 29); // 30 дней назад
      final endDate = now;
      
      // Получаем всех студентов группы
      final students = await _groupService.getGroupStudents(groupId).first;
      
      // Получаем все данные за 30 дней одним запросом
      final monthlyAttendances = await _attendanceService.getAttendanceForDateRange(groupId, startDate, endDate);
      
      // Создаем мапу для быстрого доступа к данным посещаемости по датам
      final attendanceByDate = <String, DailyAttendance>{};
      for (var attendance in monthlyAttendances) {
        attendanceByDate[attendance.date] = attendance;
      }
      
      final problematicStudents = <Map<String, dynamic>>[];
      
      for (var student in students) {
        int totalAbsentDays = 0;
        int absentWithoutReasonDays = 0;
        int consecutiveAbsentDays = 0;
        int maxConsecutiveAbsent = 0;
        int markedDaysCount = 0; // Считаем только отмеченные дни
        
        // Проверяем последние 30 дней
        for (int i = 0; i < 30; i++) {
          final date = DateTime(now.year, now.month, now.day - i);
          final dateString = '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
          
          final dailyAttendance = attendanceByDate[dateString];
          if (dailyAttendance != null && dailyAttendance.studentStatuses.isNotEmpty) {
            // Учитываем только те дни, когда была проведена отметка
            markedDaysCount++;
            final studentStatus = dailyAttendance.studentStatuses[student.id];
            
            if (studentStatus == 1) { // Отсутствует без уважительной причины
              totalAbsentDays++;
              absentWithoutReasonDays++;
              consecutiveAbsentDays++;
              maxConsecutiveAbsent = consecutiveAbsentDays > maxConsecutiveAbsent 
                  ? consecutiveAbsentDays 
                  : maxConsecutiveAbsent;
            } else if (studentStatus == 2) { // Уважительная причина
              totalAbsentDays++;
              consecutiveAbsentDays = 0; // Сбрасываем счетчик последовательных дней
            } else { // Присутствует
              consecutiveAbsentDays = 0; // Сбрасываем счетчик последовательных дней
            }
          }
          // Если данных нет за этот день - пропускаем его (не учитываем в статистике)
        }
        
        // Условия для определения проблемного студента (учитываем только отмеченные дни):
        bool isProblematic = false;
        String reason = '';
        
        // Условие 1: Больше 10 пропусков за 30 дней (только отмеченные дни)
        if (totalAbsentDays > 10) {
          isProblematic = true;
          reason = 'Больше 10 пропусков за 30 дней';
        }
        
        // Условие 2: Больше 3 дней подряд без уважительной причины
        if (!isProblematic && maxConsecutiveAbsent >= 3) {
          isProblematic = true;
          reason = 'Больше 3 дней подряд без уважительной причины';
        }
        
        // Условие 3: Больше 5 пропусков без уважительной причины
        if (!isProblematic && absentWithoutReasonDays > 5) {
          isProblematic = true;
          reason = 'Больше 5 пропусков без уважительной причины';
        }
        
        // Условие 4: Если отмечено менее 10 дней, но пропусков больше 50% от отмеченных
        if (!isProblematic && markedDaysCount >= 5 && totalAbsentDays > markedDaysCount ~/ 2) {
          isProblematic = true;
          reason = 'Больше 50% пропусков от отмеченных дней';
        }
        
        if (isProblematic) {
          problematicStudents.add({
            'name': student.name,
            'photoUrl': student.photoUrl,
            'totalAbsentDays': totalAbsentDays,
            'absentWithoutReasonDays': absentWithoutReasonDays,
            'maxConsecutiveAbsent': maxConsecutiveAbsent,
            'markedDaysCount': markedDaysCount,
            'reason': reason,
            'studentId': student.id,
          });
        }
      }
      
      // Сортируем по общему количеству пропусков (от большего к меньшему)
      problematicStudents.sort((a, b) => 
        (b['totalAbsentDays'] as int).compareTo(a['totalAbsentDays'] as int));
      
      setState(() {
        _problematicStudents = problematicStudents;
      });
      
      print('Found ${problematicStudents.length} problematic students');
    } catch (e) {
      print('Error loading problematic students: $e');
      setState(() {
        _problematicStudents = [];
      });
    }
  }

  Future<void> _loadRecentAttendance() async {
    if (_groups.isEmpty) return;
    
    try {
      final groupId = _groups.first.id;
      final now = DateTime.now();
      final startDate = DateTime(now.year, now.month, now.day - 2); // 3 дня назад
      final endDate = now;
      
      // Используем оптимизированный метод для получения данных за 3 дня
      final recentAttendances = await _attendanceService.getAttendanceForDateRange(groupId, startDate, endDate);
      
      // Преобразуем в формат для dashboard
      final attendanceData = <Map<String, dynamic>>[];
      
      // Создаем мапу для быстрого доступа
      final attendanceByDate = <String, DailyAttendance>{};
      for (var attendance in recentAttendances) {
        attendanceByDate[attendance.date] = attendance;
      }
      
      // Добавляем данные за последние 3 дня
      for (int i = 0; i < 3; i++) {
        final date = DateTime(now.year, now.month, now.day - i);
        final dateString = '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
        
        final dailyAttendance = attendanceByDate[dateString];
        
        attendanceData.add({
          'date': date,
          'groupId': groupId,
          'hasAttendance': dailyAttendance != null,
          'presentCount': dailyAttendance?.presentCount ?? 0,
          'absentCount': dailyAttendance?.absentCount ?? 0,
          'validReasonCount': dailyAttendance?.validReasonCount ?? 0,
          'totalStudents': dailyAttendance?.totalStudents ?? 0,
        });
      }
      
      setState(() {
        _recentAttendance = attendanceData;
      });
      
      print('Loaded ${attendanceData.length} recent attendance records');
    } catch (e) {
      print('Error loading recent attendance: $e');
      // В случае ошибки все равно показываем даты
      final now = DateTime.now();
      final attendanceData = <Map<String, dynamic>>[];
      
      for (int i = 0; i < 3; i++) {
        final date = DateTime(now.year, now.month, now.day - i);
        attendanceData.add({
          'date': date,
          'groupId': _groups.first.id,
          'hasAttendance': false,
          'presentCount': 0,
          'absentCount': 0,
          'validReasonCount': 0,
          'totalStudents': 0,
        });
      }
      
      setState(() {
        _recentAttendance = attendanceData;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ThemeHelper.getBackground(context),
      body: RefreshIndicator(
        onRefresh: _refreshDashboardData,
        color: ThemeHelper.getPrimaryColor(context),
        child: SafeArea(
          child: Column(
            children: [
              // Основной контент
              Expanded(
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(), // Включаем скролл для refresh
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildHeader(),
                      const SizedBox(height: 24),
                      // TODO: Проверить текущий вызов SummaryCard для дальнейшего улучшения
                      SummaryCard(
                        attendancePercentage: _weeklyAttendancePercentage.round(),
                        presentCount: _presentToday,
                        absentCount: _absentToday,
                      ),
                      const SizedBox(height: 24),
                      _buildScheduleSection(),
                      const SizedBox(height: 32),
                      _buildProblematicStudentsSection(),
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
            AppColors.primary.withOpacity(0.1),
            AppColors.secondary.withOpacity(0.05),
          ],
        ),
        border: Border.all(color: AppColors.border.withOpacity(0.5)),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.card.withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Добрый день, ${_user?.displayName?.split(' ').first ?? 'Куратор'}',
                  style: GoogleFonts.inter(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    color: AppColors.foreground,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _isLoading 
                      ? 'Загрузка...'
                      : _groups.isEmpty 
                          ? 'Пока нет группы'
                          : '${_groups.length} ${_getGroupWord(_groups.length)}',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    color: AppColors.mutedForeground,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Stack(
            children: [
              Container(
                width: 56,
                height: 56,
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
                  Icons.person,
                  color: Colors.white,
                  size: 28,
                ),
              ),
              Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.success,
                    border: Border.all(color: AppColors.background, width: 2),
                  ),
                  child: Icon(
                    Icons.check,
                    color: Colors.white,
                    size: 10,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _getGroupWord(int count) {
    if (count % 100 >= 11 && count % 100 <= 14) return 'групп';
    if (count % 10 == 1) return 'группа';
    if (count % 10 >= 2 && count % 10 <= 4) return 'группы';
    return 'групп';
  }

  Widget _buildScheduleSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Расписание на сегодня',
          actionText: 'Все',
          onActionTap: () {
            // TODO: Navigate to all schedule
          },
        ),
        const SizedBox(height: 12),
        if (_isLoading)
          Center(
            child: CircularProgressIndicator(
              color: ThemeHelper.getPrimaryColor(context),
            ),
          )
        else if (_groups.isEmpty)
          const EmptyState(
            message: 'Пока нет групп для расписания',
            icon: Icons.calendar_today,
          )
        else
          Column(
            children: _recentAttendance
                .take(3) // Показываем только последние 3 дня
                .map((attendance) => ScheduleItem(
                      date: _formatDate(attendance['date']),
                      day: _getAttendanceDayName(attendance),
                      fullDate: _formatFullDate(attendance['date']),
                      relativeTime: _getAttendanceRelativeTime(attendance['date']),
                      isActive: _isToday(attendance['date']),
                      onTap: () {
                        final group = _groups.firstWhere(
                          (g) => g.id == attendance['groupId'],
                          orElse: () => _groups.first,
                        );
                        print('Navigating to attendance screen with date: ${attendance['date']}');
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (context) => AttendanceScreen(
                              group: group,
                              initialDate: attendance['date'],
                            ),
                          ),
                        );
                      },
                    ))
                .toList(),
          ),
      ],
    );
  }

  String _getAttendanceDayName(Map<String, dynamic> attendance) {
    final hasAttendance = attendance['hasAttendance'] ?? false;
    if (!hasAttendance) return 'Нет данных';
    
    final presentCount = attendance['presentCount'] ?? 0;
    final totalCount = attendance['totalStudents'] ?? 1;
    
    if (presentCount == totalCount && totalCount > 0) return 'Все присутствуют';
    if (presentCount == 0 && totalCount > 0) return 'Все отсутствуют';
    if (totalCount == 0) return 'Нет студентов';
    return '$presentCount из $totalCount';
  }

  bool _isToday(DateTime date) {
    final now = DateTime.now();
    return date.year == now.year && date.month == now.month && date.day == now.day;
  }

  String _getAttendanceRelativeTime(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);
    
    if (difference.inDays == 0) return 'Сегодня';
    if (difference.inDays == 1) return 'Вчера';
    if (difference.inDays < 7) return '${difference.inDays} дней назад';
    if (difference.inDays < 30) return '${difference.inDays ~/ 7} нед. назад';
    return '${difference.inDays ~/ 30} мес. назад';
  }

  String _formatDate(DateTime date) {
    final months = ['янв', 'фев', 'мар', 'апр', 'май', 'июн', 'июл', 'авг', 'сен', 'окт', 'ноя', 'дек'];
    return '${date.day} ${months[date.month - 1]}';
  }

  String _formatFullDate(DateTime date) {
    final months = [
      'января', 'февраля', 'марта', 'апреля', 'мая', 'июня',
      'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря'
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  Widget _buildProblematicStudentsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Внимание: пропуски',
          actionText: 'Отчеты',
          onActionTap: () {
            Navigator.of(context).pushNamed('/reports');
          },
        ),
        const SizedBox(height: 12),
        if (_isLoading)
          Center(
            child: CircularProgressIndicator(
              color: ThemeHelper.getPrimaryColor(context),
            ),
          )
        else if (_groups.isEmpty)
          const EmptyState(
            message: 'Пока нет данных о пропусках',
            icon: Icons.people_outline,
          )
        else if (_problematicStudents.isEmpty)
          const EmptyState(
            message: 'Пока нет проблемных студентов',
            icon: Icons.people_outline,
          )
        else
          Column(
            children: _problematicStudents.map((student) => _buildProblematicStudentItem(student)).toList(),
          ),
      ],
    );
  }

  Widget _buildProblematicStudentItem(Map<String, dynamic> student) {
    final totalAbsentDays = student['totalAbsentDays'] as int;
    final absentWithoutReasonDays = student['absentWithoutReasonDays'] as int;
    final maxConsecutiveAbsent = student['maxConsecutiveAbsent'] as int;
    final markedDaysCount = student['markedDaysCount'] as int;
    final reason = student['reason'] as String;
    
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.destructive.withOpacity(0.05),
            AppColors.destructive.withOpacity(0.02),
          ],
        ),
        border: Border.all(color: AppColors.destructive.withOpacity(0.3)),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.destructive.withOpacity(0.2),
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
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [AppColors.destructive, AppColors.destructive.withOpacity(0.7)],
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.destructive.withOpacity(0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: student['photoUrl'] != null && student['photoUrl'].isNotEmpty
                      ? ClipOval(
                          child: Image.network(
                            student['photoUrl'],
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
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        student['name'],
                        style: GoogleFonts.inter(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.foreground,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: AppColors.destructive.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              reason,
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: ThemeHelper.getDestructive(context),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Expanded(
                                  child: Wrap(
                                    spacing: 8,
                                    runSpacing: 4,
                                    children: [
                                      _buildStatBadge(
                                        icon: Icons.warning,
                                        label: '$totalAbsentDays проп.',
                                        color: ThemeHelper.getDestructive(context),
                                      ),
                                      _buildStatBadge(
                                        icon: Icons.calendar_today,
                                        label: '$markedDaysCount дней',
                                        color: ThemeHelper.getPrimaryColor(context),
                                      ),
                                      if (maxConsecutiveAbsent >= 3)
                                        _buildStatBadge(
                                          icon: Icons.trending_down,
                                          label: '$maxConsecutiveAbsent подряд',
                                          color: ThemeHelper.getWarning(context),
                                        ),
                                    ],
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
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [AppColors.destructive, AppColors.destructive.withOpacity(0.7)],
                    ),
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.destructive.withOpacity(0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.warning_amber,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatBadge({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: color,
            size: 12,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: color,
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
    
    // TODO: Navigate to respective screens
    switch (index) {
      case 0: // Главная
        // Already on dashboard
        break;
      case 1: // Группы
        Navigator.of(context).pushReplacementNamed('/groups');
        break;
      case 2: // Отчеты
        Navigator.of(context).pushReplacementNamed('/reports');
        break;
      case 3: // Профиль
        Navigator.of(context).pushReplacementNamed('/profile');
        break;
    }
  }
}

class ScheduleData {
  final String date;
  final String day;
  final String fullDate;
  final String relativeTime;
  final bool isActive;

  const ScheduleData({
    required this.date,
    required this.day,
    required this.fullDate,
    required this.relativeTime,
    required this.isActive,
  });
}

class StudentData {
  final String name;
  final String group;
  final String hours;
  final bool isWarning;

  const StudentData({
    required this.name,
    required this.group,
    required this.hours,
    required this.isWarning,
  });
}
