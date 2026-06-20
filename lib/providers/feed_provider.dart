import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../constants/app_constants.dart';
import '../models/post.dart';
import '../services/supabase_service.dart';

/// Provides the (singleton-per-app) [SupabaseService] instance.
final supabaseServiceProvider = Provider<SupabaseService>((ref) {
  return SupabaseService(Supabase.instance.client);
});

/// Immutable state for the feed: the flattened list of loaded posts
/// plus pagination bookkeeping.
///
/// We keep this as plain state (rather than re-fetching from page 0
/// every time) so that scrolling further down the feed never discards
/// posts the user has already seen — required by "Preserve loaded
/// data while fetching more pages."
class FeedState {
  final List<Post> posts;
  final int nextPage;
  final bool hasMore;
  final bool isLoadingMore;

  const FeedState({
    required this.posts,
    required this.nextPage,
    required this.hasMore,
    this.isLoadingMore = false,
  });

  FeedState copyWith({
    List<Post>? posts,
    int? nextPage,
    bool? hasMore,
    bool? isLoadingMore,
  }) {
    return FeedState(
      posts: posts ?? this.posts,
      nextPage: nextPage ?? this.nextPage,
      hasMore: hasMore ?? this.hasMore,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
    );
  }

  static const empty = FeedState(posts: [], nextPage: 0, hasMore: true);
}

/// Drives the feed screen: initial load, pull-to-refresh, and
/// infinite-scroll pagination.
///
/// Using [AsyncNotifier] gives us `AsyncValue` (loading / error / data)
/// for free for the *initial* load, while [FeedState.isLoadingMore]
/// handles the "loading next page" sub-state without flipping the
/// whole provider back into a loading [AsyncValue] (which would clear
/// the list and cause a jarring full-screen spinner mid-scroll).
class FeedNotifier extends AsyncNotifier<FeedState> {
  @override
  Future<FeedState> build() async {
    return _fetchPage(page: 0, existing: const []);
  }

  Future<FeedState> _fetchPage({
    required int page,
    required List<Post> existing,
  }) async {
    final service = ref.read(supabaseServiceProvider);
    final newPosts = await service.fetchPosts(page: page);

    return FeedState(
      posts: [...existing, ...newPosts],
      nextPage: page + 1,
      hasMore: newPosts.length == AppConstants.pageSize,
    );
  }

  /// Pull-to-refresh: reloads page 0 and replaces the list entirely.
  Future<void> refresh() async {
    state = const AsyncLoading<FeedState>().copyWithPrevious(state);
    state = await AsyncValue.guard(
      () => _fetchPage(page: 0, existing: const []),
    );
  }

  /// Loads the next page and appends it to the existing list.
  ///
  /// Guards against duplicate calls (e.g. multiple scroll events firing
  /// before the first request resolves) and stops once the backend has
  /// signaled there's nothing left.
  Future<void> loadMore() async {
    final current = state.value;
    if (current == null) return;
    if (current.isLoadingMore || !current.hasMore) return;

    state = AsyncData(current.copyWith(isLoadingMore: true));

    try {
      final next = await _fetchPage(
        page: current.nextPage,
        existing: current.posts,
      );
      state = AsyncData(next.copyWith(isLoadingMore: false));
    } catch (e, st) {
      // Keep existing posts visible; just stop the loading spinner and
      // surface the error via a transient flag rather than nuking the
      // whole list into an AsyncError state.
      state = AsyncData(current.copyWith(isLoadingMore: false));
      // Re-throw so callers (e.g. a SnackBar listener) can react if desired.
      Error.throwWithStackTrace(e, st);
    }
  }

  /// Applies an optimistic like/unlike update to a single post in the
  /// currently loaded list, without touching pagination state.
  void applyLikeUpdate(String postId, Post updatedPost) {
    final current = state.value;
    if (current == null) return;

    final updatedPosts = [
      for (final p in current.posts)
        if (p.id == postId) updatedPost else p,
    ];

    state = AsyncData(current.copyWith(posts: updatedPosts));
  }

  /// Returns the current cached copy of a post, if loaded.
  Post? postById(String postId) {
    final posts = state.value?.posts;
    if (posts == null) return null;
    for (final p in posts) {
      if (p.id == postId) return p;
    }
    return null;
  }
}

final feedProvider = AsyncNotifierProvider<FeedNotifier, FeedState>(
  FeedNotifier.new,
);
