import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/ad_service.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/wallpaper_service.dart';
import '../utils/haptics.dart';
import '../utils/local_catalog.dart';
import '../utils/pinterest_theme.dart';
import '../utils/settings.dart';
import '../utils/url_utils.dart';
import '../widgets/ad_banner_widget.dart';
import '../widgets/app_toast.dart';
import '../widgets/pin_grid_card.dart';
import '../widgets/premium_motion.dart';
import '../widgets/wallpaper_preview_dialog.dart';
import 'dashboard_screen.dart';

enum GalleryFilter { all, unseen, shown }

class BoardScreen extends StatefulWidget {
  final bool embeddedInShell;
  final VoidCallback? onOpenBoardsTab;
  final VoidCallback? onWallpaperApplied;
  final int refreshSignal;

  const BoardScreen({
    super.key,
    this.embeddedInShell = false,
    this.onOpenBoardsTab,
    this.onWallpaperApplied,
    this.refreshSignal = 0,
  });

  @override
  State<BoardScreen> createState() => _BoardScreenState();
}

class _BoardScreenState extends State<BoardScreen> {
  bool _isLoading = true;
  bool _isCuratedBoard = false;
  String? _errorMessage;
  String? _errorCode;
  String? _activePinId;
  String _screenTarget = 'both';
  List<Map<String, dynamic>> _pins = [];
  GalleryFilter _filter = GalleryFilter.all;

  @override
  void initState() {
    super.initState();
    _loadPins();
  }

