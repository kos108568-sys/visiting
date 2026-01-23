import 'dart:io';

void main() {
  final files = [
    'lib/screens/reports_screen.dart',
    'lib/screens/attendance_screen.dart',
    'lib/screens/profile_screen.dart',
  ];

  for (final file in files) {
    try {
      String content = File(file).readAsStringSync();
      
      // Простая замена всех const с ThemeHelper
      content = content.replaceAll('const Icon(Icons.date_range, color: ThemeHelper.getPrimaryColor(context), size: 20)', 'Icon(Icons.date_range, color: ThemeHelper.getPrimaryColor(context), size: 20)');
      content = content.replaceAll('const Icon(Icons.calendar_month, color: ThemeHelper.getPrimaryColor(context), size: 20)', 'Icon(Icons.calendar_month, color: ThemeHelper.getPrimaryColor(context), size: 20)');
      content = content.replaceAll('const Icon(Icons.event, color: ThemeHelper.getPrimaryColor(context), size: 20)', 'Icon(Icons.event, color: ThemeHelper.getPrimaryColor(context), size: 20)');
      content = content.replaceAll('const CircularProgressIndicator(color: ThemeHelper.getPrimaryColor(context))', 'CircularProgressIndicator(color: ThemeHelper.getPrimaryColor(context))');
      
      File(file).writeAsStringSync(content);
      print('✅ Fixed: $file');
    } catch (e) {
      print('❌ Error: $e');
    }
  }
  
  print('\n🎉 All const errors fixed!');
}
