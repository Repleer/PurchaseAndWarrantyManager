"use strict";
Object.defineProperty(exports, "__esModule", { value: true });
exports.checkWarrantyExpiry = void 0;
const app_1 = require("firebase-admin/app");
const firestore_1 = require("firebase-admin/firestore");
const messaging_1 = require("firebase-admin/messaging");
const scheduler_1 = require("firebase-functions/v2/scheduler");
(0, app_1.initializeApp)();
const db = (0, firestore_1.getFirestore)();
const messaging = (0, messaging_1.getMessaging)();
function calendarDate(value) {
    return new Date(Date.UTC(value.getUTCFullYear(), value.getUTCMonth(), value.getUTCDate()));
}
function daysLeft(purchaseDate, warrantyMonths) {
    const monthIndex = purchaseDate.getUTCMonth() + warrantyMonths;
    const year = purchaseDate.getUTCFullYear() + Math.floor(monthIndex / 12);
    const month = monthIndex % 12;
    const day = purchaseDate.getUTCDate();
    const end = new Date(Date.UTC(year, month + 1, 0));
    const lastDay = end.getUTCDate();
    const until = new Date(Date.UTC(year, month, Math.min(day, lastDay)));
    return Math.round((until.getTime() - calendarDate(new Date()).getTime()) / 86_400_000);
}
exports.checkWarrantyExpiry = (0, scheduler_1.onSchedule)({
    schedule: "every 24 hours",
    timeZone: "Europe/Kyiv",
}, async () => {
    const users = await db.collection("users").listDocuments();
    for (const userRef of users) {
        const devicesSnap = await userRef.collection("devices").get();
        if (devicesSnap.empty)
            continue;
        const tokens = devicesSnap.docs
            .map((doc) => doc.data().token)
            .filter((token) => Boolean(token));
        if (tokens.length === 0)
            continue;
        const purchases = await userRef.collection("purchases").get();
        for (const purchaseDoc of purchases.docs) {
            const purchase = purchaseDoc.data();
            const purchaseDate = purchase.purchaseDate?.toDate();
            const warrantyMonths = Number(purchase.warrantyMonths ?? 0);
            if (!purchaseDate || warrantyMonths <= 0)
                continue;
            const remaining = daysLeft(purchaseDate, warrantyMonths);
            if (![30, 7, 1].includes(remaining))
                continue;
            const thresholdId = `${purchaseDoc.id}_${remaining}`;
            const notificationRef = userRef.collection("notifications").doc(thresholdId);
            if ((await notificationRef.get()).exists)
                continue;
            const title = "Нагадування про гарантію";
            const body = `${purchase.productName}: гарантія завершується через ${remaining} дн.`;
            const result = await messaging.sendEachForMulticast({
                tokens,
                notification: { title, body },
                data: { purchaseId: purchaseDoc.id, remainingDays: String(remaining) },
            });
            await notificationRef.set({
                purchaseId: purchaseDoc.id,
                sentAt: firestore_1.Timestamp.now(),
                text: body,
                read: false,
                thresholdDays: remaining,
            });
            for (let index = 0; index < result.responses.length; index++) {
                const response = result.responses[index];
                if (response.error?.code === "messaging/registration-token-not-registered") {
                    await devicesSnap.docs[index].ref.delete();
                }
            }
        }
    }
});
