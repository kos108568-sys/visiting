import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../utils/theme_helper.dart';
import '../widgets/department_bottom_navigation.dart';

class DepartmentReportsScreen extends StatefulWidget {
  const DepartmentReportsScreen({super.key});

  @override
  State<DepartmentReportsScreen> createState() => _DepartmentReportsScreenState();
}

class _DepartmentReportsScreenState extends State<DepartmentReportsScreen> {
  int _selectedIndex = 2;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ThemeHelper.getBackground(context),
      appBar: AppBar(
        backgroundColor: ThemeHelper.getCardColor(context),
        elevation: 0,
        title: Text(
          'Отчеты',
          style: GoogleFonts.inter(
            fontSize: 20,
            fontWeight: FontWeight.w600,
            color: ThemeHelper.getForegroundColor(context),
          ),
        ),
      ),
      body: const Center(
        child: Text(
          'Отчеты для заведующего отделением',
          style: TextStyle(fontSize: 18),
        ),
      ),
      bottomNavigationBar: DepartmentBottomNavigation(
        selectedIndex: _selectedIndex,
        onTap: (index) {
          setState(() {
            _selectedIndex = index;
          });
          switch (index) {
            case 0:
              Navigator.pushReplacementNamed(context, '/department_head');
              break;
            case 1:
              Navigator.pushReplacementNamed(context, '/department_analytics');
              break;
            case 2:
              // Already on reports
              break;
            case 3:
              Navigator.pushReplacementNamed(context, '/department_profile');
              break;
          }
        },
      ),
    );
  }
}
