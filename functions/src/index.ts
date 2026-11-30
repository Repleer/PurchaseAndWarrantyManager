import { initializeApp } from "firebase-admin/app";
import { getFirestore, Timestamp } from "firebase-admin/firestore";
import { getMessaging } from "firebase-admin/messaging";
import { onSchedule } from "firebase-functions/v2/scheduler";

initializeApp();

const db = getFirestore();
const messaging = getMessaging();

function calendarDate(value: Date): Date {
  return new Date(Date.UTC(value.getUTCFullYear(), value.getUTCMonth(), value.getUTCDate()));
}

function daysLeft(purchaseDate: Date, warrantyMonths: number): number {
  const monthIndex = purchaseDate.getUTCMonth() + warrantyMonths;
  const year = purchaseDate.getUTCFullYear() + Math.floor(monthIndex / 12);
  const month = monthIndex % 12;
  const day = purchaseDate.getUTCDate();
  const end = new Date(Date.UTC(year, month + 1, 0));
  const lastDay = end.getUTCDate();
  const until = new Date(Date.UTC(year, month, Math.min(day, lastDay)));
  return Math.round((until.getTime() - calendarDate(new Date()).getTime()) / 86_400_000);
}

export const checkWarrantyExpiry = onSchedule(
  {
    schedule: "every 24 hours",
    timeZone: "Europe/Kyiv",
  },
  async () => {
    const users = await db.collection("users").listDocuments();

    for (const userRef of users) {
      const devicesSnap = await userRef.collection("devices").get();
      if (devicesSnap.empty) continue;
      const tokens = devicesSnap.docs
        .map((doc) => doc.data().token as string | undefined)
        .filter((token): token is string => Boolean(token));
      if (tokens.length === 0) continue;

      const purchases = await userRef.collection("purchases").get();
      for (const purchaseDoc of purchases.docs) {
        const purchase = purchaseDoc.data();
        const purchaseDate = (purchase.purchaseDate as Timestamp)?.toDate();
        const warrantyMonths = Number(purchase.warrantyMonths ?? 0);
        if (!purchaseDate || warrantyMonths <= 0) continue;

        const remaining = daysLeft(purchaseDate, warrantyMonths);
        if (![30, 7, 1].includes(remaining)) continue;

        const thresholdId = `${purchaseDoc.id}_${remaining}`;
        const notificationRef = userRef.collection("notifications").doc(thresholdId);
        if ((await notificationRef.get()).exists) continue;

        const title = "Нагадування про гарантію";
        const body = `${purchase.productName}: гарантія завершується через ${remaining} дн.`;
        const result = await messaging.sendEachForMulticast({
          tokens,
          notification: { title, body },
          data: { purchaseId: purchaseDoc.id, remainingDays: String(remaining) },
        });

        await notificationRef.set({
          purchaseId: purchaseDoc.id,
          sentAt: Timestamp.now(),
          text: body,
          read: false,
          thresholdDays: remaining,
        });

        for (let index = 0; index < result.responses.length; index++) {
          const response = result.responses[index];
          if (
            response.error?.code === "messaging/registration-token-not-registered"
          ) {
            await devicesSnap.docs[index].ref.delete();
          }
        }
      }
    }
  },
);
