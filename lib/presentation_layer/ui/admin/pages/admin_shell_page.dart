import 'package:flutter/material.dart';

import '../widgets/admin_bottom_nav.dart';

import 'admin_home_page.dart';
import 'admin_accounts_page.dart';
import 'admin_support_page.dart';
import 'admin_profile_page.dart';

/// صفحة الغلاف الرئيسية لواجهة المسؤول.
/// تحتوي على شريط التنقل السفلي وتدير التنقل بين الصفحات الأربع (الرئيسية، الحسابات، الدعم، الحساب).
class AdminShellPage extends StatefulWidget {
  const AdminShellPage({super.key});

  /// ✅ لازم ده يتحط كـ key للـ AdminShellPage نفسه (مش للـScaffold)
  static final GlobalKey<_AdminShellPageState> shellKey =
      GlobalKey<_AdminShellPageState>();

  @override
  State<AdminShellPage> createState() => _AdminShellPageState();
}

class _AdminShellPageState extends State<AdminShellPage> {
  // مؤشر التبويب المحدد حالياً (0 = الرئيسية)
  int _index = 0;

  // قائمة صفحات المسؤول بترتيبها في التبويب
  final List<Widget> _pages = const [
    AdminHomePage(),     // 0
    AdminAccountsPage(), // 1
    AdminSupportPage(),  // 2
    AdminProfilePage(),  // 3
  ];

  /// تنتقل إلى التبويب المحدد بالمؤشر i.
  /// تُستخدم من صفحات أخرى عبر shellKey للتنقل برمجياً (ex: زر الدعم).
  void changeTab(int i) {
    if (i == _index) return;
    setState(() => _index = i);
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: IndexedStack(
          index: _index,
          children: _pages,
        ),
        bottomNavigationBar: AdminBottomNav(
          currentIndex: _index,
          onTap: changeTab,
        ),
      ),
    );
  }
}