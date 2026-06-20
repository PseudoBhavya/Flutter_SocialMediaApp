import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../constants/app_constants.dart';
import '../models/post.dart';
import 'like_button.dart';

/// A single card in the feed: thumbnail + like button/count.
///
/// Tapping the card's image triggers the Hero transition into the
/// detail screen (the Hero widget itself is wired up by the caller in
/// [FeedScreen] so the tag is visible at the call site alongside the
/// `Navigator.push`).
class PostCard extends StatelessWidget {
  const PostCard({
    super.key,
    required this.post,
    required this.onTap,
  });

  final Post post;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // WHY RepaintBoundary:
    // Without it, any repaint inside this card (e.g. the like button's
    // scale animation, or the shimmer while the image decodes) forces
    // Flutter to re-raster the *entire* ListView's render layer on
    // every frame of that animation. Wrapping each card in its own
    // RepaintBoundary gives each post its own compositing layer, so
    // animating one card's like icon repaints only that card's pixels
    // — not the 9 other cards currently on screen. This is what keeps
    // scrolling smooth even while likes are being tapped mid-scroll.
    return RepaintBoundary(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [
              // Heavy, soft shadow per spec — gives the card a "floating"
              // premium feel rather than a flat Material default.
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 30,
                spreadRadius: 2,
                offset: Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Hero(
                  tag: post.id,
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: _Thumbnail(url: post.mediaThumbUrl),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  child: LikeButton(postId: post.id),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({required this.url});

  final String url;

  @override
  Widget build(BuildContext context) {
    return CachedNetworkImage(
      imageUrl: url,
      fit: BoxFit.cover,
      // WHY memCacheWidth:
      // CachedNetworkImage by default decodes the image at its native
      // resolution and caches *that* decoded bitmap in memory. If
      // media_thumb_url still points to, say, a 1200x1200 image but we
      // only ever display it in a ~300px-wide card, we'd be holding a
      // full-resolution decoded bitmap in RAM for every single visible
      // (and recently-visible, due to caching) post — multiplying
      // memory usage many times over for no visual benefit. Setting
      // memCacheWidth to match the actual rendered width tells the
      // decoder to produce a bitmap close to that size up front, so
      // the in-memory cache stores small bitmaps instead of large
      // ones. This is the single biggest lever for keeping feed
      // scrolling memory-stable on long lists.
      memCacheWidth: AppConstants.feedThumbCacheWidth,
      placeholder: (context, url) => Container(
        color: Colors.grey[200],
        child: const Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      ),
      errorWidget: (context, url, error) => Container(
        color: Colors.grey[200],
        child: const Center(
          child: Icon(Icons.broken_image_outlined, color: Colors.grey),
        ),
      ),
    );
  }
}
