import 'package:cloud_firestore/cloud_firestore.dart';

class Group {
  final String id;
  final String name;
  final String description;
  final String curatorId;
  final DateTime createdAt;
  final int studentCount;
  final String department;

  Group({
    required this.id,
    required this.name,
    required this.description,
    required this.curatorId,
    required this.createdAt,
    this.studentCount = 0,
    this.department = '',
  });

  factory Group.fromFirestore(Map<String, dynamic> data, String documentId) {
    DateTime? createdAt;
    
    if (data['createdAt'] == null) {
      createdAt = DateTime.now();
    } else if (data['createdAt'] is Timestamp) {
      createdAt = (data['createdAt'] as Timestamp).toDate();
    } else if (data['createdAt'] is String) {
      createdAt = DateTime.parse(data['createdAt']);
    } else {
      createdAt = DateTime.now();
    }
    
    return Group(
      id: documentId,
      name: data['name'] ?? '',
      description: data['description'] ?? '',
      curatorId: data['curatorId'] ?? '',
      createdAt: createdAt,
      studentCount: data['studentCount'] ?? 0,
      department: data['department'] ?? '',
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'description': description,
      'curatorId': curatorId,
      'createdAt': Timestamp.fromDate(createdAt),
      'studentCount': studentCount,
      'department': department,
    };
  }

  Group copyWith({
    String? id,
    String? name,
    String? description,
    String? curatorId,
    DateTime? createdAt,
    int? studentCount,
    String? department,
  }) {
    return Group(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      curatorId: curatorId ?? this.curatorId,
      createdAt: createdAt ?? this.createdAt,
      studentCount: studentCount ?? this.studentCount,
      department: department ?? this.department,
    );
  }
}
