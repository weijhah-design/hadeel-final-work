/*
======================================================================
اسم الملف: notification_catalog.dart

المسار المقترح:
lib/presentation_layer/shared/helpers/notification_catalog.dart

الطبقة:
Presentation Layer / Shared / Helpers

الهدف من الملف:
تجميع "الوصف الثابت" لأنواع الإشعارات في مكان واحد فقط.

ما المقصود بـ "الوصف الثابت"؟
──────────────────────────────
المقصود الأشياء التي لا تتعلق بتنفيذ المنطق نفسه،
بل تتعلق بالهوية البصرية والوظيفية الأساسية لنوع الإشعار، مثل:

1) هل هذا النوع يحتاج Action من المستخدم أم لا؟
2) ما الأيقونة المناسبة له؟
3) ما لون الأيقونة؟
4) ما لون الخلفية المشتق داخل الجرس؟
5) ما النص القصير الذي يظهر على زر الـ action؟
6) كيف يظهر هذا النوع داخل الرحلة الحية؟
   - SnackBar
   - Dialog
   - أو لا شيء افتراضيًا
7) ما ألوان إشعار الرحلة الحية لهذا النوع؟
8) ما أولوية هذا الإشعار داخل الرحلة الحية؟

لماذا هذا الملف مهم؟
──────────────────────────────
قبل وجود هذا الملف، هذه المعلومات كانت غالبًا موزعة في أكثر من مكان:
- في NotificationsPage:
  - icon
  - color
  - action label
- وفي ملفات أخرى:
  - تحديد هل هذا النوع Action Type أو لا
  - تحديد شكل الإشعار داخل الرحلة الحية
  - تحديد كيف يظهر الإشعار وأحيانًا أيهما أهم

هذا يسبب عدة مشاكل:
1) تكرار نفس المعرفة في أكثر من ملف
2) احتمال نسيان تحديث مكان عند تعديل نوع إشعار
3) احتمال عدم التطابق بين العرض والسلوك
4) تضخم صفحات السائق والراكب بمنطق لا يخصها
5) صعوبة ترتيب الإشعارات إذا وصل أكثر من إشعار في وقت متقارب

الحل الاحترافي:
──────────────────────────────
نجعل لدينا "مرجع موحد" لأنواع الإشعارات.
أي ملف يحتاج معلومات عن نوع إشعار معين،
يسأل هذا الكاتالوج فقط.

ما الذي لا يفعله هذا الملف؟
──────────────────────────────
- لا يقرأ من Firestore
- لا يرسل إشعارات
- لا يفتح الشات
- لا يفتح نافذة التقييم
- لا يعلّم الإشعار كمقروء
- لا يرسم الصفحة مباشرة
- لا يقرر من هو المستلم
- لا يحدد متى يُرسل الإشعار

بل فقط:
يعطيك وصفًا جاهزًا وثابتًا لنوع الإشعار.

كيف يُستخدم؟
──────────────────────────────
مثال داخل NotificationsPage:

  final item = NotificationCatalog.resolve(typeStr);

  item.icon
  item.iconColor
  item.bgColor
  item.requiresAction
  item.actionLabel

ومثال آخر داخل طبقة إشعارات الرحلة الحية:

  final item = NotificationCatalog.resolve(typeStr);

  item.livePresentation
  item.liveBackgroundColor
  item.liveTextColor
  item.liveIconColor
  item.livePriority

وبهذا يصبح عندنا:
- مصدر واحد للحقيقة
- تنظيم أعلى
- سهولة صيانة وتوسعة
- توافق بصري بين الجرس والرحلة الحية
======================================================================
*/

import 'package:flutter/material.dart';
import 'package:flutter_weijhah_app/presentation_layer/shared/theme/app_theme.dart';

