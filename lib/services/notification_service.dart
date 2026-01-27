import 'package:flutter/material.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:async';
import 'dart:io';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FirebaseMessaging _firebaseMessaging = FirebaseMessaging.instance;
  final FlutterLocalNotificationsPlugin _localNotifications = FlutterLocalNotificationsPlugin();
  
  bool _isInitialized = false;
  String? _fcmToken;
  
  // Callback для обработки входящих сообщений
  final StreamController<RemoteMessage> _messageStreamController = StreamController<RemoteMessage>.broadcast();
  Stream<RemoteMessage> get messageStream => _messageStreamController.stream;

  // Stream для уведомлений из Firestore
  StreamController<Map<String, dynamic>>? _firestoreNotificationStream;
  Stream<Map<String, dynamic>>? get firestoreNotificationStream => _firestoreNotificationStream?.stream;

  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      // Инициализация timezone
      tz.initializeTimeZones();
      
      // Запрос разрешений
      await _requestPermissions();
      
      // Инициализация локальных уведомлений
      await _initializeLocalNotifications();
      
      // Инициализация Firebase Messaging
      await _initializeFirebaseMessaging();
      
      // Планируем ежедневное уведомление на 8:35
      await _scheduleDailyAttendanceReminder();
      
      // Начинаем слушать уведомления из Firestore
      _listenToFirestoreNotifications();
      
      _isInitialized = true;
      // NotificationService initialized successfully
    } catch (e) {
      // Error initializing NotificationService: $e
    }
  }

  void _listenToFirestoreNotifications() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    _firestoreNotificationStream = StreamController<Map<String, dynamic>>.broadcast();

    FirebaseFirestore.instance
        .collection('notifications')
        .where('userId', isEqualTo: user.uid)
        .where('isRead', isEqualTo: false)
        .snapshots()
        .listen((snapshot) {
      for (var change in snapshot.docChanges) {
        if (change.type == DocumentChangeType.added) {
          final notificationData = change.doc.data() as Map<String, dynamic>;
          
          // Показываем локальное уведомление
          _showLocalNotification(
            notificationData['title'] as String? ?? 'Новое уведомление',
            notificationData['body'] as String? ?? 'У вас новое уведомление',
          );
          
          // Отправляем в стрим
          _firestoreNotificationStream?.add(notificationData);
        }
      }
    });
  }

  Future<void> markNotificationAsRead(String notificationId) async {
    try {
      await FirebaseFirestore.instance
          .collection('notifications')
          .doc(notificationId)
          .update({'isRead': true});
    } catch (e) {
      // Error marking notification as read: $e
    }
  }

  Future<int> getUnreadNotificationsCount() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return 0;

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('notifications')
          .where('userId', isEqualTo: user.uid)
          .where('isRead', isEqualTo: false)
          .get();
      
      return snapshot.docs.length;
    } catch (e) {
      return 0;
    }
  }

  Future<void> _requestPermissions() async {
    // Для Android
    if (Platform.isAndroid) {
      await _firebaseMessaging.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );
    }
    
    // Для iOS
    if (Platform.isIOS) {
      final notificationPermission = await Permission.notification.request();
      if (notificationPermission.isDenied) {
        // Notification permission denied
      }
    }
  }

  Future<void> _initializeLocalNotifications() async {
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const DarwinInitializationSettings initializationSettingsIOS =
        DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const InitializationSettings initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsIOS,
    );

    await _localNotifications.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: _onNotificationTapped,
    );
  }

  Future<void> _initializeFirebaseMessaging() async {
    // Получаем FCM токен
    _fcmToken = await _firebaseMessaging.getToken();
    // FCM Token: $_fcmToken
    
    // Отслеживаем изменения токена
    _firebaseMessaging.onTokenRefresh.listen((token) {
      _fcmToken = token;
      // FCM Token refreshed: $token
    });

    // Обрабатываем сообщения в foreground
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
    
    // Обрабатываем сообщения когда приложение в фоне
    FirebaseMessaging.onMessageOpenedApp.listen(_handleMessageOpenedApp);
    
    // Обрабатываем сообщения когда приложение полностью закрыто
    final initialMessage = await _firebaseMessaging.getInitialMessage();
    if (initialMessage != null) {
      _handleMessageOpenedApp(initialMessage);
    }
  }

  void _handleForegroundMessage(RemoteMessage message) {
    // Received foreground message: ${message.messageId}
    
    // Показываем локальное уведомление
    _showLocalNotification(message.notification?.title ?? 'Новое уведомление', 
                         message.notification?.body ?? 'У вас новое уведомление');
    
    // Отправляем в поток
    _messageStreamController.add(message);
  }

  void _handleMessageOpenedApp(RemoteMessage message) {
    // Message opened app: ${message.messageId}
    _messageStreamController.add(message);
  }

  Future<void> _showLocalNotification(String title, String body) async {
    const AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails(
      'visiting_channel',
      'Visiting Notifications',
      channelDescription: 'Notifications for attendance reminders',
      importance: Importance.high,
      priority: Priority.high,
      showWhen: true,
    );

    const DarwinNotificationDetails iOSPlatformChannelSpecifics =
        DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const NotificationDetails platformChannelSpecifics = NotificationDetails(
      android: androidPlatformChannelSpecifics,
      iOS: iOSPlatformChannelSpecifics,
    );

    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch.remainder(100000),
      title,
      body,
      platformChannelSpecifics,
    );
  }

  void _onNotificationTapped(NotificationResponse response) {
    // Notification tapped: ${response.payload}
    // Здесь можно добавить навигацию по тапу на уведомление
  }

  // Методы для отправки уведомлений
  Future<void> showAttendanceReminder(String groupName, String time) async {
    const AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails(
      'attendance_channel',
      'Attendance Reminders',
      channelDescription: 'Reminders for marking attendance',
      importance: Importance.high,
      priority: Priority.high,
      showWhen: true,
    );

    const DarwinNotificationDetails iOSPlatformChannelSpecifics =
        DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const NotificationDetails platformChannelSpecifics = NotificationDetails(
      android: androidPlatformChannelSpecifics,
      iOS: iOSPlatformChannelSpecifics,
    );

    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch.remainder(100000),
      'Напоминание о посещаемости',
      'Не забудьте отметить посещаемость для группы "$groupName" в $time',
      platformChannelSpecifics,
    );
  }

  Future<void> showReportReady(String groupName) async {
    const AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails(
      'reports_channel',
      'Report Notifications',
      channelDescription: 'Notifications when reports are ready',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      showWhen: true,
    );

    const DarwinNotificationDetails iOSPlatformChannelSpecifics =
        DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
        );

    const NotificationDetails platformChannelSpecifics = NotificationDetails(
      android: androidPlatformChannelSpecifics,
      iOS: iOSPlatformChannelSpecifics,
    );

    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch.remainder(100000),
      'Отчет готов',
      'Отчет по группе "$groupName" готов к просмотру',
      platformChannelSpecifics,
    );
  }

  Future<void> showStudentAlert(String studentName, String alertType) async {
    String title;
    String body;
    
    switch (alertType) {
      case 'absent':
        title = 'Пропуск студента';
        body = 'Студент $studentName отсутствует без уважительной причины';
        break;
      case 'low_attendance':
        title = 'Низкая посещаемость';
        body = 'У студента $studentName низкая посещаемость';
        break;
      default:
        title = 'Уведомление о студенте';
        body = 'Информация о студенте $studentName';
    }

    const AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails(
      'student_alerts_channel',
      'Student Alerts',
      channelDescription: 'Alerts about student attendance',
      importance: Importance.high,
      priority: Priority.high,
      showWhen: true,
    );

    const DarwinNotificationDetails iOSPlatformChannelSpecifics =
        DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const NotificationDetails platformChannelSpecifics = NotificationDetails(
      android: androidPlatformChannelSpecifics,
      iOS: iOSPlatformChannelSpecifics,
    );

    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch.remainder(100000),
      title,
      body,
      platformChannelSpecifics,
    );
  }

  // Запланированные уведомления
  Future<void> scheduleDailyReminder(String groupName, TimeOfDay time) async {
    final now = tz.TZDateTime.now(tz.local);
    final scheduledTime = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      time.hour,
      time.minute,
    );

    // Если время уже прошло, планируем на следующий день
    final scheduledDate = scheduledTime.isBefore(now) 
        ? scheduledTime.add(const Duration(days: 1))
        : scheduledTime;

    const AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails(
      'daily_reminders_channel',
      'Daily Reminders',
      channelDescription: 'Daily attendance reminders',
      importance: Importance.high,
      priority: Priority.high,
      showWhen: true,
    );

    const DarwinNotificationDetails iOSPlatformChannelSpecifics =
        DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const NotificationDetails platformChannelSpecifics = NotificationDetails(
      android: androidPlatformChannelSpecifics,
      iOS: iOSPlatformChannelSpecifics,
    );

    await _localNotifications.zonedSchedule(
      scheduledDate.millisecondsSinceEpoch.remainder(100000),
      'Ежедневное напоминание',
      'Время отметить посещаемость для группы "$groupName"',
      scheduledDate,
      platformChannelSpecifics,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time, // Повторять ежедневно
    );
  }

  // Отмена всех запланированных уведомлений
  Future<void> cancelAllNotifications() async {
    await _localNotifications.cancelAll();
  }

  // Отмена конкретного уведомления
  Future<void> cancelNotification(int id) async {
    await _localNotifications.cancel(id);
  }

  // Получение списка активных уведомлений
  Future<List<PendingNotificationRequest>> getPendingNotifications() async {
    return await _localNotifications.pendingNotificationRequests();
  }

  // Получение FCM токена
  String? get fcmToken => _fcmToken;

  // Мгновенное уведомление для тестирования
  Future<void> showInstantNotification(String title, String body) async {
    const AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails(
      'test_channel',
      'Test Notifications',
      channelDescription: 'Channel for testing notifications',
      importance: Importance.high,
      priority: Priority.high,
      showWhen: true,
    );

    const DarwinNotificationDetails iOSPlatformChannelSpecifics =
        DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const NotificationDetails platformChannelSpecifics = NotificationDetails(
      android: androidPlatformChannelSpecifics,
      iOS: iOSPlatformChannelSpecifics,
    );

    await _localNotifications.show(
      DateTime.now().millisecondsSinceEpoch.remainder(100000),
      title,
      body,
      platformChannelSpecifics,
    );
  }

  // Планирование ежедневного напоминания о посещаемости
  Future<void> _scheduleDailyAttendanceReminder() async {
    const AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails(
      'attendance_reminder_channel',
      'Attendance Reminders',
      channelDescription: 'Daily reminders for attendance tracking',
      importance: Importance.high,
      priority: Priority.high,
      showWhen: true,
    );

    const DarwinNotificationDetails iOSPlatformChannelSpecifics =
        DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const NotificationDetails platformChannelSpecifics = NotificationDetails(
      android: androidPlatformChannelSpecifics,
      iOS: iOSPlatformChannelSpecifics,
    );

    // Планируем на 8:35 каждый день
    final now = tz.TZDateTime.now(tz.local);
    final scheduledTime = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      8, // Часы
      35, // Минуты
    );

    // Если время уже прошло, планируем на следующий день
    final scheduledDate = scheduledTime.isBefore(now) 
        ? scheduledTime.add(const Duration(days: 1))
        : scheduledTime;

    await _localNotifications.zonedSchedule(
      0, // ID уведомления
      'Время отметить посещаемость!',
      'Не забудьте отметить посещаемость студентов на сегодня',
      scheduledDate,
      platformChannelSpecifics,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time, // Повторять каждый день в это время
    );

    // Daily attendance reminder scheduled for 8:35
  }

  // Подписка на тему
  Future<void> subscribeToTopic(String topic) async {
    await _firebaseMessaging.subscribeToTopic(topic);
    // Subscribed to topic: $topic
  }

  // Отписка от темы
  Future<void> unsubscribeFromTopic(String topic) async {
    await _firebaseMessaging.unsubscribeFromTopic(topic);
    // Unsubscribed from topic: $topic
  }

  // Проверка инициализации
  bool get isInitialized => _isInitialized;
}
