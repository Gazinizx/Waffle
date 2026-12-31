import 'dart:io';
import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'backend.dart';

@pragma('vm:entry-point')
Future<void> wafflecimFirebaseBackgroundHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp();
  } catch (error) {
    debugPrint('Wafflecim Firebase background setup: $error');
  }
}

abstract final class NotificationService {
  static bool _available = false;
  static bool get isAvailable => _available;
  static Stream<RemoteMessage> get foregroundMessages =>
      FirebaseMessaging.onMessage;
  static Stream<RemoteMessage> get openedMessages =>
      FirebaseMessaging.onMessageOpenedApp;
  static Future<RemoteMessage?> getInitialMessage() =>
      FirebaseMessaging.instance.getInitialMessage();

  static Future<void> initialize() async {
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(wafflecimFirebaseBackgroundHandler);
      _available = true;
      unawaited(registerCurrentDevice());
      FirebaseMessaging.instance.onTokenRefresh.listen((token) {
        _storeToken(token);
      });
    } catch (error) {
      _available = false;
      debugPrint('Wafflecim push notifications are not configured: $error');
    }
  }

  // The deployed FCM HTTP v1 sender addresses registration tokens, not FIDs.
  static Future<void> registerCurrentDevice() async {
    final user = Backend.client.auth.currentUser;
    if (!_available || user == null) return;
    try {
      final messaging = FirebaseMessaging.instance;
      final permission = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (permission.authorizationStatus == AuthorizationStatus.denied) return;
      final token = await messaging.getToken();
      if (token != null &&
          token.isNotEmpty &&
          Backend.client.auth.currentUser?.id == user.id) {
        await _storeToken(token);
      }
    } catch (_) {
      debugPrint('Bildirim kaydı tamamlanamadı.');
    }
  }

  static Future<void> _storeToken(String token) async {
    final user = Backend.client.auth.currentUser;
    if (user == null) return;
    final platform = Platform.isIOS
        ? 'ios'
        : Platform.isAndroid
        ? 'android'
        : null;
    if (platform == null) return;
    try {
      await Backend.client.from('device_tokens').upsert({
        'user_id': user.id,
        'token': token,
        'platform': platform,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'user_id,token');
    } catch (error) {
      debugPrint('Wafflecim token could not be saved: $error');
    }
  }

  static Future<void> unregisterCurrentDevice() async {
    if (!_available) return;
    final user = Backend.client.auth.currentUser;
    if (user == null) return;
    try {
      final token = await FirebaseMessaging.instance.getToken().timeout(
        const Duration(seconds: 4),
      );
      if (token == null || token.isEmpty) return;
      await Backend.client
          .from('device_tokens')
          .delete()
          .eq('user_id', user.id)
          .eq('token', token)
          .timeout(const Duration(seconds: 4));
    } catch (_) {
      debugPrint('Cihaz kaydı kaldırılamadı.');
    } finally {
      try {
        await FirebaseMessaging.instance.deleteToken().timeout(
          const Duration(seconds: 4),
        );
      } catch (_) {
        debugPrint('Cihaz bildirim anahtarı yenilenemedi.');
      }
    }
  }
}