/*
========================================================================
NotificationLivePresentation
========================================================================

هذا enum يحدد "طريقة العرض الافتراضية" لهذا النوع داخل الرحلة الحية.

لماذا أضفناه؟
──────────────────────────────
لأننا نريد أن يكون شكل الإشعار الحي وقراره البصري
مركزيًا داخل NotificationCatalog بدل توزيعه داخل الصفحات.

ما الفائدة؟
──────────────────────────────
بدل أن تكون TrackingPage أو DriverTripLivePage مليئة بشرط مثل:
- إذا كان النوع driverArrived → Dialog
- إذا كان النوع chatMessage → SnackBar
- إذا كان النوع dropoffCompleted → لا تعرضه هنا

نجعل القرار الثابت هنا، ثم أي طبقة عرض لاحقة
تقرأه وتطبقه.

الأنواع الحالية:
──────────────────────────────
- snack  : يظهر كإشعار سفلي/عائم داخل الرحلة الحية
- dialog : يظهر كنافذة تنبيه أو AlertDialog
- none   : لا يوجد عرض افتراضي مباشر داخل الرحلة الحية

متى نستخدم none؟
──────────────────────────────
عندما يكون النوع:
- يعتمد على Action Resolver
- أو لا نريد عرضه حيًا افتراضيًا
- أو نريد فقط ظهوره في الجرس / push
========================================================================
*/
enum NotificationLivePresentation {
  snack,
  dialog,
  none,
}

/*
========================================================================
NotificationCatalogItem
========================================================================

هذا الكلاس يمثل "الوصف" الخاص بنوع إشعار واحد.

مثال:
──────────────────────────────
نوع chatMessage يحتاج:
- icon معينة
- color معين
- requiresAction = true
- actionLabel = "فتح الشات"
- livePresentation = snack
- livePriority = منخفضة نسبيًا

نوع driverArrived يحتاج:
- icon مختلفة
- لون مختلف
- requiresAction = false
- livePresentation = dialog
- livePriority = عالية جدًا

إذًا هذا الكلاس هو مجرد container منظم
للوصف الثابت لكل نوع.
*/
class NotificationCatalogItem {
  /*
  ======================================================================
  type
  ======================================================================

  اسم النوع نفسه كما هو مخزن في Firestore.

  أمثلة:
  - chatMessage
  - dropoffCompleted
  - driverOnTheWay
  - tripStarted
  */
  final String type;

  /*
  ======================================================================
  requiresAction
  ======================================================================

  هل هذا النوع يحتاج من المستخدم أن ينفذ إجراء مباشر؟

  أمثلة:
  - chatMessage      → نعم
  - dropoffCompleted → نعم
  - driverOnTheWay   → لا

  لماذا هذه القيمة مهمة؟
  لأن:
  - NotificationActionResolver يعتمد عليها
  - NotificationsPage تعتمد عليها
  - وبعض الإشعارات لا نريد تعليمها كمقروءة تلقائيًا
    لأنها تنتظر من المستخدم Action فعلي
  */
  final bool requiresAction;

  /*
  ======================================================================
  icon
  ======================================================================

  الأيقونة التي نعرضها بجانب الإشعار في القائمة
  أو نستخدمها لاحقًا داخل الرحلة الحية إذا احتجنا.
  */
  final IconData icon;

  /*
  ======================================================================
  iconColor
  ======================================================================

  اللون الأساسي للأيقونة داخل الجرس / NotificationsPage.
  */
  final Color iconColor;

  /*
  ======================================================================
  actionLabel
  ======================================================================

  النص الصغير الذي يظهر داخل الـ badge/cta في نهاية السطر
  إذا كان النوع يحتاج action.

  أمثلة:
  - "فتح الشات"
  - "قيّم الآن"

  وقد يكون null إذا كان النوع لا يحتاج زر action.
  */
  final String? actionLabel;

  /*
  ======================================================================
  livePresentation
  ======================================================================

  كيف يظهر هذا النوع افتراضيًا داخل الرحلة الحية؟

  القيم الممكنة:
  - snack
  - dialog
  - none

  هذه القيمة لا تعني أن الملف نفسه سيعرض الإشعار،
  بل تعني أن أي طبقة عرض حي لاحقة يجب أن تتبع هذا القرار
  ما لم يوجد override مقصود.
  */
  final NotificationLivePresentation livePresentation;

