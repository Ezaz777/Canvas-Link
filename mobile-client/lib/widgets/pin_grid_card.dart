import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../utils/pinterest_theme.dart';
import 'premium_motion.dart';

/// Tactile 2-column rounded wallpaper card inspired by Backdrops & Pinterest.
class PinGridCard extends StatelessWidget {
  final Map<String, dynamic> pin;
  final int index;
  final bool isActive;
  final String heroPrefix;
  final VoidCallback onTap;
  final VoidCallback onQuickSet;

  const PinGridCard({
    super.key,
    required this.pin,
    required this.index,
    required this.isActive,
    required this.heroPrefix,
    required this.onTap,
    required this.onQuickSet,
  });

  @override
  Widget build(BuildContext context) {
    final isFlagged = pin['is_flagged'] == true;
    final imageUrl = pin['image_url'] as String?;
    final fallbackUrl = pin['fallback_url'] as String?;
    final title = (pin['title'] as String?)?.trim().isNotEmpty == true
        ? pin['title'] as String
        : 'Wallpaper #${index + 1}';
    final pinId = pin['id']?.toString() ?? '$index';

    return StaggeredEntrance(
      index: index,
      child: BouncyTap(
        pressedScale: 0.95,
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: PinterestTheme.getSurfaceCard(context),
            borderRadius: BorderRadius.circular(PinterestTheme.radiusMd),
            border: Border.all(
              color: isActive
                  ? PinterestTheme.primary
                  : PinterestTheme.getHairlineSoft(context),
              width: isActive ? 2.0 : 1.0,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(PinterestTheme.radiusMd - 1),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Hero(
                  tag: 'pin_${heroPrefix}_$pinId',
                  child: imageUrl == null
                      ? const Center(
                          child: Icon(Icons.broken_image_rounded,
                              color: PinterestTheme.mute),
                        )
                      : Image.network(
                          imageUrl,
                          headers: const {
                            'User-Agent':
                                'Mozilla/5.0 (Linux; Android 10; Mobile) AppleWebKit/537.36'
                          },
                          fit: BoxFit.cover,
                          loadingBuilder: (ctx, child, progress) {
                            if (progress == null) return child;
                            return const ShimmerBox(borderRadius: 0);
                          },
                          errorBuilder: (ctx, err, stack) {
                            if (fallbackUrl != null &&
                                fallbackUrl != imageUrl) {
                              return Image.network(
                                fallbackUrl,
                                headers: const {
                                  'User-Agent':
                                      'Mozilla/5.0 (Linux; Android 10; Mobile) AppleWebKit/537.36'
                                },
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const Center(
                                  child: Icon(Icons.broken_image_rounded,
                                      color: PinterestTheme.mute),
                                ),
                              );
                            }
                            return const Center(
                              child: Icon(Icons.broken_image_rounded,
                                  color: PinterestTheme.mute),
                            );
                          },
                        ),
                ),

                // Bottom frosted gradient footer (Backdrops card style)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(10, 26, 10, 10),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withOpacity(0.78),
                        ],
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.inter(
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                isActive
                                    ? 'Active now'
                                    : isFlagged
                                        ? 'Shown before'
                                        : 'Unseen pin',
                                style: GoogleFonts.inter(
                                  color: isActive
                                      ? const Color(0xFFFF7A8A)
                                      : Colors.white70,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        BouncyTap(
                          pressedScale: 0.86,
                          onTap: onQuickSet,
                          child: Container(
                            width: 32,
                            height: 32,
                            decoration: BoxDecoration(
                              color: isActive
                                  ? PinterestTheme.primary
                                  : Colors.white.withOpacity(0.22),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withOpacity(0.35),
                                width: 1,
                              ),
                            ),
                            child: Icon(
                              isActive
                                  ? Icons.check_rounded
                                  : Icons.wallpaper_rounded,
                              color: Colors.white,
                              size: 16,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Top-left status pill
                if (isActive || !isFlagged)
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: isActive
                            ? PinterestTheme.primary.withOpacity(0.92)
                            : Colors.black.withOpacity(0.55),
                        borderRadius:
                            BorderRadius.circular(PinterestTheme.radiusFull),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isActive) ...[
                            const PulsingDot(color: Colors.white, size: 5),
                            const SizedBox(width: 5),
                          ],
                          Text(
                            isActive ? 'ACTIVE' : 'NEW',
                            style: GoogleFonts.inter(
                              color: Colors.white,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
