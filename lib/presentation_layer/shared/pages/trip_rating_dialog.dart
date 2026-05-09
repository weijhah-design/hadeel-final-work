import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

// ======================================================================
// TripRatingDialog — نافذة تقييم الرحلة المشتركة
//
// المسار: lib/presentation_layer/shared/pages/trip_rating_dialog.dart
//
// تُستخدم من:
//   - tracking_page.dart      (تلقائياً عند الإنزال)
//   - notifications_page.dart (عند الضغط على إشعار dropoffCompleted)
// ======================================================================
class TripRatingDialog extends StatefulWidget {
  final String bookingId;
  final String tripId;
  final String driverId;
  final String userId;
  final String passengerId;
  final String companyId;
  final String driverName;
  final Future<void> Function() onDone;

  const TripRatingDialog({
    super.key,
    required this.bookingId,
    required this.tripId,
    required this.driverId,
    required this.userId,
    required this.passengerId,
    required this.companyId,
    required this.driverName,
    required this.onDone,
  });

  @override
  State<TripRatingDialog> createState() => _TripRatingDialogState();
}

class _TripRatingDialogState extends State<TripRatingDialog> {
  int  _selectedStars  = 0;
  bool _isSubmitting   = false;
  bool _showComplaint  = false;
  final _complaintCtrl = TextEditingController();

