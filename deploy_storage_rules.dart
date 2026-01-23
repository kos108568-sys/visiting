import 'dart:io';

void main() {
  print('🚨 Firebase Storage Rules Deployment Helper');
  print('==========================================\n');
  
  print('📋 Инструкция по исправлению ошибки Permission Denied:\n');
  
  print('1. 📦 Установите Firebase CLI:');
  print('   npm install -g firebase-tools\n');
  
  print('2. 🔐 Войдите в Firebase:');
  print('   firebase login\n');
  
  print('3. 🚀 Разверните правила безопасности:');
  print('   firebase deploy --only storage\n');
  
  print('4. 📁 Или создайте файл firebase.json в корне проекта:\n');
  print('''{
  "storage": {
    "rules": "firebase.storage.rules"
  }
}''');
  
  print('\n5. 📝 Содержимое firebase.storage.rules уже создано\n');
  
  print('6. 🌐 Проверьте в Firebase Console:');
  print('   - Откройте https://console.firebase.google.com/');
  print('   - Проект: visiting-c83c8');
  print('   - Storage → Rules');
  print('   - Убедитесь что правила применены\n');
  
  print('7. 🔄 Пересоберите приложение:');
  print('   flutter clean');
  print('   flutter pub get');
  print('   flutter run\n');
  
  print('✅ После этих шагов загрузка фото будет работать!\n');
  
  print('🐛 Если проблема осталась:');
  print('- Проверьте логи в консоли');
  print('- Убедитесь что пользователь авторизован');
  print('- Проверьте интернет соединение');
  
  // Проверяем существует ли файл правил
  final rulesFile = File('firebase.storage.rules');
  if (rulesFile.existsSync()) {
    print('✅ Файл firebase.storage.rules найден');
    print('📄 Размер: ${rulesFile.lengthSync()} bytes');
  } else {
    print('❌ Файл firebase.storage.rules не найден');
  }
  
  // Проверяем существует ли firebase.json
  final firebaseJson = File('firebase.json');
  if (firebaseJson.existsSync()) {
    print('✅ Файл firebase.json найден');
  } else {
    print('⚠️  Файл firebase.json не найден - создайте его вручную');
  }
  
  print('\n🎯 Быстрое решение:');
  print('1. Запустите: firebase deploy --only storage');
  print('2. Проверьте правила в Firebase Console');
  print('3. Перезапустите приложение');
}
