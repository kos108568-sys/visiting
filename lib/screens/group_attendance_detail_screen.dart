import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/group.dart';
import '../models/student.dart';
import '../models/attendance.dart';

class GroupAttendanceDetailScreen extends StatefulWidget {
  final Group group;
  final DateTime date;

  const GroupAttendanceDetailScreen({
    super.key,
    required this.group,
    required this.date,
  });

  @override
  State<GroupAttendanceDetailScreen> createState() => _GroupAttendanceDetailScreenState();
}

class _GroupAttendanceDetailScreenState extends State<GroupAttendanceDetailScreen> {
  bool _isLoading = true;
  List<Student> _students = [];
  Map<String, AttendanceStatus> _attendanceStatus = {};
  Map<String, String> _absenceReasons = {};

  @override
  void initState() {
    super.initState();
    _loadAttendanceData();
  }

  Future<void> _loadAttendanceData() async {
    try {
      // Загружаем студентов группы
      final studentsSnapshot = await FirebaseFirestore.instance
          .collection('students')
          .where('groupId', isEqualTo: widget.group.id)
          .get();

      final students = studentsSnapshot.docs.map((doc) {
        return Student.fromFirestore(doc.data(), doc.id);
      }).toList();

      // Загружаем данные о посещаемости за сегодня
      final todayString = '${widget.date.year.toString().padLeft(4, '0')}-${widget.date.month.toString().padLeft(2, '0')}-${widget.date.day.toString().padLeft(2, '0')}';
      
      final attendanceDoc = await FirebaseFirestore.instance
          .collection('groups')
          .doc(widget.group.id)
          .collection('attendance')
          .doc(todayString)
          .get();

      Map<String, AttendanceStatus> attendanceStatus = {};
      Map<String, String> absenceReasons = {};

      if (attendanceDoc.exists) {
        final data = attendanceDoc.data() as Map<String, dynamic>;
        final studentStatuses = data['studentStatuses'] as Map<String, dynamic>? ?? {};
        final reasons = data['absenceReasons'] as Map<String, dynamic>? ?? {};

        for (var entry in studentStatuses.entries) {
          final status = _parseStatus(entry.value as int?);
          attendanceStatus[entry.key] = status;
        }

        for (var entry in reasons.entries) {
          absenceReasons[entry.key] = entry.value as String? ?? '';
        }
      } else {
        // Если данных о посещаемости нет, всем присваиваем статус "присутствует"
        for (var student in students) {
          attendanceStatus[student.id] = AttendanceStatus.present;
        }
      }

      setState(() {
        _students = students;
        _attendanceStatus = attendanceStatus;
        _absenceReasons = absenceReasons;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  AttendanceStatus _parseStatus(int? statusValue) {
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
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).cardColor,
        elevation: 0,
        title: Text(
          widget.group.name,
          style: GoogleFonts.inter(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: Theme.of(context).textTheme.titleLarge?.color,
          ),
        ),
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back,
            color: Theme.of(context).iconTheme.color,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                _buildDateHeader(),
                Expanded(child: _buildStudentsList()),
              ],
            ),
    );
  }

  Widget _buildDateHeader() {
    // Считаем только отсутствующих студентов
    final absentCount = _getAbsentCount();
    final presentCount = _getPresentCount();
    final totalCount = _students.length;
    
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      margin: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Theme.of(context).primaryColor.withOpacity(0.1),
            Theme.of(context).primaryColor.withOpacity(0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Отсутствующие студенты',
            style: GoogleFonts.inter(
              fontSize: 14,
              color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.7),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${widget.date.day} ${_getMonthName(widget.date.month)} ${widget.date.year}',
            style: GoogleFonts.inter(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: Theme.of(context).textTheme.titleLarge?.color,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _buildStatChip('Всего', totalCount.toString(), Colors.blue),
              const SizedBox(width: 8),
              _buildStatChip('Присутствуют', presentCount.toString(), Colors.green),
              const SizedBox(width: 8),
              _buildStatChip('Отсутствуют', absentCount.toString(), Colors.orange),
            ],
          ),
          if (absentCount > 0) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Показаны только отсутствующие ($absentCount из $totalCount)',
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: Colors.orange,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatChip(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: GoogleFonts.inter(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: GoogleFonts.inter(
              fontSize: 12,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStudentsList() {
    // Фильтруем только отсутствующих студентов
    final absentStudents = _students.where((student) {
      final status = _attendanceStatus[student.id] ?? AttendanceStatus.present;
      return status == AttendanceStatus.absent || status == AttendanceStatus.validReason;
    }).toList();

    if (absentStudents.isEmpty) {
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
              'Все студенты присутствуют',
              style: GoogleFonts.inter(
                color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.6),
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Отсутствующих нет',
              style: GoogleFonts.inter(
                color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.4),
                fontSize: 14,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      itemCount: absentStudents.length,
      itemBuilder: (context, index) {
        final student = absentStudents[index];
        final status = _attendanceStatus[student.id] ?? AttendanceStatus.present;
        final reason = _absenceReasons[student.id] ?? '';

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.5)),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.all(16),
            leading: CircleAvatar(
              backgroundColor: _getStatusColor(status).withOpacity(0.1),
              child: Icon(
                _getStatusIcon(status),
                color: _getStatusColor(status),
                size: 20,
              ),
            ),
            title: Text(
              student.name,
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).textTheme.titleMedium?.color,
              ),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 4),
                Text(
                  status.displayName,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    color: _getStatusColor(status),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (reason.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Причина: $reason',
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: Theme.of(context).textTheme.bodySmall?.color,
                    ),
                  ),
                ],
              ],
            ),
            trailing: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: _getStatusColor(status).withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                status.shortName,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _getStatusColor(status),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  int _getPresentCount() {
    return _attendanceStatus.values.where((status) => status == AttendanceStatus.present).length;
  }

  int _getAbsentCount() {
    return _attendanceStatus.values.where((status) => status != AttendanceStatus.present).length;
  }

  Color _getStatusColor(AttendanceStatus status) {
    switch (status) {
      case AttendanceStatus.present:
        return Colors.green;
      case AttendanceStatus.absent:
        return Colors.red;
      case AttendanceStatus.validReason:
        return Colors.orange;
    }
  }

  IconData _getStatusIcon(AttendanceStatus status) {
    switch (status) {
      case AttendanceStatus.present:
        return Icons.check_circle;
      case AttendanceStatus.absent:
        return Icons.cancel;
      case AttendanceStatus.validReason:
        return Icons.info;
    }
  }

  String _getMonthName(int month) {
    const months = [
      'января', 'февраля', 'марта', 'апреля', 'мая', 'июня',
      'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря'
    ];
    return months[month - 1];
  }
}
