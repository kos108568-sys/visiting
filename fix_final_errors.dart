import 'dart:io';

void main() {
  final files = {
    'lib/screens/reports_screen.dart': [
      'const CircularProgressIndicator(color: ThemeHelper.getPrimaryColor(context))',
      'CircularProgressIndicator(color: ThemeHelper.getPrimaryColor(context))'
    ],
    'lib/screens/profile_screen.dart': [
      'const CircularProgressIndicator(color: ThemeHelper.getPrimaryColor(context))',
      'CircularProgressIndicator(color: ThemeHelper.getPrimaryColor(context))',
      'ThemeHelper.getDestructive(context)Foreground',
      'ThemeHelper.getDestructive(context)'
    ],
    'lib/screens/attendance_screen.dart': [
      'const Color color = ThemeHelper.getPrimaryColor(context)',
      'Color color = ThemeHelper.getPrimaryColor(context)'
    ]
  };

  for (final file in files.keys) {
    try {
      String content = File(file).readAsStringSync();
      
      final replacements = files[file]!;
      for (int i = 0; i < replacements.length; i += 2) {
        content = content.replaceAll(replacements[i], replacements[i + 1]);
      }
      
      File(file).writeAsStringSync(content);
      print('✅ Fixed: $file');
    } catch (e) {
      print('❌ Error fixing $file: $e');
    }
  }
  
  print('\n🎉 Final errors fixed!');
}
