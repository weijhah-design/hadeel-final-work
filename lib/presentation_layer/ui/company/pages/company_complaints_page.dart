// استيراد المكتبات اللازمة للواجهات وقاعدة البيانات والجلسة والتنبيهات
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../../microservices/auth_service/data/user_session.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../../microservices/notification_service/notification_service.dart';

// صفحة عرض وإدارة الشكاوى الخاصة بالشركة
class CompanyComplaintsPage extends StatefulWidget {
  const CompanyComplaintsPage({super.key});

  @override
  State<CompanyComplaintsPage> createState() => _CompanyComplaintsPageState();
}

// حالة صفحة الشكاوى
class _CompanyComplaintsPageState extends State<CompanyComplaintsPage> {
  String _selectedSenderType = 'الكل'; // فلترة حسب نوع المرسل (راكب/سائق)
  String _selectedStatus = 'الكل';     // فلترة حسب حالة الرد (تم الرد/لم يتم الرد)

  @override
  Widget build(BuildContext context) {
    final companyId = UserSession.instance.uid; // معرف الشركة الحالي

    return Directionality(
      textDirection: TextDirection.rtl, // اتجاه عربي
      child: SafeArea(
        child: companyId == null
            ? const Center(child: Text('يجب تسجيل الدخول')) // لو مو مسجل دخول
            : Column(
                children: [
                  // شريط الفلترة العلوي
                  _buildFilterToggle(),
                  Expanded(
                    // جلب الشكاوى من قاعدة البيانات مباشرة (Stream) للتحديث اللحظي
                    child: StreamBuilder<QuerySnapshot>(
                      stream: FirebaseFirestore.instance
                          .collection('complaints')
                          .where('companyId', isEqualTo: companyId)
                          .snapshots(),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                          return const Center(
                            child: CircularProgressIndicator(color: AppColors.btnStart),
                          );
                        }
                        if (snapshot.hasError) {
                          return Center(child: Text('خطأ: ${snapshot.error}'));
                        }

                        var docs = snapshot.data?.docs ?? [];
                        
                        // ترتيب الشكاوى من الأحدث للأقدم
                        docs.sort((a, b) {
                          final aTime = (a.data() as Map<String, dynamic>)['createdAt'] as Timestamp?;
                          final bTime = (b.data() as Map<String, dynamic>)['createdAt'] as Timestamp?;
                          if (aTime == null || bTime == null) return 0;
                          return bTime.compareTo(aTime);
                        });

                        // تطبيق الفلاتر المختارة من اليوزر
                        if (_selectedSenderType != 'الكل' || _selectedStatus != 'الكل') {
                          docs = docs.where((doc) {
                            final data = doc.data() as Map<String, dynamic>;
                            final dsStatus = data['status'] as String? ?? 'UNDER_REVIEW';
                            final dsRole = data['senderRole'] as String? ?? 'passenger';

                            bool matchStatus = true;
                            if (_selectedStatus == 'تم الرد') {
                              matchStatus = dsStatus == 'RESOLVED';
                            } else if (_selectedStatus == 'لم يتم الرد') {
                              matchStatus = dsStatus == 'UNDER_REVIEW';
                            }

                            bool matchSender = true;
                            if (_selectedSenderType == 'راكب') {
                              matchSender = dsRole == 'passenger';
                            } else if (_selectedSenderType == 'سائق') {
                              matchSender = dsRole == 'driver';
                            }

                            return matchStatus && matchSender;
                          }).toList();
                        }

                        // لو القائمة فاضية بعد الفلترة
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
                                  'لا توجد شكاوى حالياً',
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

                        // عرض قائمة الشكاوى
                        return ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          itemCount: docs.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            final doc = docs[index];
                            final data = doc.data() as Map<String, dynamic>;
                            return _buildComplaintCard(doc.id, data);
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

  // بناء أزرار الفلترة
  Widget _buildFilterToggle() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      child: Row(
        children: [
          // فلتر نوع المرسل
          Expanded(child: _buildDropdown(_selectedSenderType, ['الكل', 'راكب', 'سائق'], (v) => setState(() => _selectedSenderType = v!))),
          const SizedBox(width: 12),
          // فلتر حالة الرد
          Expanded(child: _buildDropdown(_selectedStatus, ['الكل', 'تم الرد', 'لم يتم الرد'], (v) => setState(() => _selectedStatus = v!))),
        ],
      ),
    );
  }

  // بناء القائمة المنسدلة للفلترة
  Widget _buildDropdown(String value, List<String> items, ValueChanged<String?> onChanged) {
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isExpanded: true,
          icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.textDark),
          items: items.map((e) => DropdownMenuItem(value: e, child: Text(e, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)))).toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }

  // بناء بطاقة الشكوى الواحدة
  Widget _buildComplaintCard(String docId, Map<String, dynamic> data) {
    final status = data['status'] as String? ?? 'UNDER_REVIEW';
    final isResolved = status == 'RESOLVED';
    final senderName = data['senderName'] as String? ?? 'مستخدم';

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
          Expanded(
            child: Text(
              senderName, // اسم صاحب الشكوى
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
              // زر فتح الشكوى للرد عليها
              InkWell(
                onTap: () => _showReplyDialog(docId, data),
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
              // بطاقة صغيرة تظهر حالة الرد (أخضر للرد، أحمر لعدم الرد)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: isResolved ? const Color(0xFFD1FAE5) : const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  isResolved ? 'تم الرد' : 'لم يتم الرد',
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

  // إظهار نافذة منبثقة لقراءة الشكوى وكتابة الرد
  void _showReplyDialog(String docId, Map<String, dynamic> data) {
    final status = data['status'] as String? ?? 'UNDER_REVIEW';
    final isResolved = status == 'RESOLVED';
    final description = data['description'] as String? ?? '';
    final senderName = data['senderName'] as String? ?? 'مستخدم';
    final senderRoleString = data['senderRole'] == 'driver' ? 'سائق' : 'راكب';
    final existingReply = data['reply'] as String?;
    
    final replyController = TextEditingController();
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Directionality(
              textDirection: TextDirection.rtl,
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.of(context).viewInsets.bottom, // مراعاة مساحة الكيبورد
                ),
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(24),
                      topRight: Radius.circular(24),
                    ),
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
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
                        Text(
                          'رسالة من: $senderName ($senderRoleString)',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textDark,
                          ),
                        ),
                        const SizedBox(height: 8),
                        // عرض محتوى الشكوى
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
                        
                        // لو فيه رد سابق، أعرضه
                        if (isResolved && existingReply != null) ...[
                          const Text(
                            'رد الشركة:',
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
                              existingReply,
                              style: const TextStyle(
                                fontSize: 14,
                                color: Color(0xFF1B5E20),
                                height: 1.5,
                              ),
                            ),
                          ),
                        ] else ...[
                          // لو مافيه رد، أظهر حقل للكتابة
                          const Text(
                            'اكتب الرد:',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textDark,
                            ),
                          ),
                          const SizedBox(height: 8),
                          AppTextField(
                            hint: 'قم بكتابة الرد هنا...',
                            label: '',
                            controller: replyController,
                          ),
                          const SizedBox(height: 24),
                          
                          // زر إرسال الرد وتحديث القاعدة
                          isSubmitting
                              ? const Center(child: CircularProgressIndicator())
                              : AppPrimaryButton(
                                  text: 'إرسال الرد',
                                  onPressed: () async {
                                    final replyText = replyController.text.trim();
                                    if (replyText.isEmpty) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(content: Text('الرجاء كتابة الرد')),
                                      );
                                      return;
                                    }

                                    setModalState(() => isSubmitting = true);

                                    try {
                                      final now = FieldValue.serverTimestamp();
                                      // تحديث وثيقة الشكوى بالرد
                                      await FirebaseFirestore.instance
                                          .collection('complaints')
                                          .doc(docId)
                                          .update({
                                        'reply': replyText,
                                        'status': 'RESOLVED',
                                        'repliedAt': now,
                                        'updatedAt': now,
                                      });

                                      // إرسال إشعار للمرسل (سائق أو راكب)
                                      final senderId = data['senderId'] as String?;
                                      if (senderId != null) {
                                        await NotificationService.instance.addNotification(
                                          userId: senderId,
                                          title: 'تم الرد على طلبك',
                                          message: 'قامت الشركة بالرد على طلب الدعم الفني الخاص بك.',
                                          type: 'support_reply',
                                        );
                                      }
                                      
                                      if (context.mounted) {
                                        Navigator.pop(context);
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(content: Text('تم إرسال الرد بنجاح')),
                                        );
                                      }
                                    } catch (e) {
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(content: Text('خطأ: $e')),
                                        );
                                      }
                                    } finally {
                                      if (mounted) {
                                        setModalState(() => isSubmitting = false);
                                      }
                                    }
                                  },
                                ),
                        ],
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
