import 'package:cloud_firestore/cloud_firestore.dart';

class Attendance {
  final String id;
  final String groupId;
  final String studentId;
  final AttendanceStatus status;
  final DateTime date;
  final DateTime createdAt;

  Attendance({
    required this.id,
    required this.groupId,
    required this.studentId,
    required this.status,
    required this.date,
    required this.createdAt,
  });

  factory Attendance.fromFirestore(Map<String, dynamic> data, String documentId) {
    return Attendance(
      id: documentId,
      groupId: data['groupId'] ?? '',
      studentId: data['studentId'] ?? '',
      status: _parseStatus(data['status']),
      date: (data['date'] as Timestamp?)?.toDate() ?? DateTime.now(),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'groupId': groupId,
      'studentId': studentId,
      'status': status.index,
      'date': Timestamp.fromDate(date),
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  static AttendanceStatus _parseStatus(dynamic statusValue) {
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

  Attendance copyWith({
    String? id,
    String? groupId,
    String? studentId,
    AttendanceStatus? status,
    DateTime? date,
    DateTime? createdAt,
  }) {
    return Attendance(
      id: id ?? this.id,
      groupId: groupId ?? this.groupId,
      studentId: studentId ?? this.studentId,
      status: status ?? this.status,
      date: date ?? this.date,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

enum AttendanceStatus {
  present,
  absent,
  validReason;

  String get displayName {
    switch (this) {
      case AttendanceStatus.present:
        return 'Присутствует';
      case AttendanceStatus.absent:
        return 'Отсутствует';
      case AttendanceStatus.validReason:
        return 'Уважительная';
    }
  }

  String get shortName {
    switch (this) {
      case AttendanceStatus.present:
        return '✓';
      case AttendanceStatus.absent:
        return 'Н';
      case AttendanceStatus.validReason:
        return 'У';
    }
  }
}

class AttendanceSummary {
  final DateTime date;
  final Map<String, AttendanceStatus> studentStatuses;
  final int presentCount;
  final int absentCount;
  final int validReasonCount;

  AttendanceSummary({
    required this.date,
    required this.studentStatuses,
    required this.presentCount,
    required this.absentCount,
    required this.validReasonCount,
  });
}
