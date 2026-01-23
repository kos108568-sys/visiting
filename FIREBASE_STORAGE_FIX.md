# 🚨 Исправление ошибки Firebase Storage Permission Denied

## Проблема
Приложение зависает при загрузке фото студентов с ошибкой:
```
E/StorageException: Caused by: java.io.IOException: {  
  "error": {  
    "code": 403,  
    "message": "Permission denied."  
  }
}
I/flutter: Firebase error uploading photo: unauthorized - User is not authorized to perform the desired action.
```

## Причина
Отсутствуют или неправильно настроены правила безопасности Firebase Storage.

## 🛠️ Решение

### Шаг 1: Развертывание правил безопасности

1. **Установите Firebase CLI** (если еще не установлен):
   ```bash
   npm install -g firebase-tools
   ```

2. **Войдите в Firebase**:
   ```bash
   firebase login
   ```

3. **Инициализируйте Firebase в проекте** (если еще не сделано):
   ```bash
   firebase init
   ```
   - Выберите ваш проект: `visiting-c83c8`
   - Выберите `Storage`
   - Выберите `Use an existing project`

4. **Разверните правила безопасности**:
   ```bash
   firebase deploy --only storage
   ```

### Шаг 2: Проверка правил в Firebase Console

1. Откройте [Firebase Console](https://console.firebase.google.com/)
2. Выберите проект `visiting-c83c8`
3. Перейдите в `Storage` → `Rules`
4. Убедитесь что правила выглядят так:

```javascript
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    // Правила для фото студентов
    match /student_photos/{fileName} {
      // Только авторизованные пользователи могут читать
      allow read: if request.auth != null;
      
      // Только авторизованные пользователи могут загружать
      allow write: if request.auth != null;
      
      // Ограничение размера файла до 5MB
      allow write: if request.resource.size < 5 * 1024 * 1024;
      
      // Только изображения
      allow write: if request.resource.matches('.*\\.(jpg|jpeg|png|gif|bmp)$');
    }
    
    // Правила для фото профиля
    match /profile_images/{fileName} {
      // Только авторизованные пользователи могут читать
      allow read: if request.auth != null;
      
      // Только владелец может загружать свое фото профиля
      allow write: if request.auth != null && request.auth.uid == fileName.split('.').first;
      
      // Ограничение размера файла до 2MB
      allow write: if request.resource.size < 2 * 1024 * 1024;
      
      // Только изображения
      allow write: if request.resource.matches('.*\\.(jpg|jpeg|png|gif|bmp)$');
    }
  }
}
```

### Шаг 3: Проверка конфигурации Firebase

1. **Проверьте `google-services.json`**:
   - Должен быть в `android/app/google-services.json`
   - Содержит правильный `project_id`: `visiting-c83c8`

2. **Проверьте `firebase_options.dart`**:
   ```dart
   static const FirebaseOptions android = FirebaseOptions(
     apiKey: '...',
     appId: '1:941568149700:android:cf7bf3642dceb435176191',
     messagingSenderId: '...',
     projectId: 'visiting-c83c8', // ← должен быть правильный
     storageBucket: 'visiting-c83c8.appspot.com', // ← должен быть правильный
   );
   ```

### Шаг 4: Тестирование

1. **Пересоберите приложение**:
   ```bash
   flutter clean
   flutter pub get
   flutter run
   ```

2. **Проверьте логи** при загрузке фото:
   ```
   I/flutter: User is authenticated: [UID]
   I/flutter: Storage bucket: visiting-c83c8.appspot.com
   I/flutter: Upload progress: 50.0% (1024/2048 bytes)
   I/flutter: Upload success for [Student Name]
   I/flutter: Photo uploaded successfully. Download URL: [URL]
   ```

## 🐛 Отладка

Если проблема осталась:

1. **Проверьте статус пользователя**:
   ```dart
   final user = FirebaseAuth.instance.currentUser;
   print('User: ${user?.uid}');
   print('Is email verified: ${user?.emailVerified}');
   ```

2. **Проверьте права доступа**:
   ```dart
   final storage = FirebaseStorage.instance;
   print('Storage bucket: ${storage.bucket}');
   ```

3. **Проверьте сетевое соединение**:
   - Убедитесь что интернет работает
   - Попробуйте загрузить фото через Wi-Fi и мобильные данные

## 📱 Дополнительные улучшения

В код добавлено:
- ✅ **Детальное логирование** для отладки
- ✅ **Увеличенные таймауты** (60 секунд на загрузку)
- ✅ **Проверка размера файлов** (максимум 5MB)
- ✅ **Правильные content-type** для изображений
- ✅ **Метаданные** с информацией о загрузке
- ✅ **Обработка всех типов ошибок** Firebase

## 🚀 После исправления

После развертывания правил безопасности:
- ✅ Фото студентов будут загружаться без ошибок
- ✅ Приложение не будет зависать
- ✅ Будет показываться прогресс загрузки
- ✅ Ошибки будут обрабатываться корректно

---

**Важно**: Правила безопасности должны быть развернуты в Firebase Console или через Firebase CLI, иначе они не будут применяться!
