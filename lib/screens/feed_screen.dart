import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../constants/app_constants.dart';
import '../models/post.dart';
import '../providers/feed_provider.dart';
import '../providers/like_provider.dart';
import '../widgets/post_card.dart';
import 'detail_screen.dart';

class FeedScreen extends ConsumerStatefulWidget {
  const FeedScreen({super.key});

  @override
  ConsumerState<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends ConsumerState<FeedScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    final position = _scrollController.position;
    final remaining = position.maxScrollExtent - position.pixels;

    // Prefetch the next page slightly before the user actually hits
    // the bottom, so new posts are usually already loaded by the time
    // they get there.
    if (remaining < AppConstants.prefetchScrollThreshold) {
      ref.read(feedProvider.notifier).loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Listen for like-sync failures anywhere in the feed and surface a
    // SnackBar — kept separate from the LikeButton/LikeController so
    // those stay free of BuildContext concerns.
    ref.listen<String?>(likeSyncErrorProvider, (previous, next) {
      if (next != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Couldn\'t update like. Please try again.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        // Reset so the same error can fire again later.
        ref.read(likeSyncErrorProvider.notifier).state = null;
      }
    });

    final feedAsync = ref.watch(feedProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'High Performance Feed',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        centerTitle: false,
        elevation: 0,
      ),
      body: feedAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => _ErrorState(
          message: error.toString(),
          onRetry: () => ref.invalidate(feedProvider),
        ),
        data: (feedState) {
          if (feedState.posts.isEmpty) {
            return const _EmptyState();
          }
          return RefreshIndicator(
            onRefresh: () => ref.read(feedProvider.notifier).refresh(),
            child: ListView.builder(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(top: 8, bottom: 24),
              // +1 for the trailing loading/end-of-feed indicator.
              itemCount: feedState.posts.length + 1,
              itemBuilder: (context, index) {
                if (index == feedState.posts.length) {
                  return _FooterIndicator(
                    isLoadingMore: feedState.isLoadingMore,
                    hasMore: feedState.hasMore,
                  );
                }

                final Post post = feedState.posts[index];
                return PostCard(
                  post: post,
                  onTap: () => _openDetail(context, post),
                );
              },
            ),
          );
        },
      ),
    );
  }

  void _openDetail(BuildContext context, Post post) {
    Navigator.of(context).push(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (context, animation, secondaryAnimation) =>
            DetailScreen(post: post),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          // Hero handles the image transition; we fade the rest of the
          // page in alongside it for a cohesive feel.
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }
}

class _FooterIndicator extends StatelessWidget {
  const _FooterIndicator({required this.isLoadingMore, required this.hasMore});

  final bool isLoadingMore;
  final bool hasMore;

  @override
  Widget build(BuildContext context) {
    if (!hasMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text(
            'You\'re all caught up',
            style: TextStyle(color: Colors.grey),
          ),
        ),
      );
    }
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 24),
      child: Center(
        child: SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(strokeWidth: 2.5),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.photo_camera_back_outlined, size: 56, color: Colors.grey),
            SizedBox(height: 12),
            Text('No posts yet', style: TextStyle(fontSize: 16, color: Colors.grey)),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48, color: Colors.redAccent),
            const SizedBox(height: 12),
            Text(
              'Something went wrong loading the feed.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
