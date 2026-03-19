import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';

class PostCard extends StatefulWidget {
  final DocumentSnapshot post;

  const PostCard({super.key, required this.post});

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  final currentUser = FirebaseAuth.instance.currentUser;
  late final Future<DocumentSnapshot> _authorFuture;

  @override
  void initState() {
    super.initState();
    final authorId =
        (widget.post.data() as Map<String, dynamic>)['authorId'] as String?;
    if (authorId != null) {
      _authorFuture = FirebaseFirestore.instance
          .collection('users')
          .doc(authorId)
          .get();
    } else {
      _authorFuture = Future.value(
          FirebaseFirestore.instance.collection('users').doc('__none').get()
              as dynamic);
    }
  }

  String _formatTimestamp(Timestamp? ts) {
    if (ts == null) return '';
    final diff = DateTime.now().difference(ts.toDate());
    if (diff.inSeconds < 60) return '${diff.inSeconds}s';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    return DateFormat('MMM d').format(ts.toDate());
  }

  void _toggleLike(List<String> likes) {
    final updated = List<String>.from(likes);
    if (updated.contains(currentUser!.uid)) {
      updated.remove(currentUser!.uid);
    } else {
      updated.add(currentUser!.uid);
    }
    widget.post.reference.update({'likes': updated});
  }

  void _toggleRepost(List<String> reposts) {
    final updated = List<String>.from(reposts);
    if (updated.contains(currentUser!.uid)) {
      updated.remove(currentUser!.uid);
    } else {
      updated.add(currentUser!.uid);
    }
    widget.post.reference.update({'reposts': updated});
  }

  Future<void> _deletePost() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Post'),
        content: const Text('Are you sure you want to delete this post?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed == true) await widget.post.reference.delete();
  }

  Future<void> _reportPost() async {
    if (currentUser == null) return;
    await FirebaseFirestore.instance.collection('reports').add({
      'postId': widget.post.id,
      'reportedBy': currentUser!.uid,
      'timestamp': Timestamp.now(),
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Post reported. Thank you.')),
      );
    }
  }

