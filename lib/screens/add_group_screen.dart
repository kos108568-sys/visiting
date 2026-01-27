import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:io';
import 'dart:async';
import '../utils/theme_helper.dart';
import '../constants/app_colors.dart';
import '../models/group.dart';
import '../models/student.dart';
import '../services/group_service.dart';

class StudentWithPhoto {
  final String name;
  final String? photoUrl;
  final String? localImagePath;

  StudentWithPhoto({
    required this.name,
    this.photoUrl,
    this.localImagePath,
  });
}

class AddGroupScreen extends StatefulWidget {
  final Group? group; // Для редактирования существующей группы

  const AddGroupScreen({super.key, this.group});

  @override
  State<AddGroupScreen> createState() => _AddGroupScreenState();
}

class _AddGroupScreenState extends State<AddGroupScreen> {
  final GroupService _groupService = GroupService();
  final _nameController = TextEditingController();
  final _studentController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();
  
  String _selectedDepartment = 'Информационных технологий';
  String _selectedCourse = '1 курс';
  List<StudentWithPhoto> _students = [];
  bool _isLoading = false;
  String _uploadProgress = '';
  int _uploadedCount = 0;
  int _totalToUpload = 0;

  final List<String> _departments = [
    'Информационных технологий',
    'Экономики и управления',
    'Инженерных технологий',
    'Гуманитарных наук',
    'Естественных наук',
    'Искусство и дизайна',
  ];

