import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:myapp/auth/services/auth_service.dart';
import 'package:myapp/main.dart';
import 'package:myapp/profile/widgets/profile_header.dart';
import 'package:myapp/profile/widgets/profile_post_card.dart';
import 'package:go_router/go_router.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> with SingleTickerProviderStateMixin {
  late final Stream<QuerySnapshot> _likedPostsStream;
  late final Stream<DocumentSnapshot> _userDocStream;
  final currentUser = FirebaseAuth.instance.currentUser;
  late TabController _tabController;
  StreamSubscription<DocumentSnapshot>? _userDocSub;
  StreamSubscription<QuerySnapshot>? _userPostsSub;
  StreamSubscription<QuerySnapshot>? _friendsSub;
  String? _firestoreDisplayName;
  String? _firestorePhotoURL;
  String? _firestoreBio;
  List<QueryDocumentSnapshot> _userPosts = [];
  List<QueryDocumentSnapshot> _friends = [];
  bool _postsLoading = true;
  bool _friendsLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    if (currentUser != null) {
      _userPostsSub = FirebaseFirestore.instance
          .collection('posts')
          .where('authorId', isEqualTo: currentUser!.uid)
          .snapshots()
          .listen((snap) {
        if (mounted) {
          final sorted = snap.docs.toList()
            ..sort((a, b) {
              final aTime = a.data()['timestamp'];
              final bTime = b.data()['timestamp'];
              if (aTime == null || bTime == null) return 0;
              return (bTime as dynamic).compareTo(aTime);
            });
          setState(() {
            _userPosts = sorted;
            _postsLoading = false;
          });
        }
      });
      _likedPostsStream = FirebaseFirestore.instance
          .collection('posts')
          .where('likes', arrayContains: currentUser!.uid)
          .snapshots();
      _friendsSub = FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser!.uid)
          .collection('friends')
          .snapshots()
          .listen((snap) {
        if (mounted) {
          setState(() {
            _friends = snap.docs;
            _friendsLoading = false;
          });
        }
      });
      _userDocStream = FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser!.uid)
          .snapshots();
      _userDocSub = _userDocStream.listen((doc) {
        final data = doc.data() as Map<String, dynamic>?;
        if (data != null && mounted) {
          setState(() {
            _firestoreDisplayName = data['displayName'] as String?;
            _firestorePhotoURL = data['photoURL'] as String?;
            _firestoreBio = data['bio'] as String?;
          });
        }
      });
    } else {
      _likedPostsStream = const Stream.empty();
      _userDocStream = const Stream.empty();
    }
  }

  @override
  void dispose() {
    _userPostsSub?.cancel();
    _friendsSub?.cancel();
    _userDocSub?.cancel();
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authService = Provider.of<AuthService>(context, listen: false);

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SvgPicture.asset('assets/svg/campuslink.svg', height: 28,
                colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn)),
            const SizedBox(width: 8),
            const Text('Profile'),
          ],
        ),
        actions: [
          Consumer<ThemeProvider>(
            builder: (context, themeProvider, _) {
              final isDark = themeProvider.themeMode == ThemeMode.dark ||
                  (themeProvider.themeMode == ThemeMode.system &&
                      MediaQuery.platformBrightnessOf(context) == Brightness.dark);
              return IconButton(
                icon: Icon(isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
                tooltip: isDark ? 'Light mode' : 'Dark mode',
                onPressed: themeProvider.toggleTheme,
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Edit Profile',
            onPressed: () => context.push('/edit-profile'),
          ),
          IconButton(
            icon: const Icon(Icons.logout_rounded),
            tooltip: 'Sign Out',
            onPressed: () async {
              await authService.signOut();
              if (context.mounted) context.go('/');
            },
          ),
        ],
        elevation: 0,
      ),
      body: Builder(
        builder: (context) {
          if (currentUser == null) {
            return const Center(child: CircularProgressIndicator());
          }
          final firebaseUser = currentUser!;

          return NestedScrollView(
            headerSliverBuilder: (context, innerBoxIsScrolled) {
              return [
                SliverToBoxAdapter(
                  child: ProfileHeader(
                    displayName: _firestoreDisplayName ?? firebaseUser.displayName,
                    email: firebaseUser.email,
                    photoURL: _firestorePhotoURL ?? firebaseUser.photoURL,
                    bio: _firestoreBio,
                    postCount: _userPosts.length,
                    friendsCount: _friends.length,
                  ),
                ),
                SliverPersistentHeader(
                  delegate: _SliverAppBarDelegate(
                    TabBar(
                      controller: _tabController,
                      tabs: const [
                        Tab(icon: Icon(Icons.article_outlined), text: 'Posts'),
                        Tab(icon: Icon(Icons.favorite), text: 'Liked'),
                        Tab(icon: Icon(Icons.people), text: 'Friends'),
                      ],
                    ),
                  ),
                  pinned: true,
                ),
              ];
            },
            body: TabBarView(
              controller: _tabController,
              children: [
                _buildUserPostsList(),
                _buildPostsList(_likedPostsStream, emptyMessage: 'You have not liked any posts yet.'),
                _buildFriendsList(),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildUserPostsList() {
    if (_postsLoading) return const Center(child: CircularProgressIndicator());
    if (_userPosts.isEmpty) return const Center(child: Text('You have not made any posts yet.'));
    return ListView.separated(
      itemCount: _userPosts.length,
      separatorBuilder: (_, __) => const Divider(height: 1, indent: 70),
      itemBuilder: (context, index) {
        return ProfilePostCard(
          post: _userPosts[index],
          authorName: _firestoreDisplayName ?? currentUser?.displayName,
          authorPhotoURL: _firestorePhotoURL ?? currentUser?.photoURL,
        );
      },
    );
  }

  Widget _buildPostsList(Stream<QuerySnapshot<Object?>> stream,
      {String emptyMessage = 'You have not made any posts yet.'}) {
    return StreamBuilder<QuerySnapshot>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) return const Center(child: Text('Error loading posts'));
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(child: Text(emptyMessage));
        }
        final posts = snapshot.requireData.docs.toList()
          ..sort((a, b) {
            final aTime = (a.data() as Map<String, dynamic>)['timestamp'];
            final bTime = (b.data() as Map<String, dynamic>)['timestamp'];
            if (aTime == null || bTime == null) return 0;
            return (bTime as dynamic).compareTo(aTime);
          });
        return ListView.separated(
          itemCount: posts.length,
          separatorBuilder: (_, __) => const Divider(height: 1, indent: 70),
          itemBuilder: (context, index) {
            return ProfilePostCard(
              post: posts[index],
              authorName: _firestoreDisplayName ?? currentUser?.displayName,
              authorPhotoURL: _firestorePhotoURL ?? currentUser?.photoURL,
            );
          },
        );
      },
    );
  }

  Widget _buildFriendsList() {
    if (_friendsLoading) return const Center(child: CircularProgressIndicator());
    if (_friends.isEmpty) return const Center(child: Text('You have no friends yet.'));
    return ListView.builder(
      itemCount: _friends.length,
      itemBuilder: (context, index) {
        final friend = _friends[index];
        final friendData = friend.data() as Map<String, dynamic>;
            final photoURL = friendData['photoURL'] as String?;
            return ListTile(
              leading: CircleAvatar(
                radius: 25,
                backgroundImage: (photoURL != null && photoURL.isNotEmpty)
                    ? NetworkImage(photoURL)
                    : null,
                child: (photoURL == null || photoURL.isEmpty)
                    ? const Icon(Icons.person)
                    : null,
              ),
              title: Text(friendData['displayName'] ?? 'No Name'),
              onTap: () => context.push('/user/${friend.id}'),
            );
          },
        );
  }
}

class _SliverAppBarDelegate extends SliverPersistentHeaderDelegate {
  _SliverAppBarDelegate(this._tabBar);

  final TabBar _tabBar;

  @override
  double get minExtent => _tabBar.preferredSize.height;
  @override
  double get maxExtent => _tabBar.preferredSize.height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: _tabBar,
    );
  }

  @override
  bool shouldRebuild(_SliverAppBarDelegate oldDelegate) => false;
}
