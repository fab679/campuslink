import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:myapp/auth/widgets/auth_wrapper.dart';
import 'package:myapp/auth/screens/login_screen.dart';
import 'package:myapp/auth/screens/registration_screen.dart';
import 'package:myapp/home/screens/home_screen.dart';
import 'package:myapp/profile/screens/user_profile_screen.dart';
import 'package:myapp/profile/screens/edit_profile_screen.dart';
import 'package:myapp/feed/screens/comment_screen.dart';
import 'package:myapp/search/screens/search_screen.dart';
import 'package:myapp/chat/screens/chat_screen.dart';
import 'package:myapp/chat/screens/chat_list_screen.dart';
import 'package:myapp/chat/screens/create_group_screen.dart';
import 'package:myapp/chat/screens/group_chat_screen.dart';
import 'package:myapp/feed/screens/create_post_screen.dart';
import 'package:myapp/core/screens/splash_screen.dart';
import 'package:myapp/feed/screens/post_detail_screen.dart';

final GoRouter router = GoRouter(
  initialLocation: '/splash',
  routes: [
    GoRoute(
      path: '/splash',
      builder: (context, state) => const SplashScreen(),
    ),
    GoRoute(
      path: '/',
      builder: (context, state) => const AuthWrapper(),
    ),
    GoRoute(
      path: '/login',
      builder: (context, state) => const LoginScreen(),
    ),
    GoRoute(
      path: '/register',
      builder: (context, state) => const RegistrationScreen(),
    ),
    GoRoute(
      path: '/home',
      builder: (context, state) => const HomeScreen(),
    ),
    GoRoute(
      path: '/user/:userId',
      builder: (context, state) => UserProfileScreen(userId: state.pathParameters['userId']!),
    ),
    GoRoute(
      path: '/post/:postId',
      builder: (context, state) => PostDetailScreen(postId: state.pathParameters['postId']!),
    ),
    GoRoute(
      path: '/post/:postId/comments',
      builder: (context, state) => CommentScreen(postId: state.pathParameters['postId']!),
    ),
    GoRoute(
      path: '/edit-profile',
      builder: (context, state) => const EditProfileScreen(),
    ),
    GoRoute(
      path: '/search',
      builder: (context, state) => const SearchScreen(),
    ),
    GoRoute(
      path: '/chat/:userId',
      builder: (context, state) => ChatScreen(otherUserId: state.pathParameters['userId']!),
    ),
    GoRoute(
      path: '/chats',
      builder: (context, state) => const ChatListScreen(),
    ),
    GoRoute(
      path: '/create-group',
      builder: (context, state) => const CreateGroupScreen(),
    ),
    GoRoute(
      path: '/group_chat/:groupId',
      builder: (context, state) => GroupChatScreen(groupId: state.pathParameters['groupId']!),
    ),
    GoRoute(
      path: '/create-post',
      builder: (context, state) => const CreatePostScreen(),
    ),
    GoRoute(
      path: '/call/:callId',
      builder: (context, state) => Scaffold(
        appBar: AppBar(title: const Text('Video Call')),
        body: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.videocam_off, size: 64),
              SizedBox(height: 16),
              Text('Video calling is coming soon.', style: TextStyle(fontSize: 18)),
            ],
          ),
        ),
      ),
    ),
  ],
);
