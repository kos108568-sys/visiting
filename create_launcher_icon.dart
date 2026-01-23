import 'dart:io';
import 'dart:typed_data';

void main() {
  print('Создаем простой launcher icon...');
  
  // Создаем PNG файл 1024x1024 с синим фоном и буквой V
  final size = 1024;
  final bytes = Uint8List(size * size * 4); // RGBA
  
  // Заполняем синим градиентным фоном
  for (int y = 0; y < size; y++) {
    for (int x = 0; x < size; x++) {
      final index = (y * size + x) * 4;
      
      // Градиент от синего к более темному синему
      final gradient = y / size;
      final r = (74 * (1 - gradient * 0.3)).round();
      final g = (144 * (1 - gradient * 0.3)).round();
      final b = (226 * (1 - gradient * 0.3)).round();
      
      bytes[index] = r;     // R
      bytes[index + 1] = g; // G  
      bytes[index + 2] = b; // B
      bytes[index + 3] = 255; // A
    }
  }
  
  // Рисуем большую букву V в центре
  final centerX = size ~/ 2;
  final centerY = size ~/ 2;
  final vWidth = size ~/ 3;
  final vHeight = size ~/ 2;
  
  for (int y = -vHeight ~/ 2; y <= vHeight ~/ 2; y++) {
    for (int x = -vWidth ~/ 2; x <= vWidth ~/ 2; x++) {
      // Форма буквы V
      final progress = (y + vHeight ~/ 2) / vHeight;
      final allowedWidth = (vWidth * progress).round();
      
      if (x.abs() <= allowedWidth) {
        final px = centerX + x;
        final py = centerY + y;
        if (px >= 0 && px < size && py >= 0 && py < size) {
          final index = (py * size + px) * 4;
          bytes[index] = 255;     // R (белый)
          bytes[index + 1] = 255; // G (белый)
          bytes[index + 2] = 255; // B (белый)
          bytes[index + 3] = 255; // A (непрозрачный)
        }
      }
    }
  }
  
  // Создаем простую PNG структуру
  final pngData = _createSimplePNG(bytes, size, size);
  
  // Сохраняем файл
  final file = File('app_icon.png');
  file.writeAsBytesSync(pngData);
  
  print('✅ Создан app_icon.png');
  print('Теперь запустите: dart run flutter_launcher_icons');
}

Uint8List _createSimplePNG(Uint8List pixels, int width, int height) {
  final output = BytesBuilder();
  
  // PNG сигнатура
  output.add([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
  
  // IHDR chunk
  final ihdrData = BytesBuilder();
  ihdrData.add(_int32Bytes(width));
  ihdrData.add(_int32Bytes(height));
  ihdrData.add([8, 6, 0, 0, 0]); // bit depth=8, color type=6 (RGBA)
  
  _addChunk(output, 'IHDR', ihdrData.toBytes());
  
  // IDAT chunk (упрощенные данные)
  final idatData = _compressPixels(pixels);
  _addChunk(output, 'IDAT', idatData);
  
  // IEND chunk
  _addChunk(output, 'IEND', Uint8List(0));
  
  return output.toBytes();
}

void _addChunk(BytesBuilder output, String type, Uint8List data) {
  final typeBytes = type.codeUnits;
  final crc = _calculateCRC([...typeBytes, ...data]);
  
  output.add(_int32Bytes(data.length));
  output.add(typeBytes);
  output.add(data);
  output.add(_int32Bytes(crc));
}

Uint8List _int32Bytes(int value) {
  return Uint8List.fromList([
    (value >> 24) & 0xFF,
    (value >> 16) & 0xFF,
    (value >> 8) & 0xFF,
    value & 0xFF,
  ]);
}

int _calculateCRC(List<int> data) {
  int crc = 0xFFFFFFFF;
  for (int byte in data) {
    crc ^= byte;
    for (int i = 0; i < 8; i++) {
      crc = (crc & 1) != 0 ? (crc >>> 1) ^ 0xEDB88320 : crc >>> 1;
    }
  }
  return ~crc;
}

Uint8List _compressPixels(Uint8List pixels) {
  final result = BytesBuilder();
  result.add([0x78, 0x01]); // zlib header
  result.add(pixels);
  result.add([0x00, 0x00, 0x00, 0x00]); // Adler32 (упрощено)
  return result.toBytes();
}
