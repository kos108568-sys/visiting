import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/group.dart';

class DepartmentService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Получить все группы отделения
  Future<List<Group>> getDepartmentGroups(String departmentId) async {
    try {
      // Сначала пробуем найти по departmentId, если не найдено - по department
      var groupsSnapshot = await _firestore
          .collection('groups')
          .where('departmentId', isEqualTo: departmentId)
          .get();
      
      // Если по departmentId ничего не найдено, ищем по названию отдела (с разными вариантами)
      if (groupsSnapshot.docs.isEmpty) {
        print('Групп по departmentId не найдено, ищем по department...');
        
        // Получаем название отдела из departmentId
        String department = departmentId.replaceAll('dept_', '');
        
        // Пробуем разные варианты названия отдела
        final departmentVariants = [
          department,
          department.replaceAll('ых', 'ых'),
          department.replaceAll('ых', 'их'),
          department.replaceAll('Информационные технологии', 'Информационных технологий'),
          department.replaceAll('Информационных технологий', 'Информационные технологии'),
          department.replaceAll('_', ' '), // Заменяем подчеркивания на пробелы
          'Информационных технологий', // Прямое название из БД
          'Информационные технологии', // Альтернативное название
        ];
        
        for (String deptVariant in departmentVariants) {
          print('Пробуем вариант: "$deptVariant"');
          groupsSnapshot = await _firestore
              .collection('groups')
              .where('department', isEqualTo: deptVariant)
              .get();
          
          if (groupsSnapshot.docs.isNotEmpty) {
            print('Найдено групп: ${groupsSnapshot.docs.length} для варианта: "$deptVariant"');
            break;
          }
        }
      }
      
      final groups = <Group>[];
      
      for (var doc in groupsSnapshot.docs) {
        final group = Group.fromFirestore(doc.data(), doc.id);
        
        // Загружаем информацию о кураторе
        if (group.curatorId.isNotEmpty) {
          final curatorDoc = await _firestore
              .collection('users')
              .doc(group.curatorId)
              .get();
          
          if (curatorDoc.exists) {
            // Создаем расширенную модель группы с информацией о кураторе
            final groupWithCurator = Group(
              id: group.id,
              name: group.name,
              description: group.description,
              curatorId: group.curatorId,
              createdAt: group.createdAt,
              studentCount: group.studentCount,
              department: group.department,
            );
            
            groups.add(groupWithCurator);
          } else {
            groups.add(group);
          }
        } else {
          groups.add(group);
        }
      }
      
      return groups;
    } catch (e) {
      throw Exception('Ошибка при загрузке групп отделения: $e');
    }
  }

  /// Получить информацию о кураторе
  Future<Map<String, dynamic>?> getCuratorInfo(String curatorId) async {
    try {
      final curatorDoc = await _firestore
          .collection('users')
          .doc(curatorId)
          .get();
      
      if (curatorDoc.exists) {
        return curatorDoc.data() as Map<String, dynamic>;
      }
      return null;
    } catch (e) {
      throw Exception('Ошибка при загрузке информации о кураторе: $e');
    }
  }

  /// Проверить, сдала ли группа отчет за сегодня
  Future<bool> hasGroupSubmittedReportToday(String groupId) async {
    try {
      final today = DateTime.now();
      final todayString = '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
      
      // Ищем в подколлекции группы, где действительно сохраняется посещаемость
      final docRef = _firestore
          .collection('groups')
          .doc(groupId)
          .collection('attendance')
          .doc(todayString);
      
      final docSnapshot = await docRef.get();
      
      return docSnapshot.exists;
    } catch (e) {
      // В случае ошибки считаем, что отчет не сдан
      return false;
    }
  }

  /// Получить статистику по отделению
  Future<Map<String, dynamic>> getDepartmentStatistics(String departmentId) async {
    try {
      final groupsSnapshot = await _firestore
          .collection('groups')
          .where('departmentId', isEqualTo: departmentId)
          .get();
      
      final groups = groupsSnapshot.docs.map((doc) {
        return Group.fromFirestore(doc.data(), doc.id);
      }).toList();
      
      int totalGroups = groups.length;
      int submittedReports = 0;
      int pendingReports = 0;
      
      for (var group in groups) {
        final hasReport = await hasGroupSubmittedReportToday(group.id);
        if (hasReport) {
          submittedReports++;
        } else {
          pendingReports++;
        }
      }
      
      return {
        'totalGroups': totalGroups,
        'submittedReports': submittedReports,
        'pendingReports': pendingReports,
        'lastUpdated': Timestamp.now(),
      };
    } catch (e) {
      throw Exception('Ошибка при загрузке статистики отделения: $e');
    }
  }

  /// Получить название отделения по ID
  Future<String> getDepartmentName(String departmentId) async {
    try {
      final departmentDoc = await _firestore
          .collection('departments')
          .doc(departmentId)
          .get();
      
      if (departmentDoc.exists) {
        final data = departmentDoc.data() as Map<String, dynamic>;
        return data['name'] as String? ?? 'Неизвестное отделение';
      }
      return 'Неизвестное отделение';
    } catch (e) {
      return 'Информационные технологии'; // Значение по умолчанию
    }
  }

  /// Stream для реального времени обновления групп
  Stream<List<Group>> getDepartmentGroupsStream(String departmentId) {
    return _firestore
        .collection('groups')
        .where('departmentId', isEqualTo: departmentId)
        .snapshots()
        .asyncMap((snapshot) async {
          final groups = <Group>[];
          
          for (var doc in snapshot.docs) {
            final group = Group.fromFirestore(doc.data(), doc.id);
            groups.add(group);
          }
          
          return groups;
        });
  }

  /// Stream для реального времени обновления статистики
  Stream<Map<String, dynamic>> getDepartmentStatisticsStream(String departmentId) {
    return _firestore
        .collection('groups')
        .where('departmentId', isEqualTo: departmentId)
        .snapshots()
        .asyncMap((snapshot) async {
          final groups = snapshot.docs.map((doc) {
            return Group.fromFirestore(doc.data(), doc.id);
          }).toList();
          
          int totalGroups = groups.length;
          int submittedReports = 0;
          int pendingReports = 0;
          
          for (var group in groups) {
            final hasReport = await hasGroupSubmittedReportToday(group.id);
            if (hasReport) {
              submittedReports++;
            } else {
              pendingReports++;
            }
          }
          
          return {
            'totalGroups': totalGroups,
            'submittedReports': submittedReports,
            'pendingReports': pendingReports,
            'lastUpdated': Timestamp.now(),
          };
        });
  }
}
