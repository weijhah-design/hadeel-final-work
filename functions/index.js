/**
 * Cloud Functions for Weijhah (ETA Intelligence) - v3
 * --------------------------------------------------
 *
 * الهدف من هذا الملف:
 * هذا الملف هو المركز الرئيسي في المشروع لكل ما يتعلق بـ:
 *
 * 1) تحديث بعض الإحصائيات التاريخية للراكب بناءً على trip events
 * 2) إنشاء إشعارات السائق المجدولة المرتبطة بوقت الرحلة
 * 3) إنشاء إشعارات الراكب الرسمية عند تغيّر rideStatus
 * 4) إنشاء إشعار رسمي للراكب عند بدء الرحلة فعليًا
 * 5) إنشاء إشعار رسمي للطرف الآخر عند وصول رسالة شات جديدة
 */

const admin = require("firebase-admin");
admin.initializeApp();

const db = admin.firestore();

const {
  onDocumentCreated,
  onDocumentWritten,
} = require("firebase-functions/v2/firestore");

const { onSchedule } = require("firebase-functions/v2/scheduler");

/* ======================================================================
   Helper: updateRunningAverage
======================================================================== */
function updateRunningAverage(oldAvg, oldCount, newValue) {
  const safeOldAvg = Number(oldAvg || 0);
  const safeOldCount = Number(oldCount || 0);
  const safeNewValue = Number(newValue || 0);

  const newCount = safeOldCount + 1;
  const newAvg = Math.round(
    (safeOldAvg * safeOldCount + safeNewValue) / newCount
  );

  return { newAvg, newCount };
}

/* ======================================================================
   Helper: requiresActionForType
======================================================================== */
function requiresActionForType(type) {
  return type === "dropoffCompleted" || type === "chatMessage";
}

/* ======================================================================
   Helper: safeGetUserFcmToken
======================================================================== */
async function safeGetUserFcmToken(userId) {
  try {
    const userSnap = await db.collection("users").doc(userId).get();

    if (!userSnap.exists) return null;

    return userSnap.data()?.fcmToken || null;
  } catch (_) {
    return null;
  }
}

/* ======================================================================
   Helper: safeGetPassengerFcmToken
======================================================================== */
async function safeGetPassengerFcmToken(passengerId) {
  return safeGetUserFcmToken(passengerId);
}

/* ======================================================================
   Helper: safeGetDriverNameFromTripOrBooking
======================================================================== */
async function safeGetDriverNameFromTripOrBooking({ tripId, bookingAfter }) {
  try {
    let driverId = bookingAfter?.driverId || "";

    if (!driverId && tripId) {
      const tripSnap = await db.collection("trips").doc(tripId).get();

      if (tripSnap.exists) {
        driverId = tripSnap.data()?.driverId || "";
      }
    }

    if (!driverId) return "السائق";

    const driverUserSnap = await db.collection("users").doc(driverId).get();
    if (driverUserSnap.exists) {
      return (
        driverUserSnap.data()?.fullName ||
        driverUserSnap.data()?.name ||
        "السائق"
      );
    }

    const driverSnap = await db.collection("drivers").doc(driverId).get();
    if (driverSnap.exists) {
      return driverSnap.data()?.fullName || driverSnap.data()?.name || "السائق";
    }

    return "السائق";
  } catch (_) {
    return "السائق";
  }
}

/* ======================================================================
   Helper: safeGetDriverIdAndCompanyFromTrip
======================================================================== */
async function safeGetDriverIdAndCompanyFromTrip({ tripId, bookingAfter }) {
  try {
    let driverId = bookingAfter?.driverId || "";
    let companyId = bookingAfter?.companyId || "";

    if ((!driverId || !companyId) && tripId) {
      const tripSnap = await db.collection("trips").doc(tripId).get();
      if (tripSnap.exists) {
        const tripData = tripSnap.data() || {};
        if (!driverId) driverId = tripData.driverId || "";
        if (!companyId) companyId = tripData.companyId || "";
      }
    }

    return { driverId, companyId };
  } catch (_) {
    return { driverId: "", companyId: "" };
  }
}

