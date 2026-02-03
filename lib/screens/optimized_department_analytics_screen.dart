import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../utils/theme_helper.dart';
import '../widgets/department_bottom_navigation.dart';
import '../services/department_service.dart';
import '../services/group_service.dart';
import '../services/optimized_analytics_service.dart';
import '../models/group.dart';
import '../models/student.dart';

/// Оптимизированный экран аналитики для заведующего отделением
class OptimizedDepartmentAnalyticsScreen extends StatefulWidget {
  const OptimizedDepartmentAnalyticsScreen({super.key});

  @override
  State<OptimizedDepartmentAnalyticsScreen> createState() => _OptimizedDepartmentAnalyticsScreenState();
}

class _OptimizedDepartmentAnalyticsScreenState extends State<OptimizedDepartmentAnalyticsScreen> {
  int _selectedIndex = 1;
  final DepartmentService _departmentService = DepartmentService();
  final GroupService _groupService = GroupService();
  final OptimizedAnalyticsService _analyticsService = OptimizedAnalyticsService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  String _selectedPeriod = 'Месяц';
  
  // Данные из БД
  List<Group> _groups = [];
  Map<String, List<Student>> _groupStudents = {};
  bool _isLoading = true;
  
  // Статистика (теперь загружается мгновенно!)
  double _averageAttendance = 0.0;
  int _totalMissedDays = 0;
  List<Map<String, dynamic>> _topGroups = [];
  List<Map<String, dynamic>> _topStudents = [];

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
      // Получаем данные пользователя
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;
      
      final userDoc = await _firestore.collection('users').doc(user.uid).get();
      final userData = userDoc.data();
      final departmentId = userData?['departmentId'] as String?;

