import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

class CreatePostScreen extends StatefulWidget {
  const CreatePostScreen({super.key});

  @override
  State<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends State<CreatePostScreen> {
  final TextEditingController _textController = TextEditingController();
  File? _image;
  bool _emojiShowing = false;
  final ImagePicker _picker = ImagePicker();
  final _auth = FirebaseAuth.instance;
  final _firestore = FirebaseFirestore.instance;
  final _storage = FirebaseStorage.instance;
  bool _isCreatingPost = false;

  Future<void> _pickImage() async {
    final pickedFile = await _picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      setState(() {
        _image = File(pickedFile.path);
      });
    }
  }

  Future<void> _createPost() async {
    if (_textController.text.isEmpty && _image == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Write something or add a photo first.')),
      );
      return;
    }

    setState(() {
      _isCreatingPost = true;
    });

    final user = _auth.currentUser;
    if (user == null) {
      setState(() {
        _isCreatingPost = false;
      });
      return;
    }

    // Fetch display name from Firestore (always up-to-date)
    final userDoc = await _firestore.collection('users').doc(user.uid).get();
    final userData = userDoc.data();
    final authorName = userData?['displayName'] ?? user.displayName ?? user.email?.split('@')[0] ?? 'Anonymous';

    String? imageUrl;
    if (_image != null) {
      final ref = _storage.ref().child('post_images').child(const Uuid().v4());
      await ref.putFile(_image!);
      imageUrl = await ref.getDownloadURL();
    }

    await _firestore.collection('posts').add({
      'text': _textController.text,
      'imageUrl': imageUrl,
      'authorId': user.uid,
      'author': authorName,
      'timestamp': Timestamp.now(),
      'likes': [],
    });

    if (mounted) {
      setState(() {
        _isCreatingPost = false;
      });
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Create Post'),
        actions: [
          if (_isCreatingPost)
            const Padding(
              padding: EdgeInsets.only(right: 16),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white),
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton(
                onPressed: _createPost,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: theme.colorScheme.primary,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 0),
                  minimumSize: const Size(0, 34),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20)),
                ),
                child: const Text('Post',
                    style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  children: [
                    TextField(
                      controller: _textController,
                      decoration: const InputDecoration.collapsed(
                        hintText: 'What\'s on your mind?',
                      ),
                      maxLines: 5,
                    ),
                    if (_image != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 16.0),
                        child: Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12.0),
                              child: Image.file(_image!),
                            ),
                            Positioned(
                              top: 8,
                              right: 8,
                              child: GestureDetector(
                                onTap: () {
                                  setState(() {
                                    _image = null;
                                  });
                                },
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: const BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Colors.black54,
                                  ),
                                  child: const Icon(
                                    Icons.close,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            height: 50,
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.photo_camera_back_outlined),
                  onPressed: _pickImage,
                ),
                IconButton(
                  icon: const Icon(Icons.emoji_emotions_outlined),
                  onPressed: () {
                    setState(() {
                      _emojiShowing = !_emojiShowing;
                    });
                  },
                ),
              ],
            ),
          ),
          Offstage(
            offstage: !_emojiShowing,
            child: SizedBox(
              height: 250,
              child: EmojiPicker(
                onEmojiSelected: (category, emoji) {
                  _textController.text = _textController.text + emoji.emoji;
                },
                onBackspacePressed: () {
                  _textController.text = _textController.text.characters
                      .skipLast(1)
                      .toString();
                },
                config: Config(
                  emojiViewConfig: EmojiViewConfig(
                    columns: 7,
                    emojiSizeMax: 32.0,
                    verticalSpacing: 0,
                    horizontalSpacing: 0,
                    recentsLimit: 28,
                    buttonMode: ButtonMode.MATERIAL,
                    backgroundColor: theme.colorScheme.surface,
                  ),
                  categoryViewConfig: CategoryViewConfig(
                    initCategory: Category.RECENT,
                    backgroundColor: theme.colorScheme.surface,
                    indicatorColor: theme.colorScheme.primary,
                    iconColor: Colors.grey,
                    iconColorSelected: theme.colorScheme.primary,
                    backspaceColor: theme.colorScheme.primary,
                    tabIndicatorAnimDuration: kTabScrollDuration,
                    categoryIcons: const CategoryIcons(),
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
