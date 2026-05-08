// استيراد المكتبات اللازمة للتشفير وفلاتر وقاعدة البيانات والمواقع والبوابة
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_typeahead/flutter_typeahead.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../../microservices/auth_service/data/user_session.dart';
import '../../../../microservices/auth_service/data/firebase_auth_service.dart';
import '../../../../microservices/location_service/google_places_service.dart';
import '../../../../api_gateway/gateway.dart';

// الصفحة الرئيسية لإدارة الركاب للشركة
class CompanyPassengersPage extends StatefulWidget {
  const CompanyPassengersPage({super.key});

  @override
  State<CompanyPassengersPage> createState() => _CompanyPassengersPageState();
}

// حالة صفحة إدارة الركاب
class _CompanyPassengersPageState extends State<CompanyPassengersPage> {
  // _view يحدد الواجهة: null (القائمة)، 'add' (إضافة)، Map (تعديل)
  Object? _view;

  // قائمة لحفظ الركاب الحاليين لعمليات الاشتراك الجماعية
  List<Map<String, dynamic>> _currentPassengers = [];

  // تحديث قائمة الركاب عند تحميلها
  void _onPassengersLoaded(List<Map<String, dynamic>> passengers) {
    _currentPassengers = passengers;
  }

  // إظهار نافذة اختيار الركاب لتجديد أو إلغاء الاشتراك جماعياً
  Future<void> _showSubscriptionAction(BuildContext ctx, String action) async {
    final companyId = UserSession.instance.uid; // معرف الشركة
    if (companyId == null) return;

    final String title =
        action == 'renew' ? 'تجديد الاشتراك' : 'إلغاء الاشتراك';
    final Set<String> selected = {}; // مجموعة لحفظ المختارين
    bool selectAll = false; // خيار تحديد الكل

    // فتح نافذة اختيار الركاب من الأسفل
    final result = await showModalBottomSheet<Set<String>>(
      context: ctx,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          return Directionality(
            textDirection: TextDirection.rtl, // اتجاه عربي
            child: Container(
              height: MediaQuery.of(ctx).size.height * 0.75,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(24),
                  topRight: Radius.circular(24),
                ),
              ),
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  // مقبض النافذة
                  Container(
                    width: 50,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          title, // عنوان النافذة (تجديد أو إلغاء)
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textDark,
                          ),
                        ),
                        // خيار تحديد الكل
                        Row(
                          children: [
                            const Text('تحديد الكل',
                                style: TextStyle(fontSize: 13, color: AppColors.textGrey)),
                            Checkbox(
                              value: selectAll,
                              activeColor: AppColors.btnStart,
                              onChanged: (v) {
                                setSheetState(() {
                                  selectAll = v ?? false;
                                  if (selectAll) {
                                    // إضافة كل الركاب للمجموعة المختارة
                                    selected.addAll(
                                      _currentPassengers.map((p) =>
                                          (p['__id'] ?? p['passengerId'] ?? p['userId']).toString()),
                                    );
                                  } else {
                                    selected.clear();
                                  }
                                });
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  // عرض لستة الركاب مع خيار التحديد
                  Expanded(
                    child: _currentPassengers.isEmpty
                        ? const Center(
                            child: Text('لا يوجد ركاب للتحديد',
                                style: TextStyle(color: AppColors.textGrey)),
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 8),
                            itemCount: _currentPassengers.length,
                            itemBuilder: (_, i) {
                              final p = _currentPassengers[i];
                              final pid = (p['__id'] ??
                                      p['passengerId'] ??
                                      p['userId'])
                                  .toString();
                              final name = (p['name'] ?? p['fullName'] ?? 'راكب').toString();
                              final phone = (p['phoneNumber'] ?? p['phone'] ?? '').toString();
                              return CheckboxListTile(
                                activeColor: AppColors.btnStart,
                                value: selected.contains(pid),
                                title: Text(name,
                                    style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textDark)),
                                subtitle: phone.isNotEmpty
                                    ? Text(phone,
                                        style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textGrey))
                                    : null,
                                onChanged: (v) {
                                  setSheetState(() {
                                    if (v == true) {
                                      selected.add(pid);
                                    } else {
                                      selected.remove(pid);
                                      selectAll = false;
                                    }
                                  });
                                },
                              );
                            },
                          ),
                  ),
                  // زر التأكيد النهائي
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                        20, 12, 20, MediaQuery.of(ctx).padding.bottom + 20),
                    child: SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          gradient: AppGradients.primaryButton,
                          boxShadow: [
                            BoxShadow(
                              color: AppColors.btnStart.withValues(alpha: 0.3),
                              blurRadius: 16,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16)),
                          ),
                          onPressed: selected.isEmpty
                              ? null
                              : () => Navigator.pop(sheetCtx, Set<String>.from(selected)),
                          child: Text(
                            'تأكيد ${selected.length} راكب',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    // لو المستخدم ما اختار شي وقفل النافذة
    if (result == null || result.isEmpty || !ctx.mounted) return;

    final db = FirebaseFirestore.instance;
    final messenger = ScaffoldMessenger.of(ctx);
    final newStatus = action == 'renew' ? 'renew_pending' : 'cancelled';

    // تحديث حالة الاشتراك لكل راكب مختار
    for (final pid in result) {
      try {
        // البحث عن طلب الانضمام الخاص بالراكب
        final snap = await db
            .collection('joinRequests')
            .where('userId', isEqualTo: pid)
            .where('companyId', isEqualTo: companyId)
            .get();
        if (snap.docs.isEmpty) continue;

        // ترتيب الطلبات لجلب الأحدث
        final sorted = snap.docs.toList()
          ..sort((a, b) {
            final aTime = (a.data()['requestedAt'] as Timestamp?)?.toDate();
            final bTime = (b.data()['requestedAt'] as Timestamp?)?.toDate();
            if (aTime == null || bTime == null) return 0;
            return bTime.compareTo(aTime);
          });
          
        // تحديث حالة الطلب
        await sorted.first.reference
            .update({'status': newStatus, 'updatedAt': FieldValue.serverTimestamp()});
            
        // لو العملية هي إلغاء، نحدث حالة الراكب في جدول الركاب أيضاً
        if (newStatus == 'cancelled') {
          try {
            final passSnap = await db.collection('passengers')
                .where('userId', isEqualTo: pid)
                .where('companyId', isEqualTo: companyId)
                .get();
            for (final doc in passSnap.docs) {
              await doc.reference.update({
                'status': 'cancelled',
                'updatedAt': FieldValue.serverTimestamp(),
              });
            }
          } catch(e) {
            debugPrint('[CompanyPassengersPage] Error updating passenger status: $e');
          }
        }
      } catch (e) {
        debugPrint('[CompanyPassengersPage] subscription update error: $e');
      }
    }

    if (!ctx.mounted) return;
    final label = action == 'renew' ? 'التجديد' : 'الإلغاء';
    messenger.showSnackBar(SnackBar(
      content: Text('تم طلب $label لـ ${result.length} راكب'),
      backgroundColor: AppColors.green,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final companyId = UserSession.instance.uid;

    return Directionality(
      textDirection: TextDirection.rtl, // اتجاه عربي
      child: Scaffold(
        backgroundColor: const Color(0xFFF8F9FB),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
          title: Text(
            // تغيير العنوان حسب حالة العرض
            _view == null
                ? 'إدارة الركاب'
                : _view == 'add'
                    ? 'إضافة راكب جديد'
                    : 'تعديل بيانات الراكب',
            style: const TextStyle(
              color: AppColors.textDark,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.textDark),
            onPressed: _view == null
                ? () => Navigator.pop(context)
                : () => setState(() => _view = null),
          ),
          // منيو الخيارات الإضافية في الصفحة الرئيسية فقط
          actions: _view == null
              ? [
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert_rounded, color: AppColors.textDark),
                    tooltip: 'خيارات الاشتراك',
                    onSelected: (value) => _showSubscriptionAction(context, value),
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                        value: 'renew',
                        child: Row(
                          children: [
                            Icon(Icons.refresh_rounded, color: AppColors.btnStart, size: 20),
                            SizedBox(width: 10),
                            Text('تجديد الاشتراك',
                                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'cancel',
                        child: Row(
                          children: [
                            Icon(Icons.cancel_outlined, color: Colors.red, size: 20),
                            SizedBox(width: 10),
                            Text('إلغاء الاشتراك',
                                style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.red)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ]
              : null,
        ),
        body: companyId == null
            ? const Center(child: Text('يجب تسجيل الدخول'))
            : _view == 'add'
                ? AddPassengerForm(
                    companyId: companyId,
                    onCancel: () => setState(() => _view = null),
                    onSuccess: () => setState(() => _view = null),
                  )
                : _view is Map
                    ? _EditPassengerForm(
                        companyId: companyId,
                        passengerData: _view! as Map<String, dynamic>,
                        onCancel: () => setState(() => _view = null),
                        onSuccess: () => setState(() => _view = null),
                      )
                    : _PassengerList(
                        companyId: companyId,
                        onEdit: (data) => setState(() => _view = data),
                        onPassengersLoaded: _onPassengersLoaded,
                      ),
        // زر عائم لإضافة راكب جديد
        floatingActionButton: _view == null
            ? Container(
                margin: EdgeInsets.only(
                    bottom: MediaQuery.of(context).padding.bottom + 24),
                child: FloatingActionButton.extended(
                  onPressed: () => setState(() => _view = 'add'),
                  backgroundColor: Colors.transparent,
                  elevation: 0,
                  label: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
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
                        Icon(Icons.person_add_alt_1_rounded, color: Colors.white, size: 22),
                        SizedBox(width: 10),
                        Text(
                          'إضافة راكب',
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
              )
            : null,
        floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      ),
    );
  }
}

// ── ويدجت قائمة الركاب ──
class _PassengerList extends StatefulWidget {
  const _PassengerList({
    required this.companyId,
    required this.onEdit,
    this.onPassengersLoaded,
  });

  final String companyId;
  final void Function(Map<String, dynamic> passengerData) onEdit;
  final void Function(List<Map<String, dynamic>>)? onPassengersLoaded;

  @override
  State<_PassengerList> createState() => _PassengerListState();
}

class _PassengerListState extends State<_PassengerList> {
  late final Stream<QuerySnapshot> _passengersStream;
  late final Stream<QuerySnapshot> _joinRequestsStream;

  @override
  void initState() {
    super.initState();
    final db = FirebaseFirestore.instance;
    // بث مباشر للركاب النشطين
    _passengersStream = db
        .collection('passengers')
        .where('companyId', isEqualTo: widget.companyId)
        .where('status', isEqualTo: 'active')
        .snapshots();
    // بث مباشر لطلبات الانضمام المقبولة
    _joinRequestsStream = db
        .collection('joinRequests')
        .where('companyId', isEqualTo: widget.companyId)
        .where('status', isEqualTo: 'approved')
        .snapshots();
  }

  // دالة لإنشاء وثيقة راكب لو كان الطلب مقبول بس الوثيقة مو موجودة (Backfill)
  Future<void> _backfillPassengerDoc(String userId, String requestId) async {
    final db = FirebaseFirestore.instance;
    try {
      final userSnap = await db.collection('users').doc(userId).get();
      final userData = userSnap.data() ?? {};
      await db.collection('passengers').doc(userId).set({
        'passengerId': userId,
        'userId': userId,
        'companyId': widget.companyId,
        'name': userData['name'] ?? userData['fullName'] ?? '',
        'fullName': userData['fullName'] ?? userData['name'] ?? '',
        'phoneNumber': userData['phoneNumber'] ?? userData['phone'] ?? '',
        'email': userData['email'] ?? '',
        'nationalId': userData['nationalId'] ?? '',
        'city': userData['city'] ?? '',
        'district': userData['district'] ?? '',
        'latitude': userData['latitude'],
        'longitude': userData['longitude'],
        'status': 'active',
        'joinRequestId': requestId,
        'approvedAt': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {
      // تجاهل الأخطاء في عملية الخلفية
    }
  }

  @override
  Widget build(BuildContext context) {
    // دمج بيانات الركاب من مجموعتين مختلفتين في الفايربيز
    return StreamBuilder<QuerySnapshot>(
      stream: _passengersStream,
      builder: (context, passengersSnap) {
        return StreamBuilder<QuerySnapshot>(
          stream: _joinRequestsStream,
          builder: (context, requestsSnap) {
            if (passengersSnap.connectionState == ConnectionState.waiting ||
                requestsSnap.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator(color: AppColors.btnStart));
            }
            if (passengersSnap.hasError) {
              return Center(child: Text('خطأ: ${passengersSnap.error}'));
            }

            // بناء خريطة للركاب الموجودين أصلاً
            final passengerDocs = passengersSnap.data?.docs ?? [];
            final Map<String, Map<String, dynamic>> byUserId = {};
            for (final doc in passengerDocs) {
              final data = doc.data() as Map<String, dynamic>;
              final uid = (data['userId'] ?? data['passengerId'] ?? doc.id).toString();
              byUserId[uid] = {...data, '__id': doc.id};
            }

            // دمج الطلبات المقبولة اللي لسه ما عندها وثيقة راكب
            final requestDocs = requestsSnap.data?.docs ?? [];
            final List<String> toBackfill = [];

            for (final req in requestDocs) {
              final reqData = req.data() as Map<String, dynamic>;
              final userId = (reqData['userId'] ?? '').toString();
              if (userId.isEmpty) continue;

              if (!byUserId.containsKey(userId)) {
                // إضافة راكب مؤقت للقائمة وجدولة إنشائه في الخلفية
                byUserId[userId] = {
                  '__id': userId,
                  '__fromRequest': true,
                  '__requestId': req.id,
                  'passengerId': userId,
                  'userId': userId,
                  'companyId': widget.companyId,
                  'name': '',
                  'phone': '',
                  'city': '',
                  'district': '',
                  'status': 'active',
                };
                toBackfill.add('${req.id}|$userId');
              }
            }

            // تشغيل عمليات الإنشاء في الخلفية
            for (final pair in toBackfill) {
              final parts = pair.split('|');
              _backfillPassengerDoc(parts[1], parts[0]);
            }

            final allPassengers = byUserId.values.toList();

            // إبلاغ الأب بتحديث القائمة
            WidgetsBinding.instance.addPostFrameCallback((_) {
              widget.onPassengersLoaded?.call(allPassengers);
            });

            if (allPassengers.isEmpty) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.people_outline_rounded, size: 64,
                        color: AppColors.textGrey.withValues(alpha: 0.3)),
                    const SizedBox(height: 16),
                    const Text('لا يوجد ركاب حالياً',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textGrey)),
                    const SizedBox(height: 8),
                    const Text('يظهر هنا الركاب المضافون أو المقبولون عبر طلبات الانضمام',
                        style: TextStyle(fontSize: 13, color: AppColors.textGrey),
                        textAlign: TextAlign.center),
                  ],
                ),
              );
            }

            // عرض قائمة الركاب
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
              itemCount: allPassengers.length,
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final data = allPassengers[index];
                final passengerId = (data['__id'] ?? data['passengerId'] ?? data['userId']).toString();
                final fromRequest = data['__fromRequest'] == true;

                // لو الراكب جاي من طلب بس، نجيب بياناته من جدول المستخدمين
                if (fromRequest) {
                  return FutureBuilder<DocumentSnapshot>(
                    future: FirebaseFirestore.instance
                        .collection('users')
                        .doc(passengerId)
                        .get(),
                    builder: (context, userSnap) {
                      final userData = userSnap.data?.data() as Map<String, dynamic>? ?? {};
                      final enriched = {
                        ...data,
                        'name': userData['name'] ?? userData['fullName'] ?? 'راكب',
                        'phone': userData['phone'] ?? userData['phoneNumber'] ?? '',
                        'city': userData['city'] ?? '',
                        'district': userData['district'] ?? '',
                        'email': userData['email'] ?? '',
                        'nationalId': userData['nationalId'] ?? '',
                        'latitude': userData['latitude'],
                        'longitude': userData['longitude'],
                      };
                      return _buildPassengerCard(context, enriched, passengerId);
                    },
                  );
                }

                return _buildPassengerCard(context, data, passengerId);
              },
            );
          },
        );
      },
    );
  }

  // بناء بطاقة الراكب الواحدة
  Widget _buildPassengerCard(
      BuildContext context, Map<String, dynamic> data, String passengerId) {
    final editData = Map<String, dynamic>.from(data)
      ..remove('__fromRequest')
      ..remove('__requestId');

    final name = (data['name'] ?? data['fullName'] ?? 'راكب').toString();
    final phone = (data['phone'] ?? data['phoneNumber'] ?? '').toString();
    final city = (data['city'] ?? '').toString();
    final district = (data['district'] ?? '').toString();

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
      child: Row(
        children: [
          // أيقونة الراكب
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: const Color(0xFFF8B554).withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.person_rounded, color: Color(0xFFF8B554), size: 26),
          ),
          const SizedBox(width: 14),
          // معلومات الراكب
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                name.isEmpty
                    ? Container(
                        height: 14,
                        width: 100,
                        decoration: BoxDecoration(
                          color: AppColors.fieldBg,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      )
                    : Text(name,
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textDark)),
                if (phone.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(phone, style: const TextStyle(fontSize: 12, color: AppColors.textGrey)),
                ],
                if (city.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(district.isNotEmpty ? '$city - $district' : city,
                      style: const TextStyle(fontSize: 12, color: AppColors.textGrey)),
                ],
              ],
            ),
          ),
          // زر التعديل
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFFD1FAE5),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text('نشط',
                    style: TextStyle(
                        fontSize: 10, fontWeight: FontWeight.w700, color: Color(0xFF065F46))),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  InkWell(
                    onTap: () => widget.onEdit(editData),
                    borderRadius: BorderRadius.circular(8),
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: Icon(Icons.edit_rounded, color: AppColors.btnStart, size: 20),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ── مساعد بناء عناوين الحقول ──
Widget _buildFieldLabel(String label) => Text(
      label,
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textDark),
    );

