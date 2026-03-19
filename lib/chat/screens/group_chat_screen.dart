import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

class GroupChatScreen extends StatefulWidget {
  final String groupId;

  const GroupChatScreen({super.key, required this.groupId});

  @override
  State<GroupChatScreen> createState() => _GroupChatScreenState();
}

class _GroupChatScreenState extends State<GroupChatScreen> {
  final _messageController = TextEditingController();
  final _currentUser = FirebaseAuth.instance.currentUser;

  // Cache sender names/colors to avoid repeated lookups
  final Map<String, String> _nameCache = {};
  final Map<String, Color> _colorCache = {};
  int _colorIndex = 0;

  static const List<Color> _senderColors = [
    Colors.blue,
    Colors.orange,
    Colors.teal,
    Colors.purple,
    Colors.pink,
    Colors.indigo,
    Colors.brown,
    Colors.cyan,
  ];

  Color _colorForSender(String senderId) {
    return _colorCache.putIfAbsent(senderId, () {
      final color = _senderColors[_colorIndex % _senderColors.length];
      _colorIndex++;
      return color;
    });
  }

  void _sendMessage() {
    if (_messageController.text.isNotEmpty) {
      FirebaseFirestore.instance
          .collection('groups')
          .doc(widget.groupId)
          .collection('messages')
          .add({
        'text': _messageController.text,
        'senderId': _currentUser!.uid,
        'timestamp': Timestamp.now(),
      });
      _messageController.clear();
    }
  }

  String _formatTime(Timestamp? ts) {
    if (ts == null) return '';
    return DateFormat('h:mm a').format(ts.toDate());
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: FutureBuilder<DocumentSnapshot>(
          future: FirebaseFirestore.instance
              .collection('groups')
              .doc(widget.groupId)
              .get(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Text('Loading...');
            }
            if (!snapshot.hasData) {
              return const Text('Group');
            }
            final groupData =
                snapshot.data!.data() as Map<String, dynamic>;
            return Text(groupData['name'] ?? 'Group');
          },
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.videocam),
            onPressed: () {
              context.push(
                  '/call/${widget.groupId}?groupID=${widget.groupId}');
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('groups')
                  .doc(widget.groupId)
                  .collection('messages')
                  .orderBy('timestamp', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(
                      child: Text('Error loading messages'));
                }
                if (snapshot.connectionState ==
                    ConnectionState.waiting) {
                  return const Center(
                      child: CircularProgressIndicator());
                }
                if (!snapshot.hasData ||
                    snapshot.data!.docs.isEmpty) {
                  return const Center(
                      child: Text('No messages yet.'));
                }

                final messages = snapshot.data!.docs;

                return ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.symmetric(
                      vertical: 8, horizontal: 12),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final message = messages[index];
                    final messageData =
                        message.data() as Map<String, dynamic>;
                    final senderId =
                        messageData['senderId'] as String? ?? '';
                    final isMe = senderId == _currentUser!.uid;
                    final ts = messageData['timestamp'] as Timestamp?;

                    // Check if previous message (visually above, so index+1 since reversed) is from same sender
                    final bool showSenderName;
                    if (isMe) {
                      showSenderName = false;
                    } else if (index + 1 < messages.length) {
                      final prevData = messages[index + 1].data()
                          as Map<String, dynamic>;
                      showSenderName =
                          prevData['senderId'] != senderId;
                    } else {
                      showSenderName = true;
                    }

                    final senderColor = _colorForSender(senderId);

                    return Align(
                      alignment: isMe
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        margin: EdgeInsets.only(
                          top: showSenderName ? 10 : 2,
                          bottom: 2,
                          left: isMe ? 48 : 0,
                          right: isMe ? 0 : 48,
                        ),
                        constraints: BoxConstraints(
                          maxWidth:
                              MediaQuery.of(context).size.width * 0.75,
                        ),
                        decoration: BoxDecoration(
                          color: isMe
                              ? theme.colorScheme.primary
                              : theme.colorScheme
                                  .surfaceContainerHighest,
                          borderRadius: BorderRadius.only(
                            topLeft: const Radius.circular(18),
                            topRight: const Radius.circular(18),
                            bottomLeft:
                                Radius.circular(isMe ? 18 : 4),
                            bottomRight:
                                Radius.circular(isMe ? 4 : 18),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Sender name for other people's messages
                              if (showSenderName)
                                FutureBuilder<DocumentSnapshot>(
                                  future: _nameCache
                                          .containsKey(senderId)
                                      ? null
                                      : FirebaseFirestore.instance
                                          .collection('users')
                                          .doc(senderId)
                                          .get(),
                                  builder: (context, snapshot) {
                                    if (snapshot.hasData &&
                                        snapshot.data!.exists) {
                                      final userData = snapshot
                                              .data!
                                              .data()
                                          as Map<String, dynamic>;
                                      _nameCache[senderId] =
                                          userData['displayName'] ??
                                              'User';
                                    }
                                    final name = _nameCache[
                                            senderId] ??
                                        'User';
                                    return Padding(
                                      padding:
                                          const EdgeInsets.only(
                                              bottom: 4),
                                      child: Text(
                                        name,
                                        style: TextStyle(
                                          fontWeight:
                                              FontWeight.bold,
                                          fontSize: 13,
                                          color: senderColor,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              // Message text
                              Text(
                                messageData['text'] ?? '',
                                style: TextStyle(
                                  color: isMe
                                      ? Colors.white
                                      : theme
                                          .colorScheme.onSurface,
                                ),
                              ),
                              // Timestamp
                              const SizedBox(height: 4),
                              Align(
                                alignment: Alignment.bottomRight,
                                child: Text(
                                  _formatTime(ts),
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: isMe
                                        ? Colors.white70
                                        : theme
                                            .colorScheme.outline,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                  horizontal: 8, vertical: 6),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      textCapitalization:
                          TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: 'Message…',
                        filled: true,
                        fillColor: theme.colorScheme
                            .surfaceContainerHighest,
                        contentPadding:
                            const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius:
                              BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      onSubmitted: (_) => _sendMessage(),
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    icon: Icon(Icons.send_rounded,
                        color: theme.colorScheme.primary),
                    onPressed: _sendMessage,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
