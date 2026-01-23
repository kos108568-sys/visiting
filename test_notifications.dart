import 'package:flutter/material.dart';
import 'lib/services/notification_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Инициализируем сервис уведомлений
  await NotificationService().initialize();
  
  print('🚀 Тестирование уведомлений...');
  
  // 1. Тест мгновенного уведомления
  print('\n📱 1. Отправка мгновенного уведомления...');
  await NotificationService().showInstantNotification(
    'Тестовое уведомление',
    'Это тестовое мгновенное уведомление от приложения Visiting',
  );
  print('✅ Мгновенное уведомление отправлено!');
  
  // 2. Тест запланированного уведомления (через 10 секунд)
  print('\n⏰ 2. Планирование уведомления через 10 секунд...');
  await NotificationService().scheduleDailyReminder(
    'Тестовая группа',
    TimeOfDay(hour: TimeOfDay.now().hour, minute: TimeOfDay.now().minute + 1),
  );
  print('✅ Запланированное уведомление установлено!');
  
  // 3. Получаем FCM токен
  print('\n🔑 3. Получение FCM токена...');
  final notificationService = NotificationService();
  final fcmToken = notificationService.fcmToken;
  if (fcmToken != null) {
    print('✅ FCM Token: $fcmToken');
    print('💡 Используйте этот токен для отправки пуш-уведомлений через Firebase Console');
  } else {
    print('❌ Не удалось получить FCM токен');
  }
  
  print('\n🎯 Как проверить пуш-уведомления:');
  print('1. Мгновенное уведомление должно появиться сразу');
  print('2. Запланированное уведомление через 1 минуту');
  print('3. Используйте FCM токен для отправки через Firebase Console');
  print('4. Проверьте разрешения уведомлений в настройках телефона');
  
  // Ждем для демонстрации
  print('\n⏳ Ожидание 5 секунд для демонстрации...');
  await Future.delayed(const Duration(seconds: 5));
  
  print('\n✨ Тест завершен!');
}
