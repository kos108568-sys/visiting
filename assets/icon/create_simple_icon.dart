import 'dart:io';
import 'dart:typed_data';

// Создаем простой PNG значок с синим фоном и белой буквой V
void main() async {
  // Создаем простое изображение 1024x1024
  final size = 1024;
  final bytes = Uint8List(size * size * 4); // RGBA
  
  // Заполняем синим фоном
  for (int y = 0; y < size; y++) {
    for (int x = 0; x < size; x++) {
      final index = (y * size + x) * 4;
      bytes[index] = 74;     // R
      bytes[index + 1] = 144; // G  
      bytes[index + 2] = 226; // B
      bytes[index + 3] = 255; // A
    }
  }
  
  // Рисуем простую букву V в центре
  final centerX = size ~/ 2;
  final centerY = size ~/ 2;
  final vSize = size ~/ 3;
  
  for (int y = -vSize ~/ 2; y <= vSize ~/ 2; y++) {
    for (int x = -vSize ~/ 2; x <= vSize ~/ 2; x++) {
      // Простая форма буквы V
      if ((y >= 0 && (x.abs() <= y.abs())) || 
          (y < 0 && (x.abs() <= vSize ~/ 2 + y.abs()))) {
        final px = centerX + x;
        final py = centerY + y;
        if (px >= 0 && px < size && py >= 0 && py < size) {
          final index = (py * size + px) * 4;
          bytes[index] = 255;     // R (белый)
          bytes[index + 1] = 255; // G (белый)
          bytes[index + 2] = 255; // B (белый)
          bytes[index + 3] = 255; // A
        }
      }
    }
  }
  
  // Сохраняем как PNG в правильную директорию
  final file = File('assets/icon/app_icon.png');
  await file.writeAsBytes(bytes);
  
  print('Создан простой значок: assets/icon/app_icon.png');
  print('Теперь создайте адаптивную версию assets/icon/app_icon_adaptive.png');
  print('Запустите flutter pub get и dart run flutter_launcher_icons для обновления иконок приложения');
}
