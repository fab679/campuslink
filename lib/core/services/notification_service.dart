import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

/// Must be a top-level function — called when app is terminated/background.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  // Firebase is already initialized by the time this runs.
  // System tray notification is shown automatically by the OS.
}

class NotificationService {
  static final _messaging = FirebaseMessaging.instance;

  static Future<void> initialize(BuildContext context) async {
    // Capture messenger before any async gap to avoid BuildContext-across-async-gap warning.
    final messenger = ScaffoldMessenger.of(context);

    // Request permission (iOS + Android 13+)
    await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );

    // Save token and listen for refresh
    await _saveToken();
    _messaging.onTokenRefresh.listen(_persistToken);

    // Foreground: show a floating snackbar
    FirebaseMessaging.onMessage.listen((message) {
      _showSnackbar(messenger, message);
    });
  }

  static Future<void> _saveToken() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    final token = await _messaging.getToken();
    if (token != null) await _persistToken(token);
  }

  static Future<void> _persistToken(String token) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .update({'fcmToken': token});
  }

  static void _showSnackbar(ScaffoldMessengerState messenger, RemoteMessage message) {
    final n = message.notification;
    if (n == null) return;
    messenger.showSnackBar(
      SnackBar(
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (n.title != null)
              Text(n.title!,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            if (n.body != null) Text(n.body!),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4),
      ),
    );
  }
}
