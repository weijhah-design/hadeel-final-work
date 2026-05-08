/*
======================================================================
اسم الملف: live_trip_chat_page.dart

المسار:
lib/presentation_layer/shared/pages/live_trip_chat_page.dart

الطبقة:
Presentation Layer / Shared / Pages

الهدف:
صفحة دردشة موحدة تعمل لكلٍّ من السائق والراكب.
الفرق الوحيد بين الطرفين هو ChatRole الذي يحدد:
  - هل هذا المستخدم مرسِل أم مستقبِل
  - هل الإرسال مقيّد بـ stream أم مفتوح دائماً
  - من أي collection نجلب بيانات الطرف الآخر

مسار Firestore للرسائل (نفسه للطرفين):
  trips/{tripId}/chats/{passengerId}/messages/{messageId}

هيكل الرسالة:
  - text       : String
  - from       : 'driver' | 'passenger' | 'system'
  - senderRole : 'DRIVER'  | 'PASSENGER' | 'SYSTEM'
  - senderId   : userId
  - sentAt     : Timestamp

الاستخدام من جانب الراكب:
  LiveTripChatPage(
    tripId        : trip.tripId,
    currentUserId : widget.userId,          // passengerId
    targetId      : trip.driverId,
    role          : ChatRole.passenger,
    canChatStream : ctrl.isDriverHeadingToUserStream,
    initialCanChat: ctrl.isDriverHeadingToUser,
    targetPhone   : ctrl.driverPhone,
  )

الاستخدام من جانب السائق:
  LiveTripChatPage(
    tripId        : controller.tripId,
    currentUserId : driverId,
    targetId      : passengerId,
    role          : ChatRole.driver,
    // canChatStream و initialCanChat غير مطلوبين — السائق يرسل دائماً
  )

[التعديل في هذه النسخة]
──────────────────────────────
تم حذف إنشاء إشعار chatMessage من Flutter نفسه.

لماذا؟
──────────────────────────────
لأننا اعتمدنا التصميم الجديد في المشروع:
- Flutter يحفظ الرسالة فقط داخل messages
- Cloud Functions تراقب الرسالة الجديدة
- ثم تنشئ الإشعار الرسمي chatMessage
- وتحفظه في notifications
- وترسل Push Notification إذا لزم

الفائدة:
──────────────────────────────
1) مصدر الإشعار أصبح رسميًا وموحدًا
2) لم يعد الإشعار يعتمد على نجاح التطبيق المحلي
3) بقيت صفحة الشات مسؤولة فقط عن:
   - عرض الرسائل
   - حفظ الرسالة
   - التحكم في الإرسال
   - رسائل النظام
4) أصبح الفصل المعماري أنظف:
   - الرسائل ← Flutter
   - الإشعارات ← Cloud Functions

مهم:
──────────────────────────────
هذا التعديل لا يغير:
- مسار الرسائل
- تصميم الصفحة
- منطق canChat
- unread logic في الصفحات الأخرى
- طريقة عرض المحادثة

بل فقط ينقل مسؤولية الإشعار إلى المصدر الرسمي الجديد.
======================================================================
*/

import 'dart:async';
import 'dart:ui';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:flutter_weijhah_app/presentation_layer/shared/theme/app_theme.dart';

// ======================================================================
// ChatRole — يحدد هوية المستخدم الحالي داخل المحادثة
// ======================================================================
enum ChatRole { passenger, driver }

// ======================================================================
// LiveTripChatPage
// ======================================================================
class LiveTripChatPage extends StatefulWidget {
  /// معرف الرحلة
  final String tripId;

  /// معرف المستخدم الحالي (passengerId أو driverId)
  final String currentUserId;

  /// معرف الطرف الآخر (driverId أو passengerId)
  final String targetId;

  /// هوية المستخدم الحالي
  final ChatRole role;

  /// Stream تحكّم الإرسال — مطلوب فقط عند الراكب
  /// عند السائق يكون null = الإرسال مفتوح دائماً
  final Stream<bool>? canChatStream;

  /// الحالة الأولية للإرسال لحظة فتح الصفحة (broadcast stream لا يرسل آخر قيمة)
  /// مطلوب فقط عند الراكب
  final bool initialCanChat;

  /// رقم هاتف الطرف الآخر لزر الاتصال
  final String? targetPhone;