// ── مساعد بناء حقول النصوص ──
Widget _buildTextField({
  required TextEditingController controller,
  required String hint,
  TextInputType keyboardType = TextInputType.text,
  bool obscure = false,
  VoidCallback? onToggleObscure,
  String? errorText,
  int? maxLength,
  bool ltr = false,
}) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      TextField(
        controller: controller,
        keyboardType: keyboardType,
        obscureText: obscure,
        maxLength: maxLength,
        textDirection: ltr ? TextDirection.ltr : TextDirection.rtl,
        textAlign: ltr ? TextAlign.left : TextAlign.right,
        buildCounter: maxLength != null ? (_, {required currentLength, required isFocused, required maxLength}) => null : null,
        style: const TextStyle(fontSize: 15, color: AppColors.textDark),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: const TextStyle(fontSize: 14, color: AppColors.textHint),
          filled: true,
          fillColor: AppColors.fieldBg,
          errorText: errorText,
          errorMaxLines: 2,
          suffixIcon: onToggleObscure != null
              ? IconButton(
                  icon: Icon(
                    obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                    color: AppColors.textGrey,
                    size: 20,
                  ),
                  onPressed: onToggleObscure,
                )
              : null,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        ),
      ),
    ],
  );
}

// ── مساعد بناء حقل اختيار الموقع ──
Widget _buildLocationTrigger({
  required String hint,
  required String? value,
  required VoidCallback onTap,
}) {
  return GestureDetector(
    onTap: onTap,
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.fieldBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              value ?? hint,
              style: TextStyle(
                fontSize: 15,
                color: value != null ? AppColors.textDark : AppColors.textHint,
                fontWeight: value != null ? FontWeight.w600 : FontWeight.w400,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const Icon(Icons.location_on, size: 20, color: AppColors.textGrey),
        ],
      ),
    ),
  );
}

