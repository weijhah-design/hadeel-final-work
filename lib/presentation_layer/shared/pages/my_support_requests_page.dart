// استيراد المكتبات اللازمة للواجهات وقاعدة البيانات والثيم وجلسة المستخدم
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../theme/app_theme.dart';
import '../../../microservices/auth_service/data/user_session.dart';

// صفحة عرض طلبات الدعم الفني الخاصة بالمستخدم (شكاوي أو اقتراحات)
class MySupportRequestsPage extends StatefulWidget {
  const MySupportRequestsPage({super.key});

  @override
  State<MySupportRequestsPage> createState() => _MySupportRequestsPageState();
}

class _MySupportRequestsPageState extends State<MySupportRequestsPage> {
  String _selectedFilter = 'الكل'; // التبويب المختار افتراضياً

  @override
  Widget build(BuildContext context) {
    // جلب معرف المستخدم الحالي
    final userId = UserSession.instance.uid;

    return Directionality(
      textDirection: TextDirection.rtl, // اتجاه عربي
      child: Scaffold(
        backgroundColor: const Color(0xFFF8F9FB),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
          title: const Text(
            'طلباتي',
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
        body: userId == null
            ? const Center(child: Text('يجب تسجيل الدخول لعرض الطلبات')) // لو مو مسجل دخول
            : Column(
                children: [
                  _buildFilterToggle(), // شريط الفلترة (الكل، تم الرد، لم يتم الرد)
                  Expanded(
                    child: StreamBuilder<QuerySnapshot>(
                      // جلب الطلبات الخاصة بالمستخدم من الفايرستور
                      stream: FirebaseFirestore.instance
                          .collection('complaints')
                          .where('senderId', isEqualTo: userId)
                          .snapshots(),
                      builder: (context, snapshot) {
                        // حالة الانتظار
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Center(
                            child: CircularProgressIndicator(color: AppColors.btnStart),
                          );
                        }
                        // حالة الخطأ
                        if (snapshot.hasError) {
                          return Center(child: Text('خطأ: ${snapshot.error}'));
                        }

                        var docs = snapshot.data?.docs ?? [];
                        
                        // ترتيب المستندات تنازلياً حسب تاريخ الإنشاء
                        docs.sort((a, b) {
                          final aTime = (a.data() as Map<String, dynamic>)['createdAt'] as Timestamp?;
                          final bTime = (b.data() as Map<String, dynamic>)['createdAt'] as Timestamp?;
                          if (aTime == null || bTime == null) return 0;
                          return bTime.compareTo(aTime);
                        });

                        // تصفية القائمة بناءً على الفلتر المختار
                        if (_selectedFilter != 'الكل') {
                          docs = docs.where((doc) {
                            final data = doc.data() as Map<String, dynamic>;
                            final status = data['status'] as String? ?? 'UNDER_REVIEW';
                            if (_selectedFilter == 'تم الرد') {
                              return status == 'RESOLVED';
                            } else {
                              return status == 'UNDER_REVIEW';
                            }
                          }).toList();
                        }

                        // لو القائمة فاضية
                        if (docs.isEmpty) {
                          return Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.chat_bubble_outline_rounded,
                                  size: 64,
                                  color: AppColors.textGrey.withValues(alpha: 0.3),
                                ),
                                const SizedBox(height: 16),
                                const Text(
                                  'لا توجد طلبات حالياً',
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

                        // عرض الطلبات في لستة
                        return ListView.separated(
                          padding: const EdgeInsets.all(20),
                          itemCount: docs.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final data = docs[index].data() as Map<String, dynamic>;
                            return _buildComplaintCard(data); // بناء بطاقة الطلب
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  // بناء شريط التبديل بين الفلاتر
  Widget _buildFilterToggle() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.fieldBg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            _buildFilterButton('الكل'),
            _buildFilterButton('تم الرد'),
            _buildFilterButton('لم يتم الرد'),
          ],
        ),
      ),
    );
  }

  // بناء زر واحد داخل شريط الفلترة
  Widget _buildFilterButton(String label) {
    final isSelected = _selectedFilter == label;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _selectedFilter = label),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.btnStart : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
              color: isSelected ? Colors.white : AppColors.textGrey,
            ),
          ),
        ),
      ),
    );
  }

  // بناء بطاقة عرض الطلب المختصرة
  Widget _buildComplaintCard(Map<String, dynamic> data) {
    final status = data['status'] as String? ?? 'UNDER_REVIEW';
    final isResolved = status == 'RESOLVED';
    final companyName = data['companyName'] as String? ?? 'الشركة';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // اسم الشركة الموجه إليها الطلب
          Expanded(
            child: Text(
              companyName,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 15,
                color: AppColors.textDark,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 12),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              // أيقونة العين لمشاهدة التفاصيل
              InkWell(
                onTap: () => _showDetailsDialog(data),
                borderRadius: BorderRadius.circular(8),
                child: const Padding(
                  padding: EdgeInsets.all(4.0),
                  child: Icon(Icons.remove_red_eye_outlined, size: 22, color: AppColors.btnStart),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 1.5,
                height: 20,
                color: AppColors.divider,
              ),
              const SizedBox(width: 8),
              // بطاقة الحالة (تم الرد أو قيد المراجعة)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: isResolved ? const Color(0xFFD1FAE5) : const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  isResolved ? 'تم الرد' : 'قيد المراجعة',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isResolved ? const Color(0xFF065F46) : const Color(0xFF991B1B),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // إظهار نافذة سفلية تحتوي على تفاصيل الطلب والرد
  void _showDetailsDialog(Map<String, dynamic> data) {
    final status = data['status'] as String? ?? 'UNDER_REVIEW';
    final isResolved = status == 'RESOLVED';
    final description = data['description'] as String? ?? '';
    final reply = data['reply'] as String?;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true, // للسماح بالتمرير لو كان النص طويلاً
      builder: (context) {
        return Directionality(
          textDirection: TextDirection.rtl,
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(24),
                topRight: Radius.circular(24),
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // مقبض النافذة في الأعلى
                Center(
                  child: Container(
                    width: 40,
                    height: 5,
                    decoration: BoxDecoration(
                      color: AppColors.divider,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'نص الرسالة:',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textDark,
                  ),
                ),
                const SizedBox(height: 8),
                // عرض نص الشكوى أو الاقتراح
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.fieldBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    description,
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppColors.textDark,
                      height: 1.5,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                // لو فيه رد من الشركة، أظهره
                if (isResolved && reply != null && reply.isNotEmpty) ...[
                  const Text(
                    'الرد:',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F5E9),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFC8E6C9)),
                    ),
                    child: Text(
                      reply,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFF1B5E20),
                        height: 1.5,
                      ),
                    ),
                  ),
                ] else ...[
                  // لو لسه ما فيه رد، أظهر تنبيه
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF7ED),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFFEDD5)),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.hourglass_empty_rounded, color: Color(0xFFC2410C), size: 20),
                        SizedBox(width: 8),
                        Text(
                          'قيد المراجعة، سيتم الرد قريباً.',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFC2410C),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                SizedBox(height: MediaQuery.of(context).padding.bottom + 16),
              ],
            ),
          ),
        );
      },
    );
  }
}
