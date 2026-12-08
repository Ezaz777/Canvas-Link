import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../utils/haptics.dart';
import '../utils/pinterest_theme.dart';
import '../utils/settings.dart';
import 'premium_motion.dart';

/// Backdrops-inspired horizontal "peek" carousel where the active card sits centered
/// and neighboring wallpapers peek in from both edges with smooth scale & depth parallax.
class PeekWallpaperCarousel extends StatelessWidget {
  final PageController controller;
  final List<Map<String, dynamic>> pins;
  final int currentIndex;
  final int activeWallpaperIndex;
  final String? currentDate;
  final String? fallbackImageUrl;
  final String screenTarget;
  final bool isApplyingPin;
  final ValueChanged<int> onPageChanged;
  final ValueChanged<Map<String, dynamic>> onTapPin;
  final ValueChanged<Map<String, dynamic>> onSetWallpaper;
  final AnimationController burstController;
  final Animation<double> burstScale;
  final Animation<double> burstFade;

  const PeekWallpaperCarousel({
    super.key,
    required this.controller,
    required this.pins,
    required this.currentIndex,
    required this.activeWallpaperIndex,
    required this.currentDate,
    required this.fallbackImageUrl,
    required this.screenTarget,
    required this.isApplyingPin,
    required this.onPageChanged,
    required this.onTapPin,
    required this.onSetWallpaper,
    required this.burstController,
    required this.burstScale,
    required this.burstFade,
  });

