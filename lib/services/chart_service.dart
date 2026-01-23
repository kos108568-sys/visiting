import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import '../models/attendance.dart';

class ChartService {
  static List<PieChartSectionData> getAttendancePieChart(List<Attendance> attendances) {
    if (attendances.isEmpty) return [];
    
    final presentCount = attendances.where((a) => a.status == AttendanceStatus.present).length;
    final absentCount = attendances.where((a) => a.status == AttendanceStatus.absent).length;
    final validReasonCount = attendances.where((a) => a.status == AttendanceStatus.validReason).length;
    final total = attendances.length;
    
    return [
      PieChartSectionData(
        color: Colors.green,
        value: presentCount.toDouble(),
        title: '${((presentCount / total) * 100).toStringAsFixed(1)}%',
        radius: 50,
        titleStyle: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
      PieChartSectionData(
        color: Colors.red,
        value: absentCount.toDouble(),
        title: '${((absentCount / total) * 100).toStringAsFixed(1)}%',
        radius: 50,
        titleStyle: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
      PieChartSectionData(
        color: Colors.orange,
        value: validReasonCount.toDouble(),
        title: '${((validReasonCount / total) * 100).toStringAsFixed(1)}%',
        radius: 50,
        titleStyle: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
    ];
  }

  static List<BarChartGroupData> getWeeklyAttendanceChart(List<Attendance> attendances) {
    if (attendances.isEmpty) return [];
    
    // Группируем по дням недели
    final Map<int, List<Attendance>> weeklyData = {};
    for (final attendance in attendances) {
      final dayOfWeek = attendance.date.weekday; // 1 = Monday, 7 = Sunday
      weeklyData.putIfAbsent(dayOfWeek, () => []).add(attendance);
    }
    
    final List<BarChartGroupData> barGroups = [];
    
    for (int i = 1; i <= 7; i++) {
      final dayAttendances = weeklyData[i] ?? [];
      final presentCount = dayAttendances.where((a) => a.status == AttendanceStatus.present).length;
      
      barGroups.add(
        BarChartGroupData(
          x: i - 1,
          barRods: [
            BarChartRodData(
              toY: presentCount.toDouble(),
              color: Colors.blue,
              width: 20,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
            ),
          ],
        ),
      );
    }
    
    return barGroups;
  }

  static List<FlSpot> getMonthlyTrendChart(List<Attendance> attendances) {
    if (attendances.isEmpty) return [];
    
    // Группируем по месяцам
    final Map<String, List<Attendance>> monthlyData = {};
    for (final attendance in attendances) {
      final monthKey = '${attendance.date.year}-${attendance.date.month.toString().padLeft(2, '0')}';
      monthlyData.putIfAbsent(monthKey, () => []).add(attendance);
    }
    
    final List<FlSpot> spots = [];
    int index = 0;
    
    // Сортируем месяцы
    final sortedMonths = monthlyData.keys.toList()..sort();
    
    for (final month in sortedMonths) {
      final monthAttendances = monthlyData[month]!;
      final attendanceRate = monthAttendances.where((a) => a.status == AttendanceStatus.present).length / monthAttendances.length;
      
      spots.add(
        FlSpot(
          index.toDouble(),
          attendanceRate * 100, // Конвертируем в проценты
        ),
      );
      index++;
    }
    
    return spots;
  }

  static Widget buildAttendanceChart(List<Attendance> attendances, String title) {
    if (attendances.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Нет данных для отображения',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey,
              ),
            ),
          ],
        ),
      );
    }
    
    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 200,
            child: PieChart(
              PieChartData(
                sections: getAttendancePieChart(attendances),
                centerSpaceRadius: 40,
                centerSpaceColor: Colors.white,
                sectionsSpace: 2,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildLegendItem(Colors.green, 'Присутствуют'),
              const SizedBox(width: 20),
              _buildLegendItem(Colors.red, 'Отсутствуют'),
              const SizedBox(width: 20),
              _buildLegendItem(Colors.orange, 'Уважительная'),
            ],
          ),
        ],
      ),
    );
  }

  static Widget buildWeeklyChart(List<Attendance> attendances, String title) {
    if (attendances.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Нет данных для отображения',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey,
              ),
            ),
          ],
        ),
      );
    }
    
    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 200,
            child: BarChart(
              BarChartData(
                barGroups: getWeeklyAttendanceChart(attendances),
                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(showTitles: true),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        final days = ['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'];
                        return Padding(
                          padding: const EdgeInsets.only(top: 8.0),
                          child: Text(
                            days[value.toInt()],
                            style: const TextStyle(fontSize: 12),
                          ),
                        );
                      },
                    ),
                  ),
                  topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
                borderData: FlBorderData(show: false),
                gridData: FlGridData(show: false),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Widget buildTrendChart(List<Attendance> attendances, String title) {
    if (attendances.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Нет данных для отображения',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey,
              ),
            ),
          ],
        ),
      );
    }
    
    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 200,
            child: LineChart(
              LineChartData(
                lineBarsData: [
                  LineChartBarData(
                    spots: getMonthlyTrendChart(attendances),
                    isCurved: true,
                    color: Colors.blue,
                    barWidth: 3,
                    dotData: FlDotData(show: true),
                    belowBarData: BarAreaData(show: false),
                  ),
                ],
                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (value, meta) {
                        return Text(
                          '${value.toInt()}%',
                          style: const TextStyle(fontSize: 10),
                        );
                      },
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
                ),
                borderData: FlBorderData(show: false),
                gridData: FlGridData(show: true),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Widget _buildLegendItem(Color color, String text) {
    return Row(
      children: [
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          text,
          style: const TextStyle(fontSize: 12),
        ),
      ],
    );
  }

  static Map<String, dynamic> getAttendanceStatistics(List<Attendance> attendances) {
    if (attendances.isEmpty) {
      return {
        'total': 0,
        'present': 0,
        'absent': 0,
        'validReason': 0,
        'percentage': 0.0,
        'bestDay': '',
        'worstDay': '',
      };
    }
    
    final presentCount = attendances.where((a) => a.status == AttendanceStatus.present).length;
    final absentCount = attendances.where((a) => a.status == AttendanceStatus.absent).length;
    final validReasonCount = attendances.where((a) => a.status == AttendanceStatus.validReason).length;
    final percentage = (presentCount / attendances.length) * 100;
    
    // Находим лучший и худший день
    final Map<String, List<Attendance>> dailyData = {};
    for (final attendance in attendances) {
      final dayKey = attendance.date.toString().substring(0, 10);
      dailyData.putIfAbsent(dayKey, () => []).add(attendance);
    }
    
    String bestDay = '';
    String worstDay = '';
    double bestPercentage = 0.0;
    double worstPercentage = 100.0;
    
    for (final day in dailyData.entries) {
      final dayAttendances = day.value;
      final dayPercentage = (dayAttendances.where((a) => a.status == AttendanceStatus.present).length / dayAttendances.length) * 100;
      
      if (dayPercentage > bestPercentage) {
        bestPercentage = dayPercentage;
        bestDay = day.key;
      }
      
      if (dayPercentage < worstPercentage) {
        worstPercentage = dayPercentage;
        worstDay = day.key;
      }
    }
    
    return {
      'total': attendances.length,
      'present': presentCount,
      'absent': absentCount,
      'validReason': validReasonCount,
      'percentage': percentage,
      'bestDay': bestDay,
      'worstDay': worstDay,
    };
  }
}
