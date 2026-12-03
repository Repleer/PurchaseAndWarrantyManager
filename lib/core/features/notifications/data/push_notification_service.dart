import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../../../app.dart';
import '../../../routes/app_routes.dart';

/// Реєстрація FCM-токена, foreground-повідомлення та глибокий перехід
/// до деталів покупки за полем notification.data['purchaseId'].
class PushNotificationService {
  PushNotificationService(this._firestore);

  final FirebaseFirestore _firestore;
  final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();
  StreamSubscription<String>? _tokenSubscription;
  StreamSubscription<User?>? _authSubscription;
  StreamSubscription<RemoteMessage>? _foregroundSubscription;

  static const AndroidNotificationChannel _channel =
      AndroidNotificationChannel(
        'warranty_expiry',
        'Термін гарантії',
        description: 'Нагадування про завершення гарантійного терміну',
        importance: Importance.high,
      );

  Future<void> initialize() async {
    try {
      final bool isMobile =
          !kIsWeb &&
          {
            TargetPlatform.android,
            TargetPlatform.iOS,
          }.contains(defaultTargetPlatform);
      if (isMobile) {
        await FirebaseMessaging.instance.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        );
        await FirebaseMessaging.instance
            .setForegroundNotificationPresentationOptions(
              alert: true,
              badge: true,
              sound: true,
            );
      }
      await _local.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(),
          macOS: DarwinInitializationSettings(),
        ),
        onDidReceiveNotificationResponse: _onLocalNotification,
      );

      await _local
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.createNotificationChannel(_channel);
    } catch (error) {
      debugPrint(
        'Push-ініціалізація недоступна на поточній платформі: $error',
      );
    }

    _foregroundSubscription =
        FirebaseMessaging.onMessage.listen(_showForeground);
    FirebaseMessaging.onMessageOpenedApp.listen(_openPurchase);
    unawaited(_openInitialMessage());

    _authSubscription = FirebaseAuth.instance.authStateChanges().listen(
      (user) => unawaited(_bindUser(user)),
    );
  }

  Future<void> _bindUser(User? user) async {
    await _tokenSubscription?.cancel();
    _tokenSubscription = null;
    if (user == null) return;
    final bool isMobile =
        !kIsWeb &&
        {
          TargetPlatform.android,
          TargetPlatform.iOS,
        }.contains(defaultTargetPlatform);
    if (!isMobile) return;
    try {
      final String? token = await FirebaseMessaging.instance.getToken();
      if (token != null) await _saveToken(user.uid, token);
      _tokenSubscription = FirebaseMessaging.instance.onTokenRefresh.listen(
        (token) => unawaited(_saveToken(user.uid, token)),
      );
    } catch (error) {
      debugPrint('Не вдалося зареєструвати FCM-токен пристрою: $error');
    }
  }

  Future<void> _saveToken(String uid, String token) async {
    await _firestore
        .collection('users')
        .doc(uid)
        .collection('devices')
        .doc(token.hashCode.toString())
        .set({
          'token': token,
          'platform': defaultTargetPlatform.name,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
  }

  Future<void> _showForeground(RemoteMessage message) async {
    final RemoteNotification? notification = message.notification;
    await _local.show(
      id: notification.hashCode,
      title: notification?.title ?? 'Нагадування про гарантію',
      body: notification?.body ?? 'Перевірте термін дії гарантії.',
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: const DarwinNotificationDetails(),
        macOS: const DarwinNotificationDetails(),
      ),
      payload: message.data['purchaseId'],
    );
  }

  Future<void> _openInitialMessage() async {
    final RemoteMessage? message =
        await FirebaseMessaging.instance.getInitialMessage();
    if (message != null) _openPurchase(message);
  }

  void _onLocalNotification(NotificationResponse response) {
    final String? purchaseId = response.payload;
    if (purchaseId != null) _openPurchaseId(purchaseId);
  }

  void _openPurchase(RemoteMessage message) {
    final String? purchaseId = message.data['purchaseId'];
    if (purchaseId != null) _openPurchaseId(purchaseId);
  }

  void _openPurchaseId(String purchaseId) {
    final NavigatorState? navigator =
        WarrantyManagerApp.navigatorKey.currentState;
    navigator?.pushNamed(
      AppRoutes.purchaseDetails,
      arguments: {'purchaseId': purchaseId, 'openedFromNotification': true},
    );
  }

  Future<void> dispose() async {
    await _tokenSubscription?.cancel();
    await _authSubscription?.cancel();
    await _foregroundSubscription?.cancel();
  }
}
