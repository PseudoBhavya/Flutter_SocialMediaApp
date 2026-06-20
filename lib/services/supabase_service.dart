import 'package:supabase_flutter/supabase_flutter.dart';

import '../constants/app_constants.dart';
import '../models/post.dart';

/// Thin wrapper around the Supabase client.
///
/// Keeping all raw Supabase calls in one place means providers never
/// talk to `Supabase.instance` directly — they only depend on this
/// service, which makes the data layer easy to mock/test and easy to
/// swap out later.
class SupabaseService {
  SupabaseService(this._client);

  final SupabaseClient _client;

  static Future<void> initialize() async {
    await Supabase.initialize(
      url: AppConstants.supabaseUrl,
      anonKey: AppConstants.supabaseAnonKey,
    );
  }

  SupabaseClient get client => _client;

  /// Fetches a single page of posts, ordered newest-first.
  ///
  /// Uses `range()` for offset-based pagination. For very large feeds
  /// a cursor (created_at < lastSeen) is more efficient, but range-based
  /// paging is simpler and is fine at this scale / for this exercise.
  Future<List<Post>> fetchPosts({
    required int page,
    int pageSize = AppConstants.pageSize,
  }) async {
    final from = page * pageSize;
    final to = from + pageSize - 1;

    final response = await _client
        .from(AppConstants.postsTable)
        .select(
          'id, created_at, media_thumb_url, media_mobile_url, media_raw_url, like_count',
        )
        .order('created_at', ascending: false)
        .range(from, to);

    final rows = response as List<dynamic>;
    return rows
        .map((row) => Post.fromJson(row as Map<String, dynamic>))
        .toList();
  }

  /// Calls the `toggle_like` RPC for the given post/user.
  ///
  /// Returns the server's authoritative like count if the RPC returns
  /// one, otherwise `null` (the caller keeps its optimistic value).
  Future<int?> toggleLike({
    required String postId,
    String userId = AppConstants.userId,
  }) async {
    final result = await _client.rpc(
      AppConstants.toggleLikeRpc,
      params: {
        'post_id': postId,
        'user_id': userId,
      },
    );

    if (result is int) return result;
    if (result is Map && result['like_count'] != null) {
      return (result['like_count'] as num).toInt();
    }
    // RPC may legitimately return nothing (void). That's fine — the
    // optimistic update already reflects the new state.
    return null;
  }
}