/* ======================================================================
   Helper: safeGetEtaTextForPassenger
======================================================================== */
async function safeGetEtaTextForPassenger({
  tripId,
  passengerId,
  bookingAfter,
}) {
  const directEta = bookingAfter?.etaText || bookingAfter?.liveEtaText || "";

  if (directEta && String(directEta).trim().length > 0) {
    return String(directEta).trim();
  }

  try {
    const tripSnap = await db.collection("trips").doc(tripId).get();
    if (!tripSnap.exists) return "قريبًا";

    const tripData = tripSnap.data() || {};
    const livePassengerEtas = tripData.livePassengerEtas || {};
    const etaModel = livePassengerEtas[passengerId] || {};

    const etaText =
      etaModel.displayText || etaModel.etaText || etaModel.label || "";

    if (etaText && String(etaText).trim().length > 0) {
      return String(etaText).trim();
    }

    const etaSeconds = Number(etaModel.etaSeconds || 0);

    if (etaSeconds > 0) {
      const etaMinutes = Math.max(1, Math.ceil(etaSeconds / 60));
      return `حوالي ${etaMinutes} دقيقة`;
    }

    return "قريبًا";
  } catch (_) {
    return "قريبًا";
  }
}

/* ======================================================================
   Helper: safeGetUserDisplayName
======================================================================== */
async function safeGetUserDisplayName({ userId, senderRole }) {
  try {
    const normalizedRole = String(senderRole || "").toUpperCase();

    if (normalizedRole === "DRIVER") {
      const userSnap = await db.collection("users").doc(userId).get();
      if (userSnap.exists) {
        const name = userSnap.data()?.fullName || userSnap.data()?.name || "";
        if (String(name).trim().length > 0) return String(name).trim();
      }

      const driverSnap = await db.collection("drivers").doc(userId).get();
      if (driverSnap.exists) {
        const name =
          driverSnap.data()?.fullName || driverSnap.data()?.name || "";
        if (String(name).trim().length > 0) return String(name).trim();
      }

      return "السائق";
    }

    const userSnap = await db.collection("users").doc(userId).get();
    if (userSnap.exists) {
      const name = userSnap.data()?.fullName || userSnap.data()?.name || "";
      if (String(name).trim().length > 0) return String(name).trim();
    }

    const passengerSnap = await db.collection("passengers").doc(userId).get();
    if (passengerSnap.exists) {
      const name =
        passengerSnap.data()?.fullName || passengerSnap.data()?.name || "";
      if (String(name).trim().length > 0) return String(name).trim();
    }

    return "الراكب";
  } catch (_) {
    return String(senderRole || "").toUpperCase() === "DRIVER"
      ? "السائق"
      : "الراكب";
  }
}

/* ======================================================================
   Helper: safeStringMapForFcm
======================================================================== */
function safeStringMapForFcm(data = {}) {
  const result = {};

  for (const [key, value] of Object.entries(data || {})) {
    if (value === undefined || value === null) continue;

    if (
      typeof value === "string" ||
      typeof value === "number" ||
      typeof value === "boolean"
    ) {
      result[key] = String(value);
      continue;
    }

    try {
      result[key] = JSON.stringify(value);
    } catch (_) {
      result[key] = String(value);
    }
  }

  return result;
}

/* ======================================================================
   Helper: saveNotification
======================================================================== */
async function saveNotification({
  userId,
  title,
  body,
  type,
  referenceId,
  data,
}) {
  const notifRef = await db.collection("notifications").add({
    userId,
    title,
    body,
    type,
    referenceId,
    data,
    isRead: false,
    readAt: null,
    requiresAction: requiresActionForType(type),
    createdAt: admin.firestore.FieldValue.serverTimestamp(),
    updatedAt: admin.firestore.FieldValue.serverTimestamp(),
  });

  return notifRef.id;
}