  Future<void> _blockUser(String authorId) async {
    if (currentUser == null) return;
    await FirebaseFirestore.instance
        .collection('users')
        .doc(currentUser!.uid)
        .update({
      'blocked': FieldValue.arrayUnion([authorId]),
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('User blocked.')),
      );
    }
  }

  void _showMenu(bool isOwner, String? authorId, String postText) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: isOwner
              ? [
                  ListTile(
                    leading: const Icon(Icons.delete_outline, color: Colors.red),
                    title: const Text('Delete post',
                        style: TextStyle(color: Colors.red)),
                    onTap: () {
                      Navigator.pop(ctx);
                      _deletePost();
                    },
                  ),
                ]
              : [
                  ListTile(
                    leading: const Icon(Icons.flag_outlined),
                    title: const Text('Report post'),
                    onTap: () {
                      Navigator.pop(ctx);
                      _reportPost();
                    },
                  ),
                  if (authorId != null)
                    ListTile(
                      leading: const Icon(Icons.block, color: Colors.red),
                      title: const Text('Block user',
                          style: TextStyle(color: Colors.red)),
                      onTap: () {
                        Navigator.pop(ctx);
                        _blockUser(authorId);
                      },
                    ),
                ],
        ),
      ),
    );
  }

  void _showShareSheet(String postText) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.copy),
              title: const Text('Copy text'),
              onTap: () {
                Clipboard.setData(ClipboardData(text: postText));
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Copied to clipboard')),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final postData = widget.post.data() as Map<String, dynamic>;
    final likes = List<String>.from(postData['likes'] ?? []);
    final reposts = List<String>.from(postData['reposts'] ?? []);
    final isLiked = currentUser != null && likes.contains(currentUser!.uid);
    final isReposted = currentUser != null && reposts.contains(currentUser!.uid);
    final isOwner =
        currentUser != null && postData['authorId'] == currentUser!.uid;
    final authorId = postData['authorId'] as String?;
    final postText = postData['text'] as String? ?? '';
    final imageUrl = postData['imageUrl'] as String?;
    final ts = postData['timestamp'] as Timestamp?;
    final theme = Theme.of(context);
    final outline = theme.colorScheme.outline;

    return Column(
      children: [
        InkWell(
          onTap: () => context.push('/post/${widget.post.id}/comments'),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Avatar
                FutureBuilder<DocumentSnapshot>(
                  future: _authorFuture,
                  builder: (context, snap) {
                    final photoURL = snap.data?.exists == true
                        ? (snap.data!.data()
                                as Map<String, dynamic>)['photoURL']
                            as String?
                        : null;
                    return GestureDetector(
                      onTap: authorId != null
                          ? () => context.push('/user/$authorId')
                          : null,
                      child: CircleAvatar(
                        radius: 20,
                        backgroundImage: (photoURL != null && photoURL.isNotEmpty)
                            ? NetworkImage(photoURL)
                            : null,
                        child: (photoURL == null || photoURL.isEmpty)
                            ? const Icon(Icons.person, size: 20)
                            : null,
                      ),
                    );
                  },
                ),
                const SizedBox(width: 12),
                // Content column
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header: name · time | ···
                      Row(
                        children: [
                          Expanded(
                            child: FutureBuilder<DocumentSnapshot>(
                              future: _authorFuture,
                              builder: (context, snap) {
                                final authorName = snap.data?.exists == true
                                    ? (snap.data!.data() as Map<String, dynamic>)['displayName'] as String? ?? postData['author'] ?? 'Anonymous'
                                    : postData['author'] ?? 'Anonymous';
                                return RichText(
                                  text: TextSpan(
                                    children: [
                                      TextSpan(
                                        text: authorName,
                                        style: theme.textTheme.bodyMedium?.copyWith(
                                            fontWeight: FontWeight.bold),
                                      ),
                                      TextSpan(
                                        text: '  ·  ${_formatTimestamp(ts)}',
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(color: outline),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
                          GestureDetector(
                            onTap: () =>
                                _showMenu(isOwner, authorId, postText),
                            child: Icon(Icons.more_horiz,
                                size: 18, color: outline),
                          ),
                        ],
                      ),
                      // Post text
                      if (postText.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(postText, style: theme.textTheme.bodyMedium),
                      ],
                      // Post image
                      if (imageUrl != null) ...[
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.network(
                            imageUrl,
                            width: double.infinity,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      // Action row: comment | repost | like | share
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          StreamBuilder<QuerySnapshot>(
                            stream: widget.post.reference
                                .collection('comments')
                                .snapshots(),
                            builder: (context, snap) {
                              final count = snap.data?.docs.length ?? 0;
                              return _TweetAction(
                                icon: Icons.chat_bubble_outline_rounded,
                                count: count,
                                onTap: () => context.push(
                                    '/post/${widget.post.id}/comments'),
                              );
                            },
                          ),
                          _TweetAction(
                            icon: Icons.repeat_rounded,
                            count: reposts.length,
                            color: isReposted
                                ? Colors.green
                                : outline,
                            onTap: () => _toggleRepost(reposts),
                          ),
                          _TweetAction(
                            icon: isLiked
                                ? Icons.favorite_rounded
                                : Icons.favorite_border_rounded,
                            count: likes.length,
                            color: isLiked ? Colors.red : outline,
                            onTap: () => _toggleLike(likes),
                          ),
                          _TweetAction(
                            icon: Icons.share_outlined,
                            onTap: () => _showShareSheet(postText),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Divider(height: 1, color: theme.dividerColor),
      ],
    );
  }
}

class _TweetAction extends StatelessWidget {
  final IconData icon;
  final int? count;
  final Color? color;
  final VoidCallback onTap;

  const _TweetAction({
    required this.icon,
    this.count,
    this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.outline;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
        child: Row(
          children: [
            Icon(icon, size: 18, color: c),
            if (count != null) ...[
              const SizedBox(width: 4),
              Text(
                count.toString(),
                style: TextStyle(
                    fontSize: 13, color: c, fontWeight: FontWeight.w500),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
