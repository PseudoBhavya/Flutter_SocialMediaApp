import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/feed_provider.dart';
import '../models/post.dart';
import '../providers/like_provider.dart';
import '../providers/feed_provider.dart';

Post? _findPost(List<Post>? posts, String id) {
  if (posts == null) return null;
  for (final p in posts) {
    if (p.id == id) return p;
  }
  return null;
}

/// Heart icon + like count.
///
/// Reads only the two fields it needs ([Post.isLikedByMe],
/// [Post.likeCount]) via `select`, so this button rebuilds only when
/// *its own* post's like state changes — not on every feed rebuild
/// caused by, say, a different post loading further down the list.
class LikeButton extends ConsumerWidget {
  const LikeButton({super.key, required this.postId});

  final String postId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liked = ref.watch(
      feedProvider.select(
        (state) => _findPost(state.value?.posts, postId)?.isLikedByMe ?? false,
      ),
    );
    final count = ref.watch(
      feedProvider.select(
        (state) => _findPost(state.value?.posts, postId)?.likeCount ?? 0,
      ),
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          customBorder: const CircleBorder(),
          onTap: () {
            // Delegates to the per-post controller, which applies the
            // optimistic update instantly and debounces the actual
            // network sync. The button itself does no async work.
            ref.read(likeControllerProvider(postId)).onTap();
          },
          child: Padding(
            padding: const EdgeInsets.all(6.0),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 150),
              transitionBuilder: (child, anim) => ScaleTransition(
                scale: anim,
                child: child,
              ),
              child: Icon(
                liked ? Icons.favorite : Icons.favorite_border,
                key: ValueKey(liked),
                color: liked ? Colors.redAccent : Colors.grey[700],
                size: 26,
              ),
            ),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          '$count',
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ],
    );
  }
}