// ── مساعد بناء زر الحفظ ──
Widget _buildSubmitButton({
  required String label,
  required bool enabled,
  required bool isLoading,
  required VoidCallback? onPressed,
}) {
  return SizedBox(
    height: 52,
    child: DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: enabled ? AppGradients.primaryButton : null,
        color: enabled ? null : AppColors.fieldBg,
        boxShadow: enabled
            ? [BoxShadow(color: AppColors.btnStart.withValues(alpha: 0.3), blurRadius: 16, offset: const Offset(0, 8))]
            : [],
      ),
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
        onPressed: enabled && !isLoading ? onPressed : null,
        child: isLoading
            ? const SizedBox(
                width: 22, height: 22,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
            : Text(
                label,
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: enabled ? Colors.white : AppColors.textGrey.withValues(alpha: 0.5),
                ),
              ),
      ),
    ),
  );
}

// ── نافذة اختيار المواقع من جوجل بليسيز ──
void showGooglePlacesPicker({
  required BuildContext context,
  required String title,
  required bool isCity,
  required String? currentCity,
  required Function(String name, double lat, double lng) onSelected,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) {
      final nav = Navigator.of(sheetCtx);
      return Container(
        height: MediaQuery.of(sheetCtx).size.height * 0.85,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(topLeft: Radius.circular(24), topRight: Radius.circular(24)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 50, height: 5,
              decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10)),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textDark)),
                  const SizedBox(height: 16),
                  // حقل البحث الذكي عن المواقع
                  TypeAheadField<Map<String, dynamic>>(
                    builder: (context, controller, focusNode) {
                      return TextField(
                        controller: controller,
                        focusNode: focusNode,
                        autofocus: true,
                        textDirection: TextDirection.rtl,
                        decoration: InputDecoration(
                          hintText: isCity ? 'ابحث عن اسم المدينة...' : 'ابحث عن اسم الحي...',
                          hintStyle: const TextStyle(fontSize: 14, color: AppColors.textHint),
                          prefixIcon: const Icon(Icons.location_on_outlined, color: AppColors.btnStart),
                          filled: true,
                          fillColor: AppColors.fieldBg,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                        ),
                      );
                    },
                    suggestionsCallback: (pattern) async {
                      if (pattern.isEmpty) return [];
                      final query = isCity ? pattern : '$pattern, $currentCity';
                      return await GooglePlacesService.getSuggestions(query);
                    },
                    itemBuilder: (context, suggestion) => ListTile(
                      leading: const Icon(Icons.place, color: AppColors.textGrey),
                      title: Text(
                        suggestion['description'],
                        style: const TextStyle(fontSize: 14, color: AppColors.textDark),
                        textDirection: TextDirection.rtl,
                      ),
                    ),
                    onSelected: (suggestion) async {
                      final placeId = suggestion['place_id'];
                      if (placeId != null) {
                        showDialog(
                          context: sheetCtx,
                          barrierDismissible: false,
                          builder: (context) =>
                              const Center(child: CircularProgressIndicator(color: AppColors.btnStart)),
                        );
                        final details = await GooglePlacesService.getPlaceDetails(placeId);
                        nav.pop(); // إغلاق دائرة التحميل
                        if (details != null) {
                          String finalName = isCity ? details['city'] : details['district'];
                          if (finalName == 'غير محدد' || finalName.isEmpty) {
                            finalName = suggestion['description'].split(',')[0].trim();
                          }
                          onSelected(finalName, details['lat'], details['lng']);
                        }
                      }
                      nav.pop(); // إغلاق نافذة الاختيار
                    },
                    emptyBuilder: (context) => const Padding(
                      padding: EdgeInsets.all(20),
                      child: Text('لا توجد نتائج مطابقة',
                          style: TextStyle(color: AppColors.textGrey), textAlign: TextAlign.center),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

// ── نموذج إضافة راكب جديد ──
class AddPassengerForm extends StatefulWidget {
  const AddPassengerForm({
    required this.companyId,
    required this.onCancel,
    required this.onSuccess,
  });
  final String companyId;
  final VoidCallback onCancel;
  final VoidCallback onSuccess;

  @override
  State<AddPassengerForm> createState() => _AddPassengerFormState();
}

class _AddPassengerFormState extends State<AddPassengerForm> {
  // المتحكمات لكل حقل في نموذج الإضافة
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _idCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  String? _city, _district;
  double? _latitude, _longitude;
  bool _obscurePass = true, _obscureConfirm = true;
  bool _isLoading = false, _enabled = false;
  String? _phoneError, _emailError, _idError, _passError, _confirmError;

  @override
  void initState() {
    super.initState();
    // مراقبة التغيرات للتحقق من صحة المدخلات
    for (final c in [_nameCtrl, _emailCtrl, _idCtrl, _phoneCtrl, _passCtrl, _confirmCtrl]) {
      c.addListener(_validate);
    }
  }

  @override
  void dispose() {
    for (final c in [_nameCtrl, _emailCtrl, _idCtrl, _phoneCtrl, _passCtrl, _confirmCtrl]) {
      c.dispose();
    }
    super.dispose();
  }

  // التحقق من صحة مدخلات الراكب الجديد
  void _validate() {
    if (!mounted) return;
    setState(() {
      final name = _nameCtrl.text.trim();
      final phone = _phoneCtrl.text.trim();
      final email = _emailCtrl.text.trim();
      final id = _idCtrl.text.trim();
      final pass = _passCtrl.text;
      final confirm = _confirmCtrl.text;

      // تحقق رقم الجوال
      String phoneVal = phone;
      if (phoneVal.startsWith('0')) phoneVal = phoneVal.substring(1);
      _phoneError = phoneVal.isNotEmpty && !RegExp(r'^[0-9]{9}$').hasMatch(phoneVal)
          ? 'رقم الهاتف يجب أن يتكون من 9 أرقام'
          : null;

      // تحقق البريد (اختياري، لكن لو أدخل يجب أن يكون صحيحاً)
      _emailError = email.isNotEmpty &&
              !RegExp(r"^[a-zA-Z0-9.!#$%&'*+\-/=?^_`{|}~]+@[a-zA-Z0-9]+\.[a-zA-Z]+").hasMatch(email)
          ? 'يرجى إدخال بريد إلكتروني صالح'
          : null;

      // تحقق الهوية
      _idError = id.isNotEmpty && !RegExp(r'^[0-9]{10}$').hasMatch(id) 
          ? 'رقم الهوية يجب أن يتكون من 10 أرقام' 
          : null;

      // تحقق كلمة المرور
      _passError = pass.isNotEmpty && (pass.length < 8 || !RegExp(r'[a-zA-Z]').hasMatch(pass) || !RegExp(r'[0-9]').hasMatch(pass))
          ? 'كلمة المرور: 8 أحرف + حرف + رقم'
          : null;

      // تحقق التطابق
      _confirmError = confirm.isNotEmpty && confirm != pass ? 'كلمة المرور غير متطابقة' : null;

      // تفعيل الزر:
      // 1. الاسم >= 3
      // 2. الجوال موجود وصحيح
      // 3. الهوية موجودة وصحيحة
      // 4. المدينة والحي تم اختيارهما
      // 5. كلمة المرور موجودة وصحيحة
      // 6. التأكيد موجود ومطابق
      // 7. البريد (لو وجد) لازم يكون صح، بس عادي يكون فاضي
      
      _enabled = name.length >= 3 &&
          phone.isNotEmpty && _phoneError == null &&
          _emailError == null && // مسموح يكون فاضي بس لو انكتب لازم يكون صح
          id.isNotEmpty && _idError == null &&
          _city != null && _district != null &&
          pass.isNotEmpty && _passError == null &&
          confirm.isNotEmpty && _confirmError == null;
          
      debugPrint('Validation: name=${name.length}, phone=${phone.isNotEmpty}, id=${id.isNotEmpty}, city=${_city != null}, district=${_district != null}, pass=${pass.isNotEmpty}, enabled=$_enabled');
    });
  }

  // إرسال طلب الإضافة وإنشاء الحساب
  Future<void> _submit() async {
    setState(() => _isLoading = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      String phoneVal = _phoneCtrl.text.trim();
      if (phoneVal.startsWith('0')) phoneVal = phoneVal.substring(1);
      final formattedPhone = '+966$phoneVal';
      final generatedEmail = '$formattedPhone@weijhah.com';
      final password = _passCtrl.text;

      // قفل الجلسة على الشركة الحالية قبل إنشاء الحساب الفرعي لمنع تسجيل الخروج
      UserSession.instance.setCreatingSubAccount(true);
      UserSession.instance.setUid(widget.companyId);

      // 1. تسجيل المستخدم في نظام الأوث
      final user = await ApiGateway.instance.register(email: generatedEmail, password: password);
      if (user == null) {
        messenger.showSnackBar(const SnackBar(content: Text('فشل إنشاء الحساب.'), backgroundColor: Colors.red));
        return;
      }

      final uid = user.uid;
      final passwordHash = FirebaseAuthService.devMode ? sha256.convert(utf8.encode(password)).toString() : null;

      // 2. إنشاء بروفايل المستخدم
      await ApiGateway.instance.createUserProfile(
        uid: uid,
        name: _nameCtrl.text.trim(),
        email: _emailCtrl.text.trim(),
        role: 'PASSENGER',
        phone: formattedPhone,
        nationalId: _idCtrl.text.trim(),
        city: _city ?? '',
        district: _district ?? '',
        latitude: _latitude,
        longitude: _longitude,
        devPasswordHash: passwordHash,
      );

      // 3. إضافة الراكب لجدول الركاب الخاص بالشركة
      await FirebaseFirestore.instance.collection('passengers').doc(uid).set({
        'passengerId': uid, 'userId': uid, 'companyId': widget.companyId,
        'name': _nameCtrl.text.trim(), 'fullName': _nameCtrl.text.trim(),
        'phone': formattedPhone, 'phoneNumber': formattedPhone,
        'email': _emailCtrl.text.trim(),
        'nationalId': _idCtrl.text.trim(),
        'city': _city ?? '', 'district': _district ?? '',
        if (_latitude != null) 'latitude': _latitude,
        if (_longitude != null) 'longitude': _longitude,
        'status': 'active', 'addedManually': true,
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      // 4. إنشاء طلب انضمام مقبول تلقائياً
      await FirebaseFirestore.instance.collection('joinRequests').add({
        'userId': uid, 'companyId': widget.companyId,
        'status': 'approved', 'addedManually': true,
        'requestedAt': FieldValue.serverTimestamp(),
        'approvedAt': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        messenger.showSnackBar(const SnackBar(content: Text('تم إضافة الراكب بنجاح'), backgroundColor: AppColors.green));
        
        // تفريغ الحقول بعد النجاح
        _nameCtrl.clear();
        _emailCtrl.clear();
        _idCtrl.clear();
        _phoneCtrl.clear();
        _passCtrl.clear();
        _confirmCtrl.clear();
        setState(() {
          _city = null;
          _district = null;
          _latitude = null;
          _longitude = null;
        });

        widget.onSuccess();
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('حدث خطأ: ${e.toString()}'), backgroundColor: Colors.red));
    } finally {
      // إزالة قفل الجلسة وإرجاع UID الشركة للوضع الطبيعي
      UserSession.instance.reset();
      if (mounted) setState(() => _isLoading = false);
    }
  }


  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'يتم إدخال بيانات الراكب وإضافته مباشرة بحالة مقبولة للشركة',
            style: TextStyle(fontSize: 13, color: AppColors.textGrey.withValues(alpha: 0.85)),
          ),
          const SizedBox(height: 24),

          _buildFieldLabel('الاسم الكامل'), const SizedBox(height: 8),
          _buildTextField(controller: _nameCtrl, hint: 'أدخل الاسم الكامل'),
          const SizedBox(height: 16),

          _buildFieldLabel('رقم الجوال (بدون 0)'), const SizedBox(height: 8),
          _buildTextField(controller: _phoneCtrl, hint: '5XXXXXXXX',
              keyboardType: TextInputType.phone, maxLength: 9, errorText: _phoneError),
          const SizedBox(height: 16),

          _buildFieldLabel('البريد الإلكتروني'), const SizedBox(height: 8),
          _buildTextField(controller: _emailCtrl, hint: 'example@email.com',
              keyboardType: TextInputType.emailAddress, ltr: true, errorText: _emailError),
          const SizedBox(height: 16),

          _buildFieldLabel('رقم الهوية الوطنية'), const SizedBox(height: 8),
          _buildTextField(controller: _idCtrl, hint: 'أدخل رقم هويتك الوطنية',
              keyboardType: TextInputType.number, maxLength: 10, errorText: _idError),
          const SizedBox(height: 16),

          _buildFieldLabel('اختر المدينة'), const SizedBox(height: 8),
          _buildLocationTrigger(
            hint: 'بحث عن مدينة عبر خرائط جوجل...',
            value: _city,
            onTap: () => showGooglePlacesPicker(
              context: context, title: 'اختر المدينة', isCity: true, currentCity: _city,
              onSelected: (name, lat, lng) {
                setState(() { _city = name; _latitude = lat; _longitude = lng; _district = null; });
                _validate();
              },
            ),
          ),
          const SizedBox(height: 16),

          _buildFieldLabel('اختر الحي'), const SizedBox(height: 8),
          _buildLocationTrigger(
            hint: 'بحث عن حي عبر خرائط جوجل...',
            value: _district,
            onTap: () {
              if (_city == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('يرجى اختيار المدينة أولاً'), backgroundColor: Colors.orange));
                return;
              }
              showGooglePlacesPicker(
                context: context, title: 'اختر الحي في $_city', isCity: false, currentCity: _city,
                onSelected: (name, lat, lng) {
                  setState(() { _district = name; _latitude = lat; _longitude = lng; });
                  _validate();
                },
              );
            },
          ),
          const SizedBox(height: 16),

          _buildFieldLabel('كلمة المرور'), const SizedBox(height: 8),
          _buildTextField(
            controller: _passCtrl, hint: '********', obscure: _obscurePass,
            onToggleObscure: () => setState(() => _obscurePass = !_obscurePass), errorText: _passError,
          ),
          const SizedBox(height: 16),

          _buildFieldLabel('تأكيد كلمة المرور'), const SizedBox(height: 8),
          _buildTextField(
            controller: _confirmCtrl, hint: '********', obscure: _obscureConfirm,
            onToggleObscure: () => setState(() => _obscureConfirm = !_obscureConfirm), errorText: _confirmError,
          ),
          const SizedBox(height: 32),

          _buildSubmitButton(label: 'إضافة راكب', enabled: _enabled, isLoading: _isLoading, onPressed: _submit),
          const SizedBox(height: 40),
        ],
      ),
    );
  }
}

