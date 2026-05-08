// استيراد مكتبات فلاتر والملفات والثيم
import 'dart:io';
import 'package:flutter/material.dart';
import '../../../../shared/theme/app_theme.dart';

// ويدجت تسمح لليوزر برفع صورة إيصال التحويل البنكي
class CompanyReceiptUploader extends StatelessWidget {
  const CompanyReceiptUploader({
    super.key,
    required this.receiptImage,
    required this.onTap,
  });

  // ملف صورة الإيصال المختارة (لو وجدت)
  final File? receiptImage;
  // دالة تُنفذ عند الضغط على المربع لفتح الاستوديو
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'رفع الإيصال', // عنوان القسم
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: AppColors.textDark,
          ),
        ),
        const SizedBox(height: 14),
        // الضغط على المربع يفتح اختيار الصور
        GestureDetector(
          onTap: onTap,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 24),
            decoration: BoxDecoration(
              // تغيير اللون لو فيه صورة مختارة
              color: receiptImage != null
                  ? const Color(0xFFF1F8E9)
                  : AppColors.fieldBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: receiptImage != null
                    ? AppColors.green
                    : AppColors.textHint.withValues(alpha: 0.4),
                style: BorderStyle.solid,
                width: receiptImage != null ? 1.5 : 1,
              ),
            ),
            child: Column(
              children: [
                // لو فيه صورة، أعرضها مصغرة
                if (receiptImage != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(
                      receiptImage!,
                      width: 100,
                      height: 100,
                      fit: BoxFit.cover,
                    ),
                  )
                else
                  // لو مافيه صورة، أعرض أيقونة رفع
                  Icon(
                    Icons.cloud_upload_rounded,
                    size: 38,
                    color: AppColors.textGrey.withValues(alpha: 0.6),
                  ),
                const SizedBox(height: 8),
                // نص توضيحي للحالة
                Text(
                  receiptImage != null
                      ? 'تم اختيار صورة الإيصال'
                      : 'اضغط لرفع صورة الإيصال',
                  style: TextStyle(
                    fontSize: 13,
                    color: receiptImage != null
                        ? AppColors.green
                        : AppColors.textGrey,
                    fontWeight: receiptImage != null
                        ? FontWeight.bold
                        : FontWeight.normal,
                  ),
                ),
                // خيار التغيير يظهر فقط لو فيه صورة فعلاً
                if (receiptImage != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      'اضغط للتغيير',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textGrey.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
