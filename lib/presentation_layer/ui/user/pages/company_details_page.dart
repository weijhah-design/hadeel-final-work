// استيراد المكتبات اللازمة للصور والواجهات والبيانات
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../shared/theme/app_theme.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../controllers/passenger_membership_controller.dart';
import '../../../../data/models/company_model.dart';
import '../../../../microservices/company_service/company_service.dart';
import '../../../../microservices/notification_service/notification_service.dart';
// استيراد الويدجتات المساعدة (التي تم فصلها لتنظيم الكود)
import '../widgets/company/company_page_header.dart';
import '../widgets/company/company_coverage_section.dart';
import '../widgets/company/company_payment_method_card.dart';
import '../widgets/company/company_transfer_details.dart';
import '../widgets/company/company_receipt_uploader.dart';
import '../widgets/company/company_terms_checkbox.dart';
import '../widgets/company/company_footer_button.dart';

// صفحة تفاصيل الشركة وإرسال طلب الانضمام
class CompanyDetailsPage extends StatefulWidget {
  const CompanyDetailsPage({
    super.key,
    required this.company,
    this.isModal = false, // هل تُعرض كنافذة منبثقة أو صفحة كاملة
    this.isRenewal = false, // هل العملية تجديد اشتراك؟
  });

  final CompanyModel company; // بيانات الشركة
  final bool isModal;
  final bool isRenewal;

  @override
  State<CompanyDetailsPage> createState() => _CompanyDetailsPageState();
}

// حالة صفحة تفاصيل الشركة
class _CompanyDetailsPageState extends State<CompanyDetailsPage> {
  // متغيرات الحالة
  bool _agreedToTerms = false; // هل وافق على الشروط
  File? _receiptImage; // ملف صورة الحوالة
  bool _isSending = false; // هل الطلب قيد الإرسال
  final ImagePicker _picker = ImagePicker(); // أداة اختيار الصور
  final TextEditingController _noteController = TextEditingController(); // متحكم حقل الملاحظات

  @override
  void dispose() {
    _noteController.dispose(); // حذف المتحكم عند الخروج لتوفير الذاكرة
    super.dispose();
  }