// ── نموذج تعديل بيانات الراكب ──
class _EditPassengerForm extends StatefulWidget {
  const _EditPassengerForm({
    required this.companyId,
    required this.passengerData,
    required this.onCancel,
    required this.onSuccess,
  });
  final String companyId;
  final Map<String, dynamic> passengerData;
  final VoidCallback onCancel;
  final VoidCallback onSuccess;

  @override
  State<_EditPassengerForm> createState() => _EditPassengerFormState();
}

class _EditPassengerFormState extends State<_EditPassengerForm> {
  // المتحكمات لنموذج التعديل
  late final TextEditingController _nameCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _idCtrl;
  late final TextEditingController _phoneCtrl;
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  String? _city, _district;
  double? _latitude, _longitude;
  bool _isLoading = false, _enabled = false;
  bool _obscurePass = true, _obscureConfirm = true;
  String? _phoneError, _emailError, _idError, _passError, _confirmError;

  @override
  void initState() {
    super.initState();
    final d = widget.passengerData;
    // تهيئة البيانات من السجل المختار
    final rawPhone = (d['phone'] ?? d['phoneNumber'] ?? '').toString();
    final localPhone = rawPhone.startsWith('+966') ? rawPhone.substring(4) : rawPhone.replaceFirst(RegExp(r'^0'), '');

    _nameCtrl = TextEditingController(text: (d['name'] ?? d['fullName'] ?? '').toString());
    _emailCtrl = TextEditingController(text: (d['email'] ?? '').toString());
    _idCtrl = TextEditingController(text: (d['nationalId'] ?? '').toString());
    _phoneCtrl = TextEditingController(text: localPhone);
    _city = (d['city'] as String?)?.isNotEmpty == true ? d['city'] as String : null;
    _district = (d['district'] as String?)?.isNotEmpty == true ? d['district'] as String : null;
    _latitude = d['latitude'] as double?;
    _longitude = d['longitude'] as double?;

    for (final c in [_nameCtrl, _emailCtrl, _idCtrl, _phoneCtrl, _passCtrl, _confirmCtrl]) {
      c.addListener(_validate);
    }
    _validate();
  }

