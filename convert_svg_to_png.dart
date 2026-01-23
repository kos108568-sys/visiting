import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/rendering.dart';

void main() async {
  print('Конвертируем SVG в PNG для launcher icon...');
  
  // Создаем PNG 1024x1024 на основе нашего SVG дизайна
  final size = 1024;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  
  // Фон с градиентом
  final backgroundPaint = Paint()
    ..shader = LinearGradient(
      colors: [Color(0xFF4A90E2), Color(0xFF357ABD)],
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
    ).createShader(Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()));
  
  canvas.drawRect(Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()), backgroundPaint);
  
  // Белые полоски для чеклиста
  final whitePaint = Paint()..color = Colors.white;
  final startY = size * 0.25;
  final lineHeight = size / 13.5;
  final lineWidth = size * 0.44;
  final startX = size * 0.28;
  
  // Три полоски
  for (int i = 0; i < 3; i++) {
    final y = startY + (i * lineHeight * 2);
    canvas.drawRect(Rect.fromLTWH(startX, y, lineWidth, lineHeight), whitePaint);
  }
  
  // Галочки и крестик
  final iconSize = size / 36.0;
  final iconX = startX + iconSize;
  
  // Зеленые галочки
  final greenPaint = Paint()..color = Color(0xFF4CAF50);
  
  // Первая галочка
  _drawCheckmark(canvas, iconX, startY + iconSize, iconSize, greenPaint);
  
  // Вторая галочка  
  _drawCheckmark(canvas, iconX, startY + lineHeight * 2 + iconSize, iconSize, greenPaint);
  
  // Красный крестик
  final redPaint = Paint()..color = Color(0xFFF44336);
  canvas.drawRect(
    Rect.fromLTWH(iconX, startY + lineHeight * 4 + iconSize, iconSize * 1.5, iconSize * 1.5),
    redPaint,
  );
  
  // Текст "VISITING"
  final textPainter = TextPainter(
    text: TextSpan(
      text: 'VISITING',
      style: TextStyle(
        color: Colors.white,
        fontSize: size / 12,
        fontWeight: FontWeight.bold,
      ),
    ),
    textDirection: TextDirection.ltr,
  );
  textPainter.layout();
  textPainter.paint(
    canvas,
    Offset(
      (size - textPainter.width) / 2,
      size * 0.75,
    ),
  );
  
  // Сохраняем изображение
  final picture = recorder.endRecording();
  final image = await picture.toImage(size, size);
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  
  // Сохраняем файл
  final file = File('app_icon.png');
  await file.writeAsBytes(byteData!.buffer.asUint8List());
  
  print('✅ Создан app_icon.png из SVG дизайна');
  print('Теперь можно запустить: dart run flutter_launcher_icons');
}

void _drawCheckmark(Canvas canvas, double x, double y, double size, Paint paint) {
  final path = Path();
  path.moveTo(x, y + size * 0.5);
  path.lineTo(x + size * 0.3, y + size * 0.8);
  path.lineTo(x + size * 0.8, y + size * 0.2);
  canvas.drawPath(path, paint);
}