  /*
  ======================================================================
  liveBackgroundColor
  ======================================================================

  لون خلفية إشعار الرحلة الحية.

  الفكرة المعتمدة هنا:
  نستخدم لونًا غامقًا موحدًا ومتناسقًا مع النظام،
  حتى تبقى إشعارات الرحلة الحية أنيقة وثابتة بصريًا،
  بدل أن يصبح لكل نوع خلفية مختلفة تمامًا.

  هذا يساعد على:
  - الحفاظ على هوية المشروع
  - تقليل الفوضى البصرية
  - جعل الاختلاف الأساسي في لون الأيقونة فقط
  */
  final Color liveBackgroundColor;

  /*
  ======================================================================
  liveTextColor
  ======================================================================

  لون النص داخل إشعار الرحلة الحية.

  غالبًا أبيض للحفاظ على التباين الجيد مع الخلفية الغامقة.
  */
  final Color liveTextColor;

  /*
  ======================================================================
  liveIconColor
  ======================================================================

  لون الأيقونة داخل إشعار الرحلة الحية.

  هذا هو العنصر الذي يميز نوع الإشعار بصريًا
  دون كسر هوية التصميم العامة.

  أمثلة:
  - أخضر = بداية / نجاح
  - أزرق = معلومات / شات
  - أصفر = وصول / تنبيه متوسط
  - أحمر = تحذير / إلغاء / مشكلة
  */
  final Color liveIconColor;

  /*
  ======================================================================
  liveUseUnifiedStyle
  ======================================================================

  هل هذا النوع يستخدم ستايل الرحلة الحية الموحد؟

  لماذا أضفناه؟
  لأننا نريد مساحة مرنة مستقبلًا:
  - أغلب الأنواع تستخدم نفس الستايل الموحد
  - لكن لو احتجنا نوعًا خاصًا جدًا لاحقًا
    يمكننا تعطيل هذا الخيار لذلك النوع فقط

  في المرحلة الحالية:
  أغلب الأنواع = true
  */
  final bool liveUseUnifiedStyle;

  /*
  ======================================================================
  livePriority
  ======================================================================

  أولوية هذا الإشعار داخل الرحلة الحية.

  لماذا أضفناها؟
  لأننا نريد لاحقًا أن نتمكن من اتخاذ قرارات مثل:
  - إذا وصل إشعاران معًا، أيهما يظهر أولًا؟
  - هل نسمح لإشعار منخفض الأهمية أن يقطع Dialog مهم؟
  - هل إشعار chatMessage يجب أن يمر فوق bookingCancelled؟
    الجواب غالبًا: لا

  إذًا هذه القيمة تمثل "أهمية" الإشعار في سياق Live Trip.

  قاعدة مقترحة:
  - 10 = مهم جدًا / حاسم
  - 8  = مهم عالي
  - 5  = متوسط
  - 3  = خفيف / معلوماتي
  - 0  = افتراضي أو غير مهم نسبيًا

  ملاحظة:
  هذه القيمة لا تنفذ شيئًا بنفسها هنا،
  لكنها تُستخدم لاحقًا من طبقة العرض أو الـ bindings.
  */
  final int livePriority;

  const NotificationCatalogItem({
    required this.type,
    required this.requiresAction,
    required this.icon,
    required this.iconColor,
    this.actionLabel,
    this.livePresentation = NotificationLivePresentation.snack,
    this.liveBackgroundColor = const Color(0xFF0F172A),
    this.liveTextColor = Colors.white,
    this.liveUseUnifiedStyle = true,
    this.livePriority = 0,
    Color? liveIconColor,
  }) : liveIconColor = liveIconColor ?? iconColor;

  /*
  ======================================================================
  bgColor
  ======================================================================

  لون الخلفية الدائري خلف الأيقونة داخل الجرس/القائمة.

  لماذا لم نخزنه مباشرة؟
  لأننا نستطيع اشتقاقه من iconColor مع شفافية بسيطة.
  وهذا يقلل التكرار ويحافظ على التناسق البصري.
  */
  Color get bgColor => iconColor.withValues(alpha: 0.1);
}

