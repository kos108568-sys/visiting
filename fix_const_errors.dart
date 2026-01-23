import 'dart:io';

void main() {
  // Файлы для исправления
  final files = [
    'lib/screens/reports_screen.dart',
    'lib/screens/attendance_screen.dart',
    'lib/screens/profile_screen.dart',
    'lib/widgets/dashboard_widgets.dart',
  ];

  for (final file in files) {
    try {
      final content = File(file).readAsStringSync();
      
      // Исправляем const выражения
      String updatedContent = content
          // Заменяем const Icon с ThemeHelper на обычный Icon
          .replaceAllMapped(RegExp(r'const Icon\([^,]+,\s*color:\s*ThemeHelper\.[^)]+\)'), (match) {
            return match.group(0)!.replaceFirst('const ', '');
          })
          // Заменяем const CircularProgressIndicator с ThemeHelper
          .replaceAllMapped(RegExp(r'const CircularProgressIndicator\([^)]*color:\s*ThemeHelper\.[^)]+\)'), (match) {
            return match.group(0)!.replaceFirst('const ', '');
          });
      
      // Записываем обновленный файл
      File(file).writeAsStringSync(updatedContent);
      print('✅ Fixed const: $file');
      
    } catch (e) {
      print('❌ Error fixing const in $file: $e');
    }
  }
  
  print('\n🎉 Const errors fixed!');
}
