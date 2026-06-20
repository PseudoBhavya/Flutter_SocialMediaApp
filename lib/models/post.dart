/// Immutable model representing a single row in the `posts` table.
///
/// Three separate image URLs are intentional — see the memory
/// optimization notes in [FeedScreen] and [PostCard]. Only
/// [mediaThumbUrl] should ever be loaded inside the scrolling feed.
class Post {
  final String id;
  final DateTime createdAt;
  final String mediaThumbUrl;
  final String mediaMobileUrl;
  final String mediaRawUrl;
  final int likeCount;

  /// Locally-tracked "liked" state for the current hardcoded user.
  ///
  /// This is NOT part of the Supabase schema as given (the schema has
  /// no per-user like table exposed to the client), so we track it
  /// client-side and treat the RPC as the source of truth for
  /// `like_count`. This is sufficient for the optimistic-like flow
  /// described in the spec.
  final bool isLikedByMe;

  const Post({
    required this.id,
    required this.createdAt,
    required this.mediaThumbUrl,
    required this.mediaMobileUrl,
    required this.mediaRawUrl,
    required this.likeCount,
    this.isLikedByMe = false,
  });

  factory Post.fromJson(Map<String, dynamic> json) {
    return Post(
      id: json['id'].toString(),
      createdAt: DateTime.parse(json['created_at'] as String),
      mediaThumbUrl: json['media_thumb_url'] as String,
      mediaMobileUrl: json['media_mobile_url'] as String,
      mediaRawUrl: json['media_raw_url'] as String,
      likeCount: (json['like_count'] as num?)?.toInt() ?? 0,
      // 'is_liked_by_me' is an optional convenience field — present only
      // if your RPC/view happens to return it. Defaults to false.
      isLikedByMe: json['is_liked_by_me'] as bool? ?? false,
    );
  }

  Post copyWith({
    int? likeCount,
    bool? isLikedByMe,
  }) {
    return Post(
      id: id,
      createdAt: createdAt,
      mediaThumbUrl: mediaThumbUrl,
      mediaMobileUrl: mediaMobileUrl,
      mediaRawUrl: mediaRawUrl,
      likeCount: likeCount ?? this.likeCount,
      isLikedByMe: isLikedByMe ?? this.isLikedByMe,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Post &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          likeCount == other.likeCount &&
          isLikedByMe == other.isLikedByMe;

  @override
  int get hashCode => Object.hash(id, likeCount, isLikedByMe);
}
