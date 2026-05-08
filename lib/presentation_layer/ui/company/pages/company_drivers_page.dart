// استيراد المكتبات اللازمة للتشفير وفلاتر وقاعدة البيانات والجلسة والبوابة
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../../microservices/auth_service/data/user_session.dart';
import '../../../../microservices/auth_service/data/firebase_auth_service.dart';
import '../../../../api_gateway/gateway.dart';

// الصفحة الرئيسية لإدارة السائقين (عرض، إضافة، تعديل)
class CompanyDriversPage extends StatefulWidget {
  const CompanyDriversPage({super.key});

  @override
  State<CompanyDriversPage> createState() => _CompanyDriversPageState();
}

// حالة صفحة إدارة السائقين
class _CompanyDriversPageState extends State<CompanyDriversPage> {
  // _view يحدد الواجهة الحالية: null (القائمة)، 'add' (نموذج إضافة)، Map (نموذج تعديل)
  Object? _view;

  @override
  Widget build(BuildContext context) {
    final companyId = UserSession.instance.uid; // معرف الشركة

    return Directionality(
      textDirection: TextDirection.rtl, // اتجاه عربي
      child: Scaffold(
        backgroundColor: const Color(0xFFF8F9FB),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          centerTitle: true,
          title: Text(
            // تغيير العنوان حسب الواجهة المفتوحة
            _view == null
                ? 'إدارة السائقين'
                : _view == 'add'
                    ? 'إضافة سائق جديد'
                    : 'تعديل بيانات السائق',
            style: const TextStyle(
              color: AppColors.textDark,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.textDark),
            onPressed: _view == null
                ? () => Navigator.pop(context) // رجوع للصفحة السابقة
                : () => setState(() => _view = null), // العودة للقائمة
          ),
        ),
        body: companyId == null
            ? const Center(child: Text('يجب تسجيل الدخول'))
            : _view == 'add'
                ? AddDriverForm(
                    companyId: companyId,
                    onCancel: () => setState(() => _view = null),
                    onSuccess: () => setState(() => _view = null),
                  )
                : _view is Map
                    ? _EditDriverForm(
                        companyId: companyId,
                        driverData: _view! as Map<String, dynamic>,
                        onCancel: () => setState(() => _view = null),
                        onSuccess: () => setState(() => _view = null),
                      )
                    : _DriverList(
                        companyId: companyId,
                        onEdit: (data) => setState(() => _view = data),
                      ),
        // زر عائم لإضافة سائق جديد، يظهر فقط في القائمة
        floatingActionButton: _view == null
            ? Container(
                margin: EdgeInsets.only(bottom: MediaQuery.of(context).padding.bottom + 24),
                child: FloatingActionButton.extended(
                  onPressed: () => setState(() => _view = 'add'),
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
                        Icon(Icons.person_add_alt_1_rounded, color: Colors.white, size: 22),
                        SizedBox(width: 10),
                        Text(
                          'إضافة سائق',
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

// ── ويدجت قائمة السائقين ──
class _DriverList extends StatelessWidget {
  const _DriverList({required this.companyId, required this.onEdit});

  final String companyId;
  final void Function(Map<String, dynamic> driverData) onEdit;

  // دالة حذف السائق (حذف ناعم عن طريق تغيير الحالة لـ inactive)
  Future<void> _softDelete(BuildContext context, String driverId) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text('تأكيد الحذف',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textDark)),
          content: const Text('هل أنت متأكد من حذف هذا السائق؟',
              style: TextStyle(fontSize: 14, color: AppColors.textGrey)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء',
                  style: TextStyle(color: AppColors.textGrey, fontWeight: FontWeight.bold)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                elevation: 0,
              ),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('حذف',
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      ),
    );

    if (confirm == true) {
      if (!context.mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      try {
        // تحديث حالة السائق في الفايربيز
        await FirebaseFirestore.instance.collection('drivers').doc(driverId).update({
          'status': 'inactive',
          'deletedAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        messenger.showSnackBar(const SnackBar(
          content: Text('تم حذف السائق بنجاح'),
          backgroundColor: AppColors.green,
        ));
      } catch (e) {
        messenger.showSnackBar(SnackBar(
          content: Text('حدث خطأ: $e'),
          backgroundColor: Colors.red,
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // جلب السائقين النشطين التابعين للشركة
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('drivers')
          .where('companyId', isEqualTo: companyId)
          .where('status', isEqualTo: 'active')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: AppColors.btnStart));
        }
        if (snapshot.hasError) {
          return Center(child: Text('خطأ: ${snapshot.error}'));
        }
        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.airport_shuttle_outlined, size: 64,
                    color: AppColors.textGrey.withValues(alpha: 0.3)),
                const SizedBox(height: 16),
                const Text('لا يوجد سائقون حالياً',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.textGrey)),
                const SizedBox(height: 8),
                const Text('أضف سائقًا باستخدام الزر أدناه',
                    style: TextStyle(fontSize: 13, color: AppColors.textGrey)),
              ],
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
          itemCount: docs.length,
          separatorBuilder: (context, index) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final data = docs[index].data() as Map<String, dynamic>;
            final driverId = docs[index].id;
            final driverWithId = {...data, '__id': driverId};

            final name = (data['name'] ?? data['fullName'] ?? 'سائق').toString();
            final phone = (data['phoneNumber'] ?? data['phone'] ?? '').toString();
            final vehicle = (data['vehicleNumber'] ?? '').toString();

            // بناء بطاقة السائق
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
                  // أيقونة السائق
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: const Color(0xFF4CAF50).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.person_rounded, color: Color(0xFF4CAF50), size: 26),
                  ),
                  const SizedBox(width: 14),
                  // معلومات السائق
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(name,
                            style: const TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textDark)),
                        if (phone.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(phone,
                              style: const TextStyle(fontSize: 12, color: AppColors.textGrey)),
                        ],
                        if (vehicle.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              const Icon(Icons.directions_bus_rounded, size: 13, color: AppColors.textGrey),
                              const SizedBox(width: 4),
                              Text(vehicle,
                                  style: const TextStyle(fontSize: 12, color: AppColors.textGrey)),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  // أزرار التحكم (تعديل وحذف)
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
                          // زر التعديل
                          InkWell(
                            onTap: () => onEdit(driverWithId),
                            borderRadius: BorderRadius.circular(8),
                            child: const Padding(
                              padding: EdgeInsets.all(4),
                              child: Icon(Icons.edit_rounded, color: AppColors.btnStart, size: 20),
                            ),
                          ),
                          const SizedBox(width: 4),
                          // زر الحذف
                          InkWell(
                            onTap: () => _softDelete(context, driverId),
                            borderRadius: BorderRadius.circular(8),
                            child: const Padding(
                              padding: EdgeInsets.all(4),
                              child: Icon(Icons.delete_outline_rounded, color: Colors.red, size: 20),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

// ── نموذج إضافة سائق جديد ──
class AddDriverForm extends StatefulWidget {
  const AddDriverForm({
    required this.companyId,
    required this.onCancel,
    required this.onSuccess,
  });
  final String companyId;
  final VoidCallback onCancel;
  final VoidCallback onSuccess;

  @override
  State<AddDriverForm> createState() => _AddDriverFormState();
}

class _AddDriverFormState extends State<AddDriverForm> {
  // تعريف المتحكمات لكل حقل
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  final _vehicleCtrl = TextEditingController();

  bool _obscurePass = true, _obscureConfirm = true; // حالة إخفاء الباسوورد
  bool _isLoading = false, _enabled = false; // حالة التحميل وتفعيل الزر
  String? _phoneError, _emailError, _passError, _confirmError;

  @override
  void initState() {
    super.initState();
    // إضافة مستمعين للتغيرات للتحقق من صحة المدخلات لحظياً
    for (final c in [_nameCtrl, _emailCtrl, _phoneCtrl, _passCtrl, _confirmCtrl, _vehicleCtrl]) {
      c.addListener(_validate);
    }
  }

  @override
  void dispose() {
    for (final c in [_nameCtrl, _emailCtrl, _phoneCtrl, _passCtrl, _confirmCtrl, _vehicleCtrl]) {
      c.dispose();
    }
    super.dispose();
  }

  // دالة التحقق من صحة المدخلات
  void _validate() {
    setState(() {
      String phoneVal = _phoneCtrl.text.trim();
      if (phoneVal.startsWith('0')) phoneVal = phoneVal.substring(1);
      _phoneError = phoneVal.isNotEmpty && !RegExp(r'^[0-9]{9}$').hasMatch(phoneVal)
          ? 'رقم الهاتف يجب أن يتكون من 9 أرقام'
          : null;

      final email = _emailCtrl.text.trim();
      _emailError = email.isNotEmpty &&
              !RegExp(r"^[a-zA-Z0-9.!#$%&'*+\-/=?^_`{|}~]+@[a-zA-Z0-9]+\.[a-zA-Z]+").hasMatch(email)
          ? 'يرجى إدخال بريد إلكتروني صالح'
          : null;

      final pass = _passCtrl.text;
      _passError = pass.isNotEmpty &&
              (pass.length < 8 || !RegExp(r'[a-zA-Z]').hasMatch(pass) || !RegExp(r'[0-9]').hasMatch(pass))
          ? 'كلمة المرور يجب أن تحتوي على 8 أحرف على الأقل وتتضمن رقمًا'
          : null;

      final confirm = _confirmCtrl.text;
      _confirmError = confirm.isNotEmpty && confirm != pass ? 'كلمة المرور غير متطابقة' : null;

      // تفعيل زر الحفظ فقط لو كل البيانات صحيحة
      _enabled = _nameCtrl.text.trim().length >= 2 &&
          phoneVal.isNotEmpty && _phoneError == null &&
          email.isNotEmpty && _emailError == null &&
          _vehicleCtrl.text.trim().isNotEmpty &&
          pass.isNotEmpty && _passError == null &&
          confirm.isNotEmpty && _confirmError == null;
    });
  }

  // دالة إرسال الطلب لإنشاء حساب السائق
  Future<void> _submit() async {
    setState(() => _isLoading = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      String phoneInput = _phoneCtrl.text.trim();
      if (phoneInput.startsWith('0')) phoneInput = phoneInput.substring(1);
      final formattedPhone = '+966$phoneInput';
      
      // توليد إيميل وهمي للفايربيز أوث باستخدام رقم الجوال
      final generatedEmail = '$formattedPhone@weijhah.com';
      final password = _passCtrl.text;
      final name = _nameCtrl.text.trim();
      final vehicle = _vehicleCtrl.text.trim();
      final email = _emailCtrl.text.trim();

      // قفل الجلسة على الشركة الحالية قبل إنشاء الحساب الفرعي لمنع تسجيل الخروج
      UserSession.instance.setCreatingSubAccount(true);
      UserSession.instance.setUid(widget.companyId);

      // 1. إنشاء حساب في الفايربيز أوث (Firebase Auth)
      final user = await ApiGateway.instance.register(email: generatedEmail, password: password);
      if (user == null) {
        messenger.showSnackBar(const SnackBar(content: Text('فشل إنشاء الحساب.'), backgroundColor: Colors.red));
        return;
      }

      final uid = user.uid;
      // تشفير الباسوورد للتخزين في الديف مود لو احتجنا
      final passwordHash = FirebaseAuthService.devMode ? sha256.convert(utf8.encode(password)).toString() : null;
      final now = FieldValue.serverTimestamp();

      // 2. إضافة البيانات لمجموعة users (الدور DRIVER)
      final userDoc = <String, dynamic>{
        'uid': uid,
        'name': name,
        'fullName': name,
        'email': email,
        'role': 'DRIVER',
        'phone': formattedPhone,
        'phoneNumber': formattedPhone,
        'companyId': widget.companyId,
        'vehicleNumber': vehicle,
        'status': 'active',
        'canLogin': true,
        'profileImageUrl': '',
        'createdAt': now,
        'updatedAt': now,
        if (passwordHash != null) 'devPasswordHash': passwordHash,
      };
      await FirebaseFirestore.instance.collection('users').doc(uid).set(userDoc, SetOptions(merge: true));

      // 3. إضافة البيانات لمجموعة drivers الخاصة بالسائقين
      final driverDoc = <String, dynamic>{
        'uid': uid,
        'companyId': widget.companyId,
        'name': name,
        'fullName': name,
        'email': email,
        'phoneNumber': formattedPhone,
        'phone': formattedPhone,
        'role': 'DRIVER',
        'vehicleNumber': vehicle,
        'status': 'active',
        'profileImageUrl': '',
        'createdAt': now,
        'updatedAt': now,
      };
      await FirebaseFirestore.instance.collection('drivers').doc(uid).set(driverDoc);

      if (mounted) {
        messenger.showSnackBar(const SnackBar(
            content: Text('تم إضافة السائق بنجاح'), backgroundColor: AppColors.green));
        
        // تفريغ الحقول بعد النجاح
        _nameCtrl.clear();
        _emailCtrl.clear();
        _phoneCtrl.clear();
        _passCtrl.clear();
        _confirmCtrl.clear();
        _vehicleCtrl.clear();
        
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


  // مساعد لبناء عنوان الحقل
  Widget _buildLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text,
            style: const TextStyle(
                fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textDark)),
      );

  // مساعد لبناء حقل الإدخال
  Widget _buildInput({
    required TextEditingController controller,
    required String hint,
    TextInputType keyboardType = TextInputType.text,
    bool obscure = false,
    VoidCallback? onToggleObscure,
    String? errorText,
    int? maxLength,
    bool ltr = false,
  }) {
    return TextField(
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
    );
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'يتم إنشاء حساب للسائق وربطه بالشركة تلقائياً',
            style: TextStyle(fontSize: 13, color: AppColors.textGrey.withValues(alpha: 0.85)),
          ),
          const SizedBox(height: 24),

          _buildLabel('الاسم الكامل'),
          _buildInput(controller: _nameCtrl, hint: 'اسم السائق الكامل'),
          const SizedBox(height: 16),

          _buildLabel('رقم الجوال (بدون 0)'),
          _buildInput(controller: _phoneCtrl, hint: '5XXXXXXXX',
              keyboardType: TextInputType.phone, maxLength: 9, errorText: _phoneError),
          const SizedBox(height: 16),

          _buildLabel('البريد الإلكتروني'),
          _buildInput(controller: _emailCtrl, hint: 'example@email.com',
              keyboardType: TextInputType.emailAddress, ltr: true, errorText: _emailError),
          const SizedBox(height: 16),

          _buildLabel('رقم الحافلة / المركبة'),
          _buildInput(
            controller: _vehicleCtrl,
            hint: 'مثال: ABC-1234',
            ltr: true,
          ),
          const SizedBox(height: 16),

          _buildLabel('كلمة المرور'),
          _buildInput(
            controller: _passCtrl, hint: '********', obscure: _obscurePass,
            onToggleObscure: () => setState(() => _obscurePass = !_obscurePass),
            errorText: _passError,
          ),
          const SizedBox(height: 16),

          _buildLabel('تأكيد كلمة المرور'),
          _buildInput(
            controller: _confirmCtrl, hint: '********', obscure: _obscureConfirm,
            onToggleObscure: () => setState(() => _obscureConfirm = !_obscureConfirm),
            errorText: _confirmError,
          ),
          const SizedBox(height: 32),

          // زر الحفظ النهائي للإضافة
          SizedBox(
            height: 52,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: _enabled ? AppGradients.primaryButton : null,
                color: _enabled ? null : AppColors.fieldBg,
                boxShadow: _enabled
                    ? [BoxShadow(color: AppColors.btnStart.withValues(alpha: 0.3), blurRadius: 16, offset: const Offset(0, 8))]
                    : [],
              ),
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: _enabled && !_isLoading ? _submit : null,
                child: _isLoading
                    ? const SizedBox(
                        width: 22, height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                    : Text(
                        'إضافة سائق',
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: _enabled ? Colors.white : AppColors.textGrey.withValues(alpha: 0.5),
                        ),
                      ),
              ),
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }
}

// ── نموذج تعديل بيانات السائق ──
class _EditDriverForm extends StatefulWidget {
  const _EditDriverForm({
    required this.companyId,
    required this.driverData,
    required this.onCancel,
    required this.onSuccess,
  });
  final String companyId;
  final Map<String, dynamic> driverData;
  final VoidCallback onCancel;
  final VoidCallback onSuccess;

  @override
  State<_EditDriverForm> createState() => _EditDriverFormState();
}

class _EditDriverFormState extends State<_EditDriverForm> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _vehicleCtrl;
  final _passCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  bool _isLoading = false, _enabled = false;
  bool _obscurePass = true, _obscureConfirm = true;
  String? _phoneError, _emailError, _passError, _confirmError;

  @override
  void initState() {
    super.initState();
    final d = widget.driverData;
    // استخلاص رقم الجوال المحلي بدون مفتاح الدولة
    final rawPhone = (d['phone'] ?? d['phoneNumber'] ?? '').toString();
    final localPhone = rawPhone.startsWith('+966') ? rawPhone.substring(4) : rawPhone.replaceFirst(RegExp(r'^0'), '');

    // تهيئة المتحكمات بالبيانات الحالية للسائق
    _nameCtrl = TextEditingController(text: (d['name'] ?? d['fullName'] ?? '').toString());
    _emailCtrl = TextEditingController(text: (d['email'] ?? '').toString());
    _phoneCtrl = TextEditingController(text: localPhone);
    _vehicleCtrl = TextEditingController(text: (d['vehicleNumber'] ?? '').toString());

    for (final c in [_nameCtrl, _emailCtrl, _phoneCtrl, _vehicleCtrl, _passCtrl, _confirmCtrl]) {
      c.addListener(_validate);
    }
    _validate();
  }

  @override
  void dispose() {
    for (final c in [_nameCtrl, _emailCtrl, _phoneCtrl, _vehicleCtrl, _passCtrl, _confirmCtrl]) {
      c.dispose();
    }
    super.dispose();
  }

  // التحقق من صحة المدخلات في نموذج التعديل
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

      final pass = _passCtrl.text;
      _passError = pass.isNotEmpty &&
              (pass.length < 8 || !RegExp(r'[a-zA-Z]').hasMatch(pass) || !RegExp(r'[0-9]').hasMatch(pass))
          ? 'كلمة المرور يجب أن تحتوي على 8 أحرف على الأقل وتتضمن رقمًا'
          : null;

      final confirm = _confirmCtrl.text;
      _confirmError = confirm.isNotEmpty && confirm != pass ? 'كلمة المرور غير متطابقة' : null;

      _enabled = _nameCtrl.text.trim().length >= 2 &&
          phone.isNotEmpty && _phoneError == null &&
          email.isNotEmpty && _emailError == null &&
          _vehicleCtrl.text.trim().isNotEmpty &&
          _passError == null && _confirmError == null;
    });
  }

  // حفظ التعديلات في الفايربيز
  Future<void> _save() async {
    setState(() => _isLoading = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final driverId = widget.driverData['__id'] as String? ?? widget.driverData['uid'] as String? ?? '';
      final formattedPhone = '+966${_phoneCtrl.text.trim()}';

      final updates = {
        'name': _nameCtrl.text.trim(),
        'fullName': _nameCtrl.text.trim(),
        'email': _emailCtrl.text.trim(),
        'phone': formattedPhone,
        'phoneNumber': formattedPhone,
        'vehicleNumber': _vehicleCtrl.text.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      final hasPassword = _passCtrl.text.isNotEmpty;
      final passwordHash = hasPassword ? sha256.convert(utf8.encode(_passCtrl.text)).toString() : null;

      // تحديث بيانات السائق في مجموعتين (drivers و users) لضمان المزامنة
      if (driverId.isNotEmpty) {
        await FirebaseFirestore.instance.collection('drivers').doc(driverId).update(updates);
        await FirebaseFirestore.instance.collection('users').doc(driverId).update({
          ...updates,
          if (passwordHash != null) 'devPasswordHash': passwordHash,
        });
      }

      if (mounted) {
        messenger.showSnackBar(const SnackBar(
            content: Text('تم تحديث بيانات السائق بنجاح'), backgroundColor: AppColors.green));
        widget.onSuccess();
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('حدث خطأ: ${e.toString()}'), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // مساعد لبناء عنوان الحقل (نفس المستخدم في الإضافة)
  Widget _buildLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text,
            style: const TextStyle(
                fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.textDark)),
      );

  // مساعد لبناء حقل الإدخال (نفس المستخدم في الإضافة)
  Widget _buildInput({
    required TextEditingController controller,
    required String hint,
    TextInputType keyboardType = TextInputType.text,
    bool obscure = false,
    VoidCallback? onToggleObscure,
    String? errorText,
    int? maxLength,
    bool ltr = false,
  }) {
    return TextField(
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
    );
  }

  @override
  Widget build(BuildContext context) {
    // واجهة نموذج التعديل
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildLabel('الاسم الكامل'),
          _buildInput(controller: _nameCtrl, hint: 'اسم السائق الكامل'),
          const SizedBox(height: 16),

          _buildLabel('رقم الجوال (بدون 0)'),
          _buildInput(controller: _phoneCtrl, hint: '5XXXXXXXX',
              keyboardType: TextInputType.phone, maxLength: 9, errorText: _phoneError),
          const SizedBox(height: 16),

          _buildLabel('البريد الإلكتروني'),
          _buildInput(controller: _emailCtrl, hint: 'example@email.com',
              keyboardType: TextInputType.emailAddress, ltr: true, errorText: _emailError),
          const SizedBox(height: 16),

          _buildLabel('رقم الحافلة / المركبة'),
          _buildInput(
            controller: _vehicleCtrl,
            hint: 'مثال: ABC-1234',
            ltr: true,
          ),
          const SizedBox(height: 16),
          
          Text(
            'تغيير كلمة المرور (اختياري)',
            style: TextStyle(fontSize: 13, color: AppColors.textGrey.withValues(alpha: 0.85)),
          ),
          const SizedBox(height: 16),

          _buildLabel('كلمة المرور الجديدة'),
          _buildInput(
            controller: _passCtrl, hint: '********', obscure: _obscurePass,
            onToggleObscure: () => setState(() => _obscurePass = !_obscurePass),
            errorText: _passError,
          ),
          const SizedBox(height: 16),

          _buildLabel('تأكيد كلمة المرور الجديدة'),
          _buildInput(
            controller: _confirmCtrl, hint: '********', obscure: _obscureConfirm,
            onToggleObscure: () => setState(() => _obscureConfirm = !_obscureConfirm),
            errorText: _confirmError,
          ),
          const SizedBox(height: 32),

          // زر حفظ التعديلات
          SizedBox(
            height: 52,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: _enabled ? AppGradients.primaryButton : null,
                color: _enabled ? null : AppColors.fieldBg,
                boxShadow: _enabled
                    ? [BoxShadow(color: AppColors.btnStart.withValues(alpha: 0.3), blurRadius: 16, offset: const Offset(0, 8))]
                    : [],
              ),
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: _enabled && !_isLoading ? _save : null,
                child: _isLoading
                    ? const SizedBox(
                        width: 22, height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                    : Text(
                        'حفظ التعديلات',
                        style: TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: _enabled ? Colors.white : AppColors.textGrey.withValues(alpha: 0.5),
                        ),
                      ),
              ),
            ),
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }
}
