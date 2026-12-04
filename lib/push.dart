import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firebase_options.dart';
import 'screens/matches.dart';
import 'screens/news.dart';

/// Push notifications through Firebase. Fans are subscribed to two topics,
/// "matches" (goals, results) and "news", and can switch each off in More → Notifications.
class Push {
  static bool ready = false;
  static final navigatorKey = GlobalKey<NavigatorState>();
  static final messengerKey = GlobalKey<ScaffoldMessengerState>();
  static const topics = ['matches', 'news'];

  static Future<void> init() async {
    try {
      await Firebase.initializeApp(options: firebaseOptions);
      ready = true;
    } catch (_) {
      return; // the app works without notifications
    }
    final fm = FirebaseMessaging.instance;
    try {
      await fm.requestPermission(alert: true, badge: true, sound: true);
      final p = await SharedPreferences.getInstance();
      for (final tp in topics) {
        if (p.getBool('push_$tp') ?? true) {
          await fm.subscribeToTopic(tp);
        }
      }
    } catch (_) {}

    // App open: show a small banner with a "View" button.
    FirebaseMessaging.onMessage.listen((msg) {
      final n = msg.notification;
      if (n == null) return;
      messengerKey.currentState?.showSnackBar(SnackBar(
        content: Text([n.title, n.body].where((x) => x != null && x.isNotEmpty).join('\n')),
        duration: const Duration(seconds: 6),
        action: SnackBarAction(label: 'View', onPressed: () => _open(msg.data)),
      ));
    });
    // Notification tapped while the app was in the background.
    FirebaseMessaging.onMessageOpenedApp.listen((msg) => _open(msg.data));
    // Notification tapped while the app was closed.
    final first = await fm.getInitialMessage();
    if (first != null) {
      Future.delayed(const Duration(milliseconds: 800), () => _open(first.data));
    }
  }

  static void _open(Map<String, dynamic> data) {
    final nav = navigatorKey.currentState;
    if (nav == null) return;
    final id = int.tryParse('${data['id'] ?? ''}') ?? 0;
    if (id <= 0) return;
    if (data['type'] == 'news') {
      nav.push(MaterialPageRoute(builder: (_) => NewsDetail(id: id)));
    } else if (data['type'] == 'match') {
      nav.push(MaterialPageRoute(builder: (_) => MatchScreen(id: id)));
    }
  }

  static Future<bool> isOn(String topic) async =>
      (await SharedPreferences.getInstance()).getBool('push_$topic') ?? true;

  static Future<void> setOn(String topic, bool on) async {
    (await SharedPreferences.getInstance()).setBool('push_$topic', on);
    if (!ready) return;
    try {
      if (on) {
        await FirebaseMessaging.instance.subscribeToTopic(topic);
      } else {
        await FirebaseMessaging.instance.unsubscribeFromTopic(topic);
      }
    } catch (_) {}
  }
}
