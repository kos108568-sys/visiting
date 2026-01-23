import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../utils/theme_helper.dart';

class SummaryCard extends StatelessWidget {
  final int attendancePercentage;
  final int presentCount;
  final int absentCount;

  const SummaryCard({
    super.key,
    required this.attendancePercentage,
    required this.presentCount,
    required this.absentCount,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: ThemeHelper.getCardColor(context),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: ThemeHelper.getBorderColor(context)),
        boxShadow: [
          BoxShadow(
            color: ThemeHelper.getPrimaryColor(context).withValues(alpha: 0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Посещаемость за неделю',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: ThemeHelper.getMutedForeground(context),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$attendancePercentage%',
                      style: GoogleFonts.inter(
                        fontSize: 32,
                        fontWeight: FontWeight.w700,
                        color: ThemeHelper.getForegroundColor(context),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: ThemeHelper.getPrimaryColor(context).withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.trending_up,
                  color: ThemeHelper.getPrimaryColor(context),
                  size: 18,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _StatPill(
                icon: Icons.check_circle,
                text: '$presentCount присутствуют',
                isSuccess: true,
              ),
              const SizedBox(width: 12),
              _StatPill(
                icon: Icons.cancel,
                text: '$absentCount отсутствуют',
                isSuccess: false,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final IconData icon;
  final String text;
  final bool isSuccess;

  const _StatPill({
    required this.icon,
    required this.text,
    this.isSuccess = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: isSuccess 
            ? ThemeHelper.getSuccess(context).withValues(alpha: 0.1)
            : ThemeHelper.getDestructive(context).withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: isSuccess 
                ? ThemeHelper.getSuccess(context)
                : ThemeHelper.getDestructive(context),
            size: 14,
          ),
          const SizedBox(width: 6),
          Text(
            text,
            style: GoogleFonts.inter(
              fontSize: 12,
              color: isSuccess 
                  ? ThemeHelper.getSuccess(context)
                  : ThemeHelper.getDestructive(context),
            ),
          ),
        ],
      ),
    );
  }
}

class ScheduleItem extends StatelessWidget {
  final String date;
  final String day;
  final String fullDate;
  final String relativeTime;
  final bool isActive;
  final VoidCallback? onTap;

  const ScheduleItem({
    super.key,
    required this.date,
    required this.day,
    required this.fullDate,
    required this.relativeTime,
    required this.isActive,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: ThemeHelper.getCardColor(context),
          border: Border.all(color: ThemeHelper.getBorderColor(context)),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 48,
              child: Column(
                children: [
                  Text(
                    date,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: ThemeHelper.getForegroundColor(context),
                    ),
                  ),
                  Text(
                    day,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: ThemeHelper.getMutedForeground(context),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    fullDate,
                    style: GoogleFonts.inter(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: ThemeHelper.getForegroundColor(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Icon(
                        Icons.calendar_today,
                        size: 12,
                        color: ThemeHelper.getMutedForeground(context),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        relativeTime,
                        style: GoogleFonts.inter(
                          fontSize: 13,
                          color: ThemeHelper.getMutedForeground(context),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: isActive ? ThemeHelper.getPrimaryColor(context) : ThemeHelper.getCardColor(context),
                border: Border.all(color: isActive ? ThemeHelper.getPrimaryColor(context) : ThemeHelper.getBorderColor(context)),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                'Открыть',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: isActive ? Colors.white : ThemeHelper.getForegroundColor(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ProblematicStudentItem extends StatelessWidget {
  final String name;
  final String group;
  final String hours;
  final bool isWarning;
  final VoidCallback? onTap;

  const ProblematicStudentItem({
    super.key,
    required this.name,
    required this.group,
    required this.hours,
    required this.isWarning,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: ThemeHelper.getCardColor(context),
          border: Border.all(color: ThemeHelper.getBorderColor(context)),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: ThemeHelper.getInputColor(context),
              ),
              child: Icon(
                Icons.person,
                color: ThemeHelper.getMutedForeground(context),
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: ThemeHelper.getForegroundColor(context),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    group,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      color: ThemeHelper.getMutedForeground(context),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: isWarning ? const Color(0xFFfee2e2) : const Color(0xFFfff7ed),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isWarning ? Icons.warning : Icons.access_time,
                    size: 12,
                    color: isWarning ? ThemeHelper.getDestructive(context) : ThemeHelper.getWarning(context),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    hours,
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isWarning ? ThemeHelper.getDestructive(context) : ThemeHelper.getWarning(context),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  final String message;
  final IconData? icon;

  const EmptyState({
    super.key,
    required this.message,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: ThemeHelper.getCardColor(context),
        border: Border.all(color: ThemeHelper.getBorderColor(context)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(
            icon ?? Icons.inbox_outlined,
            size: 48,
            color: ThemeHelper.getMutedForeground(context),
          ),
          const SizedBox(height: 12),
          Text(
            message,
            style: GoogleFonts.inter(
              fontSize: 14,
              color: ThemeHelper.getMutedForeground(context),
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final String actionText;
  final VoidCallback? onActionTap;

  const SectionHeader({
    super.key,
    required this.title,
    required this.actionText,
    this.onActionTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: ThemeHelper.getForegroundColor(context),
          ),
        ),
        GestureDetector(
          onTap: onActionTap,
          child: Text(
            actionText,
            style: GoogleFonts.inter(
              fontSize: 13,
              color: ThemeHelper.getPrimaryColor(context),
            ),
          ),
        ),
      ],
    );
  }
}

class BottomNavigation extends StatelessWidget {
  final int selectedIndex;
  final Function(int) onTap;

  const BottomNavigation({
    super.key,
    required this.selectedIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: ThemeHelper.getBackground(context),
        border: Border(top: BorderSide(color: ThemeHelper.getBorderColor(context))),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildNavItem(
                icon: Icons.home_outlined,
                label: 'Главная',
                isSelected: selectedIndex == 0,
                onTap: () => onTap(0),
              ),
              _buildNavItem(
                icon: Icons.people_outline,
                label: 'Группы',
                isSelected: selectedIndex == 1,
                onTap: () => onTap(1),
              ),
              _buildNavItem(
                icon: Icons.bar_chart_outlined,
                label: 'Отчеты',
                isSelected: selectedIndex == 2,
                onTap: () => onTap(2),
              ),
              _buildNavItem(
                icon: Icons.person_outline,
                label: 'Профиль',
                isSelected: selectedIndex == 3,
                onTap: () => onTap(3),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required IconData icon,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Builder(
        builder: (context) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 24,
                color: isSelected ? ThemeHelper.getPrimaryColor(context) : ThemeHelper.getMutedForeground(context),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: GoogleFonts.inter(
                  fontSize: 12,
                  color: isSelected ? ThemeHelper.getPrimaryColor(context) : ThemeHelper.getMutedForeground(context),
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