  @override
  void dispose() {
    for (final c in [_nameCtrl, _emailCtrl, _idCtrl, _phoneCtrl, _passCtrl, _confirmCtrl]) {
      c.dispose();
    }
    super.dispose();
  }

  // التحقق من صحة بيانات التعديل
  void _validate() {
    setState(() {
      final phone = _phoneCtrl.text.trim();
      _phoneError = phone.isNotEmpty && (!RegExp(r'^[0-9]{9}$').hasMatch(phone) || phone.startsWith('0'))
          ? 'رقم الهاتف يجب أن يتكون من 9 أرقام بدون الصفر'
          : null;

      final email = _emailCtrl.text.trim();
      _emailError = email.isNotEmpty &&
              !RegExp(r"^[a-zA-Z0-9.!#$%&'*+\-/=?^_`{|}~]+@[a-zA-Z0-9]+\.[a-zA-Z]+").hasMatch(email)
          ? 'يرجى إدخال بريد إلكتروني صالح'
          : null;

      final id = _idCtrl.text.trim();
      _idError = id.isNotEmpty && !RegExp(r'^[0-9]{10}$').hasMatch(id) ? 'رقم الهوية يجب أن يتكون من 10 أرقام' : null;

      final pass = _passCtrl.text;
      _passError = pass.isNotEmpty &&
              (pass.length < 8 || !RegExp(r'[a-zA-Z]').hasMatch(pass) || !RegExp(r'[0-9]').hasMatch(pass))
          ? 'كلمة المرور يجب أن تحتوي على 8 أحرف على الأقل وتتضمن رقمًا'
          : null;

      final confirm = _confirmCtrl.text;
      _confirmError = confirm.isNotEmpty && confirm != pass ? 'كلمة المرور غير متطابقة' : null;

      _enabled = _nameCtrl.text.trim().length >= 3 &&
          phone.isNotEmpty && _phoneError == null &&
          _emailError == null &&
          _idError == null &&
          _passError == null && _confirmError == null;
    });
  }

