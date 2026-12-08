import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../utils/haptics.dart';
import '../utils/pinterest_theme.dart';
import '../utils/settings.dart';
import 'premium_motion.dart';

/// Shared full-screen Hero preview modal with blurred backdrop and target picker.
Future<void> showWallpaperPreviewModal({
  required BuildContext context,
  required Map<String, dynamic> pin,
  required String heroTag,
  required bool isActive,
  required String currentScreenTarget,
  required Future<void> Function(String target) onApplyTarget,
  bool canDelete = false,
  Future<void> Function()? onDeletePin,
}) async {
  HapticEngine.pop();
  final imageUrl = pin['image_url'] as String?;
  final fallbackUrl = pin['fallback_url'] as String?;
  final title = (pin['title'] as String?)?.trim().isNotEmpty == true
      ? pin['title'] as String
      : 'Pinterest Wallpaper';

  await showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close preview',
    barrierColor: Colors.black.withOpacity(0.82),
    transitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (dialogCtx, anim1, anim2) {
      return _WallpaperPreviewModalBody(
        pin: pin,
        heroTag: heroTag,
        imageUrl: imageUrl,
        fallbackUrl: fallbackUrl,
        title: title,
        isActive: isActive,
        currentScreenTarget: currentScreenTarget,
        onApplyTarget: onApplyTarget,
        canDelete: canDelete,
        onDeletePin: onDeletePin,
      );
    },
    transitionBuilder: (ctx, anim, secAnim, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
}

class _WallpaperPreviewModalBody extends StatefulWidget {
  final Map<String, dynamic> pin;
  final String heroTag;
  final String? imageUrl;
  final String? fallbackUrl;
  final String title;
  final bool isActive;
  final String currentScreenTarget;
  final Future<void> Function(String target) onApplyTarget;
  final bool canDelete;
  final Future<void> Function()? onDeletePin;

  const _WallpaperPreviewModalBody({
    required this.pin,
    required this.heroTag,
    required this.imageUrl,
    required this.fallbackUrl,
    required this.title,
    required this.isActive,
    required this.currentScreenTarget,
    required this.onApplyTarget,
    required this.canDelete,
    this.onDeletePin,
  });

  @override
  State<_WallpaperPreviewModalBody> createState() =>
      _WallpaperPreviewModalBodyState();
}

class _WallpaperPreviewModalBodyState extends State<_WallpaperPreviewModalBody> {
  bool _isApplying = false;

  Future<void> _handleApply(String target) async {
    if (_isApplying) return;
    setState(() => _isApplying = true);
    HapticEngine.confirm();
    try {
      await widget.onApplyTarget(target);
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _isApplying = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final topInset = MediaQuery.of(context).padding.top;

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        fit: StackFit.expand,
        children: [
          BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
            child: const SizedBox.expand(),
          ),
          SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, topInset > 0 ? 8 : 16, 16, bottomInset + 16),
              child: Column(
                children: [
                  // Top Bar
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      BouncyTap(
                        onTap: () => Navigator.of(context).pop(),
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.14),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white.withOpacity(0.22)),
                          ),
                          child: const Icon(Icons.close_rounded, color: Colors.white),
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            widget.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      if (widget.canDelete && widget.onDeletePin != null)
                        BouncyTap(
                          onTap: () async {
                            Navigator.of(context).pop();
                            await widget.onDeletePin!();
                          },
                          child: Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: Colors.red.withOpacity(0.22),
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.redAccent.withOpacity(0.4)),
                            ),
                            child: const Icon(Icons.delete_outline_rounded, color: Colors.white, size: 20),
                          ),
                        )
                      else
                        const SizedBox(width: 42),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Hero Wallpaper Preview
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(28),
                      child: Hero(
                        tag: widget.heroTag,
                        child: widget.imageUrl == null
                            ? const Center(
                                child: Icon(Icons.broken_image_rounded, color: Colors.white54, size: 48),
                              )
                            : Image.network(
                                widget.imageUrl!,
                                headers: const {
                                  'User-Agent':
                                      'Mozilla/5.0 (Linux; Android 10; Mobile) AppleWebKit/537.36'
                                },
                                fit: BoxFit.contain,
                                errorBuilder: (_, __, ___) {
                                  if (widget.fallbackUrl != null &&
                                      widget.fallbackUrl != widget.imageUrl) {
                                    return Image.network(
                                      widget.fallbackUrl!,
                                      fit: BoxFit.contain,
                                    );
                                  }
                                  return const Center(
                                    child: Icon(Icons.broken_image_rounded,
                                        color: Colors.white54, size: 48),
                                  );
                                },
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Bottom Target Action Pills
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.55),
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: Colors.white.withOpacity(0.14)),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _isApplying
                              ? 'Applying wallpaper...'
                              : widget.isActive
                                  ? 'Currently active — tap to re-apply'
                                  : 'Choose where to apply',
                          style: GoogleFonts.inter(
                            color: Colors.white70,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            _targetActionButton(
                              icon: Icons.home_rounded,
                              label: 'Home',
                              isPreferred: widget.currentScreenTarget == 'home',
                              onTap: () => _handleApply('home'),
                            ),
                            const SizedBox(width: 8),
                            _targetActionButton(
                              icon: Icons.lock_outline_rounded,
                              label: 'Lock',
                              isPreferred: widget.currentScreenTarget == 'lock',
                              onTap: () => _handleApply('lock'),
                            ),
                            const SizedBox(width: 8),
                            _targetActionButton(
                              icon: Icons.devices_rounded,
                              label: 'Both',
                              isPreferred: widget.currentScreenTarget == 'both',
                              highlightPrimary: true,
                              onTap: () => _handleApply('both'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _targetActionButton({
    required IconData icon,
    required String label,
    required bool isPreferred,
    bool highlightPrimary = false,
    required VoidCallback onTap,
  }) {
    final bg = highlightPrimary
        ? PinterestTheme.primary
        : isPreferred
            ? Colors.white.withOpacity(0.24)
            : Colors.white.withOpacity(0.12);

    return Expanded(
      child: BouncyTap(
        onTap: _isApplying ? null : onTap,
        child: Container(
          height: 46,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(PinterestTheme.radiusFull),
            border: Border.all(
              color: isPreferred ? Colors.white.withOpacity(0.4) : Colors.white.withOpacity(0.14),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (_isApplying && highlightPrimary)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              else
                Icon(icon, color: Colors.white, size: 17),
              const SizedBox(width: 6),
              Text(
                label,
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
