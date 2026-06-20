# High Performance Feed

An Instagram-style infinite-scroll feed built with **Flutter**, **Riverpod**, and **Supabase**, designed around three goals: low memory usage, smooth scrolling, and instant-feeling interactions.

## Project Structure

```
lib/
├── main.dart                  # App entry point, Supabase init, ProviderScope
├── models/
│   └── post.dart              # Immutable Post model
├── services/
│   └── supabase_service.dart  # All raw Supabase calls live here
├── providers/
│   ├── feed_provider.dart     # Pagination state (AsyncNotifier)
│   └── like_provider.dart     # Optimistic like + debounce logic
├── screens/
│   ├── feed_screen.dart       # Infinite list, pull-to-refresh
│   └── detail_screen.dart     # Hero transition, progressive image loading
├── widgets/
│   ├── post_card.dart         # RepaintBoundary + thumbnail card
│   └── like_button.dart       # Heart icon, selective rebuilds
└── constants/
    └── app_constants.dart     # Tunable knobs (page size, cache widths, etc.)
```

## Setup

### 1. Install dependencies

```bash
flutter pub get
```

### 2. Configure Supabase

Open `lib/constants/app_constants.dart` and set:

```dart
static const String supabaseUrl = 'https://YOUR_PROJECT_REF.supabase.co';
static const String supabaseAnonKey = 'YOUR_SUPABASE_ANON_KEY';
```

Both values are in your Supabase project's **Settings → API** page.

### 3. Backend requirements

This app assumes the backend already exists with:

**Table `posts`**
| column | type |
|---|---|
| `id` | uuid / text |
| `created_at` | timestamp |
| `media_thumb_url` | text |
| `media_mobile_url` | text |
| `media_raw_url` | text |
| `like_count` | int |

**RPC `toggle_like(post_id, user_id)`**
Should flip the like for that user/post and return the updated `like_count` (as a raw int or as `{ "like_count": n }`). If your RPC returns `void`, the app still works correctly — it just trusts its own optimistic count instead of reconciling with the server.

Row Level Security: make sure `SELECT` on `posts` and `EXECUTE` on the RPC are permitted for the anon role, since this app uses a single hardcoded `user_id` ("user_123") with no auth flow.

### 4. Run

```bash
flutter run
```

## Architecture Notes

### Pagination — `FeedNotifier` (AsyncNotifier)

The feed is modeled as one `AsyncNotifier<FeedState>`, where `FeedState` holds the flattened list of posts plus `nextPage`/`hasMore` bookkeeping. This is deliberately different from re-running the whole `build()` per page:

- **Initial load** goes through the normal `AsyncValue` loading/error/data states, so the screen can show a spinner or error UI for free.
- **Loading page 2+** does *not* touch the top-level `AsyncValue` — it flips `FeedState.isLoadingMore` instead. This means scrolling to the bottom shows a small inline spinner in the list footer, not a jarring full-screen loading state that would scroll the user back to the top.
- **Pull-to-refresh** explicitly resets to page 0 and replaces the list.

### Optimistic likes + debounce — `LikeController`

Each post gets its own `LikeController` via `Provider.autoDispose.family<LikeController, String>(postId)`. Per tap:

1. The UI updates immediately (flip `isLikedByMe`, adjust `likeCount`) — no `await` before this happens.
2. A debounce timer (600ms) is restarted on every tap. Only once tapping pauses does the actual `toggle_like` RPC fire.
3. If the user taps like → unlike → like rapidly, only the **final intended state** is sent to the server — not three separate calls — which also sidesteps race conditions from overlapping requests.
4. If the RPC fails, the optimistic change is rolled back and a SnackBar appears.
5. `autoDispose` ensures the debounce timer for a post is cleaned up once its card scrolls far enough off-screen that nothing references it anymore.

This satisfies "user taps 15 times in 2 seconds" without firing 15 requests, while the UI never feels like it's waiting on anything.

### Memory optimization

The feed list only ever requests `media_thumb_url`, never `media_mobile_url` or `media_raw_url`. On top of that, `CachedNetworkImage` is given an explicit `memCacheWidth` matching the actual rendered size of the card (300px). Without this, the image decoder would decode the network image at its *native* resolution and cache that full-size bitmap in RAM — even though it's only ever displayed at 300px wide. A handful of large images decoded at full size can blow past hundreds of MB of memory on a long scrolling session; constraining `memCacheWidth` keeps the decoded bitmaps proportional to what's actually on screen.

### RepaintBoundary

Every `PostCard` is wrapped in its own `RepaintBoundary`. Without it, animating something inside one card (the like button's scale animation, an image fade-in) would force Flutter to re-rasterize the entire visible portion of the list on every animation frame. With it, each card gets its own compositing layer, so animating one card's like icon only repaints that card.

### Hero transition + progressive image loading (detail screen)

Tapping a card triggers a `Hero` animation using the post's `id` as the tag, shared between `PostCard` and `DetailScreen`. On the detail screen:

1. The thumbnail (already cached from the feed) is shown instantly via the Hero.
2. `media_mobile_url` is fetched in the background.
3. Once it has decoded, it's cross-faded in over the thumbnail using `AnimatedOpacity`, so there's never a blank frame between the two images.
4. `media_raw_url` is **never** fetched automatically. It's only requested when the user taps "Download High Resolution," at which point it's precached via `precacheImage`.

### Riverpod rebuild discipline

`LikeButton` uses `ref.watch(feedProvider.select(...))` to read only `isLikedByMe` and `likeCount` for its specific post id. This means tapping a like button — or a new page of posts loading in — does not rebuild every `LikeButton` in the list, only the one(s) whose underlying values actually changed.

## Known simplifications

- Per-user "did I like this" state is tracked client-side rather than via a dedicated likes table, since the given schema doesn't expose one. If your backend does track per-user likes, swap `Post.isLikedByMe`'s default to come from that join/view.
- Pagination is offset-based (`range()`), which is simple and fine at this scale. For very large feeds, a cursor on `created_at` would scale better.