  final List<String> _courses = [
    '1 курс',
    '2 курс',
    '3 курс',
    '4 курс',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.group != null) {
      _nameController.text = widget.group!.name;
      _selectedDepartment = widget.group!.department;
      // Загружаем студентов группы
      _loadGroupStudents();
    }
  }

  Future<void> _loadGroupStudents() async {
    if (widget.group == null) return;
    
    try {
      final students = await _groupService.getGroupStudents(widget.group!.id).first;
      setState(() {
        _students = students.map((student) => StudentWithPhoto(
          name: student.name,
          photoUrl: student.photoUrl,
        )).toList();
      });
    } catch (e) {
      print('Error loading group students: $e');
    }
  }

  Future<void> _updateGroupStudents() async {
    if (widget.group == null) return;
    
    try {
      // Фильтруем студентов с непустыми именами
      final validStudents = _students.where((s) => s.name.trim().isNotEmpty).toList();
      
      if (validStudents.isEmpty) {
        print('No valid students to update');
        return;
      }
      
      // Получаем текущих студентов в Firestore
      final currentStudents = await _groupService.getGroupStudents(widget.group!.id).first;
      
      int updatedPhotos = 0;
      int addedStudents = 0;
      int deletedStudents = 0;
      
      // Удаляем студентов, которых больше нет в списке (последовательно)
      for (var currentStudent in currentStudents) {
        final exists = validStudents.any((s) => s.name.trim() == currentStudent.name);
        if (!exists) {
          try {
            await _groupService.deleteStudent(currentStudent.id);
            deletedStudents++;
            print('Deleted student: ${currentStudent.name}');
            
            // Небольшая задержка для стабильности
            await Future.delayed(Duration(milliseconds: 50));
          } catch (e) {
            print('Error deleting student ${currentStudent.name}: $e');
          }
        }
      }
      
      // Обновляем существующих студентов и добавляем новых (пакетная обработка)
      const batchSize = 3;
      int successCount = 0;
      int failCount = 0;
      
      for (int i = 0; i < validStudents.length; i += batchSize) {
        final end = (i + batchSize < validStudents.length) ? i + batchSize : validStudents.length;
        final batch = validStudents.sublist(i, end);
        
        print('Processing batch ${i ~/ batchSize + 1}: ${batch.length} students');
        
        // Обрабатываем пакет студентов
        for (int j = 0; j < batch.length; j++) {
          final studentWithPhoto = batch[j];
          
          try {
            print('Processing student ${i + j + 1}: ${studentWithPhoto.name.trim()}');
            
            final currentStudent = currentStudents.firstWhere(
              (s) => s.name == studentWithPhoto.name.trim(),
              orElse: () => Student(id: '', name: '', groupId: '', createdAt: DateTime.now()),
            );
            
            if (currentStudent.id.isEmpty) {
              // Новый студент - добавляем без фото
              await _groupService.addStudentToGroupWithPhoto(widget.group!.id, studentWithPhoto.name.trim(), null);
              addedStudents++;
              successCount++;
              print('Added new student: ${studentWithPhoto.name.trim()}');
            } else {
              // Существующий студент - просто пропускаем
              print('Existing student: ${studentWithPhoto.name.trim()}');
              successCount++;
            }
            
            // Небольшая задержка между студентами
            await Future.delayed(Duration(milliseconds: 200));
            
          } catch (e) {
            failCount++;
            print('Error processing student ${studentWithPhoto.name}: $e');
          }
        }
        
        // Задержка между пакетами
        if (i + batchSize < validStudents.length) {
          print('Delay between batches...');
          await Future.delayed(Duration(milliseconds: 500));
        }
      }
      
      print('Group update summary: $addedStudents added, $deletedStudents deleted, $updatedPhotos photos updated');
    } catch (e) {
      print('Error updating group students: $e');
    }
  }

  Future<String?> _uploadStudentPhoto(String imagePath, String studentName) async {
    try {
      print('Starting photo upload for $studentName from $imagePath');
      
      // Проверяем авторизацию пользователя
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        print('Error: User is not authenticated');
        return null;
      }
      print('User is authenticated: ${user.uid}');
      
      // Проверяем, что файл существует
      final file = File(imagePath);
      if (!await file.exists()) {
        print('Error: File does not exist at $imagePath');
        return null;
      }
      
      final fileSize = await file.length();
      print('File exists, size: $fileSize bytes');
      
      // Проверяем размер файла (максимум 5MB)
      if (fileSize > 5 * 1024 * 1024) {
        print('Error: File too large (>5MB): $fileSize bytes');
        return null;
      }
      
      final storageRef = FirebaseStorage.instance.ref();
      // Используем более простой путь для обратной совместимости
      final photoRef = storageRef.child('student_photos/${DateTime.now().millisecondsSinceEpoch}_${studentName.replaceAll(' ', '_')}.jpg');
      
      print('Uploading to Firebase Storage: ${photoRef.fullPath}');
      print('Storage bucket: ${FirebaseStorage.instance.bucket}');
      print('User UID: ${user.uid}');
      
      // Создаем метаданные с правильным content type
      final metadata = SettableMetadata(
        contentType: 'image/jpeg',
        customMetadata: {
          'uploaded_by': user.uid,
          'student_name': studentName,
          'upload_time': DateTime.now().toIso8601String(),
          'file_size': fileSize.toString(),
        },
      );
      
      print('Created metadata: $metadata');
      
      // Создаем upload task с таймаутом
      final uploadTask = photoRef.putFile(file, metadata);
      
      print('Starting upload task...');
      
      // Добавляем слушатель для отслеживания прогресса
      uploadTask.snapshotEvents.listen((TaskSnapshot snapshot) {
        final progress = (snapshot.bytesTransferred / snapshot.totalBytes) * 100;
        print('Upload progress for $studentName: ${progress.toStringAsFixed(1)}% (${snapshot.bytesTransferred}/${snapshot.totalBytes} bytes)');
        
        if (snapshot.state == TaskState.error) {
          print('Upload error state for $studentName');
        } else if (snapshot.state == TaskState.success) {
          print('Upload success for $studentName');
        }
      });
      
      // Ждем завершения загрузки с таймаутом 60 секунд
      final uploadResult = await uploadTask.timeout(
        Duration(seconds: 60),
        onTimeout: () {
          print('Upload timeout for $studentName after 60 seconds');
          throw TimeoutException('Upload timeout', Duration(seconds: 60));
        },
      );
      
      print('Upload completed successfully. Metadata: ${uploadResult.metadata}');
      print('Upload state: ${uploadResult.state}');
      
      // Получаем URL с таймаутом
      final downloadUrl = await photoRef.getDownloadURL().timeout(
        Duration(seconds: 15),
        onTimeout: () {
          print('Get download URL timeout for $studentName');
          throw TimeoutException('Get download URL timeout', Duration(seconds: 15));
        },
      );
      
      print('Photo uploaded successfully. Download URL: $downloadUrl');
      return downloadUrl;
      
    } on FirebaseException catch (e) {
      print('Firebase error uploading photo for $studentName:');
      print('  Code: ${e.code}');
      print('  Message: ${e.message}');
      print('  Stack trace: ${e.stackTrace}');
      
      if (e.code == 'unauthorized') {
        print('ERROR: Unauthorized access to Firebase Storage.');
        print('SOLUTION: Check Firebase Storage security rules.');
        print('CURRENT USER: ${FirebaseAuth.instance.currentUser?.uid}');
        print('STORAGE BUCKET: ${FirebaseStorage.instance.bucket}');
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('❌ Ошибка доступа к хранилищу Firebase!\n\n'
                          'Решение:\n'
                          '1. Откройте Firebase Console\n'
                          '2. Storage → Rules\n'
                          '3. Вставьте правила из файла QUICK_FIREBASE_FIX.md\n'
                          '4. Нажмите Publish'),
              backgroundColor: Colors.red,
              duration: Duration(seconds: 8),
              action: SnackBarAction(
                label: 'Инструкция',
                textColor: Colors.white,
                onPressed: () {
                  // Здесь можно открыть инструкцию
                },
              ),
            ),
          );
        }
      } else if (e.code == 'object-not-found') {
        print('ERROR: Firebase Storage bucket not found.');
        print('SOLUTION: Check Firebase configuration.');
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('❌ Хранилище Firebase не настроено!\n\n'
                          'Откройте Firebase Console → Storage и включите его'),
              backgroundColor: Colors.red,
              duration: Duration(seconds: 6),
            ),
          );
        }
      } else if (e.code == 'permission-denied') {
        print('ERROR: Permission denied. Check security rules.');
        print('SOLUTION: Update firebase.storage.rules and deploy to Firebase.');
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('❌ Доступ запрещен! Проверьте правила безопасности Firebase Storage'),
              backgroundColor: Colors.red,
              duration: Duration(seconds: 5),
            ),
          );
        }
      } else if (e.code == 'retry-limit-exceeded') {
        print('ERROR: Retry limit exceeded. Check network connection.');
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('❌ Превышен лимит попыток. Проверьте интернет соединение'),
              backgroundColor: Colors.orange,
              duration: Duration(seconds: 4),
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('❌ Ошибка Firebase: ${e.message}'),
              backgroundColor: Colors.red,
              duration: Duration(seconds: 4),
            ),
          );
        }
      }
      
      return null;
    } on TimeoutException catch (e) {
      print('Timeout uploading photo for $studentName: ${e.message}');
      return null;
    } catch (e) {
      print('Unexpected error uploading photo for $studentName: $e');
      print('Stack trace: ${StackTrace.current}');
      return null;
    }
  }

  Future<void> _pickStudentPhoto(int index) async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 800,
        maxHeight: 800,
        imageQuality: 80,
      );
      
      if (image != null) {
        setState(() {
          if (index < _students.length) {
            _students[index] = StudentWithPhoto(
              name: _students[index].name,
              photoUrl: _students[index].photoUrl,
              localImagePath: image.path,
            );
          }
        });
      }
    } catch (e) {
      print('Error picking image: $e');
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _studentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ThemeHelper.getBackground(context),
      body: SafeArea(
        child: Column(
          children: [
            // Современный заголовок
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppColors.gradientStart.withOpacity(0.1),
                    AppColors.gradientEnd.withOpacity(0.05),
                  ],
                ),
                border: Border.all(color: ThemeHelper.getBorderColor(context).withOpacity(0.5)),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.shadowColor,
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [ThemeHelper.getPrimaryColor(context), ThemeHelper.getPrimaryColor(context)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: ThemeHelper.getPrimaryColor(context).withOpacity(0.3),
                          blurRadius: 8,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => Navigator.of(context).pop(),
                        child: Icon(
                          Icons.chevron_left,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      widget.group != null ? 'Редактировать группу' : 'Новая группа',
                      style: GoogleFonts.inter(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: ThemeHelper.getForegroundColor(context),
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Основной контент
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildNameField(),
                    const SizedBox(height: 20),
                    _buildDepartmentField(),
                    const SizedBox(height: 20),
                    _buildCourseField(),
                    const SizedBox(height: 20),
                    _buildStudentSection(),
                    const SizedBox(height: 30),
                    _buildSaveButton(),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNameField() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            ThemeHelper.getCardColor(context),
            ThemeHelper.getCardColor(context).withOpacity(0.8),
          ],
        ),
        border: Border.all(color: ThemeHelper.getBorderColor(context).withOpacity(0.5)),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: ThemeHelper.getCardColor(context).withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Text(
              'Название группы',
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: ThemeHelper.getForegroundColor(context),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: TextField(
              controller: _nameController,
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: ThemeHelper.getForegroundColor(context),
              ),
              decoration: InputDecoration(
                hintText: 'Введите название группы',
                hintStyle: GoogleFonts.inter(
                  color: ThemeHelper.getMutedForeground(context),
                  fontWeight: FontWeight.w500,
                ),
                filled: true,
                fillColor: ThemeHelper.getInputColor(context),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDepartmentField() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            ThemeHelper.getCardColor(context),
            ThemeHelper.getCardColor(context).withOpacity(0.8),
          ],
        ),
        border: Border.all(color: ThemeHelper.getBorderColor(context).withOpacity(0.5)),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: ThemeHelper.getCardColor(context).withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Text(
              'Факультет',
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: ThemeHelper.getForegroundColor(context),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [ThemeHelper.getInputColor(context), ThemeHelper.getInputColor(context).withOpacity(0.8)],
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: ThemeHelper.getBorderColor(context).withOpacity(0.3)),
              ),
              child: DropdownButton<String>(
                value: _selectedDepartment,
                isExpanded: true,
                underline: null,
                icon: Icon(
                  Icons.keyboard_arrow_down,
                  color: ThemeHelper.getPrimaryColor(context),
                ),
                items: _departments.map((department) {
                  return DropdownMenuItem<String>(
                    value: department,
                    child: Text(
                      department,
                      style: GoogleFonts.inter(
                        color: ThemeHelper.getForegroundColor(context),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() {
                    _selectedDepartment = value!;
                  });
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCourseField() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            ThemeHelper.getCardColor(context),
            ThemeHelper.getCardColor(context).withOpacity(0.8),
          ],
        ),
        border: Border.all(color: ThemeHelper.getBorderColor(context).withOpacity(0.5)),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: ThemeHelper.getCardColor(context).withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Text(
              'Курс',
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: ThemeHelper.getForegroundColor(context),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [ThemeHelper.getInputColor(context), ThemeHelper.getInputColor(context).withOpacity(0.8)],
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: ThemeHelper.getBorderColor(context).withOpacity(0.3)),
              ),
              child: DropdownButton<String>(
                value: _selectedCourse,
                isExpanded: true,
                underline: null,
                icon: Icon(
                  Icons.keyboard_arrow_down,
                  color: ThemeHelper.getPrimaryColor(context),
                ),
                items: _courses.map((course) {
                  return DropdownMenuItem<String>(
                    value: course,
                    child: Text(
                      course,
                      style: GoogleFonts.inter(
                        color: ThemeHelper.getForegroundColor(context),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() {
                    _selectedCourse = value!;
                  });
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStudentSection() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            ThemeHelper.getCardColor(context),
            ThemeHelper.getCardColor(context).withOpacity(0.8),
          ],
        ),
        border: Border.all(color: ThemeHelper.getBorderColor(context).withOpacity(0.5)),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: ThemeHelper.getCardColor(context).withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
            child: Text(
              'Студенты',
              style: GoogleFonts.inter(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: ThemeHelper.getForegroundColor(context),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _studentController,
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: ThemeHelper.getForegroundColor(context),
                        ),
                        decoration: InputDecoration(
                          hintText: 'Имя студента',
                          hintStyle: GoogleFonts.inter(
                            color: ThemeHelper.getMutedForeground(context),
                            fontWeight: FontWeight.w500,
                          ),
                          filled: true,
                          fillColor: ThemeHelper.getInputColor(context),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          suffixIcon: Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [ThemeHelper.getPrimaryColor(context), ThemeHelper.getPrimaryColor(context)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: ThemeHelper.getPrimaryColor(context).withOpacity(0.3),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: _addStudent,
                                child: Icon(
                                  Icons.add,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (_students.isNotEmpty)
                  Column(
                    children: _students.asMap().entries.map((entry) {
                      final index = entry.key;
                      final student = entry.value;
                      return _buildStudentItem(student, index);
                    }).toList(),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStudentItem(StudentWithPhoto student, int index) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            ThemeHelper.getCardColor(context),
            ThemeHelper.getCardColor(context).withOpacity(0.8),
          ],
        ),
        border: Border.all(color: ThemeHelper.getBorderColor(context).withOpacity(0.5)),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: ThemeHelper.getCardColor(context).withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: () => _pickStudentPhoto(index),
                child: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [ThemeHelper.getPrimaryColor(context), ThemeHelper.getPrimaryColor(context).withOpacity(0.7)],
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: ThemeHelper.getPrimaryColor(context).withOpacity(0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: student.photoUrl != null || student.localImagePath != null
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: student.localImagePath != null
                              ? Image.file(
                                  File(student.localImagePath!),
                                  width: 48,
                                  height: 48,
                                  fit: BoxFit.cover,
                                )
                              : Image.network(
                                  student.photoUrl!,
                                  width: 48,
                                  height: 48,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) {
                                    return Icon(
                                      Icons.person,
                                      color: Colors.white,
                                      size: 24,
                                    );
                                  },
                                ),
                        )
                      : Icon(
                          Icons.add_a_photo,
                          color: Colors.white,
                          size: 24,
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                student.name,
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: ThemeHelper.getForegroundColor(context),
                ),
              ),
            ],
          ),
          IconButton(
            icon: Icon(
              Icons.delete,
              color: ThemeHelper.getDestructive(context),
              size: 20,
            ),
            onPressed: () => _removeStudent(index),
          ),
        ],
      ),
    );
  }

  void _addStudent() {
    if (_studentController.text.trim().isNotEmpty) {
      setState(() {
        _students.add(StudentWithPhoto(
          name: _studentController.text.trim(),
        ));
        _studentController.clear();
      });
    }
  }

  void _removeStudent(int index) {
    setState(() {
      _students.removeAt(index);
    });
  }

  Widget _buildSaveButton() {
    return Container(
      width: double.infinity,
      height: 56,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [ThemeHelper.getPrimaryColor(context), ThemeHelper.getPrimaryColor(context)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: ThemeHelper.getPrimaryColor(context).withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: _isLoading ? null : _saveGroup,
          child: Center(
            child: _isLoading
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _uploadProgress.isNotEmpty 
                            ? _uploadProgress 
                            : 'Сохранение...',
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      if (_totalToUpload > 0) ...[
                        const SizedBox(height: 4),
                        Text(
                          '$_uploadedCount/$_totalToUpload фото',
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ],
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.save,
                        color: Colors.white,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        widget.group != null ? 'Сохранить изменения' : 'Создать группу',
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Future<void> _saveGroup() async {
    print('_saveGroup called');
    
    if (_nameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Введите название группы'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // Показываем индикатор загрузки
    setState(() {
      _isLoading = true;
    });

    try {
      print('Starting save process...');
      
      if (widget.group != null) {
        // Редактирование существующей группы - асинхронно
        await _updateGroupAsync();
      } else {
        // Создание новой группы - асинхронно
        await _createGroupAsync();
      }
      
    } catch (e) {
      print('Error in save process: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Ошибка: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _updateGroupAsync() async {
    try {
      print('Starting group update - SYNC ONLY MODE...');
      
      // ТОЛЬКО синхронное обновление информации группы
      await _groupService.updateGroup(
        groupId: widget.group!.id,
        name: _nameController.text.trim(),
        description: '${_selectedDepartment}, ${_selectedCourse}',
        department: _selectedDepartment,
      );
      
      print('Group info updated successfully - DONE');
      
      // СРАЗУ завершаем без студентов
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Группа "${_nameController.text.trim()}" обновлена\nДля добавления студентов создайте новую группу'),
            backgroundColor: ThemeHelper.getSuccess(context),
            duration: Duration(seconds: 5),
          ),
        );
        Navigator.of(context).pop();
      }
      
    } catch (e) {
      print('Error updating group: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Ошибка обновления группы: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _addStudentsIsolated() async {
    try {
      final validStudents = _students.where((s) => s.name.trim().isNotEmpty).toList();
      
      if (validStudents.isEmpty) {
        print('No students to add');
        _finishUpdate('Группа "${_nameController.text.trim()}" обновлена', 0, 0);
        return;
      }

      print('Adding ${validStudents.length} students in ISOLATED mode...');
      
      // Получаем текущих студентов с максимальной защитой
      Set<String> currentStudentNames = {};
      try {
        final currentStudents = await _groupService
            .getGroupStudents(widget.group!.id)
            .first
            .timeout(Duration(seconds: 3));
        currentStudentNames = currentStudents.map((s) => s.name).toSet();
        print('Current students loaded: ${currentStudentNames.length}');
      } catch (e) {
        print('Error loading current students, using empty set: $e');
      }
      
      int addedCount = 0;
      int failCount = 0;
      
      // Добавляем студентов в полностью изолированном режиме
      for (int i = 0; i < validStudents.length; i++) {
        final studentName = validStudents[i].name.trim();
        
        print('Student ${i + 1}/${validStudents.length}: $studentName');
        
        // Проверяем дубликаты
        if (currentStudentNames.contains(studentName)) {
          print('⏭️ Skip (duplicate): $studentName');
          continue;
        }
        
        // Добавляем студента с полной изоляцией
        try {
          await _addSingleStudentIsolated(studentName);
          addedCount++;
          print('✅ Success: $studentName');
        } catch (e) {
          failCount++;
          print('❌ Failed: $studentName - $e');
        }
        
        // Минимальная пауза
        await Future.delayed(Duration(milliseconds: 100));
      }
      
      print('Final: $addedCount added, $failCount failed');
      _finishUpdate('Группа "${_nameController.text.trim()}" обновлена', addedCount, failCount);
      
    } catch (e) {
      print('Critical error in isolated mode: $e');
      _finishUpdate('Критическая ошибка: ${e.toString()}', 0, 1);
    }
  }

  Future<void> _addSingleStudentIsolated(String studentName) async {
    // Полностью изолированное добавление одного студента
    await _groupService.addStudentToGroupWithPhoto(
      widget.group!.id,
      studentName,
      null
    ).timeout(Duration(seconds: 2));
  }

  void _finishUpdate(String baseMessage, int addedCount, int failCount) {
    if (!mounted) return;
    
    setState(() {
      _isLoading = false;
    });
    
    String message = baseMessage;
    if (addedCount > 0) {
      message += '\nДобавлено студентов: $addedCount';
    }
    if (failCount > 0) {
      message += '\nОшибок: $failCount';
    }
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: failCount > 0 ? Colors.orange : ThemeHelper.getSuccess(context),
        duration: Duration(seconds: 4),
      ),
    );
    
    // Немедленный выход
    Navigator.of(context).pop();
  }

  Future<void> _addStudentsSafely(List<StudentWithPhoto> validStudents) async {
    int addedCount = 0;
    int failCount = 0;
    
    try {
      // Получаем текущих студентов с таймаутом
      print('Getting current students...');
      final currentStudents = await _groupService
          .getGroupStudents(widget.group!.id)
          .first
          .timeout(Duration(seconds: 10));
      
      final currentStudentNames = currentStudents.map((s) => s.name).toSet();
      print('Current students loaded: ${currentStudentNames.length}');
      
      // Добавляем студентов по ОДНОМУ с максимальной защитой
      for (int i = 0; i < validStudents.length; i++) {
        final studentWithPhoto = validStudents[i];
        final studentName = studentWithPhoto.name.trim();
        
        print('Processing student ${i + 1}/${validStudents.length}: $studentName');
        
        // Проверяем на дубликат
        if (currentStudentNames.contains(studentName)) {
          print('Student already exists, skipping: $studentName');
          continue;
        }
        
        try {
          // Добавляем студента с таймаутом
          await _groupService
              .addStudentToGroupWithPhoto(widget.group!.id, studentName, null)
              .timeout(Duration(seconds: 5));
          
          addedCount++;
          print('Successfully added: $studentName');
          
          // Обновляем UI чтобы показать прогресс
          if (mounted && i % 2 == 0) {
            setState(() {
              // Просто обновляем состояние чтобы UI не зависал
            });
          }
          
          // Небольшая задержка
          await Future.delayed(Duration(milliseconds: 100));
          
        } catch (studentError) {
          failCount++;
          print('Error adding student $studentName: $studentError');
          // Продолжаем со следующим студентом
        }
      }
      
      print('Student addition completed: $addedCount added, $failCount failed');
      
      // УБРАЛИ обновление счетчика студентов чтобы избежать падений
      
      // СРАЗУ показываем результат и выходим
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        
        String message = 'Группа "${_nameController.text.trim()}" обновлена\n';
        message += 'Студентов добавлено: $addedCount';
        if (failCount > 0) {
          message += '\nОшибок: $failCount';
        }
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: failCount > 0 ? Colors.orange : ThemeHelper.getSuccess(context),
            duration: Duration(seconds: 4),
          ),
        );
        
        // Немедленно выходим без лишних операций
        Navigator.of(context).pop();
      }
      
    } catch (e) {
      print('Critical error in _addStudentsSafely: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Критическая ошибка: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _addStudentsToExistingGroup() async {
    try {
      final validStudents = _students.where((s) => s.name.trim().isNotEmpty).toList();
      
      if (validStudents.isEmpty) {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Группа "${_nameController.text.trim()}" обновлена'),
              backgroundColor: ThemeHelper.getSuccess(context),
            ),
          );
          Navigator.of(context).pop();
        }
        return;
      }

      print('Adding ${validStudents.length} students to existing group...');
      
      // Получаем текущих студентов
      final currentStudents = await _groupService.getGroupStudents(widget.group!.id).first;
      final currentStudentNames = currentStudents.map((s) => s.name).toSet();
      
      int addedCount = 0;
      int failCount = 0;
      
      // Добавляем только новых студентов с задержками
      for (var studentWithPhoto in validStudents) {
        final studentName = studentWithPhoto.name.trim();
        
        if (!currentStudentNames.contains(studentName)) {
          try {
            print('Adding new student: $studentName');
            await _groupService.addStudentToGroupWithPhoto(widget.group!.id, studentName, null);
            addedCount++;
            print('Successfully added: $studentName');
            
            // Задержка между студентами
            await Future.delayed(Duration(milliseconds: 300));
          } catch (e) {
            failCount++;
            print('Error adding student $studentName: $e');
          }
        } else {
          print('Student already exists: $studentName');
        }
      }
      
      // Обновляем количество студентов в конце
      if (addedCount > 0) {
        try {
          await _groupService.updateStudentCount(widget.group!.id);
          print('Student count updated');
        } catch (e) {
          print('Error updating student count: $e');
        }
      }
      
      print('Group update summary: $addedCount added, $failCount failed');
      
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        
        String message = 'Группа "${_nameController.text.trim()}" обновлена\n';
        if (addedCount > 0) {
          message += 'Новых студентов добавлено: $addedCount';
        }
        if (failCount > 0) {
          message += '\nОшибок: $failCount';
        }
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: failCount > 0 ? Colors.orange : ThemeHelper.getSuccess(context),
          ),
        );
        Navigator.of(context).pop();
      }
      
    } catch (e) {
      print('Error adding students: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Ошибка добавления студентов: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _createGroupAsync() async {
    try {
      print('Starting group creation with batch processing...');
      
      // Создаем группу
      final groupId = await _groupService.createGroup(
        name: _nameController.text.trim(),
        description: '${_selectedDepartment}, ${_selectedCourse}',
        department: _selectedDepartment,
      );
      
      print('Group created successfully with ID: $groupId');
      
      // Фильтруем студентов с непустыми именами
      final validStudents = _students.where((s) => s.name.trim().isNotEmpty).toList();
      
      if (validStudents.isEmpty) {
        print('No students to add');
        
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Группа создана без студентов'),
              backgroundColor: ThemeHelper.getSuccess(context),
            ),
          );
          Navigator.of(context).pop();
        }
        return;
      }
      
      print('Processing ${validStudents.length} students in batches...');
      
      // Разбиваем на пакеты по 3 студента
      const batchSize = 3;
      int successCount = 0;
      int failCount = 0;
      
      for (int i = 0; i < validStudents.length; i += batchSize) {
        final end = (i + batchSize < validStudents.length) ? i + batchSize : validStudents.length;
        final batch = validStudents.sublist(i, end);
        
        print('Processing batch ${i ~/ batchSize + 1}: ${batch.length} students');
        
        // Добавляем пакет студентов
        for (int j = 0; j < batch.length; j++) {
          final student = batch[j];
          final studentName = student.name.trim();
          
          try {
            print('Adding student ${i + j + 1}: $studentName');
            await _groupService.addStudentToGroupWithPhoto(groupId, studentName, null);
            successCount++;
            print('Successfully added student: $studentName');
            
            // Небольшая задержка между студентами
            await Future.delayed(Duration(milliseconds: 200));
            
          } catch (e) {
            failCount++;
            print('Failed to add student $studentName: $e');
            // Продолжаем с другим студентом
          }
        }
        
        // Задержка между пакетами для стабилизации
        if (i + batchSize < validStudents.length) {
          print('Delay between batches...');
          await Future.delayed(Duration(milliseconds: 500));
        }
      }
      
      print('All students processed. Success: $successCount, Failed: $failCount');
      
      // Обновляем количество студентов в группе ОДИН РАЗ в конце
      try {
        print('Updating final student count for group $groupId...');
        await _groupService.updateStudentCount(groupId);
        print('Final student count updated successfully');
      } catch (e) {
        print('Error updating final student count: $e');
      }
      
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        String message = 'Группа "${_nameController.text.trim()}" создана\n';
        message += 'Студентов добавлено: $successCount';
        if (failCount > 0) {
          message += ' (ошибок: $failCount)';
        }
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: failCount > 0 ? Colors.orange : ThemeHelper.getSuccess(context),
            duration: Duration(seconds: 4),
          ),
        );
        Navigator.of(context).pop();
      }
      
    } catch (e) {
      print('Error creating group: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Ошибка создания группы: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}
