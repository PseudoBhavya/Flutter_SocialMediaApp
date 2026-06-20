import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../constants/app_constants.dart';
import '../models/post.dart';

/// Full-screen detail view, reached via a Hero transition from the
/// feed's thumbnail.
///
/// Image loading strategy (per spec):
///   1. Show the already-cached thumbnail immediately (zero network
///      wait — it's the same image the feed just displayed, and
///      CachedNetworkImage's disk/memory cache means this is instant).
///   2. Kick off a fetch of `media_mobile_url` in the background.
///   3. Cross-fade from thumbnail to the mobile-resolution image once
///      it's ready.
///   4. `media_raw_url` is NEVER fetched automatically — only after
///      the user explicitly taps "Download High Resolution".
class DetailScreen extends StatefulWidget {
  const DetailScreen({super.key, required this.post});

  final Post post;

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  bool _mobileImageReady = false;
  bool _isDownloadingRaw = false;
  bool _rawDownloaded = false;

  @override
  Widget build(BuildContext context) {
    final post = widget.post;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      extendBodyBehindAppBar: true,
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: Hero(
                tag: post.id,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Step 1: thumbnail, visible immediately via Hero.
                    CachedNetworkImage(
                      imageUrl: post.mediaThumbUrl,
                      fit: BoxFit.contain,
                      memCacheWidth: AppConstants.feedThumbCacheWidth,
                    ),
                    // Step 2 + 3: mobile-resolution image fades in once
                    // it has finished loading, sitting on top of the
                    // thumbnail so the transition never shows a blank
                    // frame.
                    AnimatedOpacity(
                      opacity: _mobileImageReady ? 1.0 : 0.0,
                      duration: const Duration(milliseconds: 350),
                      curve: Curves.easeOut,
                      child: CachedNetworkImage(
                        imageUrl: post.mediaMobileUrl,
                        fit: BoxFit.contain,
                        memCacheWidth: AppConstants.detailMobileCacheWidth,
                        // Fires once the mobile image has actually
                        // decoded and is ready to paint — that's the
                        // correct moment to start the fade, rather
                        // than guessing with a fixed delay.
                        imageBuilder: (context, imageProvider) {
                          if (!_mobileImageReady) {
                            // Defer the setState to after this frame to
                            // avoid calling it mid-build.
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              if (mounted) {
                                setState(() => _mobileImageReady = true);
                              }
                            });
                          }
                          return Image(image: imageProvider, fit: BoxFit.contain);
                        },
                        placeholder: (context, url) => const SizedBox.shrink(),
                        errorWidget: (context, url, error) =>
                            const SizedBox.shrink(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            _DownloadBar(
              isDownloading: _isDownloadingRaw,
              isDownloaded: _rawDownloaded,
              onDownload: () => _downloadRaw(context, post),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _downloadRaw(BuildContext context, Post post) async {
    if (_isDownloadingRaw || _rawDownloaded) return;

    setState(() => _isDownloadingRaw = true);

    try {
      // Step: only now — after explicit user action — do we touch
      // media_raw_url. We precache it through Flutter's image cache so
      // it's ready instantly if the user views it; in a real app you
      // might instead save bytes to disk/gallery here.
      final provider = CachedNetworkImageProvider(post.mediaRawUrl);
      await precacheImage(provider, context);

      if (!mounted) return;
      setState(() {
        _isDownloadingRaw = false;
        _rawDownloaded = true;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('High resolution image downloaded'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _isDownloadingRaw = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Download failed. Please try again.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }
}

class _DownloadBar extends StatelessWidget {
  const _DownloadBar({
    required this.isDownloading,
    required this.isDownloaded,
    required this.onDownload,
  });

  final bool isDownloading;
  final bool isDownloaded;
  final VoidCallback onDownload;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      color: Colors.black,
      child: FilledButton.icon(
        onPressed: isDownloading || isDownloaded ? null : onDownload,
        icon: isDownloading
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Icon(isDownloaded ? Icons.check : Icons.download_rounded),
        label: Text(
          isDownloaded
              ? 'Downloaded'
              : isDownloading
                  ? 'Downloading…'
                  : 'Download High Resolution',
        ),
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
        ),
      ),
    );
  }
}
