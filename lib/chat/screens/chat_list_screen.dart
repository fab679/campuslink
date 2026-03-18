import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

class ChatListScreen extends StatelessWidget {
  const ChatListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;

    if (currentUser == null) {
      return const Center(child: Text('Please log in to see your chats.'));
    }

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SvgPicture.asset('assets/svg/campuslink.svg', height: 28,
                  colorFilter: const ColorFilter.mode(Colors.white, BlendMode.srcIn)),
              const SizedBox(width: 8),
              const Text('Chats'),
            ],
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.group_add),
              tooltip: 'New Group',
              onPressed: () => context.push('/create-group'),
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.person_outline), text: 'Direct'),
              Tab(icon: Icon(Icons.group_outlined), text: 'Groups'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _DirectChatsTab(currentUser: currentUser),
            _GroupChatsTab(currentUser: currentUser),
          ],
        ),
      ),
    );
  }
}

class _DirectChatsTab extends StatelessWidget {
  final User currentUser;
  const _DirectChatsTab({required this.currentUser});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('chats')
          .where('users', arrayContains: currentUser.uid)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Error loading chats'));
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.chat_bubble_outline, size: 48, color: Colors.grey),
                SizedBox(height: 12),
                Text('No direct messages yet', style: TextStyle(color: Colors.grey)),
              ],
            ),
          );
        }

        final chats = snapshot.data!.docs;
        return ListView.builder(
          itemCount: chats.length,
          itemBuilder: (context, index) {
            final chat = chats[index];
            final chatData = chat.data() as Map<String, dynamic>;
            final List<dynamic> users = chatData['users'];
            final otherUserId =
                users.firstWhere((id) => id != currentUser.uid, orElse: () => null);
            if (otherUserId == null) return const SizedBox.shrink();

            return FutureBuilder<DocumentSnapshot>(
              future: FirebaseFirestore.instance
                  .collection('users')
                  .doc(otherUserId)
                  .get(),
              builder: (context, userSnapshot) {
                if (!userSnapshot.hasData) {
                  return const ListTile(
                    leading: CircleAvatar(child: Icon(Icons.person)),
                    title: Text('Loading...'),
                  );
                }

                final userData =
                    userSnapshot.data!.data() as Map<String, dynamic>? ?? {};
                final photoURL = userData['photoURL'] as String?;

                return ListTile(
                  leading: CircleAvatar(
                    backgroundImage:
                        (photoURL != null && photoURL.isNotEmpty)
                            ? NetworkImage(photoURL)
                            : null,
                    child: (photoURL == null || photoURL.isEmpty)
                        ? const Icon(Icons.person)
                        : null,
                  ),
                  title: Text(userData['displayName'] ?? 'User'),
                  subtitle: _LastMessageText(
                    collection: 'chats',
                    docId: chat.id,
                  ),
                  onTap: () => context.push('/chat/$otherUserId'),
                );
              },
            );
          },
        );
      },
    );
  }
}

class _GroupChatsTab extends StatelessWidget {
  final User currentUser;
  const _GroupChatsTab({required this.currentUser});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('groups')
          .where('members', arrayContains: currentUser.uid)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Error loading group chats'));
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.group_outlined, size: 48, color: Colors.grey),
                const SizedBox(height: 12),
                const Text('No group chats yet',
                    style: TextStyle(color: Colors.grey)),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => context.push('/create-group'),
                  icon: const Icon(Icons.add),
                  label: const Text('Create a group'),
                ),
              ],
            ),
          );
        }

        final groups = snapshot.data!.docs;
        return ListView.builder(
          itemCount: groups.length,
          itemBuilder: (context, index) {
            final group = groups[index];
            final groupData = group.data() as Map<String, dynamic>;

            return ListTile(
              leading: CircleAvatar(
                backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                child: Icon(Icons.group,
                    color: Theme.of(context).colorScheme.onPrimaryContainer),
              ),
              title: Text(groupData['name'] ?? 'Group'),
              subtitle: _LastMessageText(
                collection: 'groups',
                docId: group.id,
              ),
              onTap: () => context.push('/group_chat/${group.id}'),
            );
          },
        );
      },
    );
  }
}

/// Streams the last message text for a chat/group doc.
class _LastMessageText extends StatelessWidget {
  final String collection;
  final String docId;
  const _LastMessageText({required this.collection, required this.docId});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection(collection)
          .doc(docId)
          .collection('messages')
          .orderBy('timestamp', descending: true)
          .limit(1)
          .snapshots(),
      builder: (context, snap) {
        if (!snap.hasData || snap.data!.docs.isEmpty) {
          return const Text('No messages yet',
              style: TextStyle(color: Colors.grey));
        }
        final msg = snap.data!.docs.first.data() as Map<String, dynamic>;
        return Text(
          msg['text'] ?? '',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.grey),
        );
      },
    );
  }
}
