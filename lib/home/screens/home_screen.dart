import 'package:flutter/material.dart';
import 'package:myapp/core/services/notification_service.dart';
import 'package:myapp/core/services/presence_service.dart';
import 'package:myapp/profile/screens/profile_screen.dart';
import 'package:myapp/feed/screens/feed_screen.dart';
import 'package:myapp/chat/screens/chat_list_screen.dart';
import 'package:icons_plus/icons_plus.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _selectedIndex = 0;

  static const List<Widget> _widgetOptions = <Widget>[
    FeedScreen(),
    ChatListScreen(),
    ProfileScreen(),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    PresenceService.setOnline();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) NotificationService.initialize(context);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      PresenceService.setOnline();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      PresenceService.setOffline();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    PresenceService.setOffline();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _widgetOptions.elementAt(_selectedIndex),
      bottomNavigationBar: BottomNavigationBar(
        items: const <BottomNavigationBarItem>[
          BottomNavigationBarItem(
            icon: Icon(Bootstrap.house_heart_fill),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(AntDesign.wechat_fill),
            label: 'Chats',
          ),
          BottomNavigationBarItem(
            icon: Icon(Bootstrap.person_badge_fill),
            label: 'Profile',
          ),
        ],
        currentIndex: _selectedIndex,
        onTap: (index) => setState(() => _selectedIndex = index),
      ),
    );
  }
}