  @override
  Widget build(BuildContext context) {
    final totalCount = pins.isNotEmpty ? pins.length : 1;
    final safeCurrent = currentIndex.clamp(0, totalCount - 1);
    final isDark = PinterestTheme.isDark(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 310,
          child: Stack(
            alignment: Alignment.center,
            children: [
              PageView.builder(
                controller: controller,
                physics: const BouncingScrollPhysics(),
                itemCount: totalCount,
                onPageChanged: (idx) {
                  HapticEngine.tick();
                  onPageChanged(idx);
                },
                itemBuilder: (context, index) {
                  final pin = pins.isNotEmpty ? pins[index] : null;
                  final imageUrl = pin != null
                      ? (pin['image_url'] as String?)
                      : fallbackImageUrl;
                  final fallbackUrl =
                      pin != null ? (pin['fallback_url'] as String?) : null;
                  final isActive = index == activeWallpaperIndex;
                  final isCentered = index == safeCurrent;
                  final title = pin != null
                      ? ((pin['title'] as String?)?.trim().isNotEmpty == true
                          ? pin['title'] as String
                          : 'Daily Wallpaper')
                      : 'Current Wallpaper';

                  return AnimatedBuilder(
                    animation: controller,
                    builder: (context, child) {
                      double diff = 0.0;
                      if (controller.hasClients &&
                          controller.position.haveDimensions) {
                        final page = controller.page ?? safeCurrent.toDouble();
                        diff = (page - index).abs().clamp(0.0, 1.0);
                      } else {
                        diff = (safeCurrent - index).abs().clamp(0.0, 1.0).toDouble();
                      }

                      final scale = 1.0 - (diff * 0.12);
                      final translateY = diff * 12.0;
                      final opacity = 1.0 - (diff * 0.28);

                      return Transform.translate(
                        offset: Offset(0, translateY),
                        child: Transform.scale(
                          scale: scale,
                          child: Opacity(
                            opacity: opacity,
                            child: child,
                          ),
                        ),
                      );
                    },
                    child: _buildCarouselCard(
                      context: context,
                      pin: pin,
                      imageUrl: imageUrl,
                      fallbackUrl: fallbackUrl,
                      title: title,
                      isActive: isActive,
                      isCentered: isCentered,
                      index: index,
                      totalCount: totalCount,
                      isDark: isDark,
                    ),
                  );
                },
              ),

              // Central Elastic Burst Overlay on Wallpaper Set
              IgnorePointer(
                child: AnimatedBuilder(
                  animation: burstController,
                  builder: (context, _) {
                    if (burstController.value == 0.0 ||
                        burstController.value == 1.0) {
                      return const SizedBox.shrink();
                    }
                    return FadeTransition(
                      opacity: burstFade,
                      child: ScaleTransition(
                        scale: burstScale,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 26,
                            vertical: 20,
                          ),
                          decoration: BoxDecoration(
                            color: PinterestTheme.getCanvas(context),
                            borderRadius:
                                BorderRadius.circular(PinterestTheme.radiusLg),
                            border: Border.all(
                              color: PinterestTheme.getHairline(context),
                              width: 1.5,
                            ),
                            boxShadow: PinterestTheme.overlayShadow,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 48,
                                height: 48,
                                decoration: const BoxDecoration(
                                  color: PinterestTheme.primary,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.check_rounded,
                                  color: Colors.white,
                                  size: 28,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                'Wallpaper Set!',
                                style: GoogleFonts.inter(
                                  color: PinterestTheme.getInk(context),
                                  fontWeight: FontWeight.w800,
                                  fontSize: 17,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                Settings.getScreenTargetDisplayString(screenTarget),
                                style: GoogleFonts.inter(
                                  color: PinterestTheme.getMute(context),
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // Windowed Animated Dots (clean 5-dot bar matching Backdrops aesthetic)
        if (totalCount > 1) _buildWindowedDots(context, safeCurrent, totalCount),
      ],
    );
  }

  Widget _buildCarouselCard({
    required BuildContext context,
    required Map<String, dynamic>? pin,
    required String? imageUrl,
    required String? fallbackUrl,
    required String title,
    required bool isActive,
    required bool isCentered,
    required int index,
    required int totalCount,
    required bool isDark,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      child: BouncyTap(
        pressedScale: 0.97,
        onTap: pin == null ? null : () => onTapPin(pin),
        child: Container(
          decoration: BoxDecoration(
            color: PinterestTheme.getSurfaceCard(context),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: isActive && isCentered
                  ? PinterestTheme.primary
                  : PinterestTheme.getHairlineSoft(context),
              width: isActive && isCentered ? 2.0 : 1.0,
            ),
            boxShadow: isCentered
                ? [
                    BoxShadow(
                      color: Colors.black.withOpacity(isDark ? 0.45 : 0.14),
                      blurRadius: 22,
                      offset: const Offset(0, 10),
                    ),
                  ]
                : null,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (imageUrl != null)
                  Image.network(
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
                      if (fallbackUrl != null && fallbackUrl != imageUrl) {
                        return Image.network(
                          fallbackUrl,
                          headers: const {
                            'User-Agent':
                                'Mozilla/5.0 (Linux; Android 10; Mobile) AppleWebKit/537.36'
                          },
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _brokenImagePlaceholder(),
                        );
                      }
                      return _brokenImagePlaceholder();
                    },
                  )
                else
                  _brokenImagePlaceholder(),

                // Editorial contrast gradient scrim
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withOpacity(0.32),
                        Colors.transparent,
                        Colors.transparent,
                        Colors.black.withOpacity(0.72),
                      ],
                      stops: const [0.0, 0.25, 0.55, 1.0],
                    ),
                  ),
                ),

                // Top Status Pills (only emphasized on centered card)
                if (isCentered)
                  Positioned(
                    top: 12,
                    left: 12,
                    right: 12,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.55),
                            borderRadius:
                                BorderRadius.circular(PinterestTheme.radiusFull),
                            border: Border.all(
                                color: Colors.white.withOpacity(0.16)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.calendar_today_rounded,
                                color: Colors.white,
                                size: 11,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                currentDate ?? 'Today',
                                style: GoogleFonts.inter(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: isActive
                                ? PinterestTheme.primary.withOpacity(0.92)
                                : Colors.black.withOpacity(0.55),
                            borderRadius:
                                BorderRadius.circular(PinterestTheme.radiusFull),
                            border: Border.all(
                              color: isActive
                                  ? Colors.white.withOpacity(0.3)
                                  : Colors.white.withOpacity(0.16),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (isActive) ...[
                                const PulsingDot(color: Colors.white, size: 6),
                                const SizedBox(width: 6),
                              ],
                              Text(
                                isActive
                                    ? 'Active'
                                    : '${index + 1} / $totalCount',
                                style: GoogleFonts.inter(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                // Centered Hero Title & Quick Action Pill
                Positioned(
                  left: 14,
                  right: 14,
                  bottom: 14,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          shadows: const [
                            Shadow(
                              color: Colors.black54,
                              blurRadius: 10,
                            ),
                          ],
                        ),
                      ),
                      if (isCentered) ...[
                        const SizedBox(height: 10),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 240),
                          child: isActive
                              ? Container(
                                  key: const ValueKey('active_badge'),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.92),
                                    borderRadius: BorderRadius.circular(
                                        PinterestTheme.radiusFull),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.check_circle_rounded,
                                        color: PinterestTheme.primary,
                                        size: 16,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Current Wallpaper',
                                        style: GoogleFonts.inter(
                                          color: PinterestTheme.ink,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : BouncyTap(
                                  key: ValueKey('set_pill_$index'),
                                  onTap: (isApplyingPin || pin == null)
                                      ? null
                                      : () => onSetWallpaper(pin),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 9,
                                    ),
                                    decoration: BoxDecoration(
                                      color: PinterestTheme.primary,
                                      borderRadius: BorderRadius.circular(
                                          PinterestTheme.radiusFull),
                                      boxShadow: [
                                        BoxShadow(
                                          color: PinterestTheme.primary
                                              .withOpacity(0.42),
                                          blurRadius: 12,
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: isApplyingPin
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(
                                                Icons.wallpaper_rounded,
                                                size: 15,
                                                color: Colors.white,
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                'Set Wallpaper',
                                                style: GoogleFonts.inter(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: Colors.white,
                                                ),
                                              ),
                                              const SizedBox(width: 4),
                                              const Icon(
                                                Icons.keyboard_arrow_down_rounded,
                                                size: 16,
                                                color: Colors.white,
                                              ),
                                            ],
                                          ),
                                  ),
                                ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWindowedDots(BuildContext context, int activeIdx, int total) {
    const int maxDots = 5;
    int start = 0;
    if (total > maxDots) {
      start = math.max(0, math.min(activeIdx - 2, total - maxDots));
    }
    final count = math.min(total, maxDots);
    final isDark = PinterestTheme.isDark(context);

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(count, (i) {
        final actualIdx = start + i;
        final isActive = actualIdx == activeIdx;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          width: isActive ? 18 : 6,
          height: 6,
          decoration: BoxDecoration(
            color: isActive
                ? (isDark ? Colors.white : PinterestTheme.primary)
                : (isDark ? Colors.white24 : Colors.black26),
            borderRadius: BorderRadius.circular(3),
          ),
        );
      }),
    );
  }

  Widget _brokenImagePlaceholder() {
    return const Center(
      child: Icon(
        Icons.broken_image_rounded,
        color: PinterestTheme.mute,
        size: 36,
      ),
    );
  }
}
