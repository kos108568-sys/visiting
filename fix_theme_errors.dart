import 'dart:io';

void main() {
  // Файлы для исправления
  final files = [
    'lib/widgets/dashboard_widgets.dart',
    'lib/screens/groups_screen.dart',
  ];

  for (final file in files) {
    try {
      final content = File(file).readAsStringSync();
      
      // Исправляем ошибки с Foreground
      String updatedContent = content
          .replaceAll('ThemeHelper.getPrimaryColor(context)Foreground', 'ThemeHelper.getPrimaryColor(context)')
          .replaceAll('ThemeHelper.getPrimaryColor(context)Dark', 'ThemeHelper.getPrimaryColor(context)')
          .replaceAll('AppColors.radiusMd', '16')
          .replaceAll('AppColors.radiusSm', '12')
          .replaceAll('AppColors.radiusLg', '24');
      
      // Записываем обновленный файл
      File(file).writeAsStringSync(updatedContent);
      print('✅ Fixed: $file');
      
    } catch (e) {
      print('❌ Error fixing $file: $e');
    }
  }
  
  print('\n🎉 Theme errors fixed!');
}
