import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_functions/cloud_functions.dart';
import '../utils/theme_helper.dart';
import '../widgets/department_bottom_navigation.dart';
import '../services/group_service.dart';
import '../services/department_service.dart';
import '../models/group.dart';
import '../models/student.dart';
import '../models/attendance.dart';

class DepartmentAnalyticsScreen extends StatefulWidget {
  const DepartmentAnalyticsScreen({super.key});

  @override
  State<DepartmentAnalyticsScreen> createState() => _DepartmentAnalyticsScreenState();
}

class _DepartmentAnalyticsScreenState extends State<DepartmentAnalyticsScreen> {
  int _selectedIndex = 1;
  final GroupService _groupService = GroupService();
  final DepartmentService _departmentService = DepartmentService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  String _selectedPeriod = 'Месяц';
  
  // Данные из БД
  List<Group> _groups = [];
  Map<String, List<Student>> _groupStudents = {};
  bool _isLoading = true;
  
  // Статистика
  double _averageAttendance = 0.0;
  int _totalMissedHours = 0;
  List<Map<String, dynamic>> _topGroups = [];

  @override
  void initState() {
    super.initState();
    _loadAnalyticsData();
  }

  Future<void> _loadAnalyticsData() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
      });
    }

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception('Пользователь не авторизован');
      }

      final userDoc = await _firestore.collection('users').doc(user.uid).get();
      final userData = userDoc.data();
      final departmentId = userData?['departmentId'] as String?;

      if (departmentId == null) {
        throw Exception('Отделение не найдено');
      }

      print('🚀 Загружаем аналитику через Cloud Function...');
      print('🏢 Department ID: $departmentId');
      print('📅 Period: $_selectedPeriod');

      // 🚀 БЫСТРЫЙ ЗАПРОС К CLOUD FUNCTION
      print('🔧 Initializing Firebase Functions...');
      final functions = FirebaseFunctions.instance;
      print('✅ Firebase Functions initialized');
      
      print('📞 Creating callable function...');
      final callable = functions.httpsCallable('getDepartmentAnalyticsFull');
      print('✅ Callable function created');
      
      print('📦 Calling function with params...');
      final result = await callable.call({
        'departmentId': departmentId,
        'period': _selectedPeriod,
      });
      print('✅ Function call completed successfully');

      final data = Map<String, dynamic>.from(result.data as Map);

      print('✅ Данные получены!');
      print('📊 Средняя посещаемость: ${data['averageAttendance']}%');
      print('⏰ Всего пропущено часов: ${data['totalMissedHours']}');
      print('👥 Топ групп: ${(data['topGroups'] as List).length}');

      // Конвертируем данные в тот же формат что ожидает фронт
      final groups = (data['groups'] as List)
          .map((group) => Group.fromFirestore(Map<String, dynamic>.from(group), group['id']))
          .toList();

      final groupStudents = <String, List<Student>>{};
      final groupStudentsData = Map<String, dynamic>.from(data['groupStudents'] as Map);
      
      groupStudentsData.forEach((groupId, studentsData) {
        final students = (studentsData as List)
            .map((student) => Student(
                  id: student['id'],
                  name: student['name'],
                  groupId: student['groupId'],
                  photoUrl: student['photoUrl'],
                  createdAt: student['createdAt'] != null 
                      ? DateTime.parse(student['createdAt'])
                      : DateTime.now(),
                ))
            .toList();
        groupStudents[groupId] = students;
      });

      if (mounted) {
        setState(() {
          _groups = groups;
          _groupStudents = groupStudents;
          _averageAttendance = (data['averageAttendance'] as num).toDouble();
          _totalMissedHours = data['totalMissedHours'] as int;
          _topGroups = (data['topGroups'] as List)
              .map((group) => Map<String, dynamic>.from(group))
              .toList();
          _isLoading = false;
        });
      }

    } catch (e) {
      print('❌ Ошибка загрузки через Cloud Function: $e');
      print('📋 Stack trace: ${StackTrace.current}');
      
      // Fallback на старый метод если функция недоступна
      print('🔄 Используем fallback на старый метод...');
      await _loadAnalyticsDataOldWay();
    }
  }

  // Старый метод как fallback
  Future<void> _loadAnalyticsDataOldWay() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      final userDoc = await _firestore.collection('users').doc(user.uid).get();
      final userData = userDoc.data();
      final departmentId = userData?['departmentId'] as String?;

      if (departmentId == null) return;

      final groups = await _departmentService.getDepartmentGroups(departmentId);

      final Map<String, List<Student>> groupStudents = {};
      for (var group in groups) {
        try {
          final students = await _groupService.getGroupStudents(group.id).first;
          groupStudents[group.id] = students;
        } catch (e) {
          groupStudents[group.id] = [];
        }
      }

      await _loadAttendanceData(groups, groupStudents);

      if (mounted) {
        setState(() {
          _groups = groups;
          _groupStudents = groupStudents;
          _isLoading = false;
        });
      }

    } catch (e) {
      print('❌ Ошибка старого метода: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadAttendanceData(List<Group> groups, Map<String, List<Student>> groupStudents) async {
    final now = DateTime.now();
    final startDate = _getStartDateForPeriod(now);
    
    print('=== ЗАГРУЗКА АНАЛИТИКИ ЗА ПЕРИОД: $_selectedPeriod ===');
    print('Начальная дата: $startDate');
    print('Конечная дата: $now');
    print('Количество групп: ${groups.length}');
    
    double totalAttendance = 0.0;
    int totalStudents = 0;
    int totalMissedHours = 0;
    List<Map<String, dynamic>> topGroupsData = [];

    for (var group in groups) {
      final students = groupStudents[group.id] ?? [];
      final studentCount = students.length;
      
      print('\n--- Группа: ${group.name} ---');
      print('Студентов: $studentCount');
      
      if (studentCount == 0) {
        print('Пропускаем - нет студентов');
        continue;
      }

      // Загружаем посещаемость для группы за период
      final attendanceData = await _getGroupAttendanceData(group.id, startDate, now);
      print('Загружено записей посещаемости: ${attendanceData.length}');
      
      // Показываем детальную информацию
      if (attendanceData.isNotEmpty) {
        int presentCount = attendanceData.where((a) => a.status == AttendanceStatus.present).length;
        int absentCount = attendanceData.where((a) => a.status == AttendanceStatus.absent).length;
        int validReasonCount = attendanceData.where((a) => a.status == AttendanceStatus.validReason).length;
        
        print('Присутствуют: $presentCount');
        print('Отсутствуют: $absentCount');
        print('По уважительной причине: $validReasonCount');
      }
      
      final attendance = _calculateGroupAttendanceFromData(attendanceData, studentCount);
      final missedHours = _calculateMissedHours(attendanceData, studentCount);

      print('Расчетная посещаемость: ${attendance.toStringAsFixed(1)}%');
      print('Пропущено часов: $missedHours');

      totalAttendance += attendance * studentCount;
      totalStudents += studentCount;
      totalMissedHours += missedHours;

      topGroupsData.add({
        'name': group.name,
        'attendance': attendance,
        'students': studentCount,
        'missedHours': missedHours,
        'attendanceData': attendanceData,
      });
    }

    // Сортируем группы по посещаемости
    topGroupsData.sort((a, b) => b['attendance'].compareTo(a['attendance']));

    print('\n=== ИТОГИ ===');
    print('Средняя посещаемость: ${totalStudents > 0 ? (totalAttendance / totalStudents).toStringAsFixed(1) : 0}%');
    print('Всего пропущено часов: $totalMissedHours');
    print('Топ групп: ${topGroupsData.length}');

    if (mounted) {
      setState(() {
        _averageAttendance = totalStudents > 0 ? totalAttendance / totalStudents : 0.0;
        _totalMissedHours = totalMissedHours;
        _topGroups = topGroupsData.take(3).toList(); // Уменьшили с 4 до 3
      });
    }
  }

  DateTime _getStartDateForPeriod(DateTime now) {
    switch (_selectedPeriod) {
      case 'Неделя':
        return now.subtract(Duration(days: now.weekday - 1)); // Начало недели
      case 'Месяц':
        return DateTime(now.year, now.month, 1); // Начало месяца
      case 'Семестр':
        // Предполагаем семестр с сентября по январь и с февраля по июнь
        if (now.month >= 2 && now.month <= 6) {
          return DateTime(now.year, 2, 1); // Начало весеннего семестра
        } else {
          return DateTime(now.year, 9, 1); // Начало осеннего семестра
        }
      default:
        return DateTime(now.year, now.month, 1);
    }
  }

  Future<List<Attendance>> _getGroupAttendanceData(String groupId, DateTime startDate, DateTime endDate) async {
    try {
      print('Запрос посещаемости для группы $groupId');
      print('Период: $startDate - $endDate');
      
      final attendanceList = <Attendance>[];
      
      // Оптимизация: загружаем только последние 30 дней для месяца и семестра
      DateTime actualStartDate = startDate;
      if (_selectedPeriod == 'Месяц' || _selectedPeriod == 'Семестр') {
        actualStartDate = endDate.subtract(Duration(days: 30));
      }
      
      // Используем ту же структуру что и на главной странице
      DateTime currentDate = actualStartDate;
      while (currentDate.isBefore(endDate.add(Duration(days: 1)))) {
        final dateString = '${currentDate.year.toString().padLeft(4, '0')}-${currentDate.month.toString().padLeft(2, '0')}-${currentDate.day.toString().padLeft(2, '0')}';
        
        try {
          final docSnapshot = await _firestore
              .collection('groups')
              .doc(groupId)
              .collection('attendance')
              .doc(dateString)
              .get();
          
          if (docSnapshot.exists) {
            final data = docSnapshot.data() as Map<String, dynamic>;
            final studentStatuses = data['studentStatuses'] as Map<String, dynamic>? ?? {};
            
            // Конвертируем в нашу модель Attendance
            for (var entry in studentStatuses.entries) {
              final studentId = entry.key;
              final statusValue = entry.value;
              
              AttendanceStatus status;
              switch (statusValue) {
                case 0:
                  status = AttendanceStatus.present;
                  break;
                case 1:
                  status = AttendanceStatus.absent;
                  break;
                case 2:
                  status = AttendanceStatus.validReason;
                  break;
                default:
                  status = AttendanceStatus.present;
              }
              
              final attendance = Attendance(
                id: '${groupId}_${dateString}_${studentId}',
                groupId: groupId,
                studentId: studentId,
                status: status,
                date: currentDate,
                createdAt: currentDate,
              );
              
              attendanceList.add(attendance);
            }
          }
        } catch (e) {
          // Пропускаем ошибки для скорости
        }
        
        currentDate = currentDate.add(Duration(days: 1));
      }
      
      print('Загружено записей посещаемости: ${attendanceList.length}');
      return attendanceList;
    } catch (e) {
      print('Error loading attendance data for group $groupId: $e');
      return [];
    }
  }

  double _calculateGroupAttendanceFromData(List<Attendance> attendanceData, int studentCount) {
    // Если нет данных посещаемости, используем временную логику
    if (attendanceData.isEmpty) {
      print('Нет данных посещаемости, используем временную логику');
      return _calculateGroupAttendance(''); // Используем старую временную логику
    }
    
    print('Расчет посещаемости на основе ${attendanceData.length} записей');
    
    // Группируем посещаемость по датам, чтобы избежать дублирования
    final Map<DateTime, List<Attendance>> attendanceByDate = {};
    for (var attendance in attendanceData) {
      final date = DateTime(attendance.date.year, attendance.date.month, attendance.date.day);
      attendanceByDate.putIfAbsent(date, () => []).add(attendance);
    }
    
    print('Уникальных дней с занятиями: ${attendanceByDate.length}');
    
    int totalPresent = 0;
    int totalPossible = 0;
    
    for (var entry in attendanceByDate.entries) {
      final dayAttendance = entry.value;
      final presentCount = dayAttendance.where((a) => a.status == AttendanceStatus.present).length;
      final totalStudentsInDay = dayAttendance.length;
      
      print('День ${entry.key}: $presentCount/$totalStudentsInDay присутствуют');
      
      totalPresent += presentCount;
      totalPossible += totalStudentsInDay;
    }
    
    if (totalPossible == 0) {
      print('Нет возможных посещений, используем временную логику');
      return _calculateGroupAttendance('');
    }
    
    final attendancePercentage = (totalPresent / totalPossible) * 100;
    print('Итого: $totalPresent/$totalPossible = ${attendancePercentage.toStringAsFixed(1)}%');
    
    return attendancePercentage;
  }

  int _calculateMissedHours(List<Attendance> attendanceData, int studentCount) {
    // Если нет данных, используем улучшенную временную логику
    if (attendanceData.isEmpty) {
      // Получаем посещаемость из временной логики
      final attendance = _calculateGroupAttendance('');
      final missedHours = ((100 - attendance) * studentCount * 0.3).round(); // Разный коэффициент
      print('Расчет пропущенных часов по временной логике: $missedHours (студентов: $studentCount)');
      return missedHours;
    }
    
    // Реальная логика расчета пропущенных часов
    int missedCount = attendanceData.where((a) => a.status == AttendanceStatus.absent).length;
    int validReasonCount = attendanceData.where((a) => a.status == AttendanceStatus.validReason).length;
    
    print('Пропусков без уважительной причины: $missedCount');
    print('Пропусков по уважительной причине: $validReasonCount');
    
    // Считаем только пропуски без уважительной причины (2 часа на занятие)
    final missedHours = missedCount * 2;
    print('Итого пропущено часов: $missedHours');
    
    return missedHours;
  }

  double _calculateGroupAttendance(String groupName) {
    // Временная логика для демонстрации - разная для каждой группы и периода
    final groupHash = groupName.hashCode.abs();
    final periodHash = _selectedPeriod.hashCode;
    
    // Базовое значение зависит от группы
    double baseAttendance = 65.0 + (groupHash % 30); // 65-95%
    
    // Модификатор в зависимости от периода
    switch (_selectedPeriod) {
      case 'Неделя':
        baseAttendance += (periodHash % 10) - 5; // -5 до +5
        break;
      case 'Месяц':
        baseAttendance += (periodHash % 8) - 4; // -4 до +4
        break;
      case 'Семестр':
        baseAttendance += (periodHash % 12) - 6; // -6 до +6
        break;
    }
    
    // Ограничиваем диапазон
    if (baseAttendance < 60) baseAttendance = 60.0;
    if (baseAttendance > 98) baseAttendance = 98.0;
    
    print('Временная логика для $groupName ($_selectedPeriod): ${baseAttendance.toStringAsFixed(1)}%');
    return baseAttendance;
  }

  Color _getAttendanceColor(double attendance) {
    if (attendance >= 95) return Colors.green;
    if (attendance >= 80) return ThemeHelper.getPrimaryColor(context);
    return Colors.red;
  }

  Future<void> _debugAllGroups() async {
    try {
      print('=== ОТЛАДКА ВСЕХ ГРУПП ===');
      final allGroupsSnapshot = await _firestore.collection('groups').get();
      print('Всего групп в БД: ${allGroupsSnapshot.docs.length}');
      
      for (var doc in allGroupsSnapshot.docs) {
        final data = doc.data();
        print('Группа: ${data['name']}');
        print('  ID: ${doc.id}');
        print('  Department: ${data['department']}');
        print('  DepartmentId: ${data['departmentId']}');
        print('  CuratorId: ${data['curatorId']}');
        print('  ---');
      }
    } catch (e) {
      print('Ошибка при загрузке всех групп: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ThemeHelper.getBackground(context),
      appBar: AppBar(
        backgroundColor: ThemeHelper.getCardColor(context),
        elevation: 0,
        title: Text(
          'Аналитика',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: ThemeHelper.getForegroundColor(context),
          ),
        ),
        centerTitle: true,
      ),
      body: _isLoading 
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : _groups.isEmpty 
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.analytics_outlined,
                        size: 64,
                        color: ThemeHelper.getMutedForeground(context),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Нет данных для аналитики',
                        style: GoogleFonts.inter(
                          fontSize: 18,
                          fontWeight: FontWeight.w500,
                          color: ThemeHelper.getMutedForeground(context),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Добавьте группы и студентов для просмотра статистики',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          color: ThemeHelper.getMutedForeground(context),
                        ),
                      ),
                    ],
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                  child: Column(
                    children: [
                      _buildPeriodSelector(),
                      const SizedBox(height: 20),
                      _buildSummaryGrid(),
                      const SizedBox(height: 20),
                      _buildTopGroupsList(),
                      const SizedBox(height: 100),
                    ],
                  ),
                ),
      bottomNavigationBar: DepartmentBottomNavigation(
        selectedIndex: _selectedIndex,
        onTap: (index) {
          setState(() {
            _selectedIndex = index;
          });
          switch (index) {
            case 0:
              Navigator.pushReplacementNamed(context, '/department_head');
              break;
            case 1:
              // Already on analytics
              break;
            case 2:
              Navigator.pushReplacementNamed(context, '/department_reports');
              break;
            case 3:
              Navigator.pushReplacementNamed(context, '/department_profile');
              break;
          }
        },
      ),
    );
  }

  Widget _buildPeriodSelector() {
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: ThemeHelper.getCardColor(context).withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          _buildPeriodTab('Неделя', _selectedPeriod == 'Неделя'),
          _buildPeriodTab('Месяц', _selectedPeriod == 'Месяц'),
          _buildPeriodTab('Семестр', _selectedPeriod == 'Семестр'),
        ],
      ),
    );
  }

  Widget _buildPeriodTab(String period, bool isActive) {
    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (mounted) {
            setState(() {
              _selectedPeriod = period;
            });
            _loadAnalyticsData();
          }
        },
        child: Container(
          height: 40,
          margin: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: isActive ? ThemeHelper.getPrimaryColor(context).withValues(alpha: 0.5) : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Center(
            child: Text(
              period,
              style: GoogleFonts.inter(
                fontSize: 15,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                color: isActive
                    ? Colors.white
                    : ThemeHelper.getMutedForeground(context),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryGrid() {
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 1.4,
      children: [
        _buildSummaryCard(
          label: 'Средняя посещаемость',
          value: '${_averageAttendance.toStringAsFixed(1)}%',
          icon: Icons.trending_up,
          iconColor: ThemeHelper.getPrimaryColor(context),
        ),
        _buildSummaryCard(
          label: 'Пропущено дней',
          value: '$_totalMissedHours',
          icon: Icons.schedule,
          iconColor: Colors.orange,
          onTap: () => _showMissedDaysDialog(),
        ),
        _buildSummaryCard(
          label: 'Всего групп',
          value: '${_groups.length}',
          icon: Icons.groups,
          iconColor: Colors.blue,
        ),
        _buildSummaryCard(
          label: 'Студентов',
          value: '${_groupStudents.values.fold(0, (sum, students) => sum + students.length)}',
          icon: Icons.people,
          iconColor: Colors.green,
        ),
      ],
    );
  }

  Widget _buildSummaryCard({
    required String label,
    required String value,
    required IconData icon,
    required Color iconColor,
    VoidCallback? onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: ThemeHelper.getCardColor(context),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: iconColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    icon,
                    color: iconColor,
                    size: 18,
                  ),
                ),
                const Spacer(),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              value,
              style: GoogleFonts.inter(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: ThemeHelper.getForegroundColor(context),
                height: 1.1,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: ThemeHelper.getMutedForeground(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttendanceChart() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ThemeHelper.getCardColor(context),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Динамика посещаемости',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: ThemeHelper.getForegroundColor(context),
                ),
              ),
              Text(
                _selectedPeriod,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: ThemeHelper.getPrimaryColor(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 40,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _buildChartColumn('Пн', 60, false),
                _buildChartColumn('Вт', 85, false),
                _buildChartColumn('Ср', 45, true),
                _buildChartColumn('Чт', 90, false),
                _buildChartColumn('Пт', 75, false),
                _buildChartColumn('Сб', 30, true),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChartColumn(String label, double height, bool isLow) {
    return Expanded(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Container(
            height: height * 0.6,
            width: double.infinity,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              color: isLow ? Colors.red.shade400 : ThemeHelper.getPrimaryColor(context),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 9,
              fontWeight: FontWeight.w500,
              color: ThemeHelper.getMutedForeground(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopGroupsList() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: ThemeHelper.getCardColor(context),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Рейтинг групп',
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: ThemeHelper.getForegroundColor(context),
                ),
              ),
              Text(
                'Все',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: ThemeHelper.getPrimaryColor(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ..._topGroups.asMap().entries.map((entry) {
            final index = entry.key;
            final groupData = entry.value;
            return _buildRatingItem(
              groupData['name'],
              '${groupData['attendance'].toStringAsFixed(0)}%',
              _getAttendanceColor(groupData['attendance'].toDouble()),
              groupData['attendance'].toDouble() / 100,
            );
          }).toList(),
        ],
      ),
    );
  }

  Widget _buildRatingItem(String groupName, String percentage, Color color, double fillWidth) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ThemeHelper.getCardColor(context),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: ThemeHelper.getCardColor(context).withValues(alpha: 0.2),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              // Название группы
              Expanded(
                child: Text(
                  groupName,
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: ThemeHelper.getForegroundColor(context),
                  ),
                ),
              ),
              // Процент с иконкой
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.trending_up,
                      color: color,
                      size: 16,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      percentage,
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Прогресс-бар showing недостача до 100%
          Container(
            height: 8,
            decoration: BoxDecoration(
              color: ThemeHelper.getInputColor(context).withValues(alpha: 0.3),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Stack(
              children: [
                // Фон 100%
                FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: 1.0,
                  child: Container(
                    decoration: BoxDecoration(
                      color: ThemeHelper.getInputColor(context).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                // Недостача (пустое пространство)
                FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: fillWidth,
                  child: Container(
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showMissedDaysDialog() {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: ThemeHelper.getCardColor(context),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          width: MediaQuery.of(context).size.width * 0.9,
          height: MediaQuery.of(context).size.height * 0.8,
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              // Заголовок
              Row(
                children: [
                  Icon(
                    Icons.schedule,
                    color: Colors.orange,
                    size: 24,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Студенты с пропусками',
                          style: GoogleFonts.inter(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: ThemeHelper.getForegroundColor(context),
                          ),
                        ),
                        Text(
                          'За текущий период',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: ThemeHelper.getMutedForeground(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(
                      Icons.close,
                      color: ThemeHelper.getMutedForeground(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              
              // Список студентов
              Expanded(
                child: FutureBuilder<List<Map<String, dynamic>>>(
                  future: _getStudentsWithMissedDays(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return Center(
                        child: CircularProgressIndicator(
                          color: ThemeHelper.getPrimaryColor(context),
                        ),
                      );
                    }
                    
                    if (!snapshot.hasData || snapshot.data!.isEmpty) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.check_circle,
                              size: 64,
                              color: Colors.green.withOpacity(0.6),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Нет студентов с пропусками',
                              style: GoogleFonts.inter(
                                fontSize: 16,
                                color: ThemeHelper.getMutedForeground(context),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'За текущий период',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                color: ThemeHelper.getMutedForeground(context),
                              ),
                            ),
                          ],
                        ),
                      );
                    }
                    
                    final students = snapshot.data!;
                    
                    return Column(
                      children: [
                        // Информационная панель
                        if (students.length >= 20)
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            margin: const EdgeInsets.only(bottom: 16),
                            decoration: BoxDecoration(
                              color: Colors.blue.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Показаны топ-20 студентов с наибольшим количеством пропусков',
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                color: Colors.blue,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        
                        // Список студентов
                        Expanded(
                          child: ListView.builder(
                            itemCount: students.length,
                            itemBuilder: (context, index) {
                              final student = students[index];
                              return Container(
                                margin: const EdgeInsets.only(bottom: 12),
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: ThemeHelper.getInputColor(context),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    // Номер в топе
                                    Container(
                                      width: 24,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        color: index < 3 ? Colors.orange : Colors.grey.withOpacity(0.3),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Center(
                                        child: Text(
                                          '${index + 1}',
                                          style: GoogleFonts.inter(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            student['name'],
                                            style: GoogleFonts.inter(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w600,
                                              color: ThemeHelper.getForegroundColor(context),
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            student['groupName'],
                                            style: GoogleFonts.inter(
                                              fontSize: 14,
                                              color: ThemeHelper.getMutedForeground(context),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: Colors.orange.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        '${student['missedDays']} дн.',
                                        style: GoogleFonts.inter(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.orange,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<List<Map<String, dynamic>>> _getStudentsWithMissedDays() async {
    List<Map<String, dynamic>> studentsWithMissedDays = [];
    
    try {
      print('🚀 Загружаем студентов с пропусками через кэшированные данные...');
      print('📊 Всего топ-групп: ${_topGroups.length}');
      
      // Используем уже загруженные данные из Cloud Function
      for (var groupData in _topGroups) {
        print('🔍 Проверяем группу: ${groupData['name']}');
        print('📋 Структура groupData: ${groupData.keys.toList()}');
        
        if (groupData['attendanceData'] != null) {
          final attendanceData = groupData['attendanceData'] as List;
          print('📋 Данных посещаемости в группе: ${attendanceData.length}');
          
          for (var studentData in attendanceData) {
            print('🔍 Структура studentData: ${studentData.keys.toList()}');
            print('👤 Студент: ${studentData['name'] ?? 'NO_NAME'}, пропусков: ${studentData['missedDays'] ?? 'NO_MISSED'}');
            
            // Защита от null значений
            final missedDays = studentData['missedDays'] as int? ?? 0;
            final studentName = studentData['name'] as String? ?? 'Неизвестный студент';
            
            if (missedDays > 0) {
              studentsWithMissedDays.add({
                'name': studentName,
                'groupName': groupData['name'],
                'missedDays': missedDays,
                'totalDays': studentData['totalDays'] ?? 0,
                'presentDays': studentData['presentDays'] ?? 0,
                'studentId': studentData['studentId'] ?? 'unknown',
              });
              print('✅ Добавлен студент с пропусками: $studentName');
            }
          }
        } else {
          print('⚠️ Нет данных attendanceData для группы ${groupData['name']}');
          print('📋 Доступные поля: ${groupData.keys.toList()}');
        }
      }
      
      // Сортируем по количеству пропусков (убывание)
      studentsWithMissedDays.sort((a, b) => b['missedDays'].compareTo(a['missedDays']));
      
      print('✅ Загрузка завершена. Найдено студентов с пропусками: ${studentsWithMissedDays.length}');
      
      return studentsWithMissedDays;
      
    } catch (e) {
      print('❌ Ошибка загрузки студентов с пропусками: $e');
      return [];
    }
  }
}