  // دالة اختيار صورة الإيصال من استوديو الجوال
  Future<void> _pickReceiptImage() async {
    final XFile? image = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 70, // تقليل الجودة قليلاً لسرعة الرفع
    );
    if (image != null) {
      final file = File(image.path);
      final sizeInBytes = await file.length();
      final sizeInMB = sizeInBytes / (1024 * 1024);

      // التأكد أن حجم الصورة لا يتجاوز 2 ميجابايت
      if (sizeInMB > 2.0) {
        if (mounted) {
          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('حجم الصورة كبير جداً'),
              content: const Text('يرجى اختيار صورة للحوالة بحجم يقل عن 2 ميغابايت لتسريع عملية رفع الطلب.'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('حسناً', style: TextStyle(color: Colors.red)),
                ),
              ],
            ),
          );
        }
        return;
      }

      setState(() => _receiptImage = file); // تحديث الحالة بالصورة المختارة
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تم اختيار صورة الإيصال بنجاح'),
            backgroundColor: AppColors.green,
            duration: Duration(seconds: 2),
          ),
        );
      }
    }
  }

  // دالة إرسال طلب الانضمام للسيرفر
  Future<void> _submitJoinRequest() async {
    // التحقق من إرفاق الصورة والموافقة على الشروط
    if (_receiptImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('الرجاء إرفاق صورة الإيصال'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    if (!_agreedToTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('الرجاء الموافقة على الشروط والأحكام'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isSending = true); // بدء عملية التحميل

    final nav = Navigator.of(context);

    try {
      debugPrint('[CompanyDetailsPage] Calling submitJoinRequest...');
      // استدعاء خدمة الشركة لإرسال البيانات للفايربيز
      final result = await CompanyService.instance.submitJoinRequest(
        companyId: widget.company.id,
        companyName: widget.company.name,
        receiptImage: _receiptImage,
        note: _noteController.text.trim(),
      );

      final bool success = result.$1;
      final String? errorMessage = result.$2;

      if (!mounted) return;
      setState(() => _isSending = false);

      if (success) {
        // تحديث حالة العضوية في الكنترولر محلياً
        if (mounted) {
          context
              .read<PassengerMembershipController>()
              .setJoinRequestPending(widget.company.name);
        }

        // إرسال إشعار لصاحب الشركة بوجود طلب جديد
        try {
          await NotificationService.instance.addNotification(
            userId: widget.company.id,
            title: 'طلب انضمام جديد',
            message: 'يوجد طلب انضمام جديد إلى ${widget.company.name}. راجع طلبات الانضمام.',
            type: 'join_request',
          );
        } catch (e) {
          debugPrint('[CompanyDetailsPage] notification error: $e');
        }

        if (!mounted) return;
        // إظهار رسالة نجاح
        await showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
          title: const Text('نجاح'),
          content: Text(widget.isRenewal 
            ? 'تم إرسال طلب تجديد الاشتراك بنجاح!' 
            : 'تم إرسال طلب الانضمام بنجاح! سيتم التواصل معك قريباً.'),
          actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('حسناً'),
              ),
            ],
          ),
        );
        // العودة لصفحة البداية
        nav.popUntil((route) => route.isFirst);
      } else {
        // إظهار رسالة خطأ لو فشلت العملية
        if (!mounted) return;
        await showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('تنبيه'),
            content: Text(errorMessage ?? 'حدث خطأ أثناء إرسال الطلب. يرجى المحاولة مرة أخرى.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('موافق', style: TextStyle(color: Colors.red)),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSending = false);
        debugPrint('Error in submit: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // بناء واجهة الصفحة
    return Directionality(
      textDirection: TextDirection.rtl, // اتجاه عربي
      child: widget.isModal
          ? _buildModalContent(context) // لو كانت نافذة منبثقة
          : Scaffold(
              backgroundColor: Colors.white,
              body: Column(
                children: [
                  // شريط العنوان العلوي
                  CompanyPageHeader(
                    companyName: widget.company.name,
                    onBack: () => Navigator.pop(context),
                  ),
                  // المحتوى القابل للتمرير
                  Expanded(child: _buildScrollableContent(context)),
                  // زر الانضمام في الأسفل
                  _buildFooter(context),
                ],
              ),
            ),
    );
  }

  // بناء محتوى النافذة المنبثقة
  Widget _buildModalContent(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 12),
        // خط السحب في أعلى النافذة
        Center(
          child: Container(
            width: 50,
            height: 5,
            decoration: BoxDecoration(
              color: Colors.grey[300],
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Text(
            widget.company.name,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
            ),
          ),
        ),
        const Divider(height: 1),
        Expanded(child: _buildScrollableContent(context)),
        _buildFooter(context),
      ],
    );
  }

  // بناء المحتوى التفصيلي للشركة (تغطية، دفع، بنك، ملاحظات، إيصال)
  Widget _buildScrollableContent(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ويدجت مناطق التغطية
          CompanyCoverageSection(company: widget.company),
          const SizedBox(height: 16),

          // ويدجت طريقة الدفع
          const CompanyPaymentMethodCard(),
          const SizedBox(height: 24),

          // ويدجت تفاصيل الحساب البنكي
          CompanyTransferDetails(
            bankName: widget.company.bankName ?? 'البنك الأهلي السعودي',
            accountNumber:
                widget.company.accountNumber ?? 'يرجى التواصل مع الشركة',
            beneficiaryName:
                widget.company.beneficiaryName ?? '${widget.company.name} للنقل',
            price: widget.company.price,
          ),
          const SizedBox(height: 24),

          // حقل كتابة ملاحظات اختيارية
          const Text(
            'ملاحظات (اختياري)',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: _noteController,
            hint: 'مثلاً: تم التحويل من حساب الراجحي...',
            maxLines: 2,
          ),
          const SizedBox(height: 24),

          // ويدجت رفع الإيصال
          CompanyReceiptUploader(
            receiptImage: _receiptImage,
            onTap: _pickReceiptImage,
          ),

          // ويدجت الموافقة على الشروط
          CompanyTermsCheckbox(
            agreed: _agreedToTerms,
            onChanged: (v) => setState(() => _agreedToTerms = v),
            termsAndConditions: widget.company.termsAndConditions,
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  // بناء زر "انضم" في أسفل الصفحة
  Widget _buildFooter(BuildContext context) {
    return CompanyFooterButton(
      agreedToTerms: _agreedToTerms,
      isSending: _isSending,
      price: widget.company.price,
      isRenewal: widget.isRenewal,
      onJoin: _submitJoinRequest,
    );
  }
}