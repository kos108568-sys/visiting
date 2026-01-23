import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:excel/excel.dart' as excel;
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import '../utils/theme_helper.dart';
import '../services/group_service.dart';
import '../services/daily_attendance_service.dart';
import '../services/chart_service.dart';
import '../models/group.dart';
import '../models/student.dart';
import '../models/attendance.dart';
import '../widgets/bottom_navigation.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  final GroupService _groupService = GroupService();
  final DailyAttendanceService _attendanceService = DailyAttendanceService();
  int _selectedIndex = 2;
  
  Group? _selectedGroup;
  List<Map<String, dynamic>> _reportData = [];
  List<Map<String, dynamic>> _filteredReportData = [];
  bool _isLoading = false;
  
  String _selectedPeriod = 'week';
  DateTime? _customStartDate;
  DateTime? _customEndDate;
  
  // Управление графиками для оптимизации
  bool _showAttendanceChart = false;
  bool _showWeeklyChart = false;
  bool _showTrendChart = false;
  bool _chartsLoading = false;
  
  @override
  void initState() {
    super.initState();
    _loadGroups();
  }
  
  @override
  void dispose() {
    super.dispose();
  }
  
  Future<void> _loadGroups() async {
    // Используем StreamBuilder для загрузки групп
  }
  
  Future<void> _generateReport() async {
    if (_selectedGroup == null) return;
    
    setState(() {
      _isLoading = true;
      _reportData.clear();
      _filteredReportData.clear();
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
          if (_customStartDate == null || _customEndDate == null) return;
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
        
        // Проходим по всем записям посещаемости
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
        _filteredReportData = reportData;
        _isLoading = false;
      });
      
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      print('Error generating report: $e');
    }
  }
  
  Future<void> _exportToExcel() async {
    if (_reportData.isEmpty) return;
    
    try {
      final excelFile = excel.Excel.createExcel();
      final sheet = excelFile['Отчет по посещаемости'];
      
      final headers = ['ФИО студента', 'Посещений', 'Пропусков', '% посещаемости'];
      final headerStyle = excel.CellStyle(bold: true);
      
      for (int i = 0; i < headers.length; i++) {
        final cell = sheet.cell(excel.CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0));
        cell.value = excel.TextCellValue(headers[i]);
        cell.cellStyle = headerStyle;
      }
      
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
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Отчет сохранен: $fileName'),
          backgroundColor: ThemeHelper.getSuccess(context),
        ),
      );
      
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Ошибка при создании отчета: $e'),
          backgroundColor: ThemeHelper.getDestructive(context),
        ),
      );
    }
  }
  
  void _toggleChart(String chartType) async {
    setState(() {
      _chartsLoading = true;
    });
    
    await Future.delayed(const Duration(milliseconds: 500));
    
    setState(() {
      switch (chartType) {
        case 'attendance':
          _showAttendanceChart = !_showAttendanceChart;
          break;
        case 'weekly':
          _showWeeklyChart = !_showWeeklyChart;
          break;
        case 'trend':
          _showTrendChart = !_showTrendChart;
          break;
      }
      _chartsLoading = false;
    });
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
            _buildCleanHeader(),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _buildSelectionCard(),
                    const SizedBox(height: 16),
                    _buildCleanGenerateButton(),
                    const SizedBox(height: 16),
                    
                    if (_reportData.isNotEmpty) ...[
                      _buildResultsHeader(),
                      const SizedBox(height: 16),
                      _buildChartsSection(),
                      const SizedBox(height: 16),
                      _buildStudentsList(),
                    ] else if (!_isLoading) ...[
                      _buildEmptyState(),
                    ],
                    
                    if (_isLoading) ...[
                      const SizedBox(height: 100),
                      _buildLoadingState(),
                    ],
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
  
  Widget _buildCleanHeader() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: ThemeHelper.getCardColor(context),
        border: Border(
          bottom: BorderSide(
            color: ThemeHelper.getBorderColor(context),
            width: 0.5,
          ),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: ThemeHelper.getPrimaryColor(context).withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.analytics_outlined,
              color: ThemeHelper.getPrimaryColor(context),
              size: 20,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Отчеты',
                  style: GoogleFonts.inter(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: ThemeHelper.getForegroundColor(context),
                  ),
                ),
                if (_selectedGroup != null)
                  Text(
                    _selectedGroup!.name,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      color: ThemeHelper.getMutedForeground(context),
                    ),
                  ),
              ],
            ),
          ),
          if (_reportData.isNotEmpty)
            IconButton(
              onPressed: _exportToExcel,
              icon: Icon(
                Icons.download_outlined,
                color: ThemeHelper.getPrimaryColor(context),
              ),
              style: IconButton.styleFrom(
                backgroundColor: ThemeHelper.getPrimaryColor(context).withOpacity(0.1),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
        ],
      ),
    );
  }
  
  Widget _buildSelectionCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: ThemeHelper.getCardColor(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: ThemeHelper.getBorderColor(context),
          width: 0.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Параметры отчета',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: ThemeHelper.getForegroundColor(context),
            ),
          ),
          const SizedBox(height: 16),
          
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: ThemeHelper.getInputColor(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _selectedGroup == null 
                    ? ThemeHelper.getBorderColor(context)
                    : ThemeHelper.getPrimaryColor(context),
              ),
            ),
            child: StreamBuilder<List<Group>>(
              stream: _groupService.getCuratorGroups(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Text(
                    'Загрузка групп...',
                    style: GoogleFonts.inter(
                      color: ThemeHelper.getMutedForeground(context),
                    ),
                  );
                }
                
                final groups = snapshot.data ?? [];
                
                if (groups.isEmpty) {
                  return Text(
                    'Нет доступных групп',
                    style: GoogleFonts.inter(
                      color: ThemeHelper.getMutedForeground(context),
                    ),
                  );
                }
                
                return DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    key: ValueKey(_selectedGroup?.id ?? 'no_group'),
                    value: _selectedGroup?.id,
                    hint: Text(
                      'Выберите группу',
                      style: GoogleFonts.inter(
                        color: ThemeHelper.getMutedForeground(context),
                      ),
                    ),
                    isExpanded: true,
                    items: groups.map((group) {
                      return DropdownMenuItem<String>(
                        key: ValueKey(group.id),
                        value: group.id,
                        child: Text(
                          group.name,
                          style: GoogleFonts.inter(
                            color: ThemeHelper.getForegroundColor(context),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      );
                    }).toList(),
                    onChanged: (String? groupId) {
                      final selectedGroup = groups.firstWhere(
                        (g) => g.id == groupId,
                        orElse: () => groups.first,
                      );
                      setState(() {
                        _selectedGroup = selectedGroup;
                        _reportData.clear();
                        _filteredReportData.clear();
                      });
                    },
                  ),
                );
              },
            ),
          ),
          
          const SizedBox(height: 12),
          
          Row(
            children: [
              Expanded(
                child: _buildPeriodChip('week', 'Неделя'),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildPeriodChip('month', 'Месяц'),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _buildPeriodChip('custom', 'Период'),
              ),
            ],
          ),
          
          if (_selectedPeriod == 'custom') ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildDateField(
                    'Начало',
                    _customStartDate,
                    (date) => setState(() => _customStartDate = date),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildDateField(
                    'Конец',
                    _customEndDate,
                    (date) => setState(() => _customEndDate = date),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
  
  Widget _buildPeriodChip(String value, String label) {
    final isSelected = _selectedPeriod == value;
    return GestureDetector(
      onTap: () => setState(() => _selectedPeriod = value),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected 
              ? ThemeHelper.getPrimaryColor(context)
              : ThemeHelper.getInputColor(context),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected 
                ? ThemeHelper.getPrimaryColor(context)
                : ThemeHelper.getBorderColor(context),
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: isSelected 
                ? Colors.white
                : ThemeHelper.getForegroundColor(context),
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
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: ThemeHelper.getInputColor(context),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: ThemeHelper.getBorderColor(context),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 12,
                color: ThemeHelper.getMutedForeground(context),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              date != null 
                  ? '${date.day}.${date.month}.${date.year}'
                  : 'Выберите дату',
              style: GoogleFonts.inter(
                fontSize: 14,
                color: ThemeHelper.getForegroundColor(context),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildCleanGenerateButton() {
    final isEnabled = _selectedGroup != null && 
                     (_selectedPeriod != 'custom' || 
                      (_customStartDate != null && _customEndDate != null));
    
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: ElevatedButton(
        onPressed: isEnabled ? _generateReport : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: isEnabled 
              ? ThemeHelper.getPrimaryColor(context)
              : ThemeHelper.getMutedForeground(context).withOpacity(0.3),
          foregroundColor: isEnabled ? Colors.white : ThemeHelper.getMutedForeground(context),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          elevation: isEnabled ? 2 : 0,
        ),
        child: _isLoading
            ? SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: isEnabled ? Colors.white : ThemeHelper.getMutedForeground(context),
                ),
              )
            : Text(
                'Сформировать отчет',
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
      ),
    );
  }
  
  Widget _buildResultsHeader() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: ThemeHelper.getPrimaryColor(context).withOpacity(0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: ThemeHelper.getPrimaryColor(context).withOpacity(0.2),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.check_circle_outline,
            color: ThemeHelper.getPrimaryColor(context),
            size: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Отчет сформирован',
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: ThemeHelper.getPrimaryColor(context),
              ),
            ),
          ),
          Text(
            '${_filteredReportData.length} студентов',
            style: GoogleFonts.inter(
              fontSize: 14,
              color: ThemeHelper.getMutedForeground(context),
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.all(40),
      child: Column(
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: ThemeHelper.getMutedForeground(context).withOpacity(0.1),
              borderRadius: BorderRadius.circular(40),
            ),
            child: Icon(
              Icons.analytics_outlined,
              color: ThemeHelper.getMutedForeground(context),
              size: 40,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Выберите параметры и сформируйте отчет',
            style: GoogleFonts.inter(
              fontSize: 16,
              color: ThemeHelper.getForegroundColor(context),
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'Отобразится статистика посещаемости по выбранной группе',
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
  
  Widget _buildLoadingState() {
    return Container(
      padding: const EdgeInsets.all(20),
      child: Column(
        children: [
          CircularProgressIndicator(
            color: ThemeHelper.getPrimaryColor(context),
          ),
          const SizedBox(height: 16),
          Text(
            'Формирование отчета...',
            style: GoogleFonts.inter(
              fontSize: 16,
              color: ThemeHelper.getMutedForeground(context),
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildChartsSection() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: ThemeHelper.getCardColor(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: ThemeHelper.getBorderColor(context).withOpacity(0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Графики посещаемости',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: ThemeHelper.getForegroundColor(context),
            ),
          ),
          const SizedBox(height: 16),
          
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _buildChartButton(
                icon: Icons.pie_chart,
                title: 'Общая посещаемость',
                subtitle: 'Круговая диаграмма',
                isVisible: _showAttendanceChart,
                onTap: () => _toggleChart('attendance'),
              ),
              _buildChartButton(
                icon: Icons.bar_chart,
                title: 'По дням недели',
                subtitle: 'Столбчатая диаграмма',
                isVisible: _showWeeklyChart,
                onTap: () => _toggleChart('weekly'),
              ),
              _buildChartButton(
                icon: Icons.trending_up,
                title: 'Динамика',
                subtitle: 'Линейный график',
                isVisible: _showTrendChart,
                onTap: () => _toggleChart('trend'),
              ),
            ],
          ),
          
          const SizedBox(height: 20),
          
          if (_chartsLoading)
            Container(
              height: 200,
              child: Center(
                child: CircularProgressIndicator(
                  color: ThemeHelper.getPrimaryColor(context),
                ),
              ),
            ),
          
          if (_showAttendanceChart && !_chartsLoading)
            _buildAttendanceChart(),
          
          if (_showWeeklyChart && !_chartsLoading)
            _buildWeeklyChart(),
            
          if (_showTrendChart && !_chartsLoading)
            _buildTrendChart(),
        ],
      ),
    );
  }
  
  Widget _buildChartButton({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool isVisible,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: (MediaQuery.of(context).size.width - 80) / 2,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isVisible 
              ? ThemeHelper.getPrimaryColor(context).withOpacity(0.1)
              : ThemeHelper.getCardColor(context),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isVisible 
                ? ThemeHelper.getPrimaryColor(context)
                : ThemeHelper.getBorderColor(context),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  icon,
                  color: isVisible 
                      ? ThemeHelper.getPrimaryColor(context)
                      : ThemeHelper.getMutedForeground(context),
                  size: 20,
                ),
                const Spacer(),
                if (isVisible)
                  Icon(
                    Icons.check_circle,
                    color: ThemeHelper.getPrimaryColor(context),
                    size: 16,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: isVisible 
                    ? ThemeHelper.getPrimaryColor(context)
                    : ThemeHelper.getForegroundColor(context),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: GoogleFonts.inter(
                fontSize: 12,
                color: ThemeHelper.getMutedForeground(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildAttendanceChart() {
    List<Attendance> allAttendances = [];
    
    for (final data in _reportData) {
      final student = data['student'] as Student;
      final presentDays = data['presentDays'] as int;
      final absentWithoutReason = data['absentWithoutReason'] as int;
      final absentWithReason = data['absentWithReason'] as int;
      
      for (int i = 0; i < presentDays; i++) {
        allAttendances.add(Attendance(
          id: '${student.id}_present_$i',
          groupId: _selectedGroup?.id ?? '',
          studentId: student.id,
          status: AttendanceStatus.present,
          date: DateTime.now().subtract(Duration(days: i)),
          createdAt: DateTime.now(),
        ));
      }
      
      for (int i = 0; i < absentWithoutReason; i++) {
        allAttendances.add(Attendance(
          id: '${student.id}_absent_$i',
          groupId: _selectedGroup?.id ?? '',
          studentId: student.id,
          status: AttendanceStatus.absent,
          date: DateTime.now().subtract(Duration(days: i + presentDays)),
          createdAt: DateTime.now(),
        ));
      }
      
      for (int i = 0; i < absentWithReason; i++) {
        allAttendances.add(Attendance(
          id: '${student.id}_valid_$i',
          groupId: _selectedGroup?.id ?? '',
          studentId: student.id,
          status: AttendanceStatus.validReason,
          date: DateTime.now().subtract(Duration(days: i + presentDays + absentWithoutReason)),
          createdAt: DateTime.now(),
        ));
      }
    }
    
    return ChartService.buildAttendanceChart(allAttendances, 'Общая посещаемость');
  }
  
  Widget _buildWeeklyChart() {
    List<Attendance> allAttendances = [];
    
    for (final data in _reportData) {
      final student = data['student'] as Student;
      final presentDays = data['presentDays'] as int;
      
      for (int i = 0; i < presentDays; i++) {
        allAttendances.add(Attendance(
          id: '${student.id}_present_$i',
          groupId: _selectedGroup?.id ?? '',
          studentId: student.id,
          status: AttendanceStatus.present,
          date: DateTime.now().subtract(Duration(days: i)),
          createdAt: DateTime.now(),
        ));
      }
    }
    
    return ChartService.buildWeeklyChart(allAttendances, 'Посещаемость по дням недели');
  }
  
  Widget _buildTrendChart() {
    List<Attendance> allAttendances = [];
    
    for (final data in _reportData) {
      final student = data['student'] as Student;
      final presentDays = data['presentDays'] as int;
      
      for (int i = 0; i < presentDays; i++) {
        allAttendances.add(Attendance(
          id: '${student.id}_present_$i',
          groupId: _selectedGroup?.id ?? '',
          studentId: student.id,
          status: AttendanceStatus.present,
          date: DateTime.now().subtract(Duration(days: i)),
          createdAt: DateTime.now(),
        ));
      }
    }
    
    return ChartService.buildTrendChart(allAttendances, 'Динамика посещаемости');
  }
  
  Widget _buildStudentsList() {
    final displayData = _filteredReportData.isNotEmpty ? _filteredReportData : _reportData;
    
    return Container(
      decoration: BoxDecoration(
        color: ThemeHelper.getCardColor(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: ThemeHelper.getBorderColor(context),
          width: 0.5,
        ),
      ),
      child: Column(
        children: displayData.map((data) => _buildCleanStudentItem(data)).toList(),
      ),
    );
  }
  
  Widget _buildCleanStudentItem(Map<String, dynamic> data) {
    final student = data['student'] as Student;
    final attendancePercentage = data['attendancePercentage'] as double;
    final presentDays = data['presentDays'] as int;
    final totalAbsent = data['totalAbsent'] as int;
    
    Color statusColor;
    IconData statusIcon;
    
    if (attendancePercentage >= 80) {
      statusColor = ThemeHelper.getSuccess(context);
      statusIcon = Icons.check_circle;
    } else if (attendancePercentage >= 60) {
      statusColor = Colors.orange;
      statusIcon = Icons.warning;
    } else {
      statusColor = ThemeHelper.getDestructive(context);
      statusIcon = Icons.cancel;
    }
    
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: ThemeHelper.getBorderColor(context),
            width: 0.5,
          ),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(
              statusIcon,
              color: statusColor,
              size: 20,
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
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: ThemeHelper.getForegroundColor(context),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Посещений: $presentDays • Пропусков: $totalAbsent',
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
              color: statusColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '${attendancePercentage.toStringAsFixed(1)}%',
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: statusColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
