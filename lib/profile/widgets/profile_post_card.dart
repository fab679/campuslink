import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

class ProfilePostCard extends StatefulWidget {
  final DocumentSnapshot post;
  final String? authorName;
  final String? authorPhotoURL;

  const ProfilePostCard({
    super.key,
    required this.post,
    this.authorName,
    this.authorPhotoURL,
  });

  @override
  State<ProfilePostCard> createState() => _ProfilePostCardState();
}

class _ProfilePostCardState extends State<ProfilePostCard> {
  final currentUser = FirebaseAuth.instance.currentUser;

  String _formatTimestamp(Timestamp? ts) {
    if (ts == null) return '';
    final now = DateTime.now();
    final dt = ts.toDate();
    final diff = now.difference(dt);
    if (diff.inSeconds < 60) return '${diff.inSeconds}s';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    if (diff.inDays < 7) return '${diff.inDays}d';
    return DateFormat('MMM d').format(dt);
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

  Future<void> _deletePost() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Post'),
        content: const Text('Are you sure you want to delete this post?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await widget.post.reference.delete();
    }
  }

  @override
  Widget build(BuildContext context) {
    final postData = widget.post.data() as Map<String, dynamic>;
    final likes = List<String>.from(postData['likes'] ?? []);
    final isLiked = currentUser != null && likes.contains(currentUser!.uid);
    final isOwner = currentUser != null && postData['authorId'] == currentUser!.uid;
    final ts = postData['timestamp'] as Timestamp?;
    final theme = Theme.of(context);
    final photoURL = widget.authorPhotoURL;

    return InkWell(
      onTap: () => context.push('/post/${widget.post.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Avatar
            CircleAvatar(
              radius: 22,
              backgroundImage: (photoURL != null && photoURL.isNotEmpty)
                  ? NetworkImage(photoURL)
                  : null,
              child: (photoURL == null || photoURL.isEmpty)
                  ? const Icon(Icons.person, size: 22)
                  : null,
            ),
            const SizedBox(width: 12),
            // Content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header row
                  Row(
                    children: [
                      Expanded(
                        child: RichText(
                          text: TextSpan(
                            children: [
                              TextSpan(
                                text: widget.authorName ?? 'You',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              TextSpan(
                                text: '  ·  ${_formatTimestamp(ts)}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.outline,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (isOwner)
                        GestureDetector(
                          onTap: () {
                            showModalBottomSheet(
                              context: context,
                              builder: (ctx) => SafeArea(
                                child: ListTile(
                                  leading: const Icon(Icons.delete, color: Colors.red),
                                  title: const Text('Delete Post',
                                      style: TextStyle(color: Colors.red)),
                                  onTap: () {
                                    Navigator.pop(ctx);
                                    _deletePost();
                                  },
                                ),
                              ),
                            );
                          },
                          child: Icon(Icons.more_horiz,
                              size: 20, color: theme.colorScheme.outline),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  // Post text
                  if ((postData['text'] as String?)?.isNotEmpty == true)
                    Text(
                      postData['text'],
                      style: theme.textTheme.bodyMedium,
                    ),
                  // Post image
                  if (postData['imageUrl'] != null) ...[
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.network(
                        postData['imageUrl'],
                        width: double.infinity,
                        height: 200,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  // Action row
                  Row(
                    children: [
                      _ActionButton(
                        icon: isLiked
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        label: likes.length.toString(),
                        color: isLiked ? Colors.red : theme.colorScheme.outline,
                        onTap: () => _toggleLike(likes),
                      ),
                      const SizedBox(width: 24),
                      StreamBuilder<QuerySnapshot>(
                        stream: widget.post.reference.collection('comments').snapshots(),
                        builder: (context, snap) {
                          final count = snap.data?.docs.length ?? 0;
                          return _ActionButton(
                            icon: Icons.chat_bubble_outline_rounded,
                            label: count.toString(),
                            color: theme.colorScheme.outline,
                            onTap: () =>
                                context.push('/post/${widget.post.id}/comments'),
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              color: color,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