/*
========================================================================
NotificationCatalog
========================================================================

هذا هو المرجع المركزي لأنواع الإشعارات.

فكرته:
- لدينا خريطة ثابتة _items
- المفتاح فيها هو اسم النوع
- والقيمة هي NotificationCatalogItem

وبالتالي أي ملف يحتاج وصف نوع معيّن،
يستخدم:
  NotificationCatalog.resolve(type)

أو:
  NotificationCatalog.isActionType(type)
*/
class NotificationCatalog {
  NotificationCatalog._();

  /*
  ======================================================================
  _items
  ======================================================================

  هذه الخريطة هي "القاموس المركزي" لأنواع الإشعارات.

  كل Entry فيها يصف نوعًا واحدًا.

  ملاحظة مهمة:
  ترتيب العناصر هنا ليس له تأثير تشغيلي مباشر،
  لكنه مفيد جدًا للقراءة والصيانة.
  لذلك حاولنا ترتيبها بشكل منطقي قدر الإمكان.
  */
  static const Map<String, NotificationCatalogItem> _items = {
    /*
    ====================================================================
    tripStarted
    ====================================================================

    إشعار للراكب يفيد بأن الرحلة بدأت فعليًا.

    لماذا هذا النوع مهم؟
    لأننا اتفقنا أن الراكب يجب أن يعرف:
    - داخل الرحلة الحية
    - وفي الجرس
    - وخارج التطبيق

    هذا النوع:
    - لا يحتاج action
    - يظهر داخل الرحلة الحية كـ SnackBar
    - لونه في الرحلة الحية أخضر لأنه يدل على بداية/نجاح
    - أولوية متوسطة مائلة للأعلى لأنه مهم لكنه ليس حرجًا مثل
      الإلغاء أو الوصول
    */
    'tripStarted': NotificationCatalogItem(
      type: 'tripStarted',
      requiresAction: false,
      icon: Icons.directions_bus_rounded,
      iconColor: Color(0xFF16A34A),
      livePresentation: NotificationLivePresentation.snack,
      liveIconColor: Color(0xFF16A34A),
      livePriority: 5,
    ),

    /*
    ====================================================================
    driverOnTheWay
    ====================================================================

    إشعار للراكب يفيد بأن السائق في طريقه إليه.

    هذا النوع:
    - لا يحتاج action
    - مجرد تنبيه معلوماتي/تشغيلي
    - يظهر داخل الرحلة الحية كـ SnackBar
    - الأولوية متوسطة لأنه مهم للراكب، لكنه ليس حاسمًا مثل الوصول
    */
    'driverOnTheWay': NotificationCatalogItem(
      type: 'driverOnTheWay',
      requiresAction: false,
      icon: Icons.directions_bus_rounded,
      iconColor: AppColors.btnStart,
      livePresentation: NotificationLivePresentation.snack,
      liveIconColor: AppColors.btnStart,
      livePriority: 4,
    ),

    /*
    ====================================================================
    boardingConfirmed
    ====================================================================

    إشعار يؤكد صعود الراكب.

    لماذا أولوية هذا النوع ليست الأعلى؟
    لأنه تأكيد بعد حدوث الإجراء بالفعل،
    وليس تنبيهًا يحتاج استجابة عاجلة.
    */
    'boardingConfirmed': NotificationCatalogItem(
      type: 'boardingConfirmed',
      requiresAction: false,
      icon: Icons.directions_bus_rounded,
      iconColor: Color(0xFF16A34A),
      livePresentation: NotificationLivePresentation.snack,
      liveIconColor: Color(0xFF16A34A),
      livePriority: 4,
    ),

    /*
    ====================================================================
    driverArrived
    ====================================================================

    إشعار يفيد أن السائق وصل إلى نقطة الالتقاط.

    هذا النوع:
    - لا يحتاج action بالمعنى البرمجي
    - لكنه مهم جدًا تشغيليًا
    - اخترنا له Dialog افتراضيًا داخل الرحلة الحية
      لأنه يحتاج انتباهًا مباشرًا
    - أولوية قصوى تقريبًا
    */
    'driverArrived': NotificationCatalogItem(
      type: 'driverArrived',
      requiresAction: false,
      icon: Icons.location_on_rounded,
      iconColor: Color(0xFFF59E0B),
      livePresentation: NotificationLivePresentation.dialog,
      liveIconColor: Color(0xFFF59E0B),
      livePriority: 10,
    ),

    /*
    ====================================================================
    dropoffCompleted
    ====================================================================

    إشعار مهم جدًا للراكب:
    يعني أن الرحلة بالنسبة له اكتملت
    ويجب أن يظهر له خيار التقييم.

    لذلك:
    - requiresAction = true
    - actionLabel = "قيّم الآن"

    داخل الرحلة الحية لا نعرض له Dialog افتراضي هنا،
    لأن التعامل الأساسي معه يكون عبر Action Resolver.

    أولوية هذا النوع عالية من حيث القيمة،
    لكن بما أن livePresentation = none
    فهو عمليًا لن يظهر مباشرة إلا إذا قررنا خلاف ذلك لاحقًا.
    */
    'dropoffCompleted': NotificationCatalogItem(
      type: 'dropoffCompleted',
      requiresAction: true,
      icon: Icons.flag_rounded,
      iconColor: Color(0xFF16A34A),
      actionLabel: 'قيّم الآن',
      livePresentation: NotificationLivePresentation.none,
      liveIconColor: Color(0xFF16A34A),
      livePriority: 10,
    ),

    /*
    ====================================================================
    replanningDone
    ====================================================================

    إشعار غالبًا للسائق:
    يعني أنه تم تحديث أو إعادة تخطيط المسار.

    هذا النوع:
    - لا يحتاج action
    - يظهر داخل الرحلة الحية فقط غالبًا
    - يستخدم لونًا أحمر مائلًا للتحذير/التغيير التشغيلي

    أولوية هذا النوع فوق المتوسطة،
    لأنه مهم لتفسير تغيّر الخريطة،
    لكنه ليس أعلى من إلغاء الحجز أو الوصول.
    */
    'replanningDone': NotificationCatalogItem(
      type: 'replanningDone',
      requiresAction: false,
      icon: Icons.route_rounded,
      iconColor: Color(0xFFEF4444),
      livePresentation: NotificationLivePresentation.snack,
      liveIconColor: Color(0xFFEF4444),
      livePriority: 6,
    ),

    /*
    ====================================================================
    chatMessage
    ====================================================================

    إشعار رسالة جديدة.

    هذا النوع يحتاج action لأن المطلوب من المستخدم غالبًا
    أن يفتح المحادثة.

    لذلك:
    - requiresAction = true
    - actionLabel = "فتح الشات"

    داخل الرحلة الحية:
    - يظهر كسناك خفيف
    - أولوية منخفضة/متوسطة
      لأنه مهم، لكن لا ينبغي أن يقطع إشعارًا حاسمًا مثل الوصول
    */
    'chatMessage': NotificationCatalogItem(
      type: 'chatMessage',
      requiresAction: true,
      icon: Icons.chat_bubble_rounded,
      iconColor: Color(0xFF3B82F6),
      actionLabel: 'فتح الشات',
      livePresentation: NotificationLivePresentation.snack,
      liveIconColor: Color(0xFF3B82F6),
      livePriority: 3,
    ),

    /*
    ====================================================================
    bookingCancelled
    ====================================================================

    إشعار يفيد أن الحجز أُلغي.

    اخترنا له Dialog افتراضي داخل الرحلة الحية
    لأنه حدث نهائي وحساس للمستخدم.

    أولوية هذا النوع عالية جدًا لأنه قد يغير مسار التجربة بالكامل.
    */
    'bookingCancelled': NotificationCatalogItem(
      type: 'bookingCancelled',
      requiresAction: false,
      icon: Icons.cancel_rounded,
      iconColor: Color(0xFFDC2626),
      livePresentation: NotificationLivePresentation.dialog,
      liveIconColor: Color(0xFFDC2626),
      livePriority: 10,
    ),

    /*
    ====================================================================
    pickupSkippedNoShow
    ====================================================================

    إشعار يفيد أن الراكب اعتُبر No Show / تم تجاوز نقطة الالتقاط.

    هذا النوع أيضًا:
    - حاسم
    - ويؤثر على الرحلة مباشرة
    - لذلك أعطيناه Dialog + أولوية عالية
    */
    'pickupSkippedNoShow': NotificationCatalogItem(
      type: 'pickupSkippedNoShow',
      requiresAction: false,
      icon: Icons.person_off_rounded,
      iconColor: Color(0xFFDC2626),
      livePresentation: NotificationLivePresentation.dialog,
      liveIconColor: Color(0xFFDC2626),
      livePriority: 9,
    ),

    /*
    ====================================================================
    driverTripReminder
    ====================================================================

    تذكير قبل الرحلة للسائق.

    هذا النوع:
    - لا يحتاج action
    - يظهر كسناك
    - أولوية خفيفة إلى متوسطة
      لأنه مهم لكنه ليس عاجلًا جدًا
    */
    'driverTripReminder': NotificationCatalogItem(
      type: 'driverTripReminder',
      requiresAction: false,
      icon: Icons.alarm_rounded,
      iconColor: AppColors.btnStart,
      livePresentation: NotificationLivePresentation.snack,
      liveIconColor: AppColors.btnStart,
      livePriority: 3,
    ),

    /*
    ====================================================================
    driverTripStartNow
    ====================================================================

    تنبيه بأن وقت بدء الرحلة قد حان للسائق.

    هذا النوع أهم من reminder العادي،
    لذلك أولوية أعلى قليلًا.
    */
    'driverTripStartNow': NotificationCatalogItem(
      type: 'driverTripStartNow',
      requiresAction: false,
      icon: Icons.play_circle_rounded,
      iconColor: AppColors.btnStart,
      livePresentation: NotificationLivePresentation.snack,
      liveIconColor: AppColors.btnStart,
      livePriority: 5,
    ),

    /*
    ====================================================================
    driverLateWarning
    ====================================================================

    تحذير للسائق بأنه متأخر.

    هذا النوع:
    - لا يحتاج action برمجي
    - لكنه تحذير تشغيلي مهم
    - لذلك أعطيناه أولوية عالية
    */
    'driverLateWarning': NotificationCatalogItem(
      type: 'driverLateWarning',
      requiresAction: false,
      icon: Icons.warning_rounded,
      iconColor: Color(0xFFDC2626),
      livePresentation: NotificationLivePresentation.snack,
      liveIconColor: Color(0xFFDC2626),
      livePriority: 8,
    ),
  };

