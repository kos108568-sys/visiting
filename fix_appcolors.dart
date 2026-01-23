import 'dart:io';

void main() {
  final file = 'lib/screens/groups_screen.dart';
  
  try {
    String content = File(file).readAsStringSync();
    
    // Заменяем оставшиеся AppColors
    content = content.replaceAll('AppColors.muted', 'ThemeHelper.getMutedForeground(context)');
    
    File(file).writeAsStringSync(content);
    print('✅ Fixed AppColors in groups_screen.dart');
  } catch (e) {
    print('❌ Error: $e');
  }
  
  print('\n🎉 AppColors fixed!');
}
