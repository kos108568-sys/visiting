import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/group.dart';
import '../models/student.dart';

/// Оптимизированный сервис аналитики для новой архитектуры Firestore
class OptimizedAnalyticsService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Получение общей статистики группы (мгновенно!)
  Future<Map<String, dynamic>> getGroupSummaryStats(String groupId) async {
    try {
      final doc = await _firestore
          .collection('groups')
          .doc(groupId)
          .collection('stats')
          .doc('summary')
          .get();
      
      return doc.data() ?? {
        'totalStudents': 0,
        'totalAbsences': 0,
        'validReasons': 0,
        'averageAttendance': 0.0,
        'lastUpdate': Timestamp.now(),
      };
    } catch (e) {
      print('Error getting group summary stats: $e');
      return {};
    }
  }

  /// Получение топ студентов по пропускам (мгновенно!)
  Future<List<Map<String, dynamic>>> getTopStudentsByAbsences(
    String groupId, {
    int limit = 20,
  }) async {
    try {
      final snapshot = await _firestore
          .collection('groups')
          .doc(groupId)
          .collection('stats')
          .doc('studentStats')
          .collection('studentStats')
          .orderBy('missedDays', descending: true)
          .limit(limit)
          .get();
      
      List<Map<String, dynamic>> topStudents = [];
      
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final studentId = doc.id;
        
        // Получаем информацию о студенте
        final studentDoc = await _firestore
            .collection('students')
            .doc(studentId)
            .get();
        
        if (studentDoc.exists) {
          final studentData = studentDoc.data()!;
          topStudents.add({
            'studentId': studentId,
            'name': studentData['name'] ?? 'Неизвестный',
            'photoUrl': studentData['photoUrl'],
            'missedDays': data['missedDays'] ?? 0,
            'validReasons': data['validReasons'] ?? 0,
            'lastUpdate': data['lastUpdate'],
          });
        }
      }
      
      return topStudents;
    } catch (e) {
      print('Error getting top students by absences: $e');
      return [];
    }
  }

  /// Получение статистики всех групп отделения (быстро!)
  Future<List<Map<String, dynamic>>> getDepartmentGroupsStats(String departmentId) async {
    try {
      // Получаем группы отделения
      final groupsSnapshot = await _firestore
          .collection('groups')
          .where('departmentId', isEqualTo: departmentId)
          .get();
      
      List<Map<String, dynamic>> groupsStats = [];
      
      for (final groupDoc in groupsSnapshot.docs) {
        final groupId = groupDoc.id;
        final groupData = groupDoc.data();
        
        // Получаем статистику группы
        final statsData = await getGroupSummaryStats(groupId);
        
        groupsStats.add({
          'groupId': groupId,
          'name': groupData['name'] ?? 'Без названия',
          'curatorId': groupData['curatorId'] ?? '',
          'studentCount': groupData['studentCount'] ?? 0,
          'totalAbsences': statsData['totalAbsences'] ?? 0,
          'validReasons': statsData['validReasons'] ?? 0,
          'averageAttendance': statsData['averageAttendance'] ?? 0.0,
          'lastUpdate': statsData['lastUpdate'],
        });
      }
      
      // Сортируем по среднему attendance
      groupsStats.sort((a, b) => (b['averageAttendance'] as double).compareTo(a['averageAttendance'] as double));
      
      return groupsStats;
    } catch (e) {
      print('Error getting department groups stats: $e');
      return [];
    }
  }

  /// Получение статистики студента (мгновенно!)
  Future<Map<String, dynamic>> getStudentStats(String groupId, String studentId) async {
    try {
      final doc = await _firestore
          .collection('groups')
          .doc(groupId)
          .collection('stats')
          .doc('studentStats')
          .collection('studentStats')
          .doc(studentId)
          .get();
      
      return doc.data() ?? {
        'missedDays': 0,
        'validReasons': 0,
        'lastUpdate': Timestamp.now(),
      };
    } catch (e) {
      print('Error getting student stats: $e');
      return {
        'missedDays': 0,
        'validReasons': 0,
        'lastUpdate': Timestamp.now(),
      };
    }
  }

  /// Обновление статистики при изменении посещаемости
  Future<void> updateAttendanceStats(
    String groupId,
    Map<String, int> studentStatuses,
    Map<String, String?> absenceReasons,
  ) async {
    try {
      final batch = _firestore.batch();
      
      // Получаем текущую статистику группы
      final summaryRef = _firestore
          .collection('groups')
          .doc(groupId)
          .collection('stats')
          .doc('summary');
      
      final summaryDoc = await summaryRef.get();
      final currentStats = summaryDoc.data() ?? {};
      
      int totalAbsences = currentStats['totalAbsences'] ?? 0;
      int validReasons = currentStats['validReasons'] ?? 0;
      
      // Считаем изменения
      for (final entry in studentStatuses.entries) {
        final studentId = entry.key;
        final status = entry.value;
        
        final studentStatsRef = _firestore
            .collection('groups')
            .doc(groupId)
            .collection('stats')
            .doc('studentStats')
            .collection('studentStats')
            .doc(studentId);
        
        final studentDoc = await studentStatsRef.get();
        final studentStats = studentDoc.data() ?? {
          'missedDays': 0,
          'validReasons': 0,
        };
        
        int missedDays = studentStats['missedDays'] ?? 0;
        int validReasonsCount = studentStats['validReasons'] ?? 0;
        
        if (status == 1) { // Отсутствует
          missedDays++;
          totalAbsences++;
        } else if (status == 2) { // Уважительная причина
          validReasonsCount++;
          validReasons++;
        }
        
        // Обновляем статистику студента
        batch.set(studentStatsRef, {
          'missedDays': missedDays,
          'validReasons': validReasonsCount,
          'lastUpdate': Timestamp.now(),
        });
      }
      
      // Обновляем общую статистику группы
      final studentsSnapshot = await _firestore
          .collection('students')
          .where('groupId', isEqualTo: groupId)
          .get();
      
      final totalStudents = studentsSnapshot.docs.length;
      final averageAttendance = totalStudents > 0 
          ? ((totalStudents * 30 - totalAbsences) / (totalStudents * 30) * 100) // Предполагаем 30 дней
          : 0.0;
      
      batch.set(summaryRef, {
        'totalStudents': totalStudents,
        'totalAbsences': totalAbsences,
        'validReasons': validReasons,
        'averageAttendance': averageAttendance,
        'lastUpdate': Timestamp.now(),
      });
      
      await batch.commit();
      
    } catch (e) {
      print('Error updating attendance stats: $e');
    }
  }

  /// Получение динамики посещаемости за период
  Future<List<Map<String, dynamic>>> getAttendanceTrend(
    String groupId,
    DateTime startDate,
    DateTime endDate,
  ) async {
    try {
      final snapshot = await _firestore
          .collection('groups')
          .doc(groupId)
          .collection('attendance')
          .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(startDate))
          .where('date', isLessThanOrEqualTo: Timestamp.fromDate(endDate))
          .orderBy('date')
          .get();
      
      List<Map<String, dynamic>> trendData = [];
      
      for (final doc in snapshot.docs) {
        final data = doc.data();
        final studentStatuses = data['studentStatuses'] as Map<String, dynamic>? ?? {};
        
        int presentCount = 0;
        int totalCount = studentStatuses.length;
        
        for (final status in studentStatuses.values) {
          if (status == 0) presentCount++; // 0 = присутствует
        }
        
        final attendancePercentage = totalCount > 0 ? (presentCount / totalCount * 100) : 0.0;
        
        trendData.add({
          'date': data['date'],
          'presentCount': presentCount,
          'totalCount': totalCount,
          'attendancePercentage': attendancePercentage,
        });
      }
      
      return trendData;
    } catch (e) {
      print('Error getting attendance trend: $e');
      return [];
    }
  }

  /// Получение сравнительной статистики между группами
  Future<Map<String, dynamic>> getGroupsComparison(List<String> groupIds) async {
    try {
      List<Map<String, dynamic>> groupsData = [];
      
      for (final groupId in groupIds) {
        final groupDoc = await _firestore.collection('groups').doc(groupId).get();
        if (!groupDoc.exists) continue;
        
        final groupData = groupDoc.data()!;
        final statsData = await getGroupSummaryStats(groupId);
        
        groupsData.add({
          'groupId': groupId,
          'name': groupData['name'] ?? 'Без названия',
          'studentCount': groupData['studentCount'] ?? 0,
          'averageAttendance': statsData['averageAttendance'] ?? 0.0,
          'totalAbsences': statsData['totalAbsences'] ?? 0,
          'validReasons': statsData['validReasons'] ?? 0,
        });
      }
      
      // Сортируем по среднему attendance
      groupsData.sort((a, b) => (b['averageAttendance'] as double).compareTo(a['averageAttendance'] as double));
      
      // Рассчитываем общие показатели
      final totalStudents = groupsData.fold(0, (sum, group) => sum + (group['studentCount'] as int));
      final totalAbsences = groupsData.fold(0, (sum, group) => sum + (group['totalAbsences'] as int));
      final averageAttendance = groupsData.isEmpty ? 0.0 : 
          groupsData.fold(0.0, (sum, group) => sum + (group['averageAttendance'] as double)) / groupsData.length;
      
      return {
        'groups': groupsData,
        'summary': {
          'totalGroups': groupsData.length,
          'totalStudents': totalStudents,
          'totalAbsences': totalAbsences,
          'averageAttendance': averageAttendance,
        },
        'bestGroup': groupsData.isNotEmpty ? groupsData.first : null,
        'worstGroup': groupsData.isNotEmpty ? groupsData.last : null,
      };
    } catch (e) {
      print('Error getting groups comparison: $e');
      return {};
    }
  }
}
