import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import '../services/ad_service.dart';
import '../utils/pinterest_theme.dart';

enum AdWindowStyle {
  adaptiveBanner,
  feedInlineCard,
}

/// Premium theme-adaptive AdMob ad window with zero layout shift and Ad-Free Pass support.
class AdBannerWidget extends StatefulWidget {
  final AdWindowStyle style;
  final EdgeInsetsGeometry? margin;

  const AdBannerWidget({
    super.key,
    this.style = AdWindowStyle.adaptiveBanner,
    this.margin,
  });

  @override
  State<AdBannerWidget> createState() => _AdBannerWidgetState();
}

class _AdBannerWidgetState extends State<AdBannerWidget> {
  BannerAd? _bannerAd;
  bool _isLoaded = false;
  int? _loadedWidth;

  @override
  void dispose() {
    _bannerAd?.dispose();
    super.dispose();
  }

  Future<void> _loadForWidth(int width) async {
    if (_loadedWidth == width && _bannerAd != null) return;
    _loadedWidth = width;

    AdSize adSize = AdSize.banner;
    if (widget.style == AdWindowStyle.feedInlineCard) {
      adSize = width >= 300 ? AdSize.largeBanner : AdSize.banner;
    } else {
      final adaptive = await AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(width);
      if (adaptive != null) {
        adSize = adaptive;
      }
    }

    if (!mounted) return;
    _bannerAd?.dispose();
    _bannerAd = BannerAd(
      adUnitId: AdService.bannerAdUnitId,
      request: const AdRequest(),
      size: adSize,
      listener: BannerAdListener(
        onAdLoaded: (Ad ad) {
          if (mounted) setState(() => _isLoaded = true);
        },
        onAdFailedToLoad: (Ad ad, LoadAdError error) {
          ad.dispose();
          if (mounted) {
            setState(() {
              _bannerAd = null;
              _isLoaded = false;
            });
          }
          debugPrint('[AdBannerWidget] Failed to load banner ad: $error');
        },
      ),
    )..load();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: AdService.instance.adFreeNotifier,
      builder: (context, isAdFree, _) {
        if (isAdFree) {
          return const SizedBox.shrink();
        }

        return LayoutBuilder(
          builder: (context, constraints) {
            final maxWidth = constraints.maxWidth.isFinite && constraints.maxWidth > 0
                ? constraints.maxWidth.floor() - 24
                : 320;
            if (maxWidth >= 200 && _loadedWidth != maxWidth) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) _loadForWidth(maxWidth);
              });
            }

            return AnimatedSize(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              child: (!_isLoaded || _bannerAd == null)
                  ? const SizedBox.shrink()
                  : AnimatedOpacity(
                      opacity: _isLoaded ? 1.0 : 0.0,
                      duration: const Duration(milliseconds: 280),
                      child: Container(
                        margin: widget.margin ?? EdgeInsets.zero,
                        padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                        decoration: BoxDecoration(
                          color: PinterestTheme.getSurfaceCard(context),
                          borderRadius: BorderRadius.circular(PinterestTheme.radiusMd),
                          border: Border.all(
                            color: PinterestTheme.getHairlineSoft(context),
                            width: 1,
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: PinterestTheme.getSecondaryBg(context),
                                    borderRadius: BorderRadius.circular(PinterestTheme.radiusFull),
                                  ),
                                  child: Text(
                                    'SPONSORED',
                                    style: GoogleFonts.inter(
                                      color: PinterestTheme.getMute(context),
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.7,
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.auto_awesome_rounded,
                                  size: 13,
                                  color: PinterestTheme.getAsh(context),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(PinterestTheme.radiusSm),
                              child: SizedBox(
                                width: _bannerAd!.size.width.toDouble(),
                                height: _bannerAd!.size.height.toDouble(),
                                child: AdWidget(ad: _bannerAd!),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
            );
          },
        );
      },
    );
  }
}
