/// App-wide constants.
///
/// Centralizing these values makes it trivial to tune performance
/// (page size, cache widths) without hunting through the codebase.
library;

class AppConstants {
  AppConstants._();

  // ---------------------------------------------------------------------
  // Supabase
  // ---------------------------------------------------------------------

  /// Replace with your actual Supabase project URL.
  static const String supabaseUrl = 'https://oiorecywuuvlqwnjtelb.supabase.co';

  /// Replace with your actual Supabase anon/public key.
  static const String supabaseAnonKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im9pb3JlY3l3dXV2bHF3bmp0ZWxiIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODE5MzMxMzYsImV4cCI6MjA5NzUwOTEzNn0.bdfqaa3B44w5515B1fPDZmBBX_j08QXnM0mNJEQ6B6I';

  static const String postsTable = 'posts';
  static const String toggleLikeRpc = 'toggle_like';

  // ---------------------------------------------------------------------
  // Hardcoded user (per spec — no auth flow in this app)
  // ---------------------------------------------------------------------

  static const String userId = 'user_123';

  // ---------------------------------------------------------------------
  // Pagination
  // ---------------------------------------------------------------------

  /// Number of posts fetched per page.
  static const int pageSize = 10;

  /// When the scroll position is within this many pixels of the bottom,
  /// the next page is prefetched. Triggering slightly *before* the end
  /// (rather than exactly at the end) hides network latency from the
  /// user — by the time they reach the bottom, the next page has
  /// usually already arrived.
  static const double prefetchScrollThreshold = 600.0;

  // ---------------------------------------------------------------------
  // Image cache sizing
  // ---------------------------------------------------------------------

  /// The feed renders thumbnails inside a square-ish card roughly this
  /// many logical pixels wide. We decode network images down to this
  /// resolution (via memCacheWidth) instead of decoding them at full
  /// resolution and only displaying them small.
  ///
  /// Flutter's image cache stores *decoded* bitmaps in RAM, not the
  /// compressed bytes. A 4000x4000 JPEG decodes to a ~64MB raw bitmap
  /// (4000 * 4000 * 4 bytes per pixel) even if it's displayed in a
  /// 300x300 box. Scrolling through 20 such posts could allocate over
  /// 1GB of decoded image memory and crash on lower-end devices.
  /// Constraining memCacheWidth forces the decoder to produce a bitmap
  /// close to the actual rendered size instead.
  static const int feedThumbCacheWidth = 300;

  /// Cache width used for the "mobile" resolution image shown on the
  /// detail screen. Larger than the feed thumbnail, but still far
  /// below the raw/original resolution.
  static const int detailMobileCacheWidth = 1080;

  // ---------------------------------------------------------------------
  // Like button debounce
  // ---------------------------------------------------------------------

  /// Window during which rapid repeated taps on the like button are
  /// coalesced into a single network call. The UI updates instantly on
  /// every tap; only the network sync is delayed/collapsed.
  static const Duration likeDebounceDuration = Duration(milliseconds: 600);
}
