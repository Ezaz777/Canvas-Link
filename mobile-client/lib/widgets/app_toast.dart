import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../utils/haptics.dart';
import '../utils/pinterest_theme.dart';

enum AppToastType { success, info, error }

/// Sleek, Dynamic-Island-style frosted top pill notification that matches
/// the app's Light / Dark / AMOLED theme and never collides with the floating nav bar.
class AppToast {
  static OverlayEntry? _activeEntry;
  static Timer? _dismissTimer;

  static void show(
    BuildContext context, {
    required String message,
    AppToastType type = AppToastType.success,
    IconData? icon,
    Duration duration = const Duration(milliseconds: 2400),
    bool triggerHaptic = true,
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    _dismissTimer?.cancel();
    _activeEntry?.remove();
    _activeEntry = null;

    if (triggerHaptic) {
      switch (type) {
        case AppToastType.success:
          HapticEngine.confirm();
          break;
        case AppToastType.info:
          HapticEngine.pop();
          break;
        case AppToastType.error:
          HapticEngine.warning();
          break;
      }
    }

    late OverlayEntry entry;
    final key = GlobalKey<_AppToastPillState>();

    entry = OverlayEntry(
      builder: (_) => _AppToastPill(
        key: key,
        message: message,
        type: type,
        icon: icon,
        onDismissed: () {
          if (_activeEntry == entry) {
            _activeEntry?.remove();
            _activeEntry = null;
          }
        },
      ),
    );

    _activeEntry = entry;
    overlay.insert(entry);

    _dismissTimer = Timer(duration, () {
      key.currentState?.dismiss();
    });
  }
}

class _AppToastPill extends StatefulWidget {
  final String message;
  final AppToastType type;
  final IconData? icon;
  final VoidCallback onDismissed;

  const _AppToastPill({
    super.key,
    required this.message,
    required this.type,
    required this.icon,
    required this.onDismissed,
  });

  @override
  State<_AppToastPill> createState() => _AppToastPillState();
}

class _AppToastPillState extends State<_AppToastPill>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _slide;
  late final Animation<double> _fade;
  late final Animation<double> _scale;
  bool _isDismissing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
      reverseDuration: const Duration(milliseconds: 220),
    );
    _slide = Tween<Offset>(
      begin: const Offset(0, -1.1),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOutBack,
        reverseCurve: Curves.easeInCubic,
      ),
    );
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _scale = Tween<double>(begin: 0.92, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
    );
    _controller.forward();
  }

  Future<void> dismiss() async {
    if (_isDismissing || !mounted) return;
    _isDismissing = true;
    await _controller.reverse();
    if (mounted) widget.onDismissed();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.of(context).padding.top;
    final isDark = PinterestTheme.isDark(context);
    final isAmoled = PinterestTheme.isAmoled(context);

    final pillBg = isAmoled
        ? const Color(0xEB101014)
        : isDark
            ? const Color(0xEB1D1E24)
            : const Color(0xF0FFFFFF);
    final borderColor = isDark
        ? Colors.white.withOpacity(0.14)
        : Colors.black.withOpacity(0.08);
    final textColor = PinterestTheme.getInk(context);

    Color badgeColor;
    IconData defaultIcon;
    switch (widget.type) {
      case AppToastType.success:
        badgeColor = PinterestTheme.primary;
        defaultIcon = Icons.check_rounded;
        break;
      case AppToastType.info:
        badgeColor = isDark ? const Color(0xFF38BDF8) : PinterestTheme.charcoal;
        defaultIcon = Icons.auto_awesome_rounded;
        break;
      case AppToastType.error:
        badgeColor = PinterestTheme.error;
        defaultIcon = Icons.priority_high_rounded;
        break;
    }

    return Positioned(
      top: topInset + 10,
      left: 16,
      right: 16,
      child: Material(
        type: MaterialType.transparency,
        child: GestureDetector(
          onVerticalDragEnd: (details) {
            if ((details.primaryVelocity ?? 0) < -120) {
              HapticEngine.tick();
              dismiss();
            }
          },
          onTap: () {
            HapticEngine.tick();
            dismiss();
          },
          child: SlideTransition(
            position: _slide,
            child: FadeTransition(
              opacity: _fade,
              child: ScaleTransition(
                scale: _scale,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(PinterestTheme.radiusFull),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(isDark ? 0.55 : 0.14),
                            blurRadius: 24,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(PinterestTheme.radiusFull),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 10),
                            decoration: BoxDecoration(
                              color: pillBg,
                              borderRadius:
                                  BorderRadius.circular(PinterestTheme.radiusFull),
                              border: Border.all(color: borderColor, width: 1),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 26,
                                  height: 26,
                                  decoration: BoxDecoration(
                                    color: badgeColor,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    widget.icon ?? defaultIcon,
                                    color: Colors.white,
                                    size: 15,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Flexible(
                                  child: Text(
                                    widget.message,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: GoogleFonts.inter(
                                      color: textColor,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.1,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
