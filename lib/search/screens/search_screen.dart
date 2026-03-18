import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:go_router/go_router.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> with SingleTickerProviderStateMixin {
  final _searchController = TextEditingController();
  Stream<QuerySnapshot>? _userSearchStream;
  Stream<QuerySnapshot>? _postSearchStream;
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  void _onSearchChanged(String query) {
    final sanitizedQuery = query.trim().toLowerCase();
    if (sanitizedQuery.isNotEmpty) {
      setState(() {
        _userSearchStream = FirebaseFirestore.instance
            .collection('users')
            .where('displayNameLower', isGreaterThanOrEqualTo: sanitizedQuery)
            .where('displayNameLower', isLessThanOrEqualTo: '$sanitizedQuery\uf8ff')
            .snapshots();

        _postSearchStream = FirebaseFirestore.instance
            .collection('posts')
            .where('text', isGreaterThanOrEqualTo: query.trim())
            .where('text', isLessThanOrEqualTo: '${query.trim()}\uf8ff')
            .snapshots();
      });
    } else {
      setState(() {
        _userSearchStream = null;
        _postSearchStream = null;
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _searchController,
          autofocus: true,
          decoration: InputDecoration(
            hintText: 'Search...',
            border: InputBorder.none,
            hintStyle: TextStyle(color: theme.colorScheme.onSurface.withValues(alpha: 0.6)),
          ),
          onChanged: _onSearchChanged,
        ),
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Users'),
            Tab(text: 'Posts'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildUserResults(),
          _buildPostResults(),
        ],
      ),
    );
  }

  Widget _buildUserResults() {
    if (_searchController.text.trim().isEmpty) {
      return const Center(child: Text('Search for users to see results.'));
    }
    return StreamBuilder<QuerySnapshot>(
      stream: _userSearchStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Error loading search results'));
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Center(child: Text('No users found.'));
        }

        final users = snapshot.data!.docs;

        return ListView.builder(
          itemCount: users.length,
          itemBuilder: (context, index) {
            final user = users[index];
            final userData = user.data() as Map<String, dynamic>;
            final photoURL = userData['photoURL'];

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
              title: Text(userData['displayName'] ?? 'No Name'),
              subtitle: Text(userData['email'] ?? ''),
              onTap: () => context.push('/user/${user.id}'),
            );
          },
        );
      },
    );
  }

  Widget _buildPostResults() {
    if (_searchController.text.trim().isEmpty) {
      return const Center(child: Text('Search for posts to see results.'));
    }
    return StreamBuilder<QuerySnapshot>(
      stream: _postSearchStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Error loading search results'));
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Center(child: Text('No posts found.'));
        }

        final posts = snapshot.data!.docs;

        return ListView.builder(
          itemCount: posts.length,
          itemBuilder: (context, index) {
            final post = posts[index];
            final postData = post.data() as Map<String, dynamic>;

            return Card(
              margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              child: ListTile(
                title: Text(postData['text'] ?? ''),
                subtitle: Text('by ${postData['author'] ?? 'Anonymous'}'),
                onTap: () => context.push('/post/${post.id}/comments'),
              ),
            );
          },
        );
      },
    );
  }
}
