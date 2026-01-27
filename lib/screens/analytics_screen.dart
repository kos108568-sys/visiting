import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:excel/excel.dart' as excel;
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import '../services/group_service.dart';
import '../services/daily_attendance_service.dart';
import '../models/group.dart';
import '../models/student.dart';
import '../widgets/bottom_navigation.dart';
import '../utils/theme_helper.dart';

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  final GroupService _groupService = GroupService();
  final DailyAttendanceService _attendanceService = DailyAttendanceService();
  int _selectedIndex = 2;
  
  Group? _selectedGroup;
  List<Map<String, dynamic>> _reportData = [];
  List<Map<String, dynamic>> _reportHistory = [];
  bool _isLoading = false;
  
  String _selectedPeriod = 'week';
  DateTime? _customStartDate;
  DateTime? _customEndDate;
  
  @override
  void initState() {
    super.initState();
    _loadReportHistory();
  }
  
  Future<void> _loadReportHistory() async {
    // Загрузка истории отчетов (имитация)
    setState(() {
      _reportHistory = [
        {
          'title': 'Отчет по посещаемости (Февраль)',
          'group': 'ИП-20-3',
          'format': 'PDF',
          'size': '1.2 MB',
          'date': DateTime.now().subtract(const Duration(days: 5)),
        },
        {
          'title': 'Сводка за неделю (26.02 - 03.03)',
          'group': 'ИП-20-3',
          'format': 'Excel',
          'size': '450 KB',
          'date': DateTime.now().subtract(const Duration(days: 12)),
        },
      ];
    });
  }
  
  Future<void> _generateReport() async {
    if (_selectedGroup == null) {
      _showErrorSnackBar('Выберите группу для формирования отчета');
      return;
    }
    
    setState(() {
      _isLoading = true;
      _reportData.clear();
    });
    
    try {
      DateTime startDate;
      DateTime endDate;
      
      switch (_selectedPeriod) {
        case 'week':
          final now = DateTime.now();
          startDate = now.subtract(Duration(days: now.weekday - 1));
          endDate = startDate.add(const Duration(days: 6));
          break;
        case 'month':
          final now = DateTime.now();
          startDate = DateTime(now.year, now.month, 1);
          endDate = DateTime(now.year, now.month + 1, 0);
          break;
        case 'custom':
          if (_customStartDate == null || _customEndDate == null) {
            _showErrorSnackBar('Выберите даты начала и конца периода');
            setState(() => _isLoading = false);
            return;
          }
          startDate = _customStartDate!;
          endDate = _customEndDate!;
          break;
        default:
          return;
      }
      
      final attendances = await _attendanceService.getAttendanceForDateRange(
        _selectedGroup!.id,
        startDate,
        endDate,
      );
      
      final studentsStream = _groupService.getGroupStudents(_selectedGroup!.id);
      final students = await studentsStream.first;
      final reportData = <Map<String, dynamic>>[];
      
      for (final student in students) {
        int presentDays = 0;
        int absentWithoutReason = 0;
        int absentWithReason = 0;
        
        for (final attendance in attendances) {
          final statusIndex = attendance.studentStatuses[student.id] ?? 0;
          
          switch (statusIndex) {
            case 0: // Present
              presentDays++;
              break;
            case 1: // Absent
              absentWithoutReason++;
              break;
            case 2: // Valid Reason
              absentWithReason++;
              break;
          }
        }
        
        final totalAbsent = absentWithoutReason + absentWithReason;
        final totalDays = (endDate.difference(startDate).inDays + 1);
        final attendancePercentage = totalDays > 0 
            ? (presentDays / totalDays) * 100 
            : 0.0;
        
        reportData.add({
          'student': student,
          'presentDays': presentDays,
          'absentWithoutReason': absentWithoutReason,
          'absentWithReason': absentWithReason,
          'totalAbsent': totalAbsent,
          'totalDays': totalDays,
          'attendancePercentage': attendancePercentage,
        });
      }
      
      setState(() {
        _reportData = reportData;
        _isLoading = false;
      });
      
      // Сохраняем в историю
      final newReport = {
        'title': 'Отчет по посещаемости (${_getPeriodName()})',
        'group': _selectedGroup!.name,
        'format': 'Excel',
        'size': '~${(reportData.length * 0.5).toStringAsFixed(1)} KB',
        'date': DateTime.now(),
        'data': reportData,
      };
      
      setState(() {
        _reportHistory.insert(0, newReport);
        if (_reportHistory.length > 10) {
          _reportHistory.removeLast();
        }
      });
      
      _showSuccessSnackBar('Отчет успешно сформирован');
      
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      _showErrorSnackBar('Ошибка при формировании отчета: $e');
    }
  }
  
  String _getPeriodName() {
    switch (_selectedPeriod) {
      case 'week':
        final now = DateTime.now();
        final weekStart = now.subtract(Duration(days: now.weekday - 1));
        final weekEnd = weekStart.add(const Duration(days: 6));
        return '${weekStart.day}.${weekStart.month}-${weekEnd.day}.${weekEnd.month}';
      case 'month':
        final now = DateTime.now();
        final months = ['Январь', 'Февраль', 'Март', 'Апрель', 'Май', 'Июнь', 
                     'Июль', 'Август', 'Сентябрь', 'Октябрь', 'Ноябрь', 'Декабрь'];
        return months[now.month - 1];
      case 'custom':
        if (_customStartDate != null && _customEndDate != null) {
          return '${_customStartDate!.day}.${_customStartDate!.month}-${_customEndDate!.day}.${_customEndDate!.month}';
        }
        return 'Период';
      default:
        return '';
    }
  }
  
  void _showErrorSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: ThemeHelper.getDestructive(context),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }
  
  void _showSuccessSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: ThemeHelper.getSuccess(context),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }
  
  Future<void> _exportToExcel() async {
    if (_reportData.isEmpty) {
      _showErrorSnackBar('Нет данных для экспорта');
      return;
    }
    
    try {
      final excelFile = excel.Excel.createExcel();
      final sheet = excelFile['Отчет по посещаемости'];
      
      // Заголовки
      final headers = ['ФИО студента', 'Посещений', 'Пропусков', '% посещаемости'];
      final headerStyle = excel.CellStyle(
        bold: true,
      );
      
      for (int i = 0; i < headers.length; i++) {
        final cell = sheet.cell(excel.CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0));
        cell.value = excel.TextCellValue(headers[i]);
        cell.cellStyle = headerStyle;
      }
      
      // Данные
      for (int i = 0; i < _reportData.length; i++) {
        final data = _reportData[i];
        final student = data['student'] as Student;
        final presentDays = data['presentDays'] as int;
        final totalAbsent = data['totalAbsent'] as int;
        final attendancePercentage = data['attendancePercentage'] as double;
        
        sheet.cell(excel.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: i + 1))
            .value = excel.TextCellValue(student.name);
        sheet.cell(excel.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: i + 1))
            .value = excel.IntCellValue(presentDays);
        sheet.cell(excel.CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: i + 1))
            .value = excel.IntCellValue(totalAbsent);
        sheet.cell(excel.CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: i + 1))
            .value = excel.DoubleCellValue(attendancePercentage);
      }
      
      final directory = await getApplicationDocumentsDirectory();
      final fileName = 'Отчет_посещаемости_${_selectedGroup?.name}_${DateTime.now().millisecondsSinceEpoch}.xlsx';
      final filePath = '${directory.path}/$fileName';
      
      final file = File(filePath);
      await file.writeAsBytes(excelFile.save()!);
      
      _showSuccessSnackBar('Отчет сохранен: $fileName');
      
    } catch (e) {
      _showErrorSnackBar('Ошибка при создании отчета: $e');
    }
  }
  
  void _navigateToScreen(int index) {
    switch (index) {
      case 0:
        Navigator.pushReplacementNamed(context, '/home');
        break;
      case 1:
        Navigator.pushReplacementNamed(context, '/groups');
        break;
      case 2:
        // Already on reports screen
        break;
      case 3:
        Navigator.pushReplacementNamed(context, '/profile');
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
            _buildHeader(),
            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildFiltersCard(),
                    const SizedBox(height: 24),
                    _buildReportHistory(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomNavigation(
        selectedIndex: _selectedIndex,
        onTap: (index) {
          setState(() {
            _selectedIndex = index;
          });
          _navigateToScreen(index);
        },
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
            ThemeHelper.getPrimaryColor(context).withValues(alpha: 0.1),
            ThemeHelper.getPrimaryColor(context).withValues(alpha: 0.05),
          ],
        ),
        border: Border.all(color: ThemeHelper.getBorderColor(context).withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: ThemeHelper.getCardColor(context).withValues(alpha: 0.3),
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
                  'Отчеты',
                  style: GoogleFonts.inter(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                    color: ThemeHelper.getForegroundColor(context),
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Анализ посещаемости студентов',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    color: ThemeHelper.getMutedForeground(context),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  ThemeHelper.getPrimaryColor(context),
                  ThemeHelper.getPrimaryColor(context).withValues(alpha: 0.7),
                ],
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: ThemeHelper.getPrimaryColor(context).withValues(alpha: 0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(
              Icons.bar_chart,
              color: Colors.white,
              size: 28,
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildFiltersCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: ThemeHelper.getCardColor(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: ThemeHelper.getBorderColor(context).withValues(alpha: 0.5)),
        boxShadow: [
          BoxShadow(
            color: ThemeHelper.getCardColor(context).withValues(alpha: 0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildGroupSelector(),
          const SizedBox(height: 20),
          _buildPeriodSelector(),
          const SizedBox(height: 12),
          _buildGenerateButton(),
        ],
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
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: ThemeHelper.getForegroundColor(context),
          ),
        ),
        const SizedBox(height: 8),
        StreamBuilder<List<Group>>(
          stream: _groupService.getCuratorGroups(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return _buildSelectInput('Загрузка...', Icons.keyboard_arrow_down);
            }
            
            final groups = snapshot.data ?? [];
            
            if (groups.isEmpty) {
              return _buildSelectInput('Нет доступных групп', Icons.keyboard_arrow_down);
            }
            
            return GestureDetector(
              onTap: () => _showGroupSelector(groups),
              child: _buildSelectInput(
                _selectedGroup?.name ?? 'Выберите группу',
                Icons.keyboard_arrow_down,
              ),
            );
          },
        ),
      ],
    );
  }
  
  Widget _buildSelectInput(String text, IconData icon) {
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: ThemeHelper.getInputColor(context),
        border: Border.all(
          color: ThemeHelper.getBorderColor(context),
          width: 1,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: GoogleFonts.inter(
                fontSize: 15,
                color: ThemeHelper.getForegroundColor(context),
              ),
            ),
          ),
          Icon(
            icon,
            color: ThemeHelper.getMutedForeground(context),
            size: 20,
          ),
        ],
      ),
    );
  }
  
  void _showGroupSelector(List<Group> groups) {
    showModalBottomSheet(
      context: context,
      backgroundColor: ThemeHelper.getCardColor(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Выберите группу',
                style: GoogleFonts.inter(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: ThemeHelper.getForegroundColor(context),
                ),
              ),
              const SizedBox(height: 16),
              ...groups.map((group) => ListTile(
                title: Text(
                  group.name,
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: ThemeHelper.getForegroundColor(context),
                  ),
                ),
                onTap: () {
                  setState(() {
                    _selectedGroup = group;
                    _reportData.clear();
                  });
                  Navigator.pop(context);
                },
              )),
            ],
          ),
        );
      },
    );
  }
  
  Widget _buildPeriodSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Период',
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: ThemeHelper.getForegroundColor(context),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          height: 40,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: ThemeHelper.getInputColor(context),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: ThemeHelper.getBorderColor(context),
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: _buildPeriodOption('week', 'Неделя'),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: _buildPeriodOption('month', 'Месяц'),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: _buildPeriodOption('custom', 'Период'),
              ),
            ],
          ),
        ),
        if (_selectedPeriod == 'custom') ...[
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _buildDateField('Начало периода', _customStartDate, (date) {
                  setState(() => _customStartDate = date);
                }),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildDateField('Конец периода', _customEndDate, (date) {
                  setState(() => _customEndDate = date);
                }),
              ),
            ],
          ),
        ],
      ],
    );
  }
  
  Widget _buildPeriodOption(String value, String label) {
    final isSelected = _selectedPeriod == value;
    return GestureDetector(
      onTap: () => setState(() => _selectedPeriod = value),
      child: Container(
        height: 32,
        decoration: BoxDecoration(
          color: isSelected ? ThemeHelper.getPrimaryColor(context) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: ThemeHelper.getPrimaryColor(context).withValues(alpha: 0.2),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Center(
          child: Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: isSelected 
                  ? Colors.white
                  : ThemeHelper.getMutedForeground(context),
            ),
          ),
        ),
      ),
    );
  }
  
  Widget _buildDateField(String label, DateTime? date, Function(DateTime?) onChanged) {
    return GestureDetector(
      onTap: () async {
        final DateTime? picked = await showDatePicker(
          context: context,
          initialDate: date ?? DateTime.now(),
          firstDate: DateTime(2020),
          lastDate: DateTime.now(),
        );
        onChanged(picked);
      },
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: ThemeHelper.getInputColor(context),
          border: Border.all(
            color: ThemeHelper.getBorderColor(context),
            width: 1,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(
              Icons.calendar_today,
              color: ThemeHelper.getMutedForeground(context),
              size: 16,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                date != null 
                    ? '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}'
                    : 'Выберите дату',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  color: ThemeHelper.getForegroundColor(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildGenerateButton() {
    final isEnabled = _selectedGroup != null && 
                     (_selectedPeriod != 'custom' || 
                      (_customStartDate != null && _customEndDate != null));
    
    return GestureDetector(
      onTap: isEnabled ? _generateReport : null,
      child: Container(
        width: double.infinity,
        height: 54,
        decoration: BoxDecoration(
          gradient: isEnabled 
              ? LinearGradient(
                  colors: [
                    ThemeHelper.getPrimaryColor(context),
                    ThemeHelper.getPrimaryColor(context).withValues(alpha: 0.8),
                  ],
                )
              : null,
          color: isEnabled ? null : ThemeHelper.getCardColor(context),
          borderRadius: BorderRadius.circular(16),
          border: isEnabled 
              ? null 
              : Border.all(color: ThemeHelper.getBorderColor(context)),
          boxShadow: isEnabled
              ? [
                  BoxShadow(
                    color: ThemeHelper.getPrimaryColor(context).withValues(alpha: 0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ]
              : null,
        ),
        child: Center(
          child: _isLoading
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                )
              : Text(
                  'Сформировать отчет',
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: isEnabled ? Colors.white : ThemeHelper.getMutedForeground(context),
                  ),
                ),
        ),
      ),
    );
  }
  
  Widget _buildReportHistory() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Недавние отчеты',
          style: GoogleFonts.inter(
            fontSize: 15,
            fontWeight: FontWeight.w500,
            color: ThemeHelper.getMutedForeground(context),
          ),
        ),
        const SizedBox(height: 8),
        ..._reportHistory.map((report) => _buildHistoryItem(report)),
      ],
    );
  }
  
  Widget _buildHistoryItem(Map<String, dynamic> report) {
    return GestureDetector(
      onTap: () {
        if (report.containsKey('data')) {
          setState(() {
            _reportData = report['data'] as List<Map<String, dynamic>>;
          });
          _showReportDetails(report);
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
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
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    report['title'],
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: ThemeHelper.getForegroundColor(context),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${report['group']} • ${report['format']} • ${report['size']}',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: ThemeHelper.getMutedForeground(context),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: ThemeHelper.getPrimaryColor(context).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(
                Icons.download,
                color: ThemeHelper.getPrimaryColor(context),
                size: 20,
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  void _showReportDetails(Map<String, dynamic> report) {
    showModalBottomSheet(
      context: context,
      backgroundColor: ThemeHelper.getCardColor(context),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.8,
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    report['title'],
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: ThemeHelper.getForegroundColor(context),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(
                      Icons.close,
                      color: ThemeHelper.getForegroundColor(context),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Expanded(
                child: ListView.builder(
                  itemCount: _reportData.length,
                  itemBuilder: (context, index) {
                    final data = _reportData[index];
                    final student = data['student'] as Student;
                    final attendancePercentage = data['attendancePercentage'] as double;
                    final presentDays = data['presentDays'] as int;
                    final totalAbsent = data['totalAbsent'] as int;
                    
                    Color statusColor;
                    if (attendancePercentage >= 90) {
                      statusColor = ThemeHelper.getSuccess(context);
                    } else if (attendancePercentage >= 70) {
                      statusColor = ThemeHelper.getWarning(context);
                    } else {
                      statusColor = ThemeHelper.getDestructive(context);
                    }
                    
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: ThemeHelper.getCardColor(context),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: ThemeHelper.getBorderColor(context).withValues(alpha: 0.5)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: statusColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Icon(
                              attendancePercentage >= 90 
                                  ? Icons.check_circle
                                  : attendancePercentage >= 70
                                      ? Icons.warning
                                      : Icons.cancel,
                              color: statusColor,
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
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: ThemeHelper.getForegroundColor(context),
                                  ),
                                ),
                                Text(
                                  'Посещений: $presentDays • Пропусков: $totalAbsent',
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
                              color: statusColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '${attendancePercentage.toStringAsFixed(1)}%',
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: statusColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    _exportToExcel();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ThemeHelper.getPrimaryColor(context),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 0,
                  ),
                  child: Text(
                    'Экспорт в Excel',
                    style: GoogleFonts.inter(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
