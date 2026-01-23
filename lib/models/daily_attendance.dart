import 'package:cloud_firestore/cloud_firestore.dart';

class DailyAttendance {
  final String id;
  final String groupId;
  final String date; // "2026-01-21"
  final Map<String, int> studentStatuses; // studentId: statusIndex
  final Map<String, String?> absenceReasons; // studentId: reason
  final DateTime createdAt;
  final DateTime updatedAt;

  DailyAttendance({
    required this.id,
    required this.groupId,
    required this.date,
    required this.studentStatuses,
    required this.absenceReasons,
    required this.createdAt,
    required this.updatedAt,
  });

  factory DailyAttendance.fromFirestore(Map<String, dynamic> data, String documentId) {
    return DailyAttendance(
      id: documentId,
      groupId: data['groupId'] ?? '',
      date: data['date'] ?? '',
      studentStatuses: Map<String, int>.from(data['studentStatuses'] ?? {}),
      absenceReasons: Map<String, String?>.from(data['absenceReasons'] ?? {}),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (data['updatedAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'groupId': groupId,
      'date': date,
      'studentStatuses': studentStatuses,
      'absenceReasons': absenceReasons,
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  DailyAttendance copyWith({
    String? id,
    String? groupId,
    String? date,
    Map<String, int>? studentStatuses,
    Map<String, String?>? absenceReasons,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return DailyAttendance(
      id: id ?? this.id,
      groupId: groupId ?? this.groupId,
      date: date ?? this.date,
      studentStatuses: studentStatuses ?? this.studentStatuses,
      absenceReasons: absenceReasons ?? this.absenceReasons,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  // Получить дату в формате DateTime
  DateTime get dateDateTime {
    final parts = date.split('-');
    return DateTime(
      int.parse(parts[0]), // year
      int.parse(parts[1]), // month
      int.parse(parts[2]), // day
    );
  }

  // Получить статистику
  int get presentCount => studentStatuses.values.where((status) => status == 0).length;
  int get absentCount => studentStatuses.values.where((status) => status == 1).length;
  int get validReasonCount => studentStatuses.values.where((status) => status == 2).length;
  int get totalStudents => studentStatuses.length;
}