  // حفظ التعديلات في الفايربيز للراكب والمستخدم
  Future<void> _save() async {
    setState(() => _isLoading = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final passengerId = widget.passengerData['__id'] as String? ?? widget.passengerData['passengerId'] as String? ?? '';
      final userId = widget.passengerData['userId'] as String? ?? passengerId;
      final formattedPhone = '+966${_phoneCtrl.text.trim()}';

      final hasPassword = _passCtrl.text.isNotEmpty;
      final passwordHash = hasPassword ? sha256.convert(utf8.encode(_passCtrl.text)).toString() : null;

      final updates = {
        'name': _nameCtrl.text.trim(),
        'fullName': _nameCtrl.text.trim(),
        'email': _emailCtrl.text.trim(),
        'nationalId': _idCtrl.text.trim(),
        'phone': formattedPhone,
        'phoneNumber': formattedPhone,
        if (_city != null) 'city': _city,
        if (_district != null) 'district': _district,
        if (_latitude != null) 'latitude': _latitude,
        if (_longitude != null) 'longitude': _longitude,
        'updatedAt': FieldValue.serverTimestamp(),
        if (passwordHash != null) 'devPasswordHash': passwordHash,
      };

      // 1. تحديث جدول الركاب
      if (passengerId.isNotEmpty) {
        await FirebaseFirestore.instance.collection('passengers').doc(passengerId).update(updates);
      }

      // 2. تحديث جدول المستخدمين العام (مزامنة)
      if (userId.isNotEmpty) {
        await ApiGateway.instance.updateUserProfile(userId, updates);
      }

      if (mounted) {
        messenger.showSnackBar(const SnackBar(
            content: Text('تم تحديث بيانات الراكب بنجاح'), backgroundColor: AppColors.green));
        widget.onSuccess();
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('حدث خطأ: ${e.toString()}'), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildFieldLabel('الاسم الكامل'), const SizedBox(height: 8),
          _buildTextField(controller: _nameCtrl, hint: 'أدخل الاسم الكامل'),
          const SizedBox(height: 16),

          _buildFieldLabel('رقم الجوال (بدون 0)'), const SizedBox(height: 8),
          _buildTextField(controller: _phoneCtrl, hint: '5XXXXXXXX',
              keyboardType: TextInputType.phone, maxLength: 9, errorText: _phoneError),
          const SizedBox(height: 16),

          _buildFieldLabel('البريد الإلكتروني'), const SizedBox(height: 8),
          _buildTextField(controller: _emailCtrl, hint: 'example@email.com',
              keyboardType: TextInputType.emailAddress, ltr: true, errorText: _emailError),
          const SizedBox(height: 16),

          _buildFieldLabel('رقم الهوية الوطنية'), const SizedBox(height: 8),
          _buildTextField(controller: _idCtrl, hint: 'أدخل رقم هويتك الوطنية',
              keyboardType: TextInputType.number, maxLength: 10, errorText: _idError),
          const SizedBox(height: 16),

          _buildFieldLabel('المدينة'), const SizedBox(height: 8),
          _buildLocationTrigger(
            hint: 'بحث عن مدينة عبر خرائط جوجل...',
            value: _city,
            onTap: () => showGooglePlacesPicker(
              context: context, title: 'اختر المدينة', isCity: true, currentCity: _city,
              onSelected: (name, lat, lng) {
                setState(() { _city = name; _latitude = lat; _longitude = lng; _district = null; });
                _validate();
              },
            ),
          ),
          const SizedBox(height: 16),

          _buildFieldLabel('الحي'), const SizedBox(height: 8),
          _buildLocationTrigger(
            hint: 'بحث عن حي عبر خرائط جوجل...',
            value: _district,
            onTap: () {
              if (_city == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('يرجى اختيار المدينة أولاً'), backgroundColor: Colors.orange));
                return;
              }
              showGooglePlacesPicker(
                context: context, title: 'اختر الحي في $_city', isCity: false, currentCity: _city,
                onSelected: (name, lat, lng) {
                  setState(() { _district = name; _latitude = lat; _longitude = lng; });
                  _validate();
                },
              );
            },
          ),
          const SizedBox(height: 16),
          Text(
            'تغيير كلمة المرور (اختياري)',
            style: TextStyle(fontSize: 13, color: AppColors.textGrey.withValues(alpha: 0.85)),
          ),
          const SizedBox(height: 16),

          _buildFieldLabel('كلمة المرور الجديدة'), const SizedBox(height: 8),
          _buildTextField(
            controller: _passCtrl, hint: '********', obscure: _obscurePass,
            onToggleObscure: () => setState(() => _obscurePass = !_obscurePass), errorText: _passError,
          ),
          const SizedBox(height: 16),

          _buildFieldLabel('تأكيد كلمة المرور الجديدة'), const SizedBox(height: 8),
          _buildTextField(
            controller: _confirmCtrl, hint: '********', obscure: _obscureConfirm,
            onToggleObscure: () => setState(() => _obscureConfirm = !_obscureConfirm), errorText: _confirmError,
          ),
          const SizedBox(height: 32),

          _buildSubmitButton(label: 'حفظ التعديلات', enabled: _enabled, isLoading: _isLoading, onPressed: _save),
          const SizedBox(height: 40),
        ],
      ),
    );
  }
}