  const LiveTripChatPage({
    super.key,
    required this.tripId,
    required this.currentUserId,
    required this.targetId,
    required this.role,
    this.canChatStream,
    this.initialCanChat = true, // السائق: true دائماً
    this.targetPhone,
  });

  @override
  State<LiveTripChatPage> createState() => _LiveTripChatPageState();
}

// ======================================================================
// ألوان خاصة بالصفحة
// ======================================================================
const Color _navy = Color(0xFF0F172A);
const Color _blue = Color(0xFF2563EB);
const Color _blueBg = Color(0xFFEFF6FF);
const Color _bg = Color(0xFFF8FAFC);
const Color _white = Color(0xFFFFFFFF);
const Color _border = Color(0xFFE2E8F0);
const Color _sub = Color(0xFF94A3B8);
const Color _green = Color(0xFF16A34A);
const Color _red = Color(0xFFDC2626);

class _LiveTripChatPageState extends State<LiveTripChatPage> {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // ── Controllers ──────────────────────────────────────────────────────
  final TextEditingController _inputCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  // ── حالات الصفحة ────────────────────────────────────────────────────

  /// اسم الطرف الآخر (السائق أو الراكب)
  String _targetName = '';

  /// رابط صورة الطرف الآخر (الراكب فقط — السائق لا يرسل صورة)
  String _targetImageUrl = '';

  /// هل الطرف الآخر متصل؟
  bool _targetOnline = false;

  /// هل جارٍ إرسال رسالة؟
  bool _isSending = false;

  /// هل تحميل بيانات الطرف الآخر جارٍ؟
  bool _isLoadingProfile = true;

  /// هل الإرسال مسموح؟
  /// السائق: true دائماً | الراكب: يتحكم فيه canChatStream
  late bool _canSend;

  /// آخر حالة canChat — لمنع إرسال رسالة نظام مكررة
  bool? _lastChatStatus;

  // ── Subscriptions ────────────────────────────────────────────────────
  StreamSubscription<bool>? _canChatSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _onlineSub;

  // ── Helpers ──────────────────────────────────────────────────────────

  /// هل هذا المستخدم هو السائق؟
  bool get _isDriver => widget.role == ChatRole.driver;

  /// الـ senderRole للكتابة في Firestore
  String get _senderRole => _isDriver ? 'DRIVER' : 'PASSENGER';

  /// الـ from للكتابة في Firestore (توافق مع الكود القديم)
  String get _fromValue => _isDriver ? 'driver' : 'passenger';

  /// اسم collection الخاص بالطرف الآخر
  ///
  /// السائق → يقرأ بيانات الراكب من users
  /// الراكب → يقرأ بيانات السائق من drivers
  String get _targetCollection => _isDriver ? 'users' : 'drivers';

  /// هل هذه الرسالة من المستخدم الحالي؟
  bool _isMyMessage(Map<String, dynamic> data) {
    final role = (data['senderRole'] as String? ?? '').toUpperCase();
    final from = (data['from'] as String? ?? '').toLowerCase();
    if (_isDriver) {
      return role == 'DRIVER' || from == 'driver';
    }
    return role == 'PASSENGER' || from == 'passenger';
  }

  // ── مسار Firestore للرسائل ──────────────────────────────────────────
  // نفسه للطرفين: trips/{tripId}/chats/{passengerId}/messages
  // passengerId = widget.targetId عند السائق / widget.currentUserId عند الراكب
  CollectionReference<Map<String, dynamic>> get _messagesRef {
    final passengerId = _isDriver ? widget.targetId : widget.currentUserId;
    return _db
        .collection('trips')
        .doc(widget.tripId)
        .collection('chats')
        .doc(passengerId)
        .collection('messages');
  }

  // ── مسار isOnline ───────────────────────────────────────────────────
  // السائق → يقرأ حالة الراكب من passengers/{targetId}
  // الراكب → يقرأ حالة السائق من drivers/{targetId}
  DocumentReference<Map<String, dynamic>> get _onlineDocRef {
    if (_isDriver) {
      return _db.collection('passengers').doc(widget.targetId);
    }
    return _db.collection('drivers').doc(widget.targetId);
  }