  @override
  void didUpdateWidget(covariant BoardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshSignal != oldWidget.refreshSignal) {
      _loadPins();
    }
  }

  Future<void> _loadPins() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _errorCode = null;
    });

    try {
      final token = await AuthService.getToken();

      // Starter-pack (guest) mode: show bundled wallpapers, no network.
      if (token == null && await AuthService.isGuest()) {
        final activeId = await Settings.getActivePinId();
        final target = await Settings.getScreenTarget();
        final pins = LocalCatalog.pins();
        for (final p in pins) {
          p['is_flagged'] = p['id'] == activeId;
        }
        if (!mounted) return;
        setState(() {
          _pins = pins;
          _isCuratedBoard = true;
          _activePinId = activeId;
          _screenTarget = target;
          _isLoading = false;
          _errorCode = null;
          _errorMessage = null;
        });
        return;
      }

      if (token == null) {
        throw Exception('Not authenticated');
      }

      final activeId = await Settings.getActivePinId();
      final target = await Settings.getScreenTarget();
      final api = ApiService(token);
      final payload = await api.getBoardPinsPayload();
      final pins = List<Map<String, dynamic>>.from(payload['pins'] ?? []);

      if (!mounted) return;
      setState(() {
        _pins = pins;
        _isCuratedBoard = payload['is_curated_board'] == true;
        _activePinId = activeId;
        _screenTarget = target;
        _isLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _errorCode = e.code;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
        _errorCode = 'unknown';
        _isLoading = false;
      });
    }
  }

  List<Map<String, dynamic>> get _filteredPins {
    switch (_filter) {
      case GalleryFilter.unseen:
        return _pins.where((p) => p['is_flagged'] != true).toList();
      case GalleryFilter.shown:
        return _pins.where((p) => p['is_flagged'] == true).toList();
      case GalleryFilter.all:
        return _pins;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    return Scaffold(
      backgroundColor: PinterestTheme.getSurfaceSoft(context),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _buildHeader(context),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _loadPins,
                color: PinterestTheme.primary,
                backgroundColor: PinterestTheme.getCanvas(context),
                child: _buildBody(context, bottomInset),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 16, 10),
      child: Column(
        children: [
          Row(
            children: [
              if (!widget.embeddedInShell) ...[
                BouncyTap(
                  onTap: () => Navigator.of(context).pop(),
                  child: Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: PinterestTheme.getSurfaceCard(context),
                      shape: BoxShape.circle,
                      border: Border.all(color: PinterestTheme.getHairlineSoft(context)),
                    ),
                    child: Icon(Icons.arrow_back_rounded,
                        size: 20, color: PinterestTheme.getInk(context)),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Board Gallery',
                      style: GoogleFonts.inter(
                        color: PinterestTheme.getInk(context),
                        fontWeight: FontWeight.w800,
                        fontSize: 20,
                        letterSpacing: -0.5,
                      ),
                    ),
                    Text(
                      _isCuratedBoard
                          ? 'Preselected Starter Board • ${_pins.length} walls'
                          : 'Your Pinterest Board • ${_pins.length} pins',
                      style: GoogleFonts.inter(
                        color: PinterestTheme.getMute(context),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              BouncyTap(
                onTap: _loadPins,
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: PinterestTheme.getSurfaceCard(context),
                    shape: BoxShape.circle,
                    border: Border.all(color: PinterestTheme.getHairlineSoft(context)),
                  ),
                  child: Icon(Icons.refresh_rounded,
                      size: 19, color: PinterestTheme.getInk(context)),
                ),
              ),
            ],
          ),
          if (_pins.isNotEmpty) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                _filterPill(context, GalleryFilter.all, 'All (${_pins.length})'),
                const SizedBox(width: 8),
                _filterPill(
                  context,
                  GalleryFilter.unseen,
                  'Unseen (${_pins.where((p) => p['is_flagged'] != true).length})',
                ),
                const SizedBox(width: 8),
                _filterPill(
                  context,
                  GalleryFilter.shown,
                  'Shown (${_pins.where((p) => p['is_flagged'] == true).length})',
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _filterPill(BuildContext context, GalleryFilter filter, String label) {
    final isSelected = _filter == filter;
    final isDark = PinterestTheme.isDark(context);

    return Expanded(
      child: BouncyTap(
        enableHaptic: false,
        onTap: () {
          HapticEngine.tick();
          setState(() => _filter = filter);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 36,
          decoration: BoxDecoration(
            color: isSelected
                ? (isDark ? PinterestTheme.primary : PinterestTheme.ink)
                : PinterestTheme.getSurfaceCard(context),
            borderRadius: BorderRadius.circular(PinterestTheme.radiusFull),
            border: Border.all(
              color: isSelected
                  ? Colors.transparent
                  : PinterestTheme.getHairlineSoft(context),
            ),
          ),
          child: Center(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                color: isSelected ? Colors.white : PinterestTheme.getInk(context),
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context, double bottomInset) {
    if (_isLoading) {
      return GridView.builder(
        padding: EdgeInsets.fromLTRB(14, 8, 14, bottomInset + 104),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 0.68,
        ),
        itemCount: 6,
        itemBuilder: (_, __) => const ShimmerBox(),
      );
    }

    if (_errorMessage != null || _pins.isEmpty) {
      final isNoPins = _errorCode == 'no_pins_found' || _pins.isEmpty;
      final isNoBoard = _errorCode == 'no_board_selected';

      return ListView(
        padding: EdgeInsets.fromLTRB(24, 48, 24, bottomInset + 104),
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: PinterestTheme.cardDecoration(context: context, soft: true),
            child: Column(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: PinterestTheme.primary.withOpacity(0.14),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.collections_bookmark_rounded,
                    color: PinterestTheme.primary,
                    size: 30,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  isNoBoard
                      ? 'No Board Selected'
                      : isNoPins
                          ? 'No Wallpapers in Board'
                          : 'Failed to Load Gallery',
                  style: GoogleFonts.inter(
                    color: PinterestTheme.getInk(context),
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  isNoBoard
                      ? 'Pick one of your Pinterest boards or a Preselected Starter Board in the Boards tab.'
                      : isNoPins
                          ? 'Save some vertical images on Pinterest, or switch to a Starter Board.'
                          : (_errorMessage ?? 'Please try again.'),
                  style: GoogleFonts.inter(
                    color: PinterestTheme.getMute(context),
                    fontSize: 13.5,
                    height: 1.45,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 22),
                if (isNoPins && !isNoBoard) ...[
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: ElevatedButton.icon(
                      onPressed: () => launchExternalUrl(
                        context,
                        Uri.parse('https://www.pinterest.com'),
                      ),
                      icon: const Icon(Icons.open_in_new_rounded, size: 17),
                      label: const Text('Open Pinterest'),
                      style: PinterestTheme.primaryButtonStyle(context: context),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      if (widget.onOpenBoardsTab != null) {
                        widget.onOpenBoardsTab!();
                      } else {
                        Navigator.of(context)
                            .push(MaterialPageRoute(builder: (_) => const DashboardScreen()))
                            .then((_) => _loadPins());
                      }
                    },
                    icon: const Icon(Icons.layers_rounded, size: 17),
                    label: const Text('Choose a Board'),
                    style: isNoBoard
                        ? PinterestTheme.primaryButtonStyle(context: context)
                        : PinterestTheme.secondaryButtonStyle(context: context),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final filtered = _filteredPins;
    if (filtered.isEmpty) {
      return ListView(
        padding: EdgeInsets.fromLTRB(24, 48, 24, bottomInset + 104),
        children: [
          Center(
            child: Text(
              'No wallpapers match this filter.',
              style: GoogleFonts.inter(
                color: PinterestTheme.getMute(context),
                fontSize: 14,
              ),
            ),
          ),
        ],
      );
    }

    // Chunk pins into groups of 10 with clean inline AdMob window between chunks
    const int chunkSize = 10;
    final List<Widget> slivers = [];
    for (int start = 0; start < filtered.length; start += chunkSize) {
      final end = (start + chunkSize < filtered.length) ? start + chunkSize : filtered.length;
      final chunk = filtered.sublist(start, end);

      slivers.add(
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.68,
            ),
            delegate: SliverChildBuilderDelegate(
              (ctx, idx) {
                final pin = chunk[idx];
                final pinId = pin['id']?.toString() ?? '${start + idx}';
                final isActive = _activePinId != null && pinId == _activePinId;
                return PinGridCard(
                  pin: pin,
                  index: start + idx,
                  isActive: isActive,
                  heroPrefix: 'gallery',
                  onTap: () => _openPinModal(pin),
                  onQuickSet: () => _openPinModal(pin),
                );
              },
              childCount: chunk.length,
            ),
          ),
        ),
      );

      if (end < filtered.length || (start == 0 && filtered.length >= 4)) {
        slivers.add(
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(14, 14, 14, 14),
              child: AdBannerWidget(style: AdWindowStyle.feedInlineCard),
            ),
          ),
        );
      }
    }

    slivers.add(
      SliverToBoxAdapter(child: SizedBox(height: bottomInset + 104)),
    );

    return CustomScrollView(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: slivers,
    );
  }

  void _openPinModal(Map<String, dynamic> pin) {
    final pinId = pin['id']?.toString() ?? '0';
    final isActive = _activePinId != null && pinId == _activePinId;
    final isLocal = LocalCatalog.isLocalImage(pin['image_url'] as String?);
    final canDelete = !_isCuratedBoard && !isLocal && !pinId.startsWith('cp_');

    showWallpaperPreviewModal(
      context: context,
      pin: pin,
      heroTag: 'pin_gallery_$pinId',
      isActive: isActive,
      currentScreenTarget: _screenTarget,
      canDelete: canDelete,
      onApplyTarget: (target) => _applyWallpaper(pin, target),
      onDeletePin: canDelete ? () => _deletePin(pinId) : null,
    );
  }

  Future<void> _applyWallpaper(Map<String, dynamic> pin, String target) async {
    final imageUrl = pin['image_url'] as String;
    final pinId = pin['id']?.toString();
    final targetLabel = Settings.getScreenTargetDisplayString(target);

    try {
      final success = await WallpaperService.setWallpaperFromUrl(
        imageUrl,
        target: target,
      );
      if (!mounted) return;

      if (success) {
        await Settings.setScreenTarget(target);
        final freq = await Settings.getSyncFrequency();
        final now = DateTime.now();
        final intervalKey = Settings.getIntervalKey(now, freq);
        await Settings.setLastSyncIntervalKey(intervalKey);
        if (pinId != null) await Settings.setActivePinId(pinId);
        await Settings.setActiveImageUrl(imageUrl);

        if (pinId != null) {
          try {
            final token = await AuthService.getToken();
            if (token != null) {
              await ApiService(token).setActiveWallpaper(
                pinId,
                frequency: freq,
                hour: now.hour,
                intervalKey: intervalKey,
              );
            }
          } catch (_) {}
        }

        if (mounted) {
          setState(() {
            _screenTarget = target;
            _activePinId = pinId;
            pin['is_flagged'] = true;
          });
        }

        HapticEngine.successBurst();
        widget.onWallpaperApplied?.call();

        AppToast.show(
          context,
          message: 'Wallpaper updated on $targetLabel!',
          icon: Icons.wallpaper_rounded,
          triggerHaptic: false,
        );

        Future.delayed(const Duration(milliseconds: 600), () {
          if (mounted) AdService.instance.maybeShowInterstitialAfterSuccess();
        });
      }
    } catch (e) {
      if (mounted) {
        AppToast.show(
          context,
          message: 'Error: $e',
          type: AppToastType.error,
        );
      }
    }
  }

  Future<void> _deletePin(String pinId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: PinterestTheme.getCanvas(ctx),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(PinterestTheme.radiusLg)),
        title: Text(
          'Delete Pin?',
          style: GoogleFonts.inter(
              color: PinterestTheme.getInk(ctx), fontWeight: FontWeight.w700),
        ),
        content: Text(
          'Are you sure you want to delete this pin from your Pinterest board?',
          style: GoogleFonts.inter(color: PinterestTheme.getMute(ctx)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel',
                style: TextStyle(color: PinterestTheme.getMute(ctx))),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: PinterestTheme.error,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(PinterestTheme.radiusMd)),
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final token = await AuthService.getToken();
      if (token == null) return;
      await ApiService(token).deletePin(pinId);
      if (!mounted) return;
      HapticEngine.confirm();
      setState(() {
        _pins.removeWhere((p) => p['id'] == pinId);
      });
      widget.onWallpaperApplied?.call();
      AppToast.show(
        context,
        message: 'Pin deleted from board.',
        type: AppToastType.info,
        icon: Icons.delete_outline_rounded,
        triggerHaptic: false,
      );
    } catch (e) {
      if (mounted) {
        AppToast.show(
          context,
          message: 'Failed to delete pin: $e',
          type: AppToastType.error,
        );
      }
    }
  }
}
