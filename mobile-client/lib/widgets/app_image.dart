import 'package:flutter/material.dart';
import '../utils/pinterest_theme.dart';
import 'premium_motion.dart';

/// Renders a bundled asset image (path starting with "assets/") or a network
/// image. Uses a small decode size (cacheWidth) so big Pinterest originals do
/// not cause jank or out-of-memory freezes while scrolling.
class AppImage extends StatelessWidget {
  final String? url;
  final String? fallbackUrl;
  final BoxFit fit;
  final bool showShimmer;
  final int? cacheWidth;

  const AppImage({
    super.key,
    required this.url,
    this.fallbackUrl,
    this.fit = BoxFit.cover,
    this.showShimmer = true,
    this.cacheWidth,
  });

  static bool isAsset(String? u) => u != null && u.startsWith('assets/');

  static const Map<String, String> _headers = {
    'User-Agent':
        'Mozilla/5.0 (Linux; Android 10; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36',
  };

  Widget _broken() => const Center(
        child: Icon(
          Icons.broken_image_rounded,
          color: PinterestTheme.mute,
          size: 32,
        ),
      );

  @override
  Widget build(BuildContext context) {
    final primary = url;
    if (primary == null || primary.isEmpty) return _broken();

    if (isAsset(primary)) {
      return Image.asset(
        primary,
        fit: fit,
        cacheWidth: cacheWidth,
        errorBuilder: (_, __, ___) => _broken(),
      );
    }

    return Image.network(
      primary,
      headers: _headers,
      fit: fit,
      cacheWidth: cacheWidth,
      loadingBuilder: (ctx, child, progress) {
        if (progress == null || !showShimmer) return child;
        return const ShimmerBox(borderRadius: 0);
      },
      errorBuilder: (ctx, err, stack) {
        if (fallbackUrl != null &&
            fallbackUrl != primary &&
            !isAsset(fallbackUrl)) {
          return Image.network(
            fallbackUrl!,
            headers: _headers,
            fit: fit,
            cacheWidth: cacheWidth,
            loadingBuilder: (ctx, child, progress) {
              if (progress == null || !showShimmer) return child;
              return const ShimmerBox(borderRadius: 0);
            },
            errorBuilder: (_, __, ___) => _broken(),
          );
        }
        return _broken();
      },
    );
  }
}
