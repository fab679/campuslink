import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

class PresenceService {
  static Timer? _heartbeatTimer;

  static Future<void> setOnline() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    await FirebaseFirestore.instance.collection('users').doc(user.uid).update({
      'online': true,
      'lastSeen': Timestamp.now(),
    });
    // Start a heartbeat to keep lastSeen fresh (every 60s).
    // This ensures stale "online" flags are detectable.
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 60), (_) async {
      final u = FirebaseAuth.instance.currentUser;
      if (u == null) return;
      await FirebaseFirestore.instance.collection('users').doc(u.uid).update({
        'lastSeen': Timestamp.now(),
      });
    });
  }

  static Future<void> setOffline() async {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    await FirebaseFirestore.instance.collection('users').doc(user.uid).update({
      'online': false,
      'lastSeen': Timestamp.now(),
    });
  }

  /// Returns true only if the user doc says online AND lastSeen is within
  /// the last 2 minutes (guards against stale flags from force-killed apps).
  static bool isUserOnline(Map<String, dynamic> data) {
    final flaggedOnline = data['online'] as bool? ?? false;
    if (!flaggedOnline) return false;
    final lastSeen = data['lastSeen'] as Timestamp?;
    if (lastSeen == null) return false;
    return DateTime.now().difference(lastSeen.toDate()).inMinutes < 2;
  }

  static String formatLastSeen(Timestamp? ts) {
    if (ts == null) return 'last seen recently';
    final diff = DateTime.now().difference(ts.toDate());
    if (diff.inSeconds < 60) return 'last seen just now';
    if (diff.inMinutes < 60) return 'last seen ${diff.inMinutes}m ago';
    if (diff.inHours < 24) return 'last seen ${diff.inHours}h ago';
    return 'last seen ${DateFormat('MMM d').format(ts.toDate())}';
  }
}