/* ======================================================================
   Helper: sendFcmIfPossible
======================================================================== */
async function sendFcmIfPossible({
  fcmToken,
  title,
  body,
  data,
  logLabel,
}) {
  if (!fcmToken) return;

  try {
    await admin.messaging().send({
      token: fcmToken,
      notification: { title, body },
      data: safeStringMapForFcm(data),
    });

    console.log(logLabel);
  } catch (e) {
    console.error(`${logLabel} (failed):`, e.message);
  }
}

/* ======================================================================
   Helper: createAndDispatchNotification
======================================================================== */
async function createAndDispatchNotification({
  userId,
  title,
  body,
  type,
  referenceId,
  data = {},
}) {
  if (!userId || String(userId).trim().length === 0) return null;

  const notificationId = await saveNotification({
    userId,
    title,
    body,
    type,
    referenceId,
    data,
  });

  const fcmToken = await safeGetUserFcmToken(userId);

  await sendFcmIfPossible({
    fcmToken,
    title,
    body,
    data: {
      type,
      referenceId: referenceId || "",
      notificationId,
      ...data,
    },
    logLabel: `FCM sent to ${userId}: ${type}`,
  });

  return notificationId;
}

/* ======================================================================
   Helper: sanitizeIdPart
======================================================================== */
function sanitizeIdPart(value) {
  return String(value || "")
    .trim()
    .replace(/\s+/g, "_")
    .replace(/[^\w\-]/g, "");
}

/* ======================================================================
   Helper: buildDriverReminderNotificationId
======================================================================== */
function buildDriverReminderNotificationId({
  driverId,
  tripId,
  type,
  scheduledAt,
}) {
  const safeDriverId = sanitizeIdPart(driverId);
  const safeTripId = sanitizeIdPart(tripId);
  const safeType = sanitizeIdPart(type);
  const safeScheduledAt = scheduledAt.toISOString().replace(/[:.]/g, "-");

  return `driverNotif_${safeDriverId}_${safeTripId}_${safeType}_${safeScheduledAt}`;
}

/* ======================================================================
   Helper: getConfirmedPassengerBookingsForTrip
======================================================================== */
async function getConfirmedPassengerBookingsForTrip(tripId) {
  const snap = await db
    .collection("bookings")
    .where("tripId", "==", tripId)
    .where("status", "==", "CONFIRMED")
    .get();

  return snap.docs
    .map((doc) => ({
      bookingId: doc.id,
      ...doc.data(),
    }))
    .filter((booking) => {
      const rideStatus = String(booking.rideStatus || "").trim().toUpperCase();

      return (
        rideStatus !== "CANCELLED" &&
        rideStatus !== "COMPLETED" &&
        rideStatus !== "NO_SHOW"
      );
    });
}

