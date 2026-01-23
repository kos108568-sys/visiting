import 'dart:io';

void main() {
  final files = [
    'lib/screens/profile_screen.dart',
    'lib/screens/reports_screen.dart',
    'lib/screens/attendance_screen.dart',
  ];

  for (final file in files) {
    try {
      String content = File(file).readAsStringSync();
      
      // Убираем const из всех CircularProgressIndicator с ThemeHelper
      content = content.replaceAllMapped(
        RegExp(r'const CircularProgressIndicator\(color: ThemeHelper\.getPrimaryColor\(context\)\)'),
        (match) => 'CircularProgressIndicator(color: ThemeHelper.getPrimaryColor(context))'
      );
      
      // Убираем const из Color с ThemeHelper
      content = content.replaceAllMapped(
        RegExp(r'const Color color = ThemeHelper\.getPrimaryColor\(context\)'),
        (match) => 'Color color = ThemeHelper.getPrimaryColor(context)'
      );
      
      File(file).writeAsStringSync(content);
      print('✅ Fixed const in: $file');
    } catch (e) {
      print('❌ Error fixing $file: $e');
    }
  }
  
  print('\n🎉 Manual const fixes completed!');
}