  @override
  void initState() {
    super.initState();

    // تهيئة canSend
    _canSend = _isDriver ? true : widget.initialCanChat;
    _lastChatStatus = _isDriver ? null : widget.initialCanChat;

    _loadTargetProfile();
    _listenTargetOnline();

    // الراكب فقط: الاستماع لتغييرات canChatStream
    if (!_isDriver && widget.canChatStream != null) {
      _canChatSub = widget.canChatStream!.listen(_onCanChatChanged);
    }
  }

  @override
  void dispose() {
    _canChatSub?.cancel();
    _onlineSub?.cancel();
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  // ======================================================================
  // الدالة: _onCanChatChanged
  // يُستدعى فقط عند الراكب عند تغيير حالة isDriverHeadingToUser
  // ======================================================================
  void _onCanChatChanged(bool value) {
    if (!mounted) return;

    // تجاهل إذا لم تتغير القيمة
    if (_lastChatStatus == value) return;
    _lastChatStatus = value;

    if (value) {
      // السائق بدأ يتجه للراكب → رسالة نظام
      _sendSystemMessage(
        '🚌 السائق في طريقه إليك الآن، يمكنك التواصل معه مباشرة',
      );
    } else {
      // السائق وصل أو انتقل لراكب آخر
      _sendSystemMessage('✅ وصل السائق إلى نقطة التوقف');
    }

    setState(() => _canSend = value);
  }

  // ======================================================================
  // الدالة: _loadTargetProfile
  // جلب اسم وصورة الطرف الآخر مرة واحدة عند فتح الصفحة
  // ======================================================================
  Future<void> _loadTargetProfile() async {
    try {
      final doc = await _db
          .collection(_targetCollection)
          .doc(widget.targetId)
          .get();

      if (!mounted || !doc.exists) return;

      final data = doc.data() ?? {};
      final name =
          data['fullName'] as String? ?? data['name'] as String? ?? '';
      final imageUrl = data['profileImageUrl'] as String? ?? '';

      setState(() {
        _targetName =
            name.trim().isNotEmpty ? name.trim() : widget.targetId;
        _targetImageUrl = imageUrl;
        _isLoadingProfile = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _targetName = widget.targetId;
          _isLoadingProfile = false;
        });
      }
    }
  }

  // ======================================================================
  // الدالة: _listenTargetOnline
  // الاستماع الحي لحالة الاتصال
  // ======================================================================
  void _listenTargetOnline() {
    _onlineSub = _onlineDocRef.snapshots().listen((doc) {
      if (!mounted) return;
      final online = doc.data()?['isOnline'] as bool? ?? false;
      setState(() => _targetOnline = online);
    });
  }

  // ======================================================================
  // الدالة: _sendSystemMessage
  // يُستدعى فقط عند الراكب — رسائل النظام التلقائية
  // ======================================================================
  Future<void> _sendSystemMessage(String text) async {
    try {
      final ref = _messagesRef.doc();
      await ref.set({
        'messageId': ref.id,
        'tripId': widget.tripId,
        'passengerId': _isDriver ? widget.targetId : widget.currentUserId,
        'driverId': _isDriver ? widget.currentUserId : widget.targetId,
        'from': 'system',
        'senderRole': 'SYSTEM',
        'senderId': 'system',
        'text': text,
        'sentAt': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
      });
      _scrollToBottom();
    } catch (_) {
      // رسائل النظام صامتة
    }
  }

