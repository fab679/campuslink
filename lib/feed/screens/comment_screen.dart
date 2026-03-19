import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

class CommentScreen extends StatefulWidget {
  final String postId;

  const CommentScreen({super.key, required this.postId});

  @override
  State<CommentScreen> createState() => _CommentScreenState();
}

class _CommentScreenState extends State<CommentScreen> {
  final TextEditingController _commentController = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  final _currentUser = FirebaseAuth.instance.currentUser;
  bool _emojiShowing = false;

  @override
  void dispose() {
    _commentController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  Future<void> _addComment() async {
    final text = _commentController.text.trim();
    if (_currentUser != null && text.isNotEmpty) {
      // Fetch display name from Firestore (always up-to-date)
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(_currentUser.uid)
          .get();
      final userData = userDoc.data();
      final authorName = userData?['displayName'] ??
          _currentUser.displayName ??
          _currentUser.email?.split('@')[0] ??
          'Anonymous';
      final authorPhoto = userData?['photoURL'] as String? ?? _currentUser.photoURL;

      await FirebaseFirestore.instance
          .collection('posts')
          .doc(widget.postId)
          .collection('comments')
          .add({
        'text': text,
        'author': authorName,
        'authorId': _currentUser.uid,
        'authorPhotoURL': authorPhoto,
        'timestamp': Timestamp.now(),
      });
      _commentController.clear();
      setState(() => _emojiShowing = false);
    }
  }

  void _toggleEmoji() {
    if (!_emojiShowing) _focusNode.unfocus();
    setState(() => _emojiShowing = !_emojiShowing);
  }

  String _formatTimestamp(Timestamp ts) {
    final now = DateTime.now();
    final dt = ts.toDate();
    final diff = now.difference(dt);
    if (diff.inSeconds < 60) return '${diff.inSeconds}s';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}h';
    return DateFormat('MMM d').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Post')),
      body: Column(
        children: [
          Expanded(
            child: FutureBuilder<DocumentSnapshot>(
              future: FirebaseFirestore.instance
                  .collection('posts')
                  .doc(widget.postId)
                  .get(),
              builder: (context, postSnap) {
                if (postSnap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (postSnap.hasError ||
                    !postSnap.hasData ||
                    !postSnap.data!.exists) {
                  return const Center(child: Text('Post not found.'));
                }

                final postData =
                    postSnap.data!.data() as Map<String, dynamic>;
                final authorId = postData['authorId'] as String?;
                final imageUrl = postData['imageUrl'] as String?;
                final postText = postData['text'] as String? ?? '';
                final timestamp = postData['timestamp'] as Timestamp?;
                final likes = List<String>.from(postData['likes'] ?? []);

                return StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('posts')
                      .doc(widget.postId)
                      .collection('comments')
                      .snapshots(),
                  builder: (context, commentSnap) {
                    final comments = (commentSnap.data?.docs ?? []).toList()
                      ..sort((a, b) {
                        final aTime = (a.data() as Map<String, dynamic>)['timestamp'];
                        final bTime = (b.data() as Map<String, dynamic>)['timestamp'];
                        if (aTime == null || bTime == null) return 0;
                        return (aTime as Timestamp).compareTo(bTime as Timestamp);
                      });

                    return ListView(
                      children: [
                        // ── Original post ──
                        FutureBuilder<DocumentSnapshot>(
                          future: authorId != null
                              ? FirebaseFirestore.instance
                                  .collection('users')
                                  .doc(authorId)
                                  .get()
                              : null,
                          builder: (context, authorSnap) {
                            final authorData = authorSnap.data?.data()
                                as Map<String, dynamic>?;
                            final photoURL =
                                authorData?['photoURL'] as String?;
                            final displayName =
                                authorData?['displayName'] as String? ??
                                    postData['author'] as String? ??
                                    'Anonymous';

                            return Padding(
                              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Author row
                                  Row(
                                    children: [
                                      GestureDetector(
                                        onTap: authorId != null
                                            ? () => context
                                                .push('/user/$authorId')
                                            : null,
                                        child: CircleAvatar(
                                          radius: 22,
                                          backgroundImage: (photoURL != null &&
                                                  photoURL.isNotEmpty)
                                              ? NetworkImage(photoURL)
                                              : null,
                                          child: (photoURL == null ||
                                                  photoURL.isEmpty)
                                              ? Text(
                                                  displayName
                                                      .substring(0, 1)
                                                      .toUpperCase(),
                                                  style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold),
                                                )
                                              : null,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(displayName,
                                              style: theme
                                                  .textTheme.bodyMedium
                                                  ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.bold)),
                                          if (timestamp != null)
                                            Text(
                                              DateFormat('h:mm a · MMM d, y')
                                                  .format(
                                                      timestamp.toDate()),
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                      color: theme
                                                          .colorScheme
                                                          .outline),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  // Post text
                                  if (postText.isNotEmpty)
                                    Text(postText,
                                        style: theme.textTheme.bodyLarge),
                                  // Post image
                                  if (imageUrl != null) ...[
                                    const SizedBox(height: 12),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: Image.network(imageUrl,
                                          fit: BoxFit.cover),
                                    ),
                                  ],
                                  const SizedBox(height: 12),
                                  // Stats row
                                  Row(
                                    children: [
                                      Icon(Icons.favorite_border,
                                          size: 16,
                                          color: theme.colorScheme.outline),
                                      const SizedBox(width: 4),
                                      Text('${likes.length}',
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                  color: theme
                                                      .colorScheme.outline)),
                                      const SizedBox(width: 16),
                                      Icon(Icons.chat_bubble_outline,
                                          size: 16,
                                          color: theme.colorScheme.outline),
                                      const SizedBox(width: 4),
                                      Text('${comments.length}',
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                  color: theme
                                                      .colorScheme.outline)),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),

                        // ── Replies divider ──
                        Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 12),
                          child: Row(
                            children: [
                              Text(
                                'Replies',
                                style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                  child: Divider(
                                      color: theme.colorScheme.outlineVariant)),
                            ],
                          ),
                        ),

                        // ── Comments list ──
                        if (commentSnap.connectionState ==
                                ConnectionState.waiting &&
                            comments.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(24),
                            child: Center(child: CircularProgressIndicator()),
                          )
                        else if (comments.isEmpty)
                          Padding(
                            padding: const EdgeInsets.all(32),
                            child: Center(
                              child: Column(
                                children: [
                                  Icon(Icons.chat_bubble_outline_rounded,
                                      size: 48,
                                      color: theme.colorScheme.outline),
                                  const SizedBox(height: 8),
                                  Text(
                                    'No replies yet.\nBe the first!',
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodyMedium
                                        ?.copyWith(
                                            color: theme.colorScheme.outline),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else
                          ...comments.map((doc) {
                            final data =
                                doc.data() as Map<String, dynamic>;
                            final commentAuthorId =
                                data['authorId'] as String?;
                            final isMe =
                                commentAuthorId == _currentUser?.uid;
                            final ts = data['timestamp'] as Timestamp?;

                            return FutureBuilder<DocumentSnapshot?>(
                              future: commentAuthorId != null
                                  ? FirebaseFirestore.instance
                                      .collection('users')
                                      .doc(commentAuthorId)
                                      .get()
                                  : null,
                              builder: (context, userSnap) {
                                final userData = userSnap.data?.data()
                                    as Map<String, dynamic>?;
                                final displayName =
                                    userData?['displayName'] as String? ??
                                        data['author'] as String? ??
                                        'Anonymous';
                                final photoURL =
                                    userData?['photoURL'] as String? ??
                                        data['authorPhotoURL'] as String?;

                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 10),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      CircleAvatar(
                                        radius: 18,
                                        backgroundImage: (photoURL != null &&
                                                photoURL.isNotEmpty)
                                            ? NetworkImage(photoURL)
                                            : null,
                                        child: (photoURL == null ||
                                                photoURL.isEmpty)
                                            ? Text(
                                                displayName
                                                    .substring(0, 1)
                                                    .toUpperCase(),
                                                style: const TextStyle(
                                                    fontWeight: FontWeight.bold),
                                              )
                                            : null,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Text(
                                                  displayName,
                                                  style: theme.textTheme.bodyMedium
                                                      ?.copyWith(
                                                          fontWeight:
                                                              FontWeight.bold),
                                                ),
                                                if (isMe) ...[
                                                  const SizedBox(width: 6),
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                            horizontal: 6,
                                                            vertical: 1),
                                                    decoration: BoxDecoration(
                                                      color: theme
                                                          .colorScheme.primary,
                                                      borderRadius:
                                                          BorderRadius.circular(4),
                                                    ),
                                                    child: Text('You',
                                                        style: theme
                                                            .textTheme.labelSmall
                                                            ?.copyWith(
                                                                color:
                                                                    Colors.white)),
                                                  ),
                                                ],
                                                const Spacer(),
                                                if (ts != null)
                                                  Text(
                                                    _formatTimestamp(ts),
                                                    style: theme
                                                        .textTheme.bodySmall
                                                        ?.copyWith(
                                                            color: theme
                                                                .colorScheme
                                                                .outline),
                                                  ),
                                              ],
                                            ),
                                            const SizedBox(height: 4),
                                            Text(data['text'] ?? '',
                                                style:
                                                    theme.textTheme.bodyMedium),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            );
                          }),
                      ],
                    );
                  },
                );
              },
            ),
          ),

          // ── Input bar ──
          SafeArea(
            top: false,
            child: Container(
              decoration: BoxDecoration(
                border: Border(
                    top: BorderSide(
                        color: theme.colorScheme.outlineVariant)),
              ),
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundImage: (_currentUser?.photoURL != null &&
                            _currentUser!.photoURL!.isNotEmpty)
                        ? NetworkImage(_currentUser.photoURL!)
                        : null,
                    child: (_currentUser?.photoURL == null ||
                            _currentUser!.photoURL!.isEmpty)
                        ? const Icon(Icons.person, size: 18)
                        : null,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _commentController,
                      focusNode: _focusNode,
                      onTap: () {
                        if (_emojiShowing) {
                          setState(() => _emojiShowing = false);
                        }
                      },
                      decoration: InputDecoration(
                        hintText: 'Add a reply…',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        filled: true,
                        fillColor:
                            theme.colorScheme.surfaceContainerHighest,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 10),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _emojiShowing
                                ? Icons.keyboard_rounded
                                : Icons.emoji_emotions_outlined,
                            color: theme.colorScheme.primary,
                          ),
                          onPressed: _toggleEmoji,
                        ),
                      ),
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _addComment(),
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    icon: Icon(Icons.send_rounded,
                        color: theme.colorScheme.primary),
                    onPressed: _addComment,
                  ),
                ],
              ),
            ),
          ),

          // ── Emoji picker ──
          Offstage(
            offstage: !_emojiShowing,
            child: SizedBox(
              height: 280,
              child: EmojiPicker(
                onEmojiSelected: (_, emoji) {
                  _commentController.text += emoji.emoji;
                  _commentController.selection = TextSelection.fromPosition(
                    TextPosition(
                        offset: _commentController.text.length),
                  );
                },
                onBackspacePressed: () {
                  _commentController.text = _commentController
                      .text.characters
                      .skipLast(1)
                      .toString();
                },
                config: Config(
                  emojiViewConfig: EmojiViewConfig(
                    columns: 8,
                    emojiSizeMax: 28,
                    buttonMode: ButtonMode.MATERIAL,
                    backgroundColor: theme.colorScheme.surface,
                  ),
                  categoryViewConfig: CategoryViewConfig(
                    backgroundColor: theme.colorScheme.surface,
                    indicatorColor: theme.colorScheme.primary,
                    iconColor: theme.colorScheme.outline,
                    iconColorSelected: theme.colorScheme.primary,
                    backspaceColor: theme.colorScheme.primary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
