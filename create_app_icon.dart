import 'dart:io';
import 'dart:convert';

void main() async {
  // Создаем простой SVG значок
  final svgContent = '''
<svg width="108" height="108" viewBox="0 0 108 108" xmlns="http://www.w3.org/2000/svg">
  <!-- Фон -->
  <rect width="108" height="108" fill="#4A90E2"/>
  
  <!-- Градиентный эффект -->
  <rect width="108" height="54" fill="#357ABD"/>
  
  <!-- Иконка посещаемости (чеклист) -->
  <rect x="30" y="25" width="48" height="8" fill="white"/>
  <rect x="30" y="40" width="48" height="8" fill="white"/>
  <rect x="30" y="55" width="48" height="8" fill="white"/>
  
  <!-- Галочки для посещаемости -->
  <path d="M35 27l3 3l5 -5" fill="#4CAF50" stroke="#4CAF50" stroke-width="2"/>
  <path d="M35 42l3 3l5 -5" fill="#4CAF50" stroke="#4CAF50" stroke-width="2"/>
  <rect x="35" y="57" width="5" height="5" fill="#F44336"/>
  
  <!-- Текст "VISITING" -->
  <text x="54" y="80" font-family="Arial" font-size="8" fill="white" text-anchor="middle">VISITING</text>
</svg>
''';

  // Сохраняем SVG файл
  final svgFile = File('app_icon.svg');
  await svgFile.writeAsString(svgContent);
  
  print('SVG файл создан: app_icon.svg');
  print('Теперь используйте онлайн-генератор значков Android для создания PNG файлов:');
  print('1. Откройте https://romannurik.github.io/AndroidAssetStudio/');
  print('2. Загрузите SVG файл');
  print('3. Скачайте сгенерированные значки');
  print('4. Замените файлы в папках android/app/src/main/res/mipmap-*/');
}
