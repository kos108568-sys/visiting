import '../models/student.dart';
import '../models/group.dart';

class SearchService {
  static List<Student> searchStudents(List<Student> students, String query) {
    if (query.isEmpty) return students;
    
    final lowerQuery = query.toLowerCase();
    
    return students.where((student) {
      // Поиск по имени
      if (student.name.toLowerCase().contains(lowerQuery)) {
        return true;
      }
      
      // Поиск по имени (разделение на слова)
      final nameParts = student.name.toLowerCase().split(' ');
      for (final part in nameParts) {
        if (part.startsWith(lowerQuery)) {
          return true;
        }
      }
      
      // Поиск по ID (если нужно)
      if (student.id.toLowerCase().contains(lowerQuery)) {
        return true;
      }
      
      return false;
    }).toList();
  }
  
  static List<Group> searchGroups(List<Group> groups, String query) {
    if (query.isEmpty) return groups;
    
    final lowerQuery = query.toLowerCase();
    
    return groups.where((group) {
      // Поиск по названию
      if (group.name.toLowerCase().contains(lowerQuery)) {
        return true;
      }
      
      // Поиск по описанию
      if (group.description.toLowerCase().contains(lowerQuery)) {
        return true;
      }
      
      // Поиск по ID
      if (group.id.toLowerCase().contains(lowerQuery)) {
        return true;
      }
      
      return false;
    }).toList();
  }
  
  static List<Student> filterStudentsByStatus(
    List<Student> students, 
    List<Map<String, dynamic>> attendanceData,
    String statusFilter,
  ) {
    if (statusFilter == 'all') return students;
    
    switch (statusFilter) {
      case 'present':
        return students.where((student) {
          final data = attendanceData.firstWhere(
            (d) => d['student'].id == student.id,
            orElse: () => {},
          );
          final presentDays = data['presentDays'] as int? ?? 0;
          final totalDays = data['totalDays'] as int? ?? 1;
          return (presentDays / totalDays) >= 0.8; // 80% и более посещаемости
        }).toList();
        
      case 'absent':
        return students.where((student) {
          final data = attendanceData.firstWhere(
            (d) => d['student'].id == student.id,
            orElse: () => {},
          );
          final absentWithoutReason = data['absentWithoutReason'] as int? ?? 0;
          return absentWithoutReason >= 3; // 3 и более пропусков
        }).toList();
        
      case 'valid_reason':
        return students.where((student) {
          final data = attendanceData.firstWhere(
            (d) => d['student'].id == student.id,
            orElse: () => {},
          );
          final absentWithReason = data['absentWithReason'] as int? ?? 0;
          return absentWithReason > 0; // Есть уважительные причины
        }).toList();
        
      default:
        return students;
    }
  }
  
  static List<Map<String, dynamic>> searchAttendanceData(
    List<Map<String, dynamic>> attendanceData,
    String query,
  ) {
    if (query.isEmpty) return attendanceData;
    
    final lowerQuery = query.toLowerCase();
    
    return attendanceData.where((data) {
      final student = data['student'] as Student;
      
      // Поиск по имени студента
      if (student.name.toLowerCase().contains(lowerQuery)) {
        return true;
      }
      
      // Поиск по количеству пропусков
      final totalAbsent = data['totalAbsent'] as int? ?? 0;
      if (totalAbsent.toString().contains(query)) {
        return true;
      }
      
      // Поиск по проценту посещаемости
      final presentDays = data['presentDays'] as int? ?? 0;
      final totalDays = data['totalDays'] as int? ?? 1;
      final attendancePercentage = (presentDays / totalDays * 100).round();
      if (attendancePercentage.toString().contains(query)) {
        return true;
      }
      
      return false;
    }).toList();
  }
  
  // Расширенный поиск с несколькими критериями
  static SearchFilters createFilters() {
    return SearchFilters();
  }
}

class SearchFilters {
  String query = '';
  String statusFilter = 'all';
  String sortBy = 'name'; // name, attendance, absent
  bool ascending = true;
  
  void reset() {
    query = '';
    statusFilter = 'all';
    sortBy = 'name';
    ascending = true;
  }
  
  bool get hasFilters => query.isNotEmpty || statusFilter != 'all';
  
  Map<String, dynamic> toMap() {
    return {
      'query': query,
      'statusFilter': statusFilter,
      'sortBy': sortBy,
      'ascending': ascending,
    };
  }
  
  void fromMap(Map<String, dynamic> map) {
    query = map['query'] ?? '';
    statusFilter = map['statusFilter'] ?? 'all';
    sortBy = map['sortBy'] ?? 'name';
    ascending = map['ascending'] ?? true;
  }
}

class SortHelper {
  static List<Student> sortStudents(List<Student> students, String sortBy, bool ascending) {
    final sorted = List<Student>.from(students);
    
    switch (sortBy) {
      case 'name':
        sorted.sort((a, b) => ascending 
          ? a.name.compareTo(b.name)
          : b.name.compareTo(a.name));
        break;
      case 'id':
        sorted.sort((a, b) => ascending 
          ? a.id.compareTo(b.id)
          : b.id.compareTo(a.id));
        break;
      default:
        sorted.sort((a, b) => ascending 
          ? a.name.compareTo(b.name)
          : b.name.compareTo(a.name));
    }
    
    return sorted;
  }
  
  static List<Map<String, dynamic>> sortAttendanceData(
    List<Map<String, dynamic>> data,
    String sortBy,
    bool ascending,
  ) {
    final sorted = List<Map<String, dynamic>>.from(data);
    
    switch (sortBy) {
      case 'name':
        sorted.sort((a, b) {
          final nameA = (a['student'] as Student).name;
          final nameB = (b['student'] as Student).name;
          return ascending ? nameA.compareTo(nameB) : nameB.compareTo(nameA);
        });
        break;
      case 'attendance':
        sorted.sort((a, b) {
          final percentA = _getAttendancePercentage(a);
          final percentB = _getAttendancePercentage(b);
          return ascending ? percentA.compareTo(percentB) : percentB.compareTo(percentA);
        });
        break;
      case 'absent':
        sorted.sort((a, b) {
          final absentA = a['totalAbsent'] as int? ?? 0;
          final absentB = b['totalAbsent'] as int? ?? 0;
          return ascending ? absentA.compareTo(absentB) : absentB.compareTo(absentA);
        });
        break;
    }
    
    return sorted;
  }
  
  static double _getAttendancePercentage(Map<String, dynamic> data) {
    final presentDays = data['presentDays'] as int? ?? 0;
    final totalDays = data['totalDays'] as int? ?? 1;
    return presentDays / totalDays;
  }
}
