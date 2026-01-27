import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/theme_helper.dart';
import '../models/group.dart';
import '../services/department_service.dart';
import '../widgets/department_bottom_navigation.dart';
import 'group_attendance_detail_screen.dart';

class DepartmentHeadScreen extends StatefulWidget {
  const DepartmentHeadScreen({super.key});

  @override
  State<DepartmentHeadScreen> createState() => _DepartmentHeadScreenState();
}

class _DepartmentHeadScreenState extends State<DepartmentHeadScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final DepartmentService _departmentService = DepartmentService();
  
  List<Group> _allGroups = [];
  List<Group> _filteredGroups = [];
  List<Group> _submittedGroups = [];
  bool _isLoading = true;
  String _searchQuery = '';
  String _departmentName = 'Отделение';
  String _userName = 'Заведующий';
  Map<String, dynamic> _statistics = {};
  Map<String, String> _curatorNames = {};
  Map<String, int> _groupAbsentCount = {};
  String _selectedFilter = 'all'; // all, submitted, pending
  
  @override
  void initState() {
    super.initState();
    _loadDepartmentData();
  }
  
  Future<void> _loadDepartmentData() async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;
      
      // Получаем информацию о пользователе
      final userDoc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      final userData = userDoc.data();
      final departmentId = userData?['departmentId'] as String?;
      final department = userData?['department'] as String?;
      final fullName = userData?['fullName'] as String?;
      
      // Устанавливаем имя пользователя
      _userName = fullName ?? 'Заведующий';
      
      // Сначала пробуем найти группы по departmentId
      List<Group> groups = [];
      
      if (departmentId != null) {
        try {
          groups = await _departmentService.getDepartmentGroups(departmentId);
        } catch (e) {
          // Игнорируем ошибку
        }
      }
      
      // Если группы не найдены, пробуем искать по названию отдела (с разными вариантами)
      if (groups.isEmpty && department != null) {
        // Пробуем разные варианты названия отдела
        final departmentVariants = [
          department,
          department.replaceAll('ых', 'ых'),
          department.replaceAll('ых', 'их'),
          department.replaceAll('Информационные технологии', 'Информационных технологий'),
          department.replaceAll('Информационных технологий', 'Информационные технологии'),
        ];
        
        for (String deptVariant in departmentVariants) {
          try {
            final groupsSnapshot = await FirebaseFirestore.instance
                .collection('groups')
                .where('department', isEqualTo: deptVariant)
                .get();
            
            final foundGroups = groupsSnapshot.docs.map((doc) {
              return Group.fromFirestore(doc.data() as Map<String, dynamic>, doc.id);
            }).toList();
            
            if (foundGroups.isNotEmpty) {
              groups = foundGroups;
              break;
            }
          } catch (e) {
            // Продолжаем со следующим вариантом
          }
        }
      }
      
      // Загружаем данные о посещаемости для каждой группы
      Map<String, int> groupAbsentCount = {};
      Map<String, String> curatorNames = {};
      
      for (var group in groups) {
        try {
          // Загружаем имя куратора
          if (group.curatorId.isNotEmpty) {
            try {
              final curatorDoc = await FirebaseFirestore.instance
                  .collection('users')
                  .doc(group.curatorId)
                  .get();
              
              if (curatorDoc.exists) {
                final curatorData = curatorDoc.data() as Map<String, dynamic>;
                curatorNames[group.id] = curatorData['fullName'] as String? ?? 'Не назначен';
              } else {
                curatorNames[group.id] = 'Не назначен';
              }
            } catch (e) {
              curatorNames[group.id] = 'Не назначен';
            }
          } else {
            curatorNames[group.id] = 'Не назначен';
          }
          
          final todayString = '${DateTime.now().year.toString().padLeft(4, '0')}-${DateTime.now().month.toString().padLeft(2, '0')}-${DateTime.now().day.toString().padLeft(2, '0')}';
          
          final docSnapshot = await FirebaseFirestore.instance
              .collection('groups')
              .doc(group.id)
              .collection('attendance')
              .doc(todayString)
              .get();
          
          if (docSnapshot.exists) {
            final data = docSnapshot.data() as Map<String, dynamic>;
            final studentStatuses = data['studentStatuses'] as Map<String, dynamic>? ?? {};
            
            int absentCount = 0;
            for (var status in studentStatuses.values) {
              if (status == 1 || status == 2) absentCount++;
            }
            
            groupAbsentCount[group.id] = absentCount;
          } else {
            groupAbsentCount[group.id] = 0;
          }
        } catch (e) {
          groupAbsentCount[group.id] = 0;
          curatorNames[group.id] = 'Не назначен';
        }
      }
      
      // Разделяем группы на сдавшие и не сдавшие отчет
      List<Group> submittedGroups = [];
      List<Group> pendingGroups = [];
      
      for (var group in groups) {
        if (groupAbsentCount[group.id] != null && groupAbsentCount[group.id]! > 0) {
          submittedGroups.add(group);
        } else {
          pendingGroups.add(group);
        }
      }
      
      // Сортируем группы по имени
      submittedGroups.sort((a, b) => a.name.compareTo(b.name));
      pendingGroups.sort((a, b) => a.name.compareTo(b.name));
      
      if (mounted) {
        setState(() {
          _allGroups = groups;
          _filteredGroups = [...pendingGroups, ...submittedGroups];
          _submittedGroups = submittedGroups;
          _departmentName = department ?? 'Отделение';
          _isLoading = false;
          _groupAbsentCount = groupAbsentCount;
          _curatorNames = curatorNames;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }
  
  void _filterGroups(String query) {
    setState(() {
      _searchQuery = query.toLowerCase();
      _applyFiltersAndSort();
    });
  }
  
  void _applyFiltersAndSort() {
    List<Group> filtered = _allGroups.where((group) {
      // Фильтр по поиску
      final matchesSearch = group.name.toLowerCase().contains(_searchQuery);
      
      // Фильтр по статусу
      final isSubmitted = _hasReportToday(group);
      final matchesFilter = switch (_selectedFilter) {
        'all' => true,
        'submitted' => isSubmitted,
        'pending' => !isSubmitted,
        _ => true,
      };
      
      return matchesSearch && matchesFilter;
    }).toList();
    
    // Сортировка: сданные группы всегда внизу
    filtered.sort((a, b) {
      final isSubmittedA = _hasReportToday(a);
      final isSubmittedB = _hasReportToday(b);
      
      // Если оба сданы или оба не сданы - сортируем по названию
      if (isSubmittedA == isSubmittedB) {
        return a.name.compareTo(b.name);
      }
      
      // Не сданные группы идут первыми
      return isSubmittedA ? 1 : -1;
    });
    
    setState(() {
      _filteredGroups = filtered;
    });
  }
  
  void _updateFilter(String filter) {
    setState(() {
      _selectedFilter = filter;
      _applyFiltersAndSort();
    });
  }
  
  bool _hasReportToday(Group group) {
    // Используем реальные данные о сданных отчетах
    return _submittedGroups.contains(group);
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ThemeHelper.getBackground(context),
      body: SafeArea(
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeader(),
                    const SizedBox(height: 16),
                    _buildDateCard(),
                    const SizedBox(height: 20),
                    _buildStatsOverview(),
                    const SizedBox(height: 20),
                    _buildSearchBar(),
                    const SizedBox(height: 8),
                    _buildGroupsList(),
                  ],
                ),
              ),
      ),
      bottomNavigationBar: DepartmentBottomNavigation(
        selectedIndex: 0,
        onTap: (index) {
          switch (index) {
            case 0:
              // Already on main screen
              break;
            case 1:
              Navigator.pushReplacementNamed(context, '/department_analytics');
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

  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            ThemeHelper.getPrimaryColor(context).withValues(alpha: 0.1),
            ThemeHelper.getPrimaryColor(context).withValues(alpha: 0.05),
          ],
        ),
        border: Border.all(color: ThemeHelper.getBorderColor(context).withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: ThemeHelper.getCardColor(context).withValues(alpha: 0.3),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _userName,
            style: GoogleFonts.inter(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: ThemeHelper.getForegroundColor(context),
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _departmentName,
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: ThemeHelper.getMutedForeground(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateCard() {
    final now = DateTime.now();
    final day = now.day;
    final month = _getMonthName(now.month);
    final weekday = _getWeekdayName(now.weekday);
    
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ThemeHelper.getCardColor(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ThemeHelper.getBorderColor(context).withValues(alpha: 0.5)),
        boxShadow: [
          BoxShadow(
            color: ThemeHelper.getCardColor(context).withValues(alpha: 0.3),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  ThemeHelper.getPrimaryColor(context),
                  ThemeHelper.getPrimaryColor(context).withValues(alpha: 0.8),
                ],
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                Text(
                  '$day',
                  style: GoogleFonts.inter(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                Text(
                  month.substring(0, 3).toUpperCase(),
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Сегодня',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: ThemeHelper.getMutedForeground(context),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$weekday, $day $month ${now.year}',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: ThemeHelper.getForegroundColor(context),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: ThemeHelper.getPrimaryColor(context).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              Icons.calendar_today,
              color: ThemeHelper.getPrimaryColor(context),
              size: 20,
            ),
          ),
        ],
      ),
    );
  }

  String _getMonthName(int month) {
    const months = [
      'января', 'февраля', 'марта', 'апреля', 'мая', 'июня',
      'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря'
    ];
    return months[month - 1];
  }

  String _getWeekdayName(int weekday) {
    const weekdays = [
      'Понедельник', 'Вторник', 'Среда', 'Четверг', 'Пятница', 'Суббота', 'Воскресенье'
    ];
    return weekdays[weekday - 1];
  }

  Widget _buildStatsOverview() {
    return Row(
      children: [
        Expanded(
          child: _buildStatCard(
            'Всего групп',
            '${_allGroups.length}',
            Icons.groups,
            ThemeHelper.getPrimaryColor(context),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildStatCard(
            'Сдали отчет',
            '${_submittedGroups.length}',
            Icons.check_circle,
            ThemeHelper.getSuccess(context),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: GestureDetector(
            onTap: _showPendingGroupsDialog,
            child: _buildStatCard(
              'Не сдали',
              '${_allGroups.length - _submittedGroups.length}',
              Icons.pending,
              ThemeHelper.getDestructive(context),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ThemeHelper.getCardColor(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ThemeHelper.getBorderColor(context).withValues(alpha: 0.5)),
        boxShadow: [
          BoxShadow(
            color: ThemeHelper.getCardColor(context).withValues(alpha: 0.3),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(
            icon,
            color: color,
            size: 24,
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: GoogleFonts.inter(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: ThemeHelper.getForegroundColor(context),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: ThemeHelper.getMutedForeground(context),
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      decoration: BoxDecoration(
        color: ThemeHelper.getCardColor(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: ThemeHelper.getBorderColor(context).withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 3,
            child: TextField(
              onChanged: _filterGroups,
              decoration: InputDecoration(
                hintText: 'Поиск группы...',
                hintStyle: GoogleFonts.inter(
                  color: ThemeHelper.getMutedForeground(context),
                ),
                prefixIcon: Icon(
                  Icons.search,
                  color: ThemeHelper.getMutedForeground(context),
                ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
              style: GoogleFonts.inter(
                color: ThemeHelper.getForegroundColor(context),
              ),
            ),
          ),
          Container(
            width: 1,
            height: 40,
            color: ThemeHelper.getBorderColor(context).withValues(alpha: 0.3),
          ),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _selectedFilter,
                onChanged: (value) => _updateFilter(value!),
                isExpanded: true,
                items: const [
                  DropdownMenuItem(value: 'all', child: Text('Все группы')),
                  DropdownMenuItem(value: 'submitted', child: Text('Сдано')),
                  DropdownMenuItem(value: 'pending', child: Text('Ожидает')),
                ],
                style: GoogleFonts.inter(
                  color: ThemeHelper.getForegroundColor(context),
                ),
                icon: Icon(
                  Icons.filter_list,
                  color: ThemeHelper.getMutedForeground(context),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGroupsList() {
    if (_filteredGroups.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: ThemeHelper.getCardColor(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: ThemeHelper.getBorderColor(context).withValues(alpha: 0.5)),
        ),
        child: Column(
          children: [
            Icon(
              Icons.search_off,
              size: 48,
              color: ThemeHelper.getMutedForeground(context).withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              'Группы не найдены',
              style: GoogleFonts.inter(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: ThemeHelper.getForegroundColor(context),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Попробуйте изменить параметры поиска или фильтра',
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
      children: _filteredGroups.map((group) => _buildGroupCard(group)).toList(),
    );
  }

  Widget _buildGroupCard(Group group) {
    final isSubmitted = _submittedGroups.contains(group);
    final absentCount = _groupAbsentCount[group.id] ?? 0;
    
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: ThemeHelper.getCardColor(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isSubmitted 
              ? ThemeHelper.getSuccess(context).withValues(alpha: 0.3)
              : ThemeHelper.getDestructive(context).withValues(alpha: 0.3),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: ThemeHelper.getCardColor(context).withValues(alpha: 0.3),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            if (isSubmitted) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => GroupAttendanceDetailScreen(
                    date: DateTime.now(),
                    group: group,
                  ),
                ),
              );
            }
          },
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            group.name,
                            style: GoogleFonts.inter(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: ThemeHelper.getForegroundColor(context),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(
                                Icons.person_outline,
                                size: 16,
                                color: ThemeHelper.getMutedForeground(context),
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  'Куратор: ${_curatorNames[group.id] ?? 'Не назначен'}',
                                  style: GoogleFonts.inter(
                                    fontSize: 14,
                                    color: ThemeHelper.getMutedForeground(context),
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    _buildStatusBadge(isSubmitted),
                  ],
                ),
                if (isSubmitted && absentCount > 0) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: ThemeHelper.getPrimaryColor(context).withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.warning_amber,
                          size: 16,
                          color: ThemeHelper.getDestructive(context),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Отсутствуют: $absentCount студентов',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: ThemeHelper.getDestructive(context),
                          ),
                        ),
                        const Spacer(),
                        Icon(
                          Icons.arrow_forward_ios,
                          size: 16,
                          color: ThemeHelper.getMutedForeground(context),
                        ),
                      ],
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

  Widget _buildStatusBadge(bool isSubmitted) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isSubmitted
              ? [
                  ThemeHelper.getSuccess(context),
                  ThemeHelper.getSuccess(context).withValues(alpha: 0.8),
                ]
              : [
                  Colors.orange,
                  Colors.orange.withValues(alpha: 0.8),
                ],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isSubmitted ? Icons.check_circle_rounded : Icons.schedule_rounded,
            color: Colors.white,
            size: 16,
          ),
          const SizedBox(width: 6),
          Text(
            isSubmitted ? 'Сдано' : 'Ожидание',
            style: GoogleFonts.inter(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Colors.white,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
    );
  }

  void _showPendingGroupsDialog() {
    final pendingGroups = _allGroups.where((group) => !_submittedGroups.contains(group)).toList();
    
    if (pendingGroups.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Все группы сдали отчеты'),
          backgroundColor: ThemeHelper.getSuccess(context),
        ),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          'Группы, не сдавшие отчет',
          style: GoogleFonts.inter(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: ThemeHelper.getForegroundColor(context),
          ),
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: pendingGroups.map((group) {
              return ListTile(
                title: Text(
                  group.name,
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: ThemeHelper.getForegroundColor(context),
                  ),
                ),
                subtitle: Text(
                  'Куратор: ${_curatorNames[group.id] ?? 'Не назначен'}',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: ThemeHelper.getMutedForeground(context),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              'Закрыть',
              style: GoogleFonts.inter(
                color: ThemeHelper.getPrimaryColor(context),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
