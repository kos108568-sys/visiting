import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/group.dart';
import '../models/student.dart';

class GroupService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // Получить все группы текущего куратора
  Stream<List<Group>> getCuratorGroups() {
    final userId = _auth.currentUser?.uid;
    
    if (userId == null) {
      return Stream.value([]);
    }

    return _firestore
        .collection('groups')
        .where('curatorId', isEqualTo: userId)
        // .orderBy('createdAt', descending: true) // Временно отключаем сортировку
        .snapshots()
        .map((snapshot) {
          final groups = snapshot.docs
              .map((doc) => Group.fromFirestore(doc.data(), doc.id))
              .toList();
          
          // Сортируем на стороне клиента
          groups.sort((a, b) => b.createdAt.compareTo(a.createdAt));
          return groups;
        });
  }

  // Создать новую группу с студентами
  Future<String> createGroupWithStudents({
    required String name,
    required String description,
    required String department,
    required List<String> students,
  }) async {
    final userId = _auth.currentUser?.uid;
    
    if (userId == null) {
      throw Exception('Пользователь не авторизован');
    }

    // Создаем группу
    final groupData = {
      'name': name,
      'description': description,
      'department': department,
      'curatorId': userId,
      'createdAt': Timestamp.now(),
      'studentCount': students.length,
    };

    final docRef = await _firestore.collection('groups').add(groupData);
    final groupId = docRef.id;

    // Добавляем студентов в подколлекцию
    for (final studentName in students) {
      final studentData = {
        'name': studentName,
        'groupId': groupId,
        'createdAt': Timestamp.now(),
      };
      await _firestore.collection('students').add(studentData);
    }

    return groupId;
  }

  // Создать новую группу
  Future<String> createGroup({
    required String name,
    required String description,
    required String department,
  }) async {
    final userId = _auth.currentUser?.uid;
    
    if (userId == null) {
      throw Exception('Пользователь не авторизован');
    }

    final groupData = {
      'name': name,
      'description': description,
      'department': department,
      'curatorId': userId,
      'createdAt': Timestamp.now(),
      'studentCount': 0,
    };

    final docRef = await _firestore.collection('groups').add(groupData);
    return docRef.id;
  }

  // Обновить группу
  Future<void> updateGroup({
    required String groupId,
    String? name,
    String? description,
    String? department,
  }) async {
    final userId = _auth.currentUser?.uid;
    if (userId == null) {
      throw Exception('Пользователь не авторизован');
    }

    final updateData = <String, dynamic>{};
    if (name != null) updateData['name'] = name;
    if (description != null) updateData['description'] = description;
    if (department != null) updateData['department'] = department;

    // УБРАЛИ обновление studentCount чтобы избежать падений

    await _firestore
        .collection('groups')
        .doc(groupId)
        .update(updateData);
    
    print('Group updated successfully: $updateData');
  }

  // Удалить группу
  Future<void> deleteGroup(String groupId) async {
    final userId = _auth.currentUser?.uid;
    if (userId == null) {
      throw Exception('Пользователь не авторизован');
    }

    // Проверяем, что группа принадлежит текущему пользователю
    final groupDoc = await _firestore.collection('groups').doc(groupId).get();
    if (!groupDoc.exists) {
      throw Exception('Группа не найдена');
    }

    final groupData = groupDoc.data() as Map<String, dynamic>;
    if (groupData['curatorId'] != userId) {
      throw Exception('Нет прав на удаление этой группы');
    }

    await _firestore.collection('groups').doc(groupId).delete();
  }

  // Получить студентов группы
  Stream<List<Student>> getGroupStudents(String groupId) {
    return _firestore
        .collection('students')
        .where('groupId', isEqualTo: groupId)
        // .orderBy('createdAt', descending: false) // Временно отключаем сортировку
        .snapshots()
        .map((snapshot) {
          final students = snapshot.docs
              .map((doc) => Student.fromFirestore(doc.data(), doc.id))
              .toList();
          
          // Сортируем на стороне клиента
          students.sort((a, b) => a.createdAt.compareTo(b.createdAt));
          return students;
        });
  }

  // Получить группу по ID
  Future<Group?> getGroupById(String groupId) async {
    final doc = await _firestore.collection('groups').doc(groupId).get();
    if (!doc.exists) return null;

    final groupData = doc.data() as Map<String, dynamic>;
    final userId = _auth.currentUser?.uid;
    
    // Проверяем, что группа принадлежит текущему пользователю
    if (groupData['curatorId'] != userId) {
      return null;
    }

    return Group.fromFirestore(groupData, doc.id);
  }

  // Добавить студента в группу
  Future<void> addStudentToGroup(String groupId, String studentName) async {
    final userId = _auth.currentUser?.uid;
    if (userId == null) {
      throw Exception('Пользователь не авторизован');
    }

    final studentData = {
      'name': studentName,
      'groupId': groupId,
      'createdAt': Timestamp.now(),
    };

    await _firestore.collection('students').add(studentData);
  }

  // Добавить студента в группу с фото
  Future<void> addStudentToGroupWithPhoto(String groupId, String studentName, String? photoUrl) async {
    final userId = _auth.currentUser?.uid;
    if (userId == null) {
      throw Exception('Пользователь не авторизован');
    }

    print('Adding student $studentName to group $groupId with photoUrl: $photoUrl');

    final studentData = {
      'name': studentName,
      'groupId': groupId,
      'createdAt': Timestamp.now(),
      if (photoUrl != null) 'photoUrl': photoUrl,
    };

    print('Student data to save: $studentData');

    final docRef = await _firestore.collection('students').add(studentData);
    print('Student added successfully with ID: ${docRef.id}');
    
    // УБРАЛИ обновление studentCount здесь - будет обновлено в конце
  }

  // Обновить количество студентов в группе
  Future<void> updateStudentCount(String groupId) async {
    try {
      final students = await getGroupStudents(groupId).first;
      await _firestore.collection('groups').doc(groupId).update({
        'studentCount': students.length,
      });
      print('Updated student count for group $groupId: ${students.length}');
    } catch (e) {
      print('Error updating student count: $e');
    }
  }

  // Обновить фото студента
  Future<void> updateStudentPhoto(String studentId, String photoUrl) async {
    try {
      await _firestore.collection('students').doc(studentId).update({
        'photoUrl': photoUrl,
      });
    } catch (e) {
      print('Error updating student photo: $e');
      throw Exception('Ошибка при обновлении фото студента: $e');
    }
  }

  // Удалить студента
  Future<void> deleteStudent(String studentId) async {
    await _firestore.collection('students').doc(studentId).delete();
  }
}
