import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart' as excel;
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import '../utils/theme_helper.dart';
import '../widgets/department_bottom_navigation.dart';
import '../models/group.dart';
import '../models/student.dart';
import '../services/department_service.dart';

class DepartmentReportsScreen extends StatefulWidget {
  const DepartmentReportsScreen({super.key});

  @override
  State<DepartmentReportsScreen> createState() => _DepartmentReportsScreenState();
}

class _DepartmentReportsScreenState extends State<DepartmentReportsScreen> {
  int _selectedIndex = 2;
  final DepartmentService _departmentService = DepartmentService();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  
  Group? _selectedGroup;
  String _selectedPeriod = 'Месяц';
  DateTime? _startDate;
  DateTime? _endDate;
  bool _isLoading = false;
  
  List<Group> _groups = [];
  List<Map<String, dynamic>> _reportHistory = [];
  
  @override
  void initState() {
    super.initState();
    _loadGroups();
    _loadReportHistory();
  }
  
  Future<void> _loadGroups() async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        print('Пользователь не авторизован');
        return;
      }
      
      final userDoc = await _firestore.collection('users').doc(user.uid).get();
      final userData = userDoc.data();
      final departmentId = userData?['departmentId'] as String?;
      
      if (departmentId != null) {
        final groups = await _departmentService.getDepartmentGroups(departmentId);
        if (mounted) {
          setState(() {
            // Добавляем опцию "Все группы" в начало списка
            _groups = [
              Group(id: 'all', name: 'Все группы', description: 'Сводный отчет по всем группам', curatorId: '', createdAt: DateTime.now()),
              ...groups,
            ];
          });
        }
      }
    } catch (e) {
      print('Error loading groups: $e');
    }
  }
  
  Future<void> _loadReportHistory() async {
    // Имитация истории отчетов
    setState(() {
      _reportHistory = [
        {
          'name': 'Отчет_ИС-23-4_Март.xlsx',
          'date': 'Сегодня, 14:30',
          'size': '245 KB',
        },
        {
          'name': 'Сводка_Отделение_2.xlsx',
          'date': '10 марта 2024',
          'size': '1.2 MB',
        },
        {
          'name': 'Отчет_ИП-20-3_Февраль.xlsx',
          'date': '1 марта 2024',
          'size': '856 KB',
        },
      ];
    });
  }
  
  String _getPeriodDisplay() {
    switch (_selectedPeriod) {
      case 'День':
        return '${DateTime.now().day}.${DateTime.now().month}.${DateTime.now().year}';
      case 'Неделя':
        final now = DateTime.now();
        final weekStart = now.subtract(Duration(days: now.weekday - 1));
        final weekEnd = weekStart.add(const Duration(days: 6));
        return '${weekStart.day}.${weekStart.month}-${weekEnd.day}.${weekEnd.month}';
      case 'Месяц':
        final months = ['Январь', 'Февраль', 'Март', 'Апрель', 'Май', 'Июнь', 
                     'Июль', 'Август', 'Сентябрь', 'Октябрь', 'Ноябрь', 'Декабрь'];
        return '${months[DateTime.now().month - 1]} ${DateTime.now().year}';
      case 'Период':
        if (_startDate != null && _endDate != null) {
          return '${_startDate!.day}.${_startDate!.month}-${_endDate!.day}.${_endDate!.month}';
        }
        return 'Выберите период';
      default:
        return '';
    }
  }
  
  Future<void> _generateReport() async {
    if (_selectedGroup == null) {
      _showSnackBar('Выберите группу для формирования отчета', Colors.orange);
      return;
    }
    
    setState(() => _isLoading = true);
    
    try {
      // Определяем период
      DateTime startDate;
      DateTime endDate;
      
      switch (_selectedPeriod) {
        case 'День':
          final now = DateTime.now();
          startDate = DateTime(now.year, now.month, now.day);
          endDate = DateTime(now.year, now.month, now.day, 23, 59, 59);
          break;
        case 'Неделя':
          final now = DateTime.now();
          startDate = now.subtract(Duration(days: now.weekday - 1));
          startDate = DateTime(startDate.year, startDate.month, startDate.day);
          endDate = startDate.add(const Duration(days: 6, hours: 23, minutes: 59, seconds: 59));
          break;
        case 'Месяц':
          final now = DateTime.now();
          startDate = DateTime(now.year, now.month, 1);
          endDate = DateTime(now.year, now.month + 1, 0, 23, 59, 59);
          break;
        case 'Период':
          if (_startDate == null || _endDate == null) {
            _showSnackBar('Выберите даты начала и конца периода', Colors.orange);
            setState(() => _isLoading = false);
            return;
          }
          startDate = DateTime(_startDate!.year, _startDate!.month, _startDate!.day);
          endDate = DateTime(_endDate!.year, _endDate!.month, _endDate!.day, 23, 59, 59);
          break;
        default:
          throw Exception('Неизвестный период');
      }
      
      List<Group> groupsToProcess;
      List<Student> allStudents = [];
      
      if (_selectedGroup!.id == 'all') {
        // Обрабатываем все группы
        groupsToProcess = _groups.where((g) => g.id != 'all').toList();
        
        // Получаем студентов из всех групп
        for (final group in groupsToProcess) {
          final studentsSnapshot = await _firestore
              .collection('students')
              .where('groupId', isEqualTo: group.id)
              .get();
          
          final groupStudents = studentsSnapshot.docs.map((doc) {
            final data = doc.data();
            return Student(
              id: doc.id,
              name: data['name'] ?? '',
              groupId: group.id,
              createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
            );
          }).toList();
          
          allStudents.addAll(groupStudents);
        }
        
        print('Всего групп для обработки: ${groupsToProcess.length}');
        print('Всего студентов: ${allStudents.length}');
      } else {
        // Обрабатываем одну группу
        groupsToProcess = [_selectedGroup!];
        
        final studentsSnapshot = await _firestore
            .collection('students')
            .where('groupId', isEqualTo: _selectedGroup!.id)
            .get();
        
        allStudents = studentsSnapshot.docs.map((doc) {
          final data = doc.data();
          return Student(
            id: doc.id,
            name: data['name'] ?? '',
            groupId: _selectedGroup!.id,
            createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
          );
        }).toList();
        
        print('Обработка одной группы: ${_selectedGroup!.name}');
        print('Найдено студентов: ${allStudents.length}');
      }
      
      // Получаем данные посещаемости для всех групп
      final attendanceList = <Map<String, dynamic>>[];
      DateTime currentDate = startDate;
      
      while (currentDate.isBefore(endDate.add(const Duration(days: 1)))) {
        final dateString = '${currentDate.year}-${currentDate.month.toString().padLeft(2, '0')}-${currentDate.day.toString().padLeft(2, '0')}';
        
        for (final group in groupsToProcess) {
          try {
            final docSnapshot = await _firestore
                .collection('groups')
                .doc(group.id)
                .collection('attendance')
                .doc(dateString)
                .get();
            
            if (docSnapshot.exists) {
              final data = docSnapshot.data() as Map<String, dynamic>;
              final studentStatuses = data['studentStatuses'] as Map<String, dynamic>? ?? {};
              final absenceReasons = data['absenceReasons'] as Map<String, dynamic>? ?? {};
              
              attendanceList.add({
                'date': currentDate,
                'studentStatuses': studentStatuses,
                'absenceReasons': absenceReasons,
                'dateString': dateString,
                'groupName': group.name,
              });
              
              print('Найдена запись за дату: $dateString, группа: ${group.name}');
            }
          } catch (e) {
            print('Ошибка загрузки данных за $dateString для группы ${group.name}: $e');
          }
        }
        
        currentDate = currentDate.add(Duration(days: 1));
      }
      
      print('Всего найдено записей посещаемости: ${attendanceList.length}');
      
      // Создаем Excel файл по примеру analytics_screen.dart
      final excelFile = excel.Excel.createExcel();
      final sheet = excelFile['Отчет по пропускам'];
      
      // Заголовки
      final headers = ['Дата', 'Группа', 'ФИО студента', 'Причина пропуска'];
      final headerStyle = excel.CellStyle(
        bold: true,
      );
      
      for (int i = 0; i < headers.length; i++) {
        final cell = sheet.cell(excel.CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0));
        cell.value = excel.TextCellValue(headers[i]);
        cell.cellStyle = headerStyle;
      }
      
      // Собираем данные по пропускам
      int rowIndex = 1;
      List<Map<String, dynamic>> absentStudents = [];
      
      print('Анализ пропусков по ${attendanceList.length} записям');
      
      for (final attendanceRecord in attendanceList) {
        final studentStatuses = attendanceRecord['studentStatuses'] as Map<String, dynamic>? ?? {};
        final absenceReasons = attendanceRecord['absenceReasons'] as Map<String, dynamic>? ?? {};
        final attendanceDate = attendanceRecord['date'] as DateTime;
        final dateStr = '${attendanceDate.day.toString().padLeft(2, '0')}.${attendanceDate.month.toString().padLeft(2, '0')}.${attendanceDate.year}';
        final groupName = attendanceRecord['groupName'] as String;
        
        print('Анализ даты: $dateStr, группа: $groupName');
        print('Причины пропусков: $absenceReasons');
        
        for (final student in allStudents) {
          final status = studentStatuses[student.id] ?? 0;
          
          // Добавляем только студентов с пропусками (1 - без причины, 2 - по уважительной причине)
          if (status == 1 || status == 2) {
            String reason = absenceReasons[student.id] ?? 'Без уважительной причины';
            
            // Если status == 2, это уважительная причина
            if (status == 2 && reason.isEmpty) {
              reason = 'По уважительной причине';
            }
            
            absentStudents.add({
              'date': dateStr,
              'group': groupName,
              'name': student.name,
              'reason': reason,
            });
            
            print('Пропуск: ${student.name} ($groupName) - $reason (статус: $status)');
          }
        }
      }
      
      print('Всего пропусков найдено: ${absentStudents.length}');
      
      if (absentStudents.isEmpty) {
        _showSnackBar('Пропусков за выбранный период не найдено. Файл будет пустым.', Colors.orange);
      } else {
        _showSnackBar('Найдено пропусков: ${absentStudents.length}', Colors.green);
      }
      
      // Заполняем Excel данными
      for (final absentStudent in absentStudents) {
        sheet.cell(excel.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rowIndex))
            .value = excel.TextCellValue(absentStudent['date']);
        sheet.cell(excel.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: rowIndex))
            .value = excel.TextCellValue(absentStudent['group']);
        sheet.cell(excel.CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: rowIndex))
            .value = excel.TextCellValue(absentStudent['name']);
        sheet.cell(excel.CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: rowIndex))
            .value = excel.TextCellValue(absentStudent['reason']);
        
        rowIndex++;
      }
      
      // Если нет данных, добавляем информационную строку
      if (absentStudents.isEmpty) {
        sheet.cell(excel.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 1))
            .value = excel.TextCellValue('Нет данных за период');
        sheet.cell(excel.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: 1))
            .value = excel.TextCellValue(_selectedPeriod);
        sheet.cell(excel.CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: 1))
            .value = excel.TextCellValue('Выберите другой период');
        sheet.cell(excel.CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: 1))
            .value = excel.TextCellValue('или добавьте данные');
      }
      
      // Сохраняем файл в папку Downloads
      Directory? downloadsDir;
      if (Platform.isAndroid) {
        // Пробуем разные пути для Downloads на Android
        final possiblePaths = [
          '/storage/emulated/0/Download',
          '/storage/emulated/0/Downloads',
          '/sdcard/Download',
          '/sdcard/Downloads',
        ];
        
        for (final path in possiblePaths) {
          final dir = Directory(path);
          if (await dir.exists()) {
            downloadsDir = dir;
            break;
          }
        }
        
        // Если ни один путь не сработал, пробуем получить через getExternalStorageDirectory
        if (downloadsDir == null) {
          try {
            final externalDir = await getExternalStorageDirectory();
            if (externalDir != null) {
              downloadsDir = Directory('${externalDir.path}/Download');
              if (!await downloadsDir.exists()) {
                downloadsDir = Directory('${externalDir.path}/Downloads');
              }
            }
          } catch (e) {
            print('Ошибка получения external storage: $e');
          }
        }
      } else {
        downloadsDir = await getDownloadsDirectory();
      }
      
      if (downloadsDir == null) {
        _showSnackBar('Не удалось получить доступ к папке Downloads', Colors.red);
        setState(() => _isLoading = false);
        return;
      }
      
      // Создаем папку если ее нет
      if (!await downloadsDir.exists()) {
        await downloadsDir.create(recursive: true);
      }
      
      final fileName = _selectedGroup!.id == 'all' 
          ? 'Сводный_отчет_Все_группы_${DateTime.now().millisecondsSinceEpoch}.xlsx'
          : 'Отчет_${_selectedGroup!.name}_${DateTime.now().millisecondsSinceEpoch}.xlsx';
      final filePath = '${downloadsDir.path}/$fileName';
      final file = File(filePath);
      
      await file.writeAsBytes(excelFile.save()!);
      
      print('Файл сохранен в: $filePath');
      print('Папка Downloads: ${downloadsDir.path}');
      
      // Добавляем в историю
      final fileSize = await file.length();
      final newReport = {
        'name': fileName,
        'date': 'Сейчас',
        'size': '${(fileSize / 1024).toStringAsFixed(1)} KB',
        'path': filePath,
      };
      
      setState(() {
        _reportHistory.insert(0, newReport);
        if (_reportHistory.length > 10) {
          _reportHistory.removeLast();
        }
      });
      
      _showSnackBar('Отчет сохранен в Downloads: $fileName', Colors.green);
      
    } catch (e) {
      print('Ошибка при формировании отчета: $e');
      _showSnackBar('Ошибка при формировании отчета: $e', Colors.red);
    } finally {
      setState(() => _isLoading = false);
    }
  }
  
  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        margin: const EdgeInsets.all(16),
      ),
    );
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
                  children: [
                    _buildExportCard(),
                    const SizedBox(height: 24),
                    _buildHistoryCard(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: DepartmentBottomNavigation(
        selectedIndex: _selectedIndex,
        onTap: (index) {
          setState(() => _selectedIndex = index);
          switch (index) {
            case 0:
              Navigator.pushReplacementNamed(context, '/department_head');
              break;
            case 1:
              Navigator.pushReplacementNamed(context, '/department_analytics');
              break;
            case 2:
              // Already on reports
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
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: ThemeHelper.getCardColor(context),
        border: Border(bottom: BorderSide(color: ThemeHelper.getBorderColor(context))),
      ),
      child: Text(
        'Отчеты',
        style: GoogleFonts.inter(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: ThemeHelper.getForegroundColor(context),
        ),
        textAlign: TextAlign.center,
      ),
    );
  }

  Widget _buildExportCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: ThemeHelper.getCardColor(context),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Новый отчет',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: ThemeHelper.getForegroundColor(context),
            ),
          ),
          const SizedBox(height: 16),
          
          _buildGroupSelector(),
          const SizedBox(height: 16),
          
          _buildPeriodSelector(),
          const SizedBox(height: 16),
          
          _buildDateSelector(),
          const SizedBox(height: 16),
          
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
          'Объект отчета',
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: ThemeHelper.getMutedForeground(context),
          ),
        ),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: _showGroupSelector,
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: ThemeHelper.getInputColor(context),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _selectedGroup?.name ?? 'Выберите группу',
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      color: ThemeHelper.getForegroundColor(context),
                    ),
                  ),
                ),
                Icon(
                  Icons.keyboard_arrow_down,
                  color: ThemeHelper.getMutedForeground(context),
                  size: 20,
                ),
              ],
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
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: ThemeHelper.getMutedForeground(context),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          height: 44,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: ThemeHelper.getInputColor(context),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: ['День', 'Неделя', 'Месяц', 'Период'].map((period) {
              final isActive = _selectedPeriod == period;
              return Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _selectedPeriod = period),
                  child: Container(
                    height: 36,
                    decoration: BoxDecoration(
                      color: isActive ? ThemeHelper.getCardColor(context) : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: isActive
                          ? [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.1),
                                blurRadius: 2,
                                offset: const Offset(0, 1),
                              ),
                            ]
                          : null,
                    ),
                    child: Center(
                      child: Text(
                        period,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: isActive 
                              ? ThemeHelper.getForegroundColor(context)
                              : ThemeHelper.getMutedForeground(context),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildDateSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Выбор дат',
          style: GoogleFonts.inter(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: ThemeHelper.getMutedForeground(context),
          ),
        ),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: _selectedPeriod == 'Период' ? _showDateRangePicker : null,
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: ThemeHelper.getInputColor(context),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _getPeriodDisplay(),
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      color: ThemeHelper.getForegroundColor(context),
                    ),
                  ),
                ),
                Icon(
                  Icons.calendar_today,
                  color: ThemeHelper.getMutedForeground(context),
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGenerateButton() {
    return GestureDetector(
      onTap: _isLoading ? null : _generateReport,
      child: Container(
        width: double.infinity,
        height: 48,
        margin: const EdgeInsets.only(top: 8),
        decoration: BoxDecoration(
          color: _isLoading ? ThemeHelper.getMutedForeground(context) : ThemeHelper.getPrimaryColor(context),
          borderRadius: BorderRadius.circular(12),
          boxShadow: _isLoading ? null : [
            BoxShadow(
              color: ThemeHelper.getPrimaryColor(context).withValues(alpha: 0.3),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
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
              : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.download,
                      color: Colors.white,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Скачать в Excel',
                      style: GoogleFonts.inter(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildHistoryCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: ThemeHelper.getCardColor(context),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'История выгрузок',
            style: GoogleFonts.inter(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: ThemeHelper.getForegroundColor(context),
            ),
          ),
          const SizedBox(height: 16),
          ..._reportHistory.asMap().entries.map((entry) {
            final index = entry.key;
            final report = entry.value;
            return _buildHistoryItem(report, index == 0);
          }).toList(),
        ],
      ),
    );
  }

  Widget _buildHistoryItem(Map<String, dynamic> report, bool isFirst) {
    return Column(
      children: [
        if (!isFirst) const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            border: isFirst 
                ? null 
                : Border(top: BorderSide(color: ThemeHelper.getBorderColor(context))),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.file_present,
                  color: Colors.green,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      report['name'],
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: ThemeHelper.getForegroundColor(context),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      report['date'],
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        color: ThemeHelper.getMutedForeground(context),
                      ),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: () async {
                  if (report.containsKey('path')) {
                    try {
                      final file = File(report['path']);
                      if (await file.exists()) {
                        _showSnackBar('Открытие файла: ${report['name']}', Colors.blue);
                        // Здесь можно добавить логику открытия файла
                      } else {
                        _showSnackBar('Файл не найден', Colors.orange);
                      }
                    } catch (e) {
                      _showSnackBar('Ошибка открытия файла', Colors.red);
                    }
                  } else {
                    _showSnackBar('Путь к файлу не найден', Colors.orange);
                  }
                },
                child: Container(
                  padding: const EdgeInsets.all(8),
                  child: Icon(
                    Icons.download,
                    color: ThemeHelper.getPrimaryColor(context),
                    size: 20,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _showGroupSelector() {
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
              ..._groups.map((group) => ListTile(
                title: Text(
                  group.name,
                  style: GoogleFonts.inter(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: ThemeHelper.getForegroundColor(context),
                  ),
                ),
                onTap: () {
                  setState(() => _selectedGroup = group);
                  Navigator.pop(context);
                },
              )),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showDateRangePicker() async {
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: ThemeHelper.getPrimaryColor(context),
            ),
          ),
          child: child!,
        );
      },
    );
    
    if (picked != null) {
      setState(() {
        _startDate = picked.start;
        _endDate = picked.end;
      });
    }
  }
}
