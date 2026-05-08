// استيراد المكتبات اللازمة للواجهات وقاعدة البيانات والثيم والجلسة وصفحات الإضافة والتعديل
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../../microservices/auth_service/data/user_session.dart';

import 'add_trip_page.dart';
import 'edit_trip_page.dart';

// صفحة عرض قائمة الرحلات الخاصة بالشركة
class CompanyTripsPage extends StatelessWidget {
  const CompanyTripsPage({super.key});

  @override
  Widget build(BuildContext context) {
    // جلب معرف الشركة الحالي من الجلسة
    final companyId = UserSession.instance.uid;

    return Directionality(
      textDirection: TextDirection.rtl, // اتجاه الواجهة عربي
      child: Scaffold(
        backgroundColor: const Color(0xFFF8F9FB),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
          title: const Text(
            'إدارة الرحلات',
            style: TextStyle(
              color: AppColors.textDark,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: AppColors.textDark,
            ),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        // بناء القائمة بناءً على تدفق البيانات من الفايربيز
        body: companyId == null
            ? const Center(child: Text('يجب تسجيل الدخول')) // لو مو مسجل دخول
            : StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('trips')
                    .where('companyId', isEqualTo: companyId)
                    .snapshots(),
                builder: (context, snapshot) {
                  // عرض مؤشر تحميل أثناء جلب البيانات
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(
                      child: CircularProgressIndicator(
                          color: AppColors.btnStart),
                    );
                  }
                  // عرض رسالة خطأ لو صار شي
                  if (snapshot.hasError) {
                    return Center(
                      child: Text('خطأ: ${snapshot.error}'),
                    );
                  }
                  // جلب المستندات من السناب شوت
                  final docs = snapshot.data?.docs ?? [];
                  // لو مافيه رحلات، أظهر رسالة تنبيه
                  if (docs.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.directions_bus_rounded,
                            size: 64,
                            color:
                                AppColors.textGrey.withValues(alpha: 0.3),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'لا توجد رحلات حالياً',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textGrey,
                            ),
                          ),
                        ],
                      ),
                    );
                  }
                  // عرض قائمة الرحلات مرتبة
                  return ListView.separated(
                    padding: const EdgeInsets.all(20),
                    itemCount: docs.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final doc = docs[index];
                      final data = doc.data() as Map<String, dynamic>;
                      return Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.03),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                  // أيقونة الحافلة للرحلة
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF6B9DF7)
                                          .withValues(alpha: 0.15),
                                      borderRadius:
                                          BorderRadius.circular(10),
                                    ),
                                    child: const Icon(
                                      Icons.directions_bus_rounded,
                                      color: Color(0xFF6B9DF7),
                                      size: 22,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    data['tripName'] as String? ?? 'رحلة بدون اسم',
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textDark,
                                    ),
                                  ),
                                ),
                                // زر التعديل يفتح صفحة تعديل الرحلة
                                IconButton(
                                  icon: const Icon(Icons.edit_rounded, color: AppColors.btnStart, size: 22),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) => EditTripPage(
                                          tripId: doc.id,
                                          tripData: data,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                                const SizedBox(width: 12),
                                // زر الحذف يظهر ديالوج تأكيد
                                IconButton(
                                  icon: const Icon(Icons.delete_outline_rounded, color: Colors.red, size: 22),
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(),
                                  onPressed: () => _showDeleteDialog(context, doc.id),
                                ),
                              ],
                            ),
                              const SizedBox(height: 12),
                              // عرض أحياء التغطية لو كانت موجودة
                              if (data['coverageAreas'] != null &&
                                  (data['coverageAreas'] as List).isNotEmpty)
                                _buildInfoRow(
                                    Icons.location_on_outlined,
                                    'أحياء التغطية: ${(data['coverageAreas'] as List).map((area) {
                                      if (area is Map) return area['name']?.toString() ?? 'مجهول';
                                      return area.toString();
                                    }).join('، ')}'),
                              // عرض عدد المقاعد
                              if (data['seats'] != null)
                                _buildInfoRow(Icons.event_seat_outlined,
                                    'عدد المقاعد: ${data['seats']} مقعد'),
                              // عرض وقت بداية الرحلة
                              if (data['startTimeLabel'] != null)
                                _buildInfoRow(Icons.access_time_rounded,
                                    data['startTimeLabel'] as String),
                            ],
                          ),
                      );
                    },
                  );
                },
              ),
        // زر عائم لإضافة رحلة جديدة
        floatingActionButton: Container(
          margin: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom + 24),
          child: FloatingActionButton.extended(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const AddTripPage()),
              );
            },
            backgroundColor: Colors.transparent,
            elevation: 0,
            label: Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              decoration: BoxDecoration(
                gradient: AppGradients.primaryButton,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.btnStart.withValues(alpha: 0.35),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.add_road_rounded, color: Colors.white, size: 22),
                  SizedBox(width: 10),
                  Text(
                    'إضافة رحلة',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      ),
    );
  }

  // دالة لإظهار نافذة تأكيد حذف الرحلة
  void _showDeleteDialog(BuildContext context, String tripId) {
    showDialog(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('تأكيد الحذف', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          content: const Text('هل أنت متأكد من حذف الرحلة؟', style: TextStyle(fontSize: 15, color: AppColors.textDark)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء', style: TextStyle(color: AppColors.textGrey, fontWeight: FontWeight.bold)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () async {
                Navigator.pop(ctx);
                // حذف الرحلة من الفايربيز
                await FirebaseFirestore.instance.collection('trips').doc(tripId).delete();
              },
              child: const Text('حذف', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );
  }

  // ويدجت لبناء سطر معلومات الرحلة (أيقونة ونص)
  Widget _buildInfoRow(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Icon(icon, size: 16, color: AppColors.textGrey),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textGrey,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
