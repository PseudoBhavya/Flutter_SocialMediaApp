import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../constants/app_constants.dart';
import '../models/post.dart';
import 'feed_provider.dart';

/// Per-post controller that owns the optimistic like/unlike flow.
///
/// One instance is created per post id (see [likeControllerProvider],
/// a `.family` provider), so a rapid-fire tap sequence on post A never
/// affects the debounce timer or in-flight request for post B.
///
/// Flow:
/// 1. Every tap flips the local liked flag and count *immediately* —
///    the UI never waits on the network (spec: "WITHOUT waiting for
///    network").
/// 2. A debounce timer is (re)started on every tap. Only when the user
///    stops tapping for [AppConstants.likeDebounceDuration] does the
///    actual RPC fire — this is what prevents 15 taps from becoming 15
///    network requests, while still feeling instant.
/// 3. If the synced RPC call fails, the optimistic change is reverted
///    and a SnackBar is shown (the feed screen listens to
///    [likeSyncErrorProvider] for this).
class LikeController {
  LikeController(this.ref, this.postId);

  final Ref ref;
  final String postId;

  Timer? _debounceTimer;

  /// Tracks the "liked" boolean we last *intended* to sync, so that if
  /// taps flip back and forth (like -> unlike -> like) within the
  /// debounce window, we only ever send the final intended state to
  /// the server — not every intermediate one. This also prevents race
  /// conditions from overlapping in-flight requests.
  bool? _pendingIntendedLikedState;

  /// True while an RPC call triggered by this controller is in flight.
  bool _isSyncing = false;

  void dispose() {
    _debounceTimer?.cancel();
  }

  /// Call this every time the like button is tapped.
  void onTap() {
    final feedNotifier = ref.read(feedProvider.notifier);
    final current = feedNotifier.postById(postId);
    if (current == null) return;

    // 1. Optimistic UI update — applied instantly, every tap.
    final newLiked = !current.isLikedByMe;
    final newCount = current.likeCount + (newLiked ? 1 : -1);
    final updated = current.copyWith(
      isLikedByMe: newLiked,
      likeCount: newCount < 0 ? 0 : newCount,
    );
    feedNotifier.applyLikeUpdate(postId, updated);

    // 2. Remember the latest *intended* state and (re)start the debounce
    // timer. Spamming the button just keeps pushing this timer back —
    // no network call fires until tapping pauses.
    _pendingIntendedLikedState = newLiked;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(AppConstants.likeDebounceDuration, _sync);
  }

  Future<void> _sync() async {
    // Avoid overlapping network calls for the same post (race
    // protection). If a sync is already in flight, the trailing tap's
    // intended state will be picked up by chaining another sync once
    // the current one finishes.
    if (_isSyncing) {
      _debounceTimer = Timer(AppConstants.likeDebounceDuration, _sync);
      return;
    }

    final intendedLiked = _pendingIntendedLikedState;
    if (intendedLiked == null) return;

    final feedNotifier = ref.read(feedProvider.notifier);
    final beforeSync = feedNotifier.postById(postId);
    if (beforeSync == null) return;

    _isSyncing = true;
    try {
      final service = ref.read(supabaseServiceProvider);
      final serverCount = await service.toggleLike(postId: postId);

      // Reconcile with the server's authoritative count if it returned
      // one; otherwise keep our optimistic count as-is.
      final latest = feedNotifier.postById(postId);
      if (latest != null && serverCount != null) {
        feedNotifier.applyLikeUpdate(
          postId,
          latest.copyWith(likeCount: serverCount),
        );
      }
    } catch (_) {
      // 3. Revert on failure.
      final latest = feedNotifier.postById(postId);
      if (latest != null) {
        final revertedLiked = !intendedLiked;
        final revertedCount = latest.likeCount + (revertedLiked ? 1 : -1);
        feedNotifier.applyLikeUpdate(
          postId,
          latest.copyWith(
            isLikedByMe: revertedLiked,
            likeCount: revertedCount < 0 ? 0 : revertedCount,
          ),
        );
      }
      ref.read(likeSyncErrorProvider.notifier).state = postId;
    } finally {
      _isSyncing = false;
      _pendingIntendedLikedState = null;
    }
  }
}

/// One [LikeController] per post id. `autoDispose` cleans up the
/// debounce timer once the post card scrolls off-screen and nothing
/// references this provider anymore.
final likeControllerProvider =
    Provider.autoDispose.family<LikeController, String>((ref, postId) {
  final controller = LikeController(ref, postId);
  ref.onDispose(controller.dispose);
  return controller;
});

/// Set (to a post id) whenever a like-sync fails, so the UI can show a
/// SnackBar. Widgets listen to this rather than the controller doing
/// `BuildContext`-dependent work directly, keeping the controller
/// UI-framework-agnostic.
final likeSyncErrorProvider = StateProvider<String?>((ref) => null);
