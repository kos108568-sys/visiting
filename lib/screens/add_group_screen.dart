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
      // Получаем текущих студентов в Firestore
      final currentStudents = await _groupService.getGroupStudents(widget.group!.id).first;
      
      int updatedPhotos = 0;
      int addedStudents = 0;
      int deletedStudents = 0;
      
      // Удаляем студентов, которых больше нет в списке
      for (var currentStudent in currentStudents) {
        final exists = _students.any((s) => s.name == currentStudent.name);
        if (!exists) {
          await _groupService.deleteStudent(currentStudent.id);
          deletedStudents++;
        }
      }
      
      // Обновляем существующих студентов и добавляем новых
      for (var studentWithPhoto in _students) {
        final currentStudent = currentStudents.firstWhere(
          (s) => s.name == studentWithPhoto.name,
          orElse: () => Student(id: '', name: '', groupId: '', createdAt: DateTime.now()),
        );
        
        String? photoUrl;
        
        // Если есть локальный путь - загружаем новое фото
        if (studentWithPhoto.localImagePath != null) {
          try {
            photoUrl = await _uploadStudentPhoto(studentWithPhoto.localImagePath!, studentWithPhoto.name);
          } catch (e) {
            print('Error uploading photo for ${studentWithPhoto.name}: $e');
            photoUrl = studentWithPhoto.photoUrl; // Используем старое фото
          }
        } else {
          // Используем существующее фото или null
          photoUrl = studentWithPhoto.photoUrl;
        }
        
        if (currentStudent.id.isEmpty) {
          // Новый студент - добавляем
          await _groupService.addStudentToGroupWithPhoto(widget.group!.id, studentWithPhoto.name, photoUrl);
          addedStudents++;
        } else {
          // Существующий студент - обновляем фото если нужно
          if (photoUrl != null && photoUrl != currentStudent.photoUrl) {
            await _groupService.updateStudentPhoto(currentStudent.id, photoUrl);
            updatedPhotos++;
          }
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
    if (_nameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Пожалуйста, введите название группы'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      if (widget.group != null) {
        // Редактирование существующей группы
        await _groupService.updateGroup(
          groupId: widget.group!.id,
          name: _nameController.text.trim(),
          description: '${_selectedDepartment}, ${_selectedCourse}',
          department: _selectedDepartment,
        );
        
        // Обновляем студентов с фото
        await _updateGroupStudents();
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Группа успешно обновлена'),
              backgroundColor: ThemeHelper.getSuccess(context),
            ),
          );
          Navigator.of(context).pop();
        }
      } else {
        // Создание новой группы
        final groupId = await _groupService.createGroup(
          name: _nameController.text.trim(),
          description: '${_selectedDepartment}, ${_selectedCourse}',
          department: _selectedDepartment,
        );
        
        // Добавляем студентов с фото
        int uploadedPhotos = 0;
        int totalPhotos = _students.where((s) => s.localImagePath != null).length;
        
        // Обновляем UI для показа прогресса
        setState(() {
          _uploadProgress = 'Загрузка фото студентов...';
          _uploadedCount = 0;
          _totalToUpload = totalPhotos;
        });
        
        // Используем Future.wait для параллельной загрузки фото
        final futures = <Future<void>>[];
        
        for (var studentWithPhoto in _students) {
          futures.add(() async {
            try {
              String? photoUrl;
              
              // Загружаем фото если есть локальный путь
              if (studentWithPhoto.localImagePath != null) {
                photoUrl = await _uploadStudentPhoto(studentWithPhoto.localImagePath!, studentWithPhoto.name);
                if (photoUrl != null) {
                  uploadedPhotos++;
                  setState(() {
                    _uploadedCount = uploadedPhotos;
                    _uploadProgress = 'Загружено фото: $_uploadedCount/$_totalToUpload';
                  });
                }
              } else {
                photoUrl = studentWithPhoto.photoUrl;
              }
              
              // Создаем студента с фото
              await _groupService.addStudentToGroupWithPhoto(groupId, studentWithPhoto.name, photoUrl);
            } catch (e) {
              print('Error adding student ${studentWithPhoto.name}: $e');
              // Продолжаем добавление других студентов
            }
          }());
        }
        
        // Ждем завершения всех загрузок
        await Future.wait(futures);
        
        // Сбрасываем прогресс
        setState(() {
          _uploadProgress = '';
          _uploadedCount = 0;
          _totalToUpload = 0;
        });
        
        if (mounted) {
          String message = 'Группа успешно создана';
          if (totalPhotos > 0) {
            message += ' (загружено фото: $uploadedPhotos/$totalPhotos)';
          }
          
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(message),
              backgroundColor: ThemeHelper.getSuccess(context),
              duration: Duration(seconds: totalPhotos > 0 ? 4 : 2),
            ),
          );
          Navigator.of(context).pop();
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Ошибка: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _uploadProgress = '';
          _uploadedCount = 0;
          _totalToUpload = 0;
        });
      }
    }
  }
}
