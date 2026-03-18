import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:go_router/go_router.dart';
import 'package:myapp/profile/widgets/profile_header.dart';
import 'package:myapp/profile/widgets/profile_post_card.dart';

class UserProfileScreen extends StatefulWidget {
  final String userId;

  const UserProfileScreen({super.key, required this.userId});

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  late final Future<DocumentSnapshot> _userFuture;
  late final Stream<QuerySnapshot> _userPostsStream;
  late final Stream<QuerySnapshot> _friendsStream;
  final _currentUser = FirebaseAuth.instance.currentUser;

  @override
  void initState() {
    super.initState();
    _userFuture = FirebaseFirestore.instance.collection('users').doc(widget.userId).get();
    _userPostsStream = FirebaseFirestore.instance
        .collection('posts')
        .where('authorId', isEqualTo: widget.userId)
        .snapshots();
    _friendsStream = FirebaseFirestore.instance
        .collection('users')
        .doc(widget.userId)
        .collection('friends')
        .snapshots();
  }

  Future<void> _toggleFriend(bool isAlreadyFriend, Map<String, dynamic> userData) async {
    if (_currentUser == null) return;
    final myFriendsRef = FirebaseFirestore.instance
        .collection('users').doc(_currentUser.uid).collection('friends').doc(widget.userId);
    final theirFriendsRef = FirebaseFirestore.instance
        .collection('users').doc(widget.userId).collection('friends').doc(_currentUser.uid);

    try {
      if (isAlreadyFriend) {
        await myFriendsRef.delete();
        await theirFriendsRef.delete();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Removed ${userData['displayName']} from friends.')),
          );
        }
      } else {
        final myDoc = await FirebaseFirestore.instance.collection('users').doc(_currentUser.uid).get();
        final myData = myDoc.data() as Map<String, dynamic>;
        await myFriendsRef.set({
          'uid': widget.userId,
          'displayName': userData['displayName'],
          'photoURL': userData['photoURL'],
        });
        await theirFriendsRef.set({
          'uid': _currentUser.uid,
          'displayName': myData['displayName'],
          'photoURL': myData['photoURL'],
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('You and ${userData['displayName']} are now friends!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Something went wrong. Try again.'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        actions: [
          if (_currentUser != null && _currentUser.uid != widget.userId)
            PopupMenuButton<String>(
              onSelected: (value) async {
                if (value == 'block') {
                  await FirebaseFirestore.instance
                      .collection('users')
                      .doc(_currentUser.uid)
                      .update({
                    'blocked': FieldValue.arrayUnion([widget.userId]),
                  });
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('User blocked.')),
                    );
                    context.pop();
                  }
                } else if (value == 'report') {
                  await FirebaseFirestore.instance.collection('reports').add({
                    'reportedUserId': widget.userId,
                    'reportedBy': _currentUser.uid,
                    'timestamp': Timestamp.now(),
                  });
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('User reported. Thank you.')),
                    );
                  }
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'report', child: Text('Report user')),
                PopupMenuItem(
                  value: 'block',
                  child: Text('Block user',
                      style: TextStyle(color: Colors.red)),
                ),
              ],
            ),
        ],
      ),
      body: FutureBuilder<DocumentSnapshot>(
        future: _userFuture,
        builder: (context, userSnapshot) {
          if (userSnapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (userSnapshot.hasError || !userSnapshot.hasData || userSnapshot.data == null) {
            return const Center(child: Text('Error loading user data'));
          }
          final userData = userSnapshot.data!.data() as Map<String, dynamic>;

          return NestedScrollView(
            headerSliverBuilder: (context, innerBoxIsScrolled) {
              return [
                SliverToBoxAdapter(
                  child: Column(
                    children: [
                      StreamBuilder<QuerySnapshot>(
                        stream: _userPostsStream,
                        builder: (context, postSnap) {
                          final postCount = postSnap.data?.docs.length ?? 0;
                          return StreamBuilder<QuerySnapshot>(
                            stream: _friendsStream,
                            builder: (context, friendSnap) {
                              final friendsCount = friendSnap.data?.docs.length ?? 0;
                              return ProfileHeader(
                                displayName: userData['displayName'],
                                email: userData['email'],
                                photoURL: userData['photoURL'],
                                bio: userData['bio'] as String?,
                                postCount: postCount,
                                friendsCount: friendsCount,
                              );
                            },
                          );
                        },
                      ),
                      const SizedBox(height: 12),
                      if (_currentUser != null && _currentUser.uid != widget.userId)
                        StreamBuilder<DocumentSnapshot>(
                          stream: FirebaseFirestore.instance
                              .collection('users')
                              .doc(_currentUser.uid)
                              .collection('friends')
                              .doc(widget.userId)
                              .snapshots(),
                          builder: (context, friendSnapshot) {
                            final isAlreadyFriend = friendSnapshot.data?.exists ?? false;
                            return Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                ElevatedButton.icon(
                                  onPressed: () => _toggleFriend(isAlreadyFriend, userData),
                                  icon: Icon(isAlreadyFriend ? Icons.person_remove : Icons.person_add),
                                  label: Text(isAlreadyFriend ? 'Remove Friend' : 'Add Friend'),
                                ),
                                const SizedBox(width: 12),
                                ElevatedButton.icon(
                                  onPressed: () => context.push('/chat/${widget.userId}'),
                                  icon: const Icon(Icons.message),
                                  label: const Text('Message'),
                                ),
                              ],
                            );
                          },
                        ),
                      const SizedBox(height: 20),
                      Text(
                        '${userData['displayName'] ?? 'User'}\'s Posts',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const Divider(thickness: 2, indent: 20, endIndent: 20),
                    ],
                  ),
                ),
              ];
            },
            body: StreamBuilder<QuerySnapshot>(
              stream: _userPostsStream,
              builder: (context, postSnapshot) {
                if (postSnapshot.hasError) {
                  return const Center(child: Text('Error loading posts'));
                }
                if (postSnapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!postSnapshot.hasData || postSnapshot.data!.docs.isEmpty) {
                  return const Center(child: Text('This user has not made any posts yet.'));
                }

                final posts = postSnapshot.requireData.docs.toList()
                  ..sort((a, b) {
                    final aTime = (a.data() as Map<String, dynamic>)['timestamp'];
                    final bTime = (b.data() as Map<String, dynamic>)['timestamp'];
                    if (aTime == null || bTime == null) return 0;
                    return (bTime as dynamic).compareTo(aTime);
                  });

                return ListView.separated(
                  padding: EdgeInsets.zero,
                  itemCount: posts.length,
                  separatorBuilder: (_, __) =>
                      const Divider(height: 1, indent: 70),
                  itemBuilder: (context, index) {
                    return ProfilePostCard(
                      post: posts[index],
                      authorName: userData['displayName'] as String?,
                      authorPhotoURL: userData['photoURL'] as String?,
                    );
                  },
                );
              },
            ),
          );
        },
      ),
    );
  }
}
