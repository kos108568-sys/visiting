import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Сервис для миграции на новую архитектуру Firestore
class MigrationService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Миграция всех групп на новую архитектуру со статистикой
  Future<void> migrateGroupsToNewArchitecture() async {
    try {
      print('🚀 Начинаем миграцию групп на новую архитектуру...');
      
      // Получаем все группы
      final groupsSnapshot = await _firestore.collection('groups').get();
      
      for (final groupDoc in groupsSnapshot.docs) {
        await _migrateSingleGroup(groupDoc.id, groupDoc.data());
      }
      
      print('✅ Миграция групп завершена успешно!');
      
    } catch (e) {
      print('❌ Ошибка миграции групп: $e');
      rethrow;
    }
  }

  /// Миграция одной группы
  Future<void> _migrateSingleGroup(String groupId, Map<String, dynamic> groupData) async {
    print('📊 Миграция группы: ${groupData['name']}');
    
    try {
      // 1. Обновляем основную информацию группы
      await _updateGroupMainInfo(groupId, groupData);
      
      // 2. Создаем статистику группы
      await _createGroupStats(groupId);
      
      // 3. Создаем статистику студентов
      await _createStudentStats(groupId);
      
      print('✅ Группа ${groupData['name']} мигрирована успешно');
      
    } catch (e) {
      print('❌ Ошибка миграции группы ${groupData['name']}: $e');
    }
  }

  /// Обновление основной информации группы
  Future<void> _updateGroupMainInfo(String groupId, Map<String, dynamic> groupData) async {
    // Получаем количество студентов
    final studentsSnapshot = await _firestore
        .collection('students')
        .where('groupId', isEqualTo: groupId)
        .get();
    
    await _firestore.collection('groups').doc(groupId).update({
      'studentCount': studentsSnapshot.docs.length,
      'updatedAt': Timestamp.now(),
    });
  }

  /// Создание статистики группы
  Future<void> _createGroupStats(String groupId) async {
    final statsRef = _firestore
        .collection('groups')
        .doc(groupId)
        .collection('stats')
        .doc('summary');
    
    // Инициализируем базовую статистику
    await statsRef.set({
      'totalStudents': 0,
      'totalAbsences': 0,
      'validReasons': 0,
      'averageAttendance': 0.0,
      'lastUpdate': Timestamp.now(),
    });
  }

  /// Создание статистики студентов
  Future<void> _createStudentStats(String groupId) async {
    // Получаем всех студентов группы
    final studentsSnapshot = await _firestore
        .collection('students')
        .where('groupId', isEqualTo: groupId)
        .get();
    
    final batch = _firestore.batch();
    
    for (final studentDoc in studentsSnapshot.docs) {
      final studentId = studentDoc.id;
      final studentStatsRef = _firestore
          .collection('groups')
          .doc(groupId)
          .collection('stats')
          .doc('studentStats')
          .collection('studentStats')
          .doc(studentId);
      
      // Инициализируем статистику студента
      batch.set(studentStatsRef, {
        'missedDays': 0,
        'validReasons': 0,
        'lastUpdate': Timestamp.now(),
      });
    }
    
    await batch.commit();
  }

  /// Обновление статистики на основе данных посещаемости
  Future<void> updateStatsFromAttendance(String groupId) async {
    try {
      print('📊 Обновление статистики для группы $groupId');
      
      // Получаем все данные посещаемости за последние 30 дней
      final now = DateTime.now();
      final startDate = now.subtract(Duration(days: 30));
      
      final attendanceSnapshot = await _firestore
          .collection('groups')
          .doc(groupId)
          .collection('attendance')
          .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(startDate))
          .get();
      
      // Получаем студентов группы
      final studentsSnapshot = await _firestore
          .collection('students')
          .where('groupId', isEqualTo: groupId)
          .get();
      
      // Считаем статистику
      Map<String, int> studentMissedDays = {};
      Map<String, int> studentValidReasons = {};
      int totalAbsences = 0;
      int validReasons = 0;
      int totalAttendanceRecords = 0;
      
      for (final studentDoc in studentsSnapshot.docs) {
        studentMissedDays[studentDoc.id] = 0;
        studentValidReasons[studentDoc.id] = 0;
      }
      
      for (final attendanceDoc in attendanceSnapshot.docs) {
        final data = attendanceDoc.data();
        final studentStatuses = data['studentStatuses'] as Map<String, dynamic>? ?? {};
        final absenceReasons = data['absenceReasons'] as Map<String, dynamic>? ?? {};
        
        for (final entry in studentStatuses.entries) {
          final studentId = entry.key;
          final status = entry.value as int;
          
          totalAttendanceRecords++;
          
          if (status == 1) { // Отсутствует
            totalAbsences++;
            studentMissedDays[studentId] = (studentMissedDays[studentId] ?? 0) + 1;
          } else if (status == 2) { // Уважительная причина
            validReasons++;
            studentValidReasons[studentId] = (studentValidReasons[studentId] ?? 0) + 1;
          }
        }
      }
      
      // Обновляем общую статистику группы
      final averageAttendance = totalAttendanceRecords > 0 
          ? ((totalAttendanceRecords - totalAbsences) / totalAttendanceRecords * 100)
          : 0.0;
      
      await _firestore
          .collection('groups')
          .doc(groupId)
          .collection('stats')
          .doc('summary')
          .update({
        'totalStudents': studentsSnapshot.docs.length,
        'totalAbsences': totalAbsences,
        'validReasons': validReasons,
        'averageAttendance': averageAttendance,
        'lastUpdate': Timestamp.now(),
      });
      
      // Обновляем статистику студентов
      final batch = _firestore.batch();
      
      for (final studentDoc in studentsSnapshot.docs) {
        final studentId = studentDoc.id;
        final studentStatsRef = _firestore
            .collection('groups')
            .doc(groupId)
            .collection('stats')
            .doc('studentStats')
            .collection('studentStats')
            .doc(studentId);
        
        batch.set(studentStatsRef, {
          'missedDays': studentMissedDays[studentId] ?? 0,
          'validReasons': studentValidReasons[studentId] ?? 0,
          'lastUpdate': Timestamp.now(),
        });
      }
      
      await batch.commit();
      
      print('✅ Статистика для группы $groupId обновлена успешно');
      
    } catch (e) {
      print('❌ Ошибка обновления статистики для группы $groupId: $e');
    }
  }

  /// Создание коллекции для уведомлений
  Future<void> createNotificationStructure() async {
    try {
      print('🔔 Создание структуры уведомлений...');
      
      // Получаем всех пользователей
      final usersSnapshot = await _firestore.collection('users').get();
      
      for (final userDoc in usersSnapshot.docs) {
        final userId = userDoc.id;
        
        // Создаем коллекцию уведомлений для пользователя
        await _firestore
            .collection('users')
            .doc(userId)
            .collection('notifications')
            .add({
          'type': 'system',
          'message': 'Добро пожаловать в обновленную систему Visiting!',
          'createdAt': Timestamp.now(),
          'read': false,
        });
      }
      
      print('✅ Структура уведомлений создана успешно');
      
    } catch (e) {
      print('❌ Ошибка создания структуры уведомлений: $e');
    }
  }

  /// Полная миграция на новую архитектуру
  Future<void> performFullMigration() async {
    try {
      print('🚀 Начинаем полную миграцию на новую архитектуру...');
      
      // 1. Миграция групп
      await migrateGroupsToNewArchitecture();
      
      // 2. Обновление статистики на основе существующих данных
      final groupsSnapshot = await _firestore.collection('groups').get();
      for (final groupDoc in groupsSnapshot.docs) {
        await updateStatsFromAttendance(groupDoc.id);
      }
      
      // 3. Создание структуры уведомлений
      await createNotificationStructure();
      
      print('✅ Полная миграция завершена успешно!');
      
    } catch (e) {
      print('❌ Ошибка полной миграции: $e');
      rethrow;
    }
  }
}
