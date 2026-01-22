import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/attendance.dart';
import '../models/group.dart';
import '../models/student.dart';

class AttendanceService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Получить посещаемость для группы на определенную дату
  Future<AttendanceSummary?> getAttendanceForGroup(String groupId, DateTime date) async {
    try {
      // Получаем все записи для группы
      final snapshot = await _firestore
          .collection('attendance')
          .where('groupId', isEqualTo: groupId)
          .get();

      if (snapshot.docs.isEmpty) {
        return null;
      }

      final startOfDay = DateTime(date.year, date.month, date.day);
      final endOfDay = startOfDay.add(const Duration(days: 1));

      // Фильтруем записи для конкретной даты на стороне клиента
      final attendanceRecords = snapshot.docs
          .map((doc) => Attendance.fromFirestore(doc.data(), doc.id))
          .where((attendance) {
            return attendance.date.isAfter(startOfDay.subtract(const Duration(seconds: 1))) &&
                   attendance.date.isBefore(endOfDay);
          })
          .toList();

      if (attendanceRecords.isEmpty) {
        return null;
      }

      return _createAttendanceSummary(date, attendanceRecords);
    } catch (e) {
      print('Error in getAttendanceForGroup: $e');
      return null;
    }
  }

  // Получить посещаемость для группы за последние 3 дня (для dashboard)
  Future<List<Map<String, dynamic>>> getRecentAttendanceForDashboard(String groupId) async {
    try {
      // Получаем все записи для группы
      final snapshot = await _firestore
          .collection('attendance')
          .where('groupId', isEqualTo: groupId)
          .get();

      if (snapshot.docs.isEmpty) {
        // Возвращаем пустые данные для 3 дней
        final now = DateTime.now();
        final attendanceData = <Map<String, dynamic>>[];
        for (int i = 0; i < 3; i++) {
          final date = DateTime(now.year, now.month, now.day - i);
          attendanceData.add({
            'date': date,
            'hasAttendance': false,
            'presentCount': 0,
            'absentCount': 0,
            'validReasonCount': 0,
            'totalStudents': 0,
          });
        }
        return attendanceData;
      }

      final allRecords = snapshot.docs
          .map((doc) => Attendance.fromFirestore(doc.data(), doc.id))
          .toList();

      // Группируем по датам
      final now = DateTime.now();
      final attendanceData = <Map<String, dynamic>>[];
      
      for (int i = 0; i < 3; i++) {
        final date = DateTime(now.year, now.month, now.day - i);
        final startOfDay = date;
        final endOfDay = startOfDay.add(const Duration(days: 1));
        
        // Фильтруем записи для конкретной даты
        final dayRecords = allRecords.where((attendance) {
          return attendance.date.isAfter(startOfDay.subtract(const Duration(seconds: 1))) &&
                 attendance.date.isBefore(endOfDay);
        }).toList();
        
        if (dayRecords.isEmpty) {
          attendanceData.add({
            'date': date,
            'hasAttendance': false,
            'presentCount': 0,
            'absentCount': 0,
            'validReasonCount': 0,
            'totalStudents': 0,
          });
        } else {
          final summary = _createAttendanceSummary(date, dayRecords);
          attendanceData.add({
            'date': date,
            'hasAttendance': true,
            'presentCount': summary.presentCount,
            'absentCount': summary.absentCount,
            'validReasonCount': summary.validReasonCount,
            'totalStudents': summary.studentStatuses.length,
          });
        }
      }
      
      return attendanceData;
    } catch (e) {
      print('Error in getRecentAttendanceForDashboard: $e');
      // Возвращаем пустые данные при ошибке
      final now = DateTime.now();
      final attendanceData = <Map<String, dynamic>>[];
      for (int i = 0; i < 3; i++) {
        final date = DateTime(now.year, now.month, now.day - i);
        attendanceData.add({
          'date': date,
          'hasAttendance': false,
          'presentCount': 0,
          'absentCount': 0,
          'validReasonCount': 0,
          'totalStudents': 0,
        });
      }
      return attendanceData;
    }
  }

  // Сохранить посещаемость для группы
  Future<void> saveAttendanceForGroup(
    String groupId,
    Map<String, AttendanceStatus> studentStatuses,
    DateTime date,
  ) async {
    final userId = _auth.currentUser?.uid;
    if (userId == null) {
      throw Exception('Пользователь не авторизован');
    }

    try {
      final startOfDay = DateTime(date.year, date.month, date.day);
      final endOfDay = startOfDay.add(const Duration(days: 1));

      // Получаем существующие записи для этой даты (упрощенный запрос)
      final existingSnapshot = await _firestore
          .collection('attendance')
          .where('groupId', isEqualTo: groupId)
          .get();

      // Фильтруем записи для конкретной даты на стороне клиента
      final existingDocs = existingSnapshot.docs.where((doc) {
        final docDate = (doc.data()['date'] as Timestamp).toDate();
        return docDate.isAfter(startOfDay.subtract(const Duration(seconds: 1))) &&
               docDate.isBefore(endOfDay);
      }).toList();

      // Удаляем старые записи за эту дату
      for (final doc in existingDocs) {
        await doc.reference.delete();
      }

      // Создаем новые записи
      final batch = _firestore.batch();
      for (final entry in studentStatuses.entries) {
        final attendance = Attendance(
          id: '',
          groupId: groupId,
          studentId: entry.key,
          status: entry.value,
          date: date,
          createdAt: DateTime.now(),
        );

        final docRef = _firestore.collection('attendance').doc();
        batch.set(docRef, attendance.toFirestore());
      }

      await batch.commit();
    } catch (e) {
      print('Error in saveAttendanceForGroup: $e');
      rethrow;
    }
  }

  // Получить статистику по группе за период
  Future<Map<String, dynamic>> getGroupStatistics(String groupId, {int days = 30}) async {
    final now = DateTime.now();
    final startDate = now.subtract(Duration(days: days));

    final snapshot = await _firestore
        .collection('attendance')
        .where('groupId', isEqualTo: groupId)
        .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(startDate))
        .where('date', isLessThanOrEqualTo: Timestamp.fromDate(now))
        .get();

    final attendanceRecords = snapshot.docs
        .map((doc) => Attendance.fromFirestore(doc.data(), doc.id))
        .toList();

    if (attendanceRecords.isEmpty) {
      return {
        'totalDays': 0,
        'presentDays': 0,
        'averageAttendance': 0.0,
      };
    }

    int totalDays = 0;
    int presentDays = 0;

    // Группируем по дням
    final groupedByDate = <DateTime, List<Attendance>>{};
    for (final record in attendanceRecords) {
      final dateKey = DateTime(
        record.date.year,
        record.date.month,
        record.date.day,
      );
      groupedByDate.putIfAbsent(dateKey, () => []).add(record);
    }

    // Считаем дни с присутствующими
    for (final entry in groupedByDate.entries) {
      totalDays++;
      final hasPresent = entry.value.any((record) => record.status == AttendanceStatus.present);
      if (hasPresent) presentDays++;
    }

    return {
      'totalDays': totalDays,
      'presentDays': presentDays,
      'averageAttendance': totalDays > 0 ? (presentDays / totalDays * 100).roundToDouble() : 0.0,
    };
  }

  AttendanceSummary _createAttendanceSummary(DateTime date, List<Attendance> records) {
    final studentStatuses = <String, AttendanceStatus>{};
    int presentCount = 0;
    int absentCount = 0;
    int validReasonCount = 0;

    for (final record in records) {
      studentStatuses[record.studentId] = record.status;
      
      switch (record.status) {
        case AttendanceStatus.present:
          presentCount++;
          break;
        case AttendanceStatus.absent:
          absentCount++;
          break;
        case AttendanceStatus.validReason:
          validReasonCount++;
          break;
      }
    }

    return AttendanceSummary(
      date: date,
      studentStatuses: studentStatuses,
      presentCount: presentCount,
      absentCount: absentCount,
      validReasonCount: validReasonCount,
    );
  }

  // Проверить, есть ли сохраненная посещаемость для группы на сегодня
  Future<bool> hasAttendanceForToday(String groupId) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    
    final summary = await getAttendanceForGroup(groupId, today);
    return summary != null;
  }

  // Получить последние 3 дня с посещаемостью для группы
  Future<List<Map<String, dynamic>>> getRecentAttendanceDays(String groupId) async {
    final attendanceData = await getRecentAttendanceForDashboard(groupId);
    
    return attendanceData.map((data) => {
      'date': data['date'],
      'hasAttendance': data['hasAttendance'],
      'presentCount': data['presentCount'],
      'absentCount': data['absentCount'],
      'validReasonCount': data['validReasonCount'],
      'totalStudents': data['totalStudents'],
    }).toList();
  }
}