  // ======================================================================
  // الدالة: _sendMessage
  //
  // الهدف:
  // إرسال رسالة المستخدم الحالي إلى Firestore.
  //
  // ماذا تفعل هذه الدالة في التصميم الجديد؟
  // 1) تحفظ الرسالة فقط داخل messages
  // 2) لا تنشئ إشعار chatMessage بنفسها
  //
  // لماذا؟
  // لأن إشعار الشات أصبح مسؤولية Cloud Functions:
  // - عند إنشاء الرسالة الجديدة
  // - تقوم الـ function بإنشاء الإشعار الرسمي
  // - ثم تحفظه في notifications وترسل Push إذا لزم
  //
  // إذن:
  // Flutter = حفظ الرسالة
  // Cloud Functions = إنشاء الإشعار
  // ======================================================================
  Future<void> _sendMessage() async {
    final text = _inputCtrl.text.trim();
    if (text.isEmpty || _isSending || !_canSend) return;

    setState(() => _isSending = true);
    _inputCtrl.clear();

    try {
      final ref = _messagesRef.doc();

      await ref.set({
        'messageId': ref.id,
        'tripId': widget.tripId,
        'passengerId': _isDriver ? widget.targetId : widget.currentUserId,
        'driverId': _isDriver ? widget.currentUserId : widget.targetId,
        'from': _fromValue,
        'senderRole': _senderRole,
        'senderId': widget.currentUserId,
        'text': text,
        'sentAt': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
      });

      _scrollToBottom();
    } catch (_) {
      // إذا فشل حفظ الرسالة نفسها فقط هنا نعيد النص للمستخدم
      _inputCtrl.text = text;

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تعذر إرسال الرسالة، حاول مرة أخرى'),
          backgroundColor: _red,
        ),
      );
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  // ======================================================================
  // الدالة: _callTarget — الاتصال بالطرف الآخر
  // ======================================================================
  Future<void> _callTarget() async {
    final phone = widget.targetPhone?.trim() ?? '';
    if (phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('رقم الهاتف غير متوفر')),
      );
      return;
    }
    final uri = Uri(scheme: 'tel', path: phone);
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) return;
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOut,
      );
    });
  }

  String _formatTime(Timestamp? ts) {
    if (ts == null) return '';
    final dt = ts.toDate().toLocal();
    return '${dt.hour.toString().padLeft(2, '0')}:'
        '${dt.minute.toString().padLeft(2, '0')}';
  }

  String get _targetInitial =>
      _targetName.isNotEmpty ? _targetName[0].toUpperCase() : '؟';

  // ======================================================================
  // build
  // ======================================================================
  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _bg,
        appBar: _buildAppBar(),
        body: Column(
          children: [
            Expanded(child: _buildMessagesList()),
            _buildInputBar(),
          ],
        ),
      ),
    );
  }

  // ======================================================================
  // AppBar — تصميم الراكب (كحلي) مع بيانات الطرف الآخر
  // ======================================================================
  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: _navy,
      elevation: 0,
      leading: GestureDetector(
        onTap: () => Navigator.pop(context),
        child: Container(
          margin: const EdgeInsets.all(8),
          decoration: const BoxDecoration(
            color: Color(0x22FFFFFF),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: Colors.white,
            size: 16,
          ),
        ),
      ),
      title: Row(
        children: [
          _buildAvatar(),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _isLoadingProfile
                  ? Container(
                      width: 80,
                      height: 11,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    )
                  : Text(
                      _targetName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
              Row(
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: _targetOnline
                          ? const Color(0xFF86EFAC)
                          : Colors.white38,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _targetOnline ? 'متصل الآن' : 'غير متصل',
                    style: TextStyle(
                      color: _targetOnline
                          ? const Color(0xFF86EFAC)
                          : Colors.white54,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      actions: [
        if (widget.targetPhone?.isNotEmpty == true)
          GestureDetector(
            onTap: _callTarget,
            child: Container(
              width: 38,
              height: 38,
              margin: const EdgeInsets.only(left: 12),
              decoration: BoxDecoration(
                color: _green.withOpacity(0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.phone_rounded,
                color: Color(0xFF86EFAC),
                size: 18,
              ),
            ),
          ),
        const SizedBox(width: 8),
      ],
    );
  }

  // ======================================================================
  // الأفاتار — صورة حقيقية أو حرف احتياطي مع نقطة حالة الاتصال
  // ======================================================================
  Widget _buildAvatar() {
    return Stack(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: const BoxDecoration(
            color: Color(0x33FFFFFF),
            shape: BoxShape.circle,
          ),
          clipBehavior: Clip.antiAlias,
          child: _targetImageUrl.isNotEmpty
              ? Image.network(
                  _targetImageUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => _buildInitial(),
                )
              : _buildInitial(),
        ),
        Positioned(
          bottom: 0,
          left: 0,
          child: Container(
            width: 11,
            height: 11,
            decoration: BoxDecoration(
              color: _targetOnline ? _green : _sub,
              shape: BoxShape.circle,
              border: Border.all(color: _navy, width: 2),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInitial() {
    return Center(
      child: Text(
        _targetInitial,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w900,
          fontSize: 16,
        ),
      ),
    );
  }

  // ======================================================================
  // قائمة الرسائل الحية
  // ======================================================================
  Widget _buildMessagesList() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _messagesRef.orderBy('sentAt').snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: _navy),
          );
        }

        if (snapshot.hasError) {
          return Center(
            child: Text(
              'تعذر تحميل الرسائل',
              style: TextStyle(color: Colors.red.shade700, fontSize: 13),
            ),
          );
        }

        final docs = snapshot.data?.docs ?? [];

        if (docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: const BoxDecoration(
                    color: _blueBg,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.chat_bubble_outline_rounded,
                    color: _blue,
                    size: 28,
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'لا توجد رسائل بعد',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _navy,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _canSend
                      ? 'ابدأ المحادثة'
                      : 'يمكنك التحدث عندما يصبح السائق متجهاً إليك',
                  style: const TextStyle(fontSize: 13, color: _sub),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        }

        WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());

        return ListView.builder(
          controller: _scrollCtrl,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final data = docs[index].data();
            final senderRole =
                (data['senderRole'] as String? ?? '').toUpperCase();
            final from = (data['from'] as String? ?? '').toLowerCase();
            final text = data['text'] as String? ?? '';
            final time = _formatTime(data['sentAt'] as Timestamp?);

            if (senderRole == 'SYSTEM' || from == 'system') {
              return _buildSystemBubble(text);
            }

            return _buildBubble(
              text: text,
              time: time,
              isMe: _isMyMessage(data),
            );
          },
        );
      },
    );
  }

  // ======================================================================
  // فقاعة رسالة النظام — بانر وسطي رمادي
  // ======================================================================
  Widget _buildSystemBubble(String text) {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 10, horizontal: 24),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 12,
            color: Color(0xFF64748B),
            fontWeight: FontWeight.w600,
            height: 1.4,
          ),
        ),
      ),
    );
  }

  // ======================================================================
  // فقاعة رسالة عادية — تصميم الراكب (كحلي للمرسل، أبيض للمستقبل)
  // ======================================================================
  Widget _buildBubble({
    required String text,
    required String time,
    required bool isMe,
  }) {
    return Align(
      alignment: isMe ? Alignment.centerLeft : Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.72,
        ),
        child: Column(
          crossAxisAlignment:
              isMe ? CrossAxisAlignment.start : CrossAxisAlignment.end,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                color: isMe ? _navy : _white,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft:
                      isMe ? Radius.zero : const Radius.circular(16),
                  bottomRight:
                      isMe ? const Radius.circular(16) : Radius.zero,
                ),
                border: isMe ? null : Border.all(color: _border),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Text(
                text,
                style: TextStyle(
                  color: isMe ? Colors.white : _navy,
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                time,
                style: const TextStyle(fontSize: 10, color: _sub),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ======================================================================
  // شريط الإدخال
  // ======================================================================
  Widget _buildInputBar() {
    final bool locked = !_canSend;

    return Container(
      padding: EdgeInsets.fromLTRB(
        12,
        10,
        12,
        MediaQuery.of(context).padding.bottom + 12,
      ),
      decoration: const BoxDecoration(
        color: _white,
        border: Border(top: BorderSide(color: _border)),
      ),
      child: Row(
        children: [
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              decoration: BoxDecoration(
                color: locked ? const Color(0xFFF1F5F9) : _bg,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: locked ? _border : _blue.withOpacity(0.4),
                ),
              ),
              child: TextField(
                controller: _inputCtrl,
                enabled: !locked,
                maxLines: null,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _sendMessage(),
                style: const TextStyle(fontSize: 14, color: _navy),
                decoration: InputDecoration(
                  hintText: locked
                      ? 'بانتظار توجه السائق إليك...'
                      : 'اكتب رسالتك...',
                  hintStyle: TextStyle(
                    fontSize: 13,
                    color: locked ? _border : _sub,
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  border: InputBorder.none,
                  disabledBorder: InputBorder.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: locked || _isSending
                  ? const Color(0xFFCBD5E1)
                  : _navy,
              shape: BoxShape.circle,
              boxShadow: locked
                  ? []
                  : [
                      BoxShadow(
                        color: _navy.withOpacity(0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
            ),
            child: IconButton(
              padding: EdgeInsets.zero,
              onPressed: locked || _isSending ? null : _sendMessage,
              icon: _isSending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(
                      Icons.send_rounded,
                      color: Colors.white,
                      size: 18,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}