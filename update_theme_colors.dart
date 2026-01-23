import 'dart:io';
import 'dart:convert';

void main() {
  // Файлы для обновления
  final files = [
    'lib/screens/groups_screen.dart',
    'lib/screens/attendance_screen.dart',
    'lib/screens/reports_screen.dart',
    'lib/screens/profile_screen.dart',
    'lib/screens/add_group_screen.dart',
    'lib/screens/group_details_screen.dart',
    'lib/widgets/bottom_navigation.dart',
    'lib/widgets/dashboard_widgets.dart',
  ];

  for (final file in files) {
    try {
      final content = File(file).readAsStringSync();
      
      // Заменяем AppColors на ThemeHelper
      String updatedContent = content
          .replaceAll('AppColors.background', 'ThemeHelper.getBackground(context)')
          .replaceAll('AppColors.foreground', 'ThemeHelper.getForegroundColor(context)')
          .replaceAll('AppColors.card', 'ThemeHelper.getCardColor(context)')
          .replaceAll('AppColors.border', 'ThemeHelper.getBorderColor(context)')
          .replaceAll('AppColors.input', 'ThemeHelper.getInputColor(context)')
          .replaceAll('AppColors.mutedForeground', 'ThemeHelper.getMutedForeground(context)')
          .replaceAll('AppColors.primary', 'ThemeHelper.getPrimaryColor(context)')
          .replaceAll('AppColors.primaryForeground', 'ThemeHelper.getButtonTextColor(context)')
          .replaceAll('AppColors.primaryLight', 'ThemeHelper.getPrimaryColor(context)')
          .replaceAll('AppColors.primaryDark', 'ThemeHelper.getPrimaryColor(context)')
          .replaceAll('AppColors.secondary', 'ThemeHelper.getPrimaryColor(context)')
          .replaceAll('AppColors.secondaryForeground', 'ThemeHelper.getButtonTextColor(context)')
          .replaceAll('AppColors.secondaryLight', 'ThemeHelper.getPrimaryColor(context)')
          .replaceAll('AppColors.secondaryDark', 'ThemeHelper.getPrimaryColor(context)')
          .replaceAll('AppColors.success', 'ThemeHelper.getSuccess(context)')
          .replaceAll('AppColors.successForeground', 'Colors.white')
          .replaceAll('AppColors.successLight', 'ThemeHelper.getSuccess(context)')
          .replaceAll('AppColors.successDark', 'ThemeHelper.getSuccess(context)')
          .replaceAll('AppColors.warning', 'ThemeHelper.getWarning(context)')
          .replaceAll('AppColors.warningForeground', 'Colors.white')
          .replaceAll('AppColors.warningLight', 'ThemeHelper.getWarning(context)')
          .replaceAll('AppColors.warningDark', 'ThemeHelper.getWarning(context)')
          .replaceAll('AppColors.destructive', 'ThemeHelper.getDestructive(context)')
          .replaceAll('AppColors.destructiveForeground', 'Colors.white')
          .replaceAll('AppColors.destructiveLight', 'ThemeHelper.getDestructive(context)')
          .replaceAll('AppColors.destructiveDark', 'ThemeHelper.getDestructive(context)')
          .replaceAll('AppColors.radiusMd', '16')
          .replaceAll('AppColors.radiusSm', '12')
          .replaceAll('AppColors.radiusLg', '24');
      
      // Записываем обновленный файл
      File(file).writeAsStringSync(updatedContent);
      print('✅ Updated: $file');
      
    } catch (e) {
      print('❌ Error updating $file: $e');
    }
  }
  
  print('\n🎉 Theme colors migration completed!');
}
