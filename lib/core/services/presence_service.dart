import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

class PresenceService {
  static Future<void> setOnline() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    await FirebaseFirestore.instance.collection('users').doc(user.uid).update({
      'online': true,
      'lastSeen': Timestamp.now(),
    });
  }

  static Future<void> setOffline() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    await FirebaseFirestore.instance.collection('users').doc(user.uid).update({
      'online': false,
      'lastSeen': Timestamp.now(),
    });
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
