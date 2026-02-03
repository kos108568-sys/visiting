import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import '../services/migration_service.dart';

/// Виджет для выполнения миграции на новую архитектуру
class MigrationWidget extends StatefulWidget {
  const MigrationWidget({super.key});

  @override
  State<MigrationWidget> createState() => _MigrationWidgetState();
}

class _MigrationWidgetState extends State<MigrationWidget> {
  final MigrationService _migrationService = MigrationService();
  bool _isMigrating = false;
  String _status = 'Готов к миграции';
  bool _migrationCompleted = false;

  Future<void> _performMigration() async {
    setState(() {
      _isMigrating = true;
      _status = 'Выполняется миграция...';
    });

    try {
      await _migrationService.performFullMigration();
      
      setState(() {
        _isMigrating = false;
        _status = '✅ Миграция завершена успешно!';
        _migrationCompleted = true;
      });

      // Показываем снэкбар об успехе
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Миграция на новую архитектуру завершена успешно!'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 5),
          ),
        );
      }
    } catch (e) {
      setState(() {
        _isMigrating = false;
        _status = '❌ Ошибка миграции: $e';
      });

      // Показываем снэкбар об ошибке
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Ошибка миграции: $e'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 5),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Миграция архитектуры'),
        backgroundColor: Theme.of(context).primaryColor,
      ),
      body: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              _migrationCompleted ? Icons.check_circle : Icons.cloud_upload,
              size: 100,
              color: _migrationCompleted ? Colors.green : Theme.of(context).primaryColor,
            ),
            const SizedBox(height: 20),
            Text(
              'Миграция на новую архитектуру Firestore',
              style: Theme.of(context).textTheme.headlineSmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            Text(
              'Это обновит структуру базы данных для улучшения производительности и добавит новые возможности аналитики.',
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 30),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.blue.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Text(
                    'Что будет сделано:',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  _buildFeatureItem('✅ Создание коллекций статистики'),
                  _buildFeatureItem('✅ Оптимизация запросов аналитики'),
                  _buildFeatureItem('✅ Мгновенная загрузка топов'),
                  _buildFeatureItem('✅ Сохранение всех существующих данных'),
                ],
              ),
            ),
            const SizedBox(height: 30),
            Text(
              _status,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: _migrationCompleted ? Colors.green : 
                       _isMigrating ? Colors.orange : Colors.black,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            if (!_migrationCompleted)
              ElevatedButton(
                onPressed: _isMigrating ? null : _performMigration,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).primaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _isMigrating
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text('Миграция...'),
                        ],
                      )
                    : Text('Начать миграцию'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeatureItem(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodyMedium,
      ),
    );
  }
}