  @override
  void dispose() {
    _complaintCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_selectedStars == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('يرجى اختيار تقييم قبل الإرسال')),
      );
      return;
    }
    setState(() => _isSubmitting = true);
    try {
      final db  = FirebaseFirestore.instance;
      final now = FieldValue.serverTimestamp();

      await db.collection('ratings').add({
        'bookingId'  : widget.bookingId,
        'tripId'     : widget.tripId,
        'driverId'   : widget.driverId,
        'driverName' : widget.driverName,
        'passengerId': widget.passengerId,
        'userId'     : widget.passengerId, // alias لتوافق dashboard
        'companyId'  : widget.companyId,
        'score'      : _selectedStars,
        'rating'     : _selectedStars,    // alias لتوافق computeRatingStats
        'comment'    : '',
        'submittedAt': now,
        'createdAt'  : now,
        'updatedAt'  : now,
      });

      // تحديث متوسط تقييم السائق فقط إذا كان driverId صالحاً
      if (widget.driverId.isNotEmpty) {
        final driverDoc = await db.collection('drivers').doc(widget.driverId).get();
        if (driverDoc.exists) {
          final d        = driverDoc.data() ?? {};
          final oldAvg   = (d['ratingAverage'] as num?)?.toDouble() ?? 0.0;
          final oldCount = (d['ratingsCount']  as num?)?.toInt()    ?? 0;
          final newCount = oldCount + 1;
          final newAvg   = ((oldAvg * oldCount) + _selectedStars) / newCount;
          await db.collection('drivers').doc(widget.driverId).update({
            'ratingAverage': double.parse(newAvg.toStringAsFixed(2)),
            'ratingsCount' : newCount,
            'updatedAt'    : now,
          });
        }
      }

      final complaintText = _complaintCtrl.text.trim();
      if (complaintText.isNotEmpty) {
        // جلب الاسم الحقيقي للراكب لعرضه في صفحة شكاوى الشركة
        String senderName = widget.passengerId;
        try {
          final userDoc = await db.collection('users').doc(widget.passengerId).get();
          if (userDoc.exists) {
            final ud = userDoc.data() ?? {};
            final n = ((ud['fullName'] ?? ud['name'] ?? '') as String).trim();
            if (n.isNotEmpty) senderName = n;
          } else {
            final pDoc = await db.collection('passengers').doc(widget.passengerId).get();
            if (pDoc.exists) {
              final pd = pDoc.data() ?? {};
              final n = ((pd['fullName'] ?? pd['name'] ?? '') as String).trim();
              if (n.isNotEmpty) senderName = n;
            }
          }
        } catch (_) {}

        await db.collection('complaints').add({
          'bookingId'    : widget.bookingId,
          'tripId'       : widget.tripId,
          'driverId'     : widget.driverId,
          'driverName'   : widget.driverName,
          'passengerId'  : widget.passengerId,
          'userId'       : widget.passengerId,
          'senderId'     : widget.passengerId,
          'senderName'   : senderName,
          'senderRole'   : 'passenger',
          'companyId'    : widget.companyId,
          'complaintType': 'SERVICE',
          'description'  : complaintText,
          'status'       : 'OPEN',
          'submittedAt'  : now,
          'resolvedAt'   : null,
          'createdAt'    : now,
          'updatedAt'    : now,
        });
      }

      if (mounted) {
        Navigator.pop(context);
        await widget.onDone();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('فشل إرسال التقييم: $e'),
            backgroundColor: const Color(0xFFDC2626),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Dialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(28, 36, 28, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 80, height: 80,
                decoration: const BoxDecoration(
                  color: Color(0xFF0F172A), shape: BoxShape.circle,
                ),
                child: const Icon(Icons.flag_rounded, color: Colors.white, size: 38),
              ),
              const SizedBox(height: 20),
              const Text(
                'تم إنهاء الرحلة!',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A)),
              ),
              const SizedBox(height: 6),
              Text(
                'كيف كانت تجربتك مع ${widget.driverName}؟',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: Color(0xFF64748B), height: 1.5),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (i) {
                  final star = i + 1;
                  return GestureDetector(
                    onTap: () => setState(() => _selectedStars = star),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: Icon(
                        _selectedStars >= star
                            ? Icons.star_rounded
                            : Icons.star_outline_rounded,
                        size: 40,
                        color: _selectedStars >= star
                            ? const Color(0xFFF59E0B)
                            : const Color(0xFFCBD5E1),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 8),
              if (_selectedStars > 0)
                Text(
                  _ratingLabel(_selectedStars),
                  style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w600,
                    color: _selectedStars >= 4
                        ? const Color(0xFF16A34A)
                        : _selectedStars == 3
                            ? const Color(0xFFF59E0B)
                            : const Color(0xFFDC2626),
                  ),
                ),
              const SizedBox(height: 20),
              GestureDetector(
                onTap: () => setState(() => _showComplaint = !_showComplaint),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      _showComplaint
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.add_rounded,
                      size: 18, color: const Color(0xFF64748B),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _showComplaint ? 'إخفاء الشكوى' : 'إضافة شكوى (اختياري)',
                      style: const TextStyle(fontSize: 13, color: Color(0xFF64748B),
                          fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              if (_showComplaint) ...[
                const SizedBox(height: 12),
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: TextField(
                    controller: _complaintCtrl,
                    maxLines: 3, maxLength: 300,
                    textDirection: TextDirection.rtl,
                    decoration: const InputDecoration(
                      hintText: 'اكتب شكواك هنا...',
                      hintStyle: TextStyle(color: Color(0xFF94A3B8)),
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.all(14),
                      counterStyle: TextStyle(color: Color(0xFF94A3B8)),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity, height: 52,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submit,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F172A),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: _isSubmitting
                      ? const SizedBox(width: 22, height: 22,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5))
                      : const Text('إرسال التقييم',
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity, height: 44,
                child: TextButton(
                  onPressed: _isSubmitting ? null : () async {
                    Navigator.pop(context);
                    await widget.onDone();
                  },
                  style: TextButton.styleFrom(foregroundColor: const Color(0xFF94A3B8)),
                  child: const Text('تخطي',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _ratingLabel(int stars) {
    switch (stars) {
      case 1: return 'سيئ جداً';
      case 2: return 'سيئ';
      case 3: return 'مقبول';
      case 4: return 'جيد';
      case 5: return 'ممتاز! 🌟';
      default: return '';
    }
  }
}