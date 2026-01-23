import 'package:flutter/material.dart';

class ThemeHelper {
  // Получаем цвета из текущей темы
  static Color getBackground(BuildContext context) {
    return Theme.of(context).scaffoldBackgroundColor;
  }
  
  static Color getCardColor(BuildContext context) {
    return Theme.of(context).cardColor;
  }
  
  static Color getPrimaryColor(BuildContext context) {
    return Theme.of(context).colorScheme.primary;
  }
  
  static Color getForegroundColor(BuildContext context) {
    return Theme.of(context).colorScheme.onSurface;
  }
  
  static Color getBorderColor(BuildContext context) {
    return Theme.of(context).dividerColor;
  }
  
  static Color getInputColor(BuildContext context) {
    return Theme.of(context).colorScheme.surface;
  }
  
  static Color getMutedForeground(BuildContext context) {
    return Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6);
  }
  
  // Для совместимости со старым AppColors
  static Color getPrimary(BuildContext context) => Theme.of(context).colorScheme.primary;
  static Color getSuccess(BuildContext context) => Colors.green;
  static Color getWarning(BuildContext context) => Colors.orange;
  static Color getDestructive(BuildContext context) => Colors.red;
  
  // Получаем цвет текста в зависимости от темы
  static Color getTextColor(BuildContext context) {
    return Theme.of(context).colorScheme.onSurface;
  }
  
  // Получаем цвет для кнопок
  static Color getButtonColor(BuildContext context) {
    return Theme.of(context).colorScheme.primary;
  }
  
  static Color getButtonTextColor(BuildContext context) {
    return Theme.of(context).colorScheme.onPrimary;
  }
  
  // Получаем цвет для AppBar
  static Color getAppBarColor(BuildContext context) {
    return Theme.of(context).appBarTheme.backgroundColor ?? 
           Theme.of(context).colorScheme.surface;
  }
  
  static Color getAppBarTextColor(BuildContext context) {
    return Theme.of(context).appBarTheme.foregroundColor ?? 
           Theme.of(context).colorScheme.onSurface;
  }
  
  // Получаем цвет для BottomNavigationBar
  static Color getBottomNavColor(BuildContext context) {
    return Theme.of(context).bottomNavigationBarTheme.backgroundColor ??
           Theme.of(context).colorScheme.surface;
  }
  
  static Color getBottomNavSelectedColor(BuildContext context) {
    return Theme.of(context).bottomNavigationBarTheme.selectedItemColor ??
           Theme.of(context).colorScheme.primary;
  }
  
  static Color getBottomNavUnselectedColor(BuildContext context) {
    return Theme.of(context).bottomNavigationBarTheme.unselectedItemColor ??
           Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.6);
  }
  
  // Проверка темной темы
  static bool isDarkMode(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark;
  }
  
  // Получаем адаптивный цвет в зависимости от темы
  static Color getAdaptiveColor(BuildContext context, Color lightColor, Color darkColor) {
    return isDarkMode(context) ? darkColor : lightColor;
  }
}
