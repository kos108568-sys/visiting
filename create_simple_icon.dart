import 'dart:io';
import 'dart:typed_data';

void main() {
  print('Создаем минимальный launcher icon...');
  
  // Создаем очень маленький PNG 32x32 для теста
  final size = 32;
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
  
  // Рисуем простую букву V в центре (белая)
  final centerX = size ~/ 2;
  final centerY = size ~/ 2;
  
  // Простая V
  for (int i = 0; i < 8; i++) {
    final x1 = centerX - 8 + i;
    final y1 = centerY - 4 + i;
    final x2 = centerX + 8 - i;
    final y2 = centerY - 4 + i;
    
    if (x1 >= 0 && x1 < size && y1 >= 0 && y1 < size) {
      final index = (y1 * size + x1) * 4;
      bytes[index] = 255;     // R
      bytes[index + 1] = 255; // G
      bytes[index + 2] = 255; // B
      bytes[index + 3] = 255; // A
    }
    
    if (x2 >= 0 && x2 < size && y2 >= 0 && y2 < size) {
      final index = (y2 * size + x2) * 4;
      bytes[index] = 255;     // R
      bytes[index + 1] = 255; // G
      bytes[index + 2] = 255; // B
      bytes[index + 3] = 255; // A
    }
  }
  
  // Создаем BMP файл (проще чем PNG)
  final bmpData = _createBMP(bytes, size, size);
  
  // Сохраняем файл
  final file = File('app_icon_simple.png');
  file.writeAsBytesSync(bmpData);
  
  print('✅ Создан app_icon_simple.png');
  print('Размер файла: ${bmpData.length} байт');
}

Uint8List _createBMP(Uint8List pixels, int width, int height) {
  final output = BytesBuilder();
  
  // BMP header (14 bytes)
  output.add([0x42, 0x4D]); // "BM"
  output.add(_int32Bytes(54 + pixels.length)); // File size
  output.add([0x00, 0x00, 0x00, 0x00]); // Reserved
  output.add([0x36, 0x00, 0x00, 0x00]); // Offset to pixel data
  
  // DIB header (40 bytes)
  output.add([0x28, 0x00, 0x00, 0x00]); // Header size
  output.add(_int32Bytes(width)); // Width
  output.add(_int32Bytes(height)); // Height
  output.add([0x01, 0x00]); // Planes
  output.add([0x20, 0x00]); // Bits per pixel (32)
  output.add([0x00, 0x00, 0x00, 0x00]); // Compression (none)
  output.add([0x00, 0x00, 0x00, 0x00]); // Image size (can be 0 for uncompressed)
  output.add([0x13, 0x0B, 0x00, 0x00]); // X pixels per meter
  output.add([0x13, 0x0B, 0x00, 0x00]); // Y pixels per meter
  output.add([0x00, 0x00, 0x00, 0x00]); // Colors used
  output.add([0x00, 0x00, 0x00, 0x00]); // Important colors
  
  // Pixel data (BMP stores bottom-to-top)
  for (int y = height - 1; y >= 0; y--) {
    for (int x = 0; x < width; x++) {
      final index = (y * width + x) * 4;
      output.add([
        pixels[index + 2], // B
        pixels[index + 1], // G
        pixels[index],     // R
        pixels[index + 3], // A
      ]);
    }
  }
  
  return output.toBytes();
}

Uint8List _int32Bytes(int value) {
  return Uint8List.fromList([
    value & 0xFF,
    (value >> 8) & 0xFF,
    (value >> 16) & 0xFF,
    (value >> 24) & 0xFF,
  ]);
}
