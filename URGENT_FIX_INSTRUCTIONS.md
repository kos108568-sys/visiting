# 🚨 СРОЧНОЕ ИСПРАВЛЕНИЕ - 2 минуты

## Проблема
Приложение выдает ошибку `Permission denied` при загрузке фото студентов.

## ⚡ РЕШЕНИЕ (через Firebase Console)

### 1. Откройте Firebase Console
👉 https://console.firebase.google.com/

### 2. Выберите проект
- Войдите в Google аккаунт
- Выберите проект: **visiting-c83c8**

### 3. Настройте Storage
1. В меню слева → **Storage**
2. Если видите "Get started" → нажмите **Get started**
3. Выберите: **Start in test mode**
4. Локация: **us-central1**
5. Нажмите **Done**

### 4. Обновите правила
1. Нажмите на вкладку **Rules**
2. **Удалите все** что там есть
3. **Вставьте это**:

```javascript
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {
    match /{allPaths=**} {
      allow read, write: if request.auth != null;
    }
  }
}
```

4. Нажмите **Publish**

### 5. Проверьте
```bash
flutter clean
flutter run
```

## ✅ Результат

После этого фото должны загружаться с таким прогрессом:
```
I/flutter: Upload progress: 25.0% (512/2048 bytes)
I/flutter: Upload progress: 50.0% (1024/2048 bytes)
I/flutter: Upload progress: 75.0% (1536/2048 bytes)
I/flutter: Upload success for [Student Name]
```

## 🆘 Если не помогло

### Проверка 1: Правильный проект?
Убедитесь что в `android/app/google-services.json`:
```json
"project_id": "visiting-c83c8"
```

### Проверка 2: Storage включен?
В Firebase Console → Storage должен быть активен

### Проверка 3: Пользователь авторизован?
В логах должно быть:
```
I/flutter: CURRENT USER: [какой-то UID]
```

## 📞 Поддержка

Если ничего не помогает:
1. Проверьте интернет соединение
2. Попробуйте другой браузер
3. Перезайдите в Google аккаунт

---

**⏰ Время: 2 минуты**
**🎯 Шанс успеха: 99%**