  /*
  ======================================================================
  resolve
  ======================================================================

  الهدف:
  جلب الوصف المناسب لنوع الإشعار.

  المدخل:
  - type = اسم النوع كما هو مخزن في Firestore

  المخرج:
  - NotificationCatalogItem جاهز

  لماذا يوجد fallback؟
  لأن النظام قد يستقبل نوعًا:
  - جديدًا لم نضفه بعد
  - أو مكتوبًا بشكل غير متوقع
  - أو من نسخة قديمة

  في هذه الحالة لا نريد أن ينهار UI،
  بل نعرض نوعًا افتراضيًا آمنًا.

  ملاحظة:
  fallback نفسه يستخدم:
  - snack
  - ألوان افتراضية
  - أولوية صفرية
  حتى يبقى التعامل معه آمنًا ومحايدًا.
  */
  static NotificationCatalogItem resolve(String type) {
    return _items[type] ??
        const NotificationCatalogItem(
          type: 'unknown',
          requiresAction: false,
          icon: Icons.notifications_active_rounded,
          iconColor: AppColors.btnStart,
          livePresentation: NotificationLivePresentation.snack,
          livePriority: 0,
        );
  }

  /*
  ======================================================================
  isActionType
  ======================================================================

  الهدف:
  اختصار شائع لمعرفة هل النوع يتطلب action أم لا.

  بدل أن يكتب كل ملف:
    NotificationCatalog.resolve(type).requiresAction

  يمكنه ببساطة أن يكتب:
    NotificationCatalog.isActionType(type)

  هذه الدالة لا تقرر شيئًا جديدًا،
  بل فقط تعيد القيمة الموجودة أصلًا داخل catalog.
  */
  static bool isActionType(String type) => resolve(type).requiresAction;
}