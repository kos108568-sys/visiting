import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/daily_attendance.dart';
import '../models/attendance.dart';

class DailyAttendanceService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Получить документ посещаемости для группы на конкретную дату
  Future<DailyAttendance?> getAttendanceForGroup(String groupId, DateTime date) async {
    try {
      final dateString = _formatDate(date);
      
      final docRef = _firestore
          .collection('groups')
          .doc(groupId)
          .collection('attendance')
          .doc(dateString);

      final docSnapshot = await docRef.get();

      if (!docSnapshot.exists) {
        return null;
      }

      return DailyAttendance.fromFirestore(docSnapshot.data()!, docSnapshot.id);
    } catch (e) {
      print('Error getting attendance: $e');
      return null;
    }
  }

  // Сохранить посещаемость для группы на конкретную дату
  Future<void> saveAttendanceForGroup(
    String groupId,
    Map<String, AttendanceStatus> studentStatuses,
    DateTime date, {
    Map<String, String?>? absenceReasons,
  }) async {
    try {
      final dateString = _formatDate(date);
      print('Saving attendance for date: $dateString (original date: $date)');
      
      final docRef = _firestore
          .collection('groups')
          .doc(groupId)
          .collection('attendance')
          .doc(dateString);

      // Конвертируем AttendanceStatus в int
      final studentStatusesMap = studentStatuses.map(
        (key, value) => MapEntry(key, value.index),
      );

      final dailyAttendance = DailyAttendance(
        id: dateString,
        groupId: groupId,
        date: dateString,
        studentStatuses: studentStatusesMap,
        absenceReasons: absenceReasons ?? {},
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      await docRef.set(dailyAttendance.toFirestore());
      print('Successfully saved attendance for date: $dateString');
    } catch (e) {
      print('Error saving attendance: $e');
      rethrow;
    }
  }

  // Получить посещаемость для группы за последние 3 дня
  Future<List<DailyAttendance>> getRecentAttendanceForGroup(String groupId) async {
    try {
      final now = DateTime.now();
      final attendanceList = <DailyAttendance>[];

      for (int i = 0; i < 3; i++) {
        final date = DateTime(now.year, now.month, now.day - i);
        final attendance = await getAttendanceForGroup(groupId, date);
        if (attendance != null) {
          attendanceList.add(attendance);
        }
      }

      return attendanceList;
    } catch (e) {
      print('Error getting recent attendance: $e');
      return [];
    }
  }

  // Получить данные для dashboard
  Future<List<Map<String, dynamic>>> getRecentAttendanceForDashboard(String groupId) async {
    try {
      final now = DateTime.now();
      final attendanceData = <Map<String, dynamic>>[];

      for (int i = 0; i < 3; i++) {
        final date = DateTime(now.year, now.month, now.day - i);
        final attendance = await getAttendanceForGroup(groupId, date);

        if (attendance != null) {
          attendanceData.add({
            'date': date,
            'hasAttendance': true,
            'presentCount': attendance.presentCount,
            'absentCount': attendance.absentCount,
            'validReasonCount': attendance.validReasonCount,
            'totalStudents': attendance.totalStudents,
            'studentStatuses': attendance.studentStatuses,
          });
        } else {
          attendanceData.add({
            'date': date,
            'hasAttendance': false,
            'presentCount': 0,
            'absentCount': 0,
            'validReasonCount': 0,
            'totalStudents': 0,
            'studentStatuses': <String, int>{},
          });
        }
      }

      return attendanceData;
    } catch (e) {
      print('Error getting dashboard data: $e');
      return [];
    }
  }

  // Проверить есть ли посещаемость на сегодня
  Future<bool> hasAttendanceForToday(String groupId) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final attendance = await getAttendanceForGroup(groupId, today);
    return attendance != null;
  }

  // Удалить посещаемость за дату
  Future<void> deleteAttendanceForDate(String groupId, DateTime date) async {
    try {
      final dateString = _formatDate(date);
      final docRef = _firestore
          .collection('groups')
          .doc(groupId)
          .collection('attendance')
          .doc(dateString);

      await docRef.delete();
    } catch (e) {
      print('Error deleting attendance: $e');
      rethrow;
    }
  }

  // Получить статистику по группе за период
  Future<Map<String, dynamic>> getGroupStatistics(String groupId, {int days = 30}) async {
    try {
      final now = DateTime.now();
      final startDate = now.subtract(Duration(days: days));
      
      int totalDays = 0;
      int presentDays = 0;
      int absentDays = 0;
      int validReasonDays = 0;

      for (int i = 0; i < days; i++) {
        final date = startDate.add(Duration(days: i));
        final attendance = await getAttendanceForGroup(groupId, date);
        
        if (attendance != null) {
          totalDays++;
          if (attendance.absentCount > 0) {
            absentDays++;
          } else if (attendance.validReasonCount > 0) {
            validReasonDays++;
          } else {
            presentDays++;
          }
        }
      }

      return {
        'totalDays': totalDays,
        'presentDays': presentDays,
        'absentDays': absentDays,
        'validReasonDays': validReasonDays,
        'attendanceRate': totalDays > 0 ? (presentDays / totalDays * 100).round() : 0,
      };
    } catch (e) {
      print('Error getting statistics: $e');
      return {
        'totalDays': 0,
        'presentDays': 0,
        'absentDays': 0,
        'validReasonDays': 0,
        'attendanceRate': 0,
      };
    }
  }

  // Получить посещаемость за период дат
  Future<List<DailyAttendance>> getAttendanceForDateRange(String groupId, DateTime startDate, DateTime endDate) async {
    try {
      print('Getting attendance for date range: ${_formatDate(startDate)} to ${_formatDate(endDate)}');
      
      final startCleanDate = DateTime(startDate.year, startDate.month, startDate.day);
      final endCleanDate = DateTime(endDate.year, endDate.month, endDate.day);
      
      final docRef = _firestore
          .collection('groups')
          .doc(groupId)
          .collection('attendance');
      
      final querySnapshot = await docRef
          .where('date', isGreaterThanOrEqualTo: _formatDate(startCleanDate))
          .where('date', isLessThanOrEqualTo: _formatDate(endCleanDate))
          .get();
      
      final attendances = querySnapshot.docs
          .map((doc) => DailyAttendance.fromFirestore(doc.data(), doc.id))
          .toList();
      
      print('Found ${attendances.length} attendance records for date range');
      return attendances;
    } catch (e) {
      print('Error getting attendance for date range: $e');
      return [];
    }
  }
  String _formatDate(DateTime date) {
    // Создаем чистую дату без времени для форматирования
    final cleanDate = DateTime(date.year, date.month, date.day);
    final formatted = '${cleanDate.year}-${cleanDate.month.toString().padLeft(2, '0')}-${cleanDate.day.toString().padLeft(2, '0')}';
    return formatted;
  }
}
