# Настройка Firebase Storage для загрузки фото студентов

## Проблема
Ошибка `404 Not Found` при загрузке фото в Firebase Storage обычно возникает из-за неправильной конфигурации Firebase Storage или правил безопасности.

## Решение

### 1. Проверьте конфигурацию Firebase Storage

#### В Firebase Console:
1. Перейдите в [Firebase Console](https://console.firebase.google.com)
2. Выберите ваш проект
3. В меню слева выберите "Storage"
4. Убедитесь, что Storage настроен:
   - Должен быть создан bucket (например: `your-project-name.appspot.com`)
   - Если bucket не создан, нажмите "Get started"

### 2. Настройте правила безопасности

#### В Firebase Console:
1. Перейдите в Storage → Rules
2. Замените правила на:

```javascript
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    match /{allPaths=**} {
      // Allow read/write access to authenticated users
      allow read, write: if request.auth != null;
    }
  }
}
```

3. Нажмите "Publish"

### 3. Проверьте конфигурацию в Flutter

#### Убедитесь, что `firebase_core` правильно настроен:
```dart
// lib/main.dart
import 'package:firebase_core/firebase_core.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const MyApp());
}
```

#### Проверьте `google-services.json` (Android) и `GoogleService-Info.plist` (iOS)

### 4. Диагностика

Приложение теперь выводит детальную информацию в консоль:
```
Starting photo upload for StudentName from /path/to/image
User is authenticated: uid12345
File exists, size: 1024 bytes
Uploading to Firebase Storage: student_photos/1705987654321_StudentName.jpg
Storage bucket: your-project-name.appspot.com
```

### 5. Возможные проблемы и решения

#### Проблема: `User is not authenticated`
**Решение:** Убедитесь, что пользователь вошел в систему через Firebase Auth

#### Проблема: `Storage bucket` пустой или неверный
**Решение:** Проверьте конфигурацию Firebase в проекте

#### Проблема: `404 Not Found`
**Решение:** 
1. Проверьте правила безопасности Firebase Storage
2. Убедитесь, что bucket создан
3. Проверьте права доступа

### 6. Тестирование

После настройки:
1. Перезапустите приложение
2. Попробуйте загрузить фото студента
3. Проверьте консоль на наличие ошибок
4. В Firebase Console → Storage должны появиться загруженные файлы

### 7. Структура файлов в Storage

```
your-project-name.appspot.com/
└── student_photos/
    ├── 1705987654321_Иван.jpg
    ├── 1705987654322_Мария.jpg
    └── ...
```

### 8. Правила для продакшена

Для продакшена можно использовать более строгие правила:
```javascript
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    match /student_photos/{userId}/{allPaths=**} {
      allow read, write: if request.auth != null && request.auth.uid == userId;
    }
  }
}
```

Это позволит пользователям загружать фото только в свою папку.
