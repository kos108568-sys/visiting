import 'dart:io';

void main() {
  // Файлы для исправления
  final files = [
    'lib/screens/attendance_screen.dart',
    'lib/screens/add_group_screen.dart',
  ];

  for (final file in files) {
    try {
      final content = File(file).readAsStringSync();
      
      // Исправляем ошибки с Dark
      String updatedContent = content
          .replaceAll('ThemeHelper.getSuccess(context)Dark', 'ThemeHelper.getSuccess(context)')
          .replaceAll('ThemeHelper.getDestructive(context)Dark', 'ThemeHelper.getDestructive(context)')
          .replaceAll('ThemeHelper.getPrimaryColor(context)Dark', 'ThemeHelper.getPrimaryColor(context)')
          .replaceAll('ThemeHelper.getWarning(context)Dark', 'ThemeHelper.getWarning(context)');
      
      // Записываем обновленный файл
      File(file).writeAsStringSync(updatedContent);
      print('✅ Fixed: $file');
      
    } catch (e) {
      print('❌ Error fixing $file: $e');
    }
  }
  
  print('\n🎉 Dark errors fixed!');
}