/* ======================================================================
   Helper: prepareDriverTripRemindersForTrip
======================================================================== */
async function prepareDriverTripRemindersForTrip({
  tripId,
  trip,
}) {
  if (!trip || !trip.startAt || !trip.driverId) return;
  if (trip.status === "COMPLETED") return;

  const startMs = trip.startAt.toDate().getTime();
  const nowMs = Date.now();

  // نخلي النافذة تغطي -15 إلى +10
  if (nowMs > startMs + 10 * 60 * 1000) return;

  const driverId = trip.driverId;
  const tripName = trip.tripName || "رحلتك";
  const fcmToken = await safeGetUserFcmToken(driverId);

  async function saveAndSendNotification(
    offsetMs,
    title,
    body,
    type,
    extraData = {}
  ) {
    const scheduledAt = new Date(startMs + offsetMs);
    const delayMs = scheduledAt.getTime() - Date.now();

    // تجاهل الإشعارات القديمة جدًا
    if (delayMs < -2 * 60 * 1000) return;

    const notificationId = buildDriverReminderNotificationId({
      driverId,
      tripId,
      type,
      scheduledAt,
    });

    const notifRef = db.collection("notifications").doc(notificationId);
    const existingSnap = await notifRef.get();
    const existingData = existingSnap.exists ? existingSnap.data() : null;

    // لا تعيد الإرسال إذا سبق
    if (existingData?.sentAt) {
      console.log(
        `Skip duplicate send: ${type} for trip ${tripId} at ${scheduledAt.toISOString()}`
      );
      return;
    }

    // لا ننشئ الإشعار إلا إذا دخل وقته أو بقي له دقيقة فقط
    if (delayMs > 60 * 1000) {
      return;
    }

    const notifData = {
      notificationId,
      userId: driverId,
      tripId,
      title,
      body,
      type,
      referenceId: tripId,
      data: {
        tripId,
        tripName,
        driverId,
        scheduledAt: scheduledAt.toISOString(),
        ...extraData,
      },
      isRead: false,
      readAt: null,
      requiresAction: requiresActionForType(type),
      scheduledAt: admin.firestore.Timestamp.fromDate(scheduledAt),
      sentAt: existingData?.sentAt || null,
      createdAt:
        existingData?.createdAt ||
        admin.firestore.FieldValue.serverTimestamp(),
      updatedAt: admin.firestore.FieldValue.serverTimestamp(),
    };

    // نحفظ فقط عند دخول الوقت
    await notifRef.set(notifData, { merge: true });

    // مهم جدًا:
    // حتى لو ما فيه fcmToken، نعتبر الإشعار "تم إيصاله" عبر Firestore
    // حتى لا يعاد إنشاؤه كل دقيقة
    if (!fcmToken) {
      await notifRef.update({
        sentAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      console.log(
        `Saved without push (no token): ${type} → ${driverId}`
      );
      return;
    }

    try {
      await admin.messaging().send({
        token: fcmToken,
        notification: { title, body },
        data: safeStringMapForFcm({
          tripId,
          type,
          notifId: notificationId,
        }),
      });

      await notifRef.update({
        sentAt: admin.firestore.FieldValue.serverTimestamp(),
        updatedAt: admin.firestore.FieldValue.serverTimestamp(),
      });

      console.log(`FCM sent: ${type} → ${driverId}`);
    } catch (e) {
      console.error(`FCM send failed for ${type}:`, e.message);
    }
  }

  // 0) عند تفعيل زر البدء قبل 15 دقيقة
  await saveAndSendNotification(
    -15 * 60 * 1000,
    "✅ الرحلة أصبحت مفعلة الآن",
    `يمكنك الآن بدء ${tripName} لأن وقت الرحلة اقترب`,
    "driverTripReminder",
    { minutesLeft: 15, startEnabled: true }
  );

  // 1) قبل 10 دقائق
  await saveAndSendNotification(
    -10 * 60 * 1000,
    "⏰ تبقى 10 دقائق يا كابتن!",
    `تبقى 10 دقائق على بدء ${tripName}، استعد للتحرك`,
    "driverTripReminder",
    { minutesLeft: 10 }
  );

  // 2) قبل 5 دقائق
  await saveAndSendNotification(
    -5 * 60 * 1000,
    "🚨 تبقى 5 دقائق فقط!",
    `الطلاب في انتظارك، تبقى 5 دقائق على ${tripName} — الأفضل تتحرك الآن`,
    "driverTripReminder",
    { minutesLeft: 5 }
  );

  // 3) عند وقت الرحلة
  await saveAndSendNotification(
    0,
    "🚀 تقدر تبدأ رحلتك الآن!",
    `حان وقت ${tripName} يا كابتن، تقدر تبدأ الآن`,
    "driverTripStartNow"
  );

  // 4) بعد 5 دقائق من التأخر
  await saveAndSendNotification(
    5 * 60 * 1000,
    "⚠️ الركاب في انتظارك!",
    `تأخرت عليهم يا كابتن! الركاب ينتظرون — ابدأ ${tripName} الآن`,
    "driverLateWarning"
  );

  console.log(`Driver reminders prepared safely for trip: ${tripId}`);
}

/* ======================================================================
   Trigger: onTripEventCreated
======================================================================== */
exports.onTripEventCreated = onDocumentCreated(
  "trips/{tripId}/events/{eventId}",
  async (event) => {
    const snap = event.data;
    if (!snap) return;

    const data = snap.data();

    const type = data.type;
    const stopId = data.stopId || null;
    const passengerId = data.passengerId || null;
    const ts = data.ts || null;

    if (!passengerId) {
      console.log("No passengerId. Skipping.", { type, stopId });
      return;
    }

    const passengerRef = db.collection("passengers").doc(passengerId);

    const passengerSnap = await passengerRef.get();
    const passengerData = passengerSnap.exists ? passengerSnap.data() : {};

    const tripsCount = Number(passengerData.tripsCount || 0);
    const noShowCount = Number(passengerData.noShowCount || 0);
    const cancelCount = Number(passengerData.cancelCount || 0);

    const update = {
      lastTripAt: admin.firestore.FieldValue.serverTimestamp(),
    };

    if (type === "NO_SHOW") {
      update.noShowCount = noShowCount + 1;
      update.tripsCount = tripsCount + 1;
      update.riskScore = Number(passengerData.riskScore || 0) + 1;

      await passengerRef.set(update, { merge: true });
      console.log("Updated passenger for NO_SHOW", { passengerId, stopId });
      return;
    }

    if (type === "CANCELLED") {
      update.cancelCount = cancelCount + 1;

      await passengerRef.set(update, { merge: true });
      console.log("Updated passenger for CANCELLED", { passengerId, stopId });
      return;
    }

    if (type === "BOARDED") {
      update.tripsCount = tripsCount + 1;

      const tripId = event.params.tripId;

      if (stopId) {
        const arrivedQuery = await db
          .collection("trips")
          .doc(tripId)
          .collection("events")
          .where("type", "==", "ARRIVED")
          .where("stopId", "==", stopId)
          .where("passengerId", "==", passengerId)
          .orderBy("ts", "desc")
          .limit(1)
          .get();

        if (!arrivedQuery.empty && ts && ts.toDate) {
          const arrivedEvent = arrivedQuery.docs[0].data();
          const arrivedTs = arrivedEvent.ts;

          if (arrivedTs && arrivedTs.toDate) {
            const delaySec = Math.max(
              0,
              Math.round(
                (ts.toDate().getTime() - arrivedTs.toDate().getTime()) / 1000
              )
            );

            const oldAvgDelay = Number(passengerData.avgBoardingDelaySec || 0);
            const oldDelayCount = Number(passengerData.delaySamplesCount || 0);

            const { newAvg, newCount } = updateRunningAverage(
              oldAvgDelay,
              oldDelayCount,
              delaySec
            );

            update.avgBoardingDelaySec = newAvg;
            update.delaySamplesCount = newCount;

            console.log("Computed delay", {
              passengerId,
              stopId,
              delaySec,
              newAvg,
            });
          }
        }
      }

      await passengerRef.set(update, { merge: true });
      console.log("Updated passenger for BOARDED", { passengerId, stopId });
      return;
    }

    console.log("Ignored type:", type);
  }
);

/* ======================================================================
   Trigger: scheduleDriverTripReminders
======================================================================== */
exports.scheduleDriverTripReminders = onDocumentWritten(
  "trips/{tripId}",
  async (event) => {
    const after = event.data?.after;
    if (!after || !after.exists) return;

    const trip = after.data();
    const tripId = event.params.tripId;

    await prepareDriverTripRemindersForTrip({
      tripId,
      trip,
    });
  }
);

/* ======================================================================
   Trigger: sweepUpcomingDriverTripReminders
======================================================================== */
exports.sweepUpcomingDriverTripReminders = onSchedule(
  {
    schedule: "every 1 minutes",
    timeZone: "Asia/Riyadh",
    region: "us-central1",
  },
  async () => {
    const now = Date.now();

    // غطينا حتى +15 دقائق للأمام لأن التفعيل يبدأ عند -15
    const windowStart = new Date(now - 15 * 60 * 1000);
    const windowEnd = new Date(now + 15 * 60 * 1000);

    const tripsSnap = await db
      .collection("trips")
      .where("startAt", ">=", windowStart)
      .where("startAt", "<=", windowEnd)
      .get();

    if (tripsSnap.empty) {
      console.log("No trips in reminder sweep window.");
      return;
    }

    for (const doc of tripsSnap.docs) {
      try {
        await prepareDriverTripRemindersForTrip({
          tripId: doc.id,
          trip: doc.data(),
        });
      } catch (e) {
        console.error(`Reminder sweep failed for trip ${doc.id}:`, e);
      }
    }
  }
);

/* ======================================================================
   Trigger: onPassengerRideStatusChanged
======================================================================== */
exports.onPassengerRideStatusChanged = onDocumentWritten(
  "bookings/{bookingId}",
  async (event) => {
    const before = event.data?.before?.data();
    const after = event.data?.after?.data();

    if (!after || !before) return;
    if (before.rideStatus === after.rideStatus) return;

    const bookingId = event.params.bookingId;

    const passengerId = after.userId || after.passengerId;
    const tripId = after.tripId;
    const rideStatus = after.rideStatus;

    if (!passengerId || !tripId) return;

    let title = "";
    let body = "";
    let type = "";
    let notificationData = { tripId, bookingId };

    if (rideStatus === "DRIVER_ON_THE_WAY") {
      if (after.isCurrentTarget !== true) {
        return;
      }

      const etaText = await safeGetEtaTextForPassenger({
        tripId,
        passengerId,
        bookingAfter: after,
      });

      title = "السائق في طريقه إليك 🚌";
      body = `الوقت المتوقع للوصول: ${etaText}`;
      type = "driverOnTheWay";
      notificationData = {
        tripId,
        bookingId,
        etaText,
      };
    } else if (rideStatus === "ARRIVED") {
      title = "السائق وصل! 📍";
      body = "السائق ينتظرك عند نقطة الالتقاط — أسرع";
      type = "driverArrived";
      notificationData = {
        tripId,
        bookingId,
      };
    } else if (rideStatus === "BOARDED") {
      title = "تم تسجيل صعودك ✅";
      body = "استمتع برحلتك — ستصل لوجهتك قريبًا";
      type = "boardingConfirmed";
      notificationData = {
        tripId,
        bookingId,
      };
    } else if (rideStatus === "COMPLETED") {
      const driverName = await safeGetDriverNameFromTripOrBooking({
        tripId,
        bookingAfter: after,
      });

      // جلب driverId و companyId لربط التقييم بالسائق والشركة الصحيحين
      const { driverId: resolvedDriverId, companyId: resolvedCompanyId } =
        await safeGetDriverIdAndCompanyFromTrip({ tripId, bookingAfter: after });

      title = "وصلت لوجهتك! 🏁";
      body = `قيّم رحلتك مع ${driverName}`;
      type = "dropoffCompleted";
      notificationData = {
        tripId,
        bookingId,
        driverName,
        driverId: resolvedDriverId,
        companyId: resolvedCompanyId,
      };
    } else if (rideStatus === "CANCELLED") {
      title = "تم إلغاء الحجز";
      body = "تم إلغاء رحلتك الحالية ولن تظهر ضمن الرحلات النشطة";
      type = "bookingCancelled";
      notificationData = {
        tripId,
        bookingId,
      };
    } else if (rideStatus === "NO_SHOW") {
      title = "تم تسجيل عدم الحضور";
      body = "تم تجاوز نقطة الالتقاط لعدم حضورك";
      type = "pickupSkippedNoShow";
      notificationData = {
        tripId,
        bookingId,
      };
    } else {
      return;
    }

    await createAndDispatchNotification({
      userId: passengerId,
      title,
      body,
      type,
      referenceId: bookingId,
      data: notificationData,
    });

    console.log(`Passenger notification saved: ${type} → ${passengerId}`);
  }
);

/* ======================================================================
   Trigger: onTripStartedForPassengers
======================================================================== */
exports.onTripStartedForPassengers = onDocumentWritten(
  "trips/{tripId}",
  async (event) => {
    const before = event.data?.before?.data();
    const after = event.data?.after?.data();

    if (!before || !after) return;

    const beforeStatus = String(before.status || "").trim().toUpperCase();
    const afterStatus = String(after.status || "").trim().toUpperCase();

    if (beforeStatus === afterStatus) return;
    if (afterStatus !== "ACTIVE") return;

    const tripId = event.params.tripId;
    const tripName = after.tripName || "رحلتك";

    const confirmedBookings = await getConfirmedPassengerBookingsForTrip(tripId);

    if (confirmedBookings.length === 0) {
      console.log(`No confirmed passengers to notify for tripStarted: ${tripId}`);
      return;
    }

    for (const booking of confirmedBookings) {
      const passengerId = booking.userId || booking.passengerId || "";
      const bookingId = booking.bookingId || "";

      if (!passengerId) continue;

      await createAndDispatchNotification({
        userId: passengerId,
        title: "بدأت الرحلة الآن 🚌",
        body: `انطلقت ${tripName} ويمكنك متابعة الرحلة مباشرة`,
        type: "tripStarted",
        referenceId: tripId,
        data: {
          tripId,
          bookingId,
          tripName,
        },
      });
    }

    console.log(
      `tripStarted notifications sent for trip ${tripId} to ${confirmedBookings.length} passengers`
    );
  }
);

/* ======================================================================
   Trigger: onChatMessageCreated
======================================================================== */
exports.onChatMessageCreated = onDocumentCreated(
  "trips/{tripId}/chats/{passengerId}/messages/{messageId}",
  async (event) => {
    const snap = event.data;
    if (!snap) return;

    const message = snap.data() || {};

    const tripId = event.params.tripId;
    const passengerIdFromPath = event.params.passengerId;

    const senderRole = String(message.senderRole || "").toUpperCase();
    const fromValue = String(message.from || "").toLowerCase();
    const senderId = String(message.senderId || "").trim();
    const messageText = String(message.text || "").trim();

    const isSystemMessage =
      senderRole === "SYSTEM" || fromValue === "system" || senderId === "system";

    if (isSystemMessage) return;
    if (!senderId) return;

    const isSenderDriver =
      senderRole === "DRIVER" || fromValue === "driver";

    let receiverId = "";
    let passengerId = String(message.passengerId || "").trim();
    let driverId = String(message.driverId || "").trim();

    if (!passengerId) {
      passengerId = passengerIdFromPath;
    }

    if (isSenderDriver) {
      receiverId = passengerId;
    } else {
      if (driverId) {
        receiverId = driverId;
      } else {
        try {
          const tripSnap = await db.collection("trips").doc(tripId).get();
          if (tripSnap.exists) {
            driverId = String(tripSnap.data()?.driverId || "").trim();
            receiverId = driverId;
          }
        } catch (_) {}
      }
    }

    if (!receiverId) return;
    if (!passengerId) return;

    const senderName = await safeGetUserDisplayName({
      userId: senderId,
      senderRole,
    });

    const targetId = senderId;

    await createAndDispatchNotification({
      userId: receiverId,
      title: `رسالة من ${senderName} 💬`,
      body:
        messageText.length > 80
          ? `${messageText.substring(0, 80)}...`
          : messageText || "لديك رسالة جديدة",
      type: "chatMessage",
      referenceId: tripId,
      data: {
        tripId,
        senderId,
        senderName,
        senderIsDriver: isSenderDriver,
        targetId,
        passengerId,
        openChat: true,
      },
    });

    console.log(
      `chatMessage notification saved: ${senderId} -> ${receiverId} on trip ${tripId}`
    );
  }
);