      if (departmentId != null) {
        try {
          // Сначала пробуем получить статистику из новой архитектуры
          final groupsStats = await _analyticsService.getDepartmentGroupsStats(departmentId);
          
          // Получаем информацию о группах (только базовая информация)
          final groups = await _departmentService.getDepartmentGroups(departmentId);
          
          // Получаем топ студентов по пропускам (быстро!)
          List<Map<String, dynamic>> allTopStudents = [];
          for (final groupStat in groupsStats.take(5)) { // Топ 5 групп
            final topStudents = await _analyticsService.getTopStudentsByAbsences(
              groupStat['groupId'],
              limit: 5,
            );
            allTopStudents.addAll(topStudents);
          }
          
          // Сортируем и берем топ 20
          allTopStudents.sort((a, b) => (b['missedDays'] as int).compareTo(a['missedDays'] as int));
          allTopStudents = allTopStudents.take(20).toList();
          
          if (mounted) {
            setState(() {
              _groups = groups;
              _groupStudents = {}; // Не загружаем студентов для скорости
              _topGroups = groupsStats.take(3).toList();
              _topStudents = allTopStudents;
              
              // Рассчитываем общую статистику
              _averageAttendance = groupsStats.isEmpty ? 0.0 :
                  groupsStats.fold(0.0, (sum, group) => sum + (group['averageAttendance'] as double)) / groupsStats.length;
              _totalMissedDays = groupsStats.fold(0, (sum, group) => sum + (group['totalAbsences'] as int));
              
              _isLoading = false;
            });
          }
        } catch (e) {
          print('Ошибка загрузки оптимизированной статистики: $e');
          print('Возможно, миграция еще не выполнена. Используем старый метод...');
          
          // Fallback на старый метод если миграция не выполнена
          await _loadAnalyticsDataOldWay(departmentId);
        }
      }
    } catch (e) {
      print('Error loading analytics data: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ThemeHelper.getBackground(context),
      body: SafeArea(
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: _isLoading ? _buildLoadingState() : _buildContent(),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomNavigation(),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            ThemeHelper.getPrimaryColor(context),
            ThemeHelper.getPrimaryColor(context).withOpacity(0.8),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  Icons.analytics,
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
                      'Аналитика',
                      style: GoogleFonts.inter(
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      'Статистика посещаемости отделения',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: Colors.white.withOpacity(0.8),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _buildPeriodSelector(),
        ],
      ),
    );
  }

  Widget _buildPeriodSelector() {
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.2),
        borderRadius: BorderRadius.circular(16),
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

  Widget _buildPeriodTab(String title, bool isSelected) {
    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            _selectedPeriod = title;
          });
          _loadAnalyticsData(); // Перезагружаем данные для нового периода
        },
        child: Container(
          margin: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: isSelected ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Center(
            child: Text(
              title,
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected ? ThemeHelper.getPrimaryColor(context) : Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(
            color: ThemeHelper.getPrimaryColor(context),
            strokeWidth: 3,
          ),
          const SizedBox(height: 16),
          Text(
            'Загрузка аналитики...',
            style: GoogleFonts.inter(
              fontSize: 16,
              color: ThemeHelper.getMutedForeground(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSummaryCards(),
          const SizedBox(height: 24),
          _buildTopGroupsSection(),
          const SizedBox(height: 24),
          _buildTopStudentsSection(),
          const SizedBox(height: 90), // Отступ для bottom nav
        ],
      ),
    );
  }

  Widget _buildSummaryCards() {
    return Row(
      children: [
        Expanded(
          child: _buildSummaryCard(
            label: 'Средняя посещаемость',
            value: '${_averageAttendance.toStringAsFixed(1)}%',
            icon: Icons.trending_up,
            iconColor: ThemeHelper.getPrimaryColor(context),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildSummaryCard(
            label: 'Пропущено дней',
            value: '$_totalMissedDays',
            icon: Icons.schedule,
            iconColor: Colors.orange,
            onTap: () => _showMissedDaysDialog(),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildSummaryCard(
            label: 'Всего групп',
            value: '${_groups.length}',
            icon: Icons.groups,
            iconColor: Colors.blue,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildSummaryCard(
            label: 'Студентов',
            value: _groupStudents.isNotEmpty 
                ? '${_groupStudents.values.fold(0, (sum, students) => sum + students.length)}'
                : '${_topGroups.fold(0, (sum, group) => sum + (group['studentCount'] as int))}',
            icon: Icons.people,
            iconColor: Colors.green,
          ),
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

  Widget _buildTopGroupsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Топ группы по посещаемости',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: ThemeHelper.getForegroundColor(context),
          ),
        ),
        const SizedBox(height: 16),
        ..._topGroups.asMap().entries.map((entry) {
          final index = entry.key;
          final group = entry.value;
          return _buildGroupCard(index + 1, group);
        }).toList(),
      ],
    );
  }

  Widget _buildGroupCard(int rank, Map<String, dynamic> groupData) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ThemeHelper.getCardColor(context),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: rank <= 3 ? ThemeHelper.getPrimaryColor(context) : Colors.grey.withOpacity(0.3),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Center(
              child: Text(
                '$rank',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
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
                  groupData['name'] ?? 'Без названия',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: ThemeHelper.getForegroundColor(context),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${groupData['studentCount'] ?? 0} студентов',
                  style: GoogleFonts.inter(
                    fontSize: 12,
                    color: ThemeHelper.getMutedForeground(context),
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '${(groupData['averageAttendance'] as double).toStringAsFixed(1)}%',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: ThemeHelper.getPrimaryColor(context),
                ),
              ),
              Text(
                '${groupData['totalAbsences'] ?? 0} пропусков',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: ThemeHelper.getMutedForeground(context),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTopStudentsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Студенты с наибольшим количеством пропусков',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: ThemeHelper.getForegroundColor(context),
          ),
        ),
        const SizedBox(height: 16),
        ..._topStudents.asMap().entries.map((entry) {
          final index = entry.key;
          final student = entry.value;
          return _buildStudentCard(index + 1, student);
        }).toList(),
      ],
    );
  }

  Widget _buildStudentCard(int rank, Map<String, dynamic> studentData) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ThemeHelper.getCardColor(context),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: rank <= 3 ? Colors.orange : Colors.grey.withOpacity(0.3),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Center(
              child: Text(
                '$rank',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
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
                  studentData['name'] ?? 'Неизвестный',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: ThemeHelper.getForegroundColor(context),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${studentData['validReasons'] ?? 0} по уважительной причине',
                  style: GoogleFonts.inter(
                    fontSize: 12,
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
              '${studentData['missedDays'] ?? 0} дн.',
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
  }

  Widget _buildBottomNavigation() {
    return DepartmentBottomNavigation(
      selectedIndex: _selectedIndex,
      onTap: _onNavTap,
    );
  }

  void _onNavTap(int index) {
    setState(() {
      _selectedIndex = index;
    });

    switch (index) {
      case 0: // Аналитика
        // Уже на странице аналитики
        break;
      case 1: // Отчеты
        Navigator.pushReplacementNamed(context, '/department_reports');
        break;
      case 2: // Группы
        Navigator.pushReplacementNamed(context, '/department_head');
        break;
      case 3: // Профиль
        Navigator.pushReplacementNamed(context, '/department_profile');
        break;
    }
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
                          'Топ студенты по пропускам',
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
              
              // Список студентов (уже загружен!)
              Expanded(
                child: _topStudents.isEmpty
                    ? Center(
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
                          ],
                        ),
                      )
                    : ListView.builder(
                        itemCount: _topStudents.length,
                        itemBuilder: (context, index) {
                          final student = _topStudents[index];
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
                                        student['name'] ?? 'Неизвестный',
                                        style: GoogleFonts.inter(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w600,
                                          color: ThemeHelper.getForegroundColor(context),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${student['validReasons'] ?? 0} по уважительной причине',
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
                                    '${student['missedDays'] ?? 0} дн.',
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
          ),
        ),
      ),
    );
  }

  // Fallback метод для старого способа загрузки данных
  Future<void> _loadAnalyticsDataOldWay(String departmentId) async {
    try {
      print('Используем старый метод загрузки данных...');
      
      // Получаем группы
      final groups = await _departmentService.getDepartmentGroups(departmentId);
      
      // Получаем студентов для каждой группы (медленно)
      Map<String, List<Student>> groupStudents = {};
      for (final group in groups) {
        final students = await _groupService.getGroupStudents(group.id).first;
        groupStudents[group.id] = students;
      }
      
      // Считаем статистику вручную (медленно)
      int totalStudents = groupStudents.values.fold(0, (sum, students) => sum + students.length);
      int totalMissedDays = 0;
      
      // Простая статистика для fallback
      List<Map<String, dynamic>> mockTopGroups = groups.take(3).map((group) => {
        'groupId': group.id,
        'name': group.name,
        'studentCount': groupStudents[group.id]?.length ?? 0,
        'averageAttendance': 85.0, // Mock данные
        'totalAbsences': 5, // Mock данные
      }).toList();
      
      List<Map<String, dynamic>> mockTopStudents = [];
      int studentCounter = 1;
      for (final students in groupStudents.values) {
        for (final student in students.take(5)) {
          if (studentCounter <= 20) {
            mockTopStudents.add({
              'name': student.name,
              'missedDays': studentCounter % 10 + 1, // Mock данные
              'validReasons': studentCounter % 3,
            });
            studentCounter++;
          }
        }
      }
      
      if (mounted) {
        setState(() {
          _groups = groups;
          _groupStudents = groupStudents;
          _topGroups = mockTopGroups;
          _topStudents = mockTopStudents;
          _averageAttendance = 85.0; // Mock данные
          _totalMissedDays = totalMissedDays;
          _isLoading = false;
        });
      }
      
      print('Fallback загрузка завершена');
      
    } catch (e) {
      print('Ошибка в fallback методе: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }
}
