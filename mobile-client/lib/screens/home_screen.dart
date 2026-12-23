import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/ad_service.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../services/wallpaper_service.dart';
import '../utils/haptics.dart';
import '../utils/image_utils.dart';
import '../utils/local_catalog.dart';
import '../utils/pinterest_theme.dart';
import '../utils/settings.dart';
import '../utils/url_utils.dart';
import '../widgets/ad_banner_widget.dart';
import '../widgets/app_toast.dart';
import '../widgets/peek_wallpaper_carousel.dart';
import '../widgets/pin_grid_card.dart';
import '../widgets/premium_motion.dart';
import '../widgets/wallpaper_preview_dialog.dart';
import '../workers/wallpaper_worker.dart';
import 'dashboard_screen.dart';
import 'login_screen.dart';
import 'onboarding_screen.dart';

enum ExploreFilter { all, unseen, shown }

class HomeScreen extends StatefulWidget {
  final VoidCallback? onOpenBoardsTab;
  final VoidCallback? onOpenGalleryTab;
  final VoidCallback? onOpenSettingsTab;
  final ValueChanged<bool>? onNeedsBoardChanged;
  final int refreshSignal;

  const HomeScreen({
    super.key,
    this.onOpenBoardsTab,
    this.onOpenGalleryTab,
    this.onOpenSettingsTab,
    this.onNeedsBoardChanged,
    this.refreshSignal = 0,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with TickerProviderStateMixin {
  late AnimationController _animController;
  late AnimationController _burstAnimController;
  late Animation<double> _burstScaleAnimation;
  late Animation<double> _burstFadeAnimation;
  late PageController _pageController;

  bool _isSyncing = false;
  bool _isApplyingPin = false;
  bool _isLoadingPreview = true;
  bool _isLoadingStarterBoards = false;
  String? _selectingStarterBoardId;

  String? _currentImageUrl;
  String? _currentPinId;
  String? _currentDate;
  String? _errorMessage;
  String? _errorCode;
  int? _totalPins;
  int _syncFrequency = 24;
  TimeOfDay _dailySyncTime = const TimeOfDay(hour: 8, minute: 0);
  String _screenTarget = 'both';
  bool _isCuratedBoard = false;
  bool _isGuest = false;

  List<Map<String, dynamic>> _pins = [];
  List<Map<String, dynamic>> _starterBoards = [];
  int _currentIndex = 0;
  int _activeWallpaperIndex = 0;
  int? _flaggedCount;
  int? _unflaggedCount;
  bool _isUnflaggedCycle = false;
  ExploreFilter _activeFilter = ExploreFilter.all;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(viewportFraction: 0.76);
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..forward();

    _burstAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _burstScaleAnimation = CurvedAnimation(
      parent: _burstAnimController,
      curve: Curves.elasticOut,
    );
    _burstFadeAnimation = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _burstAnimController,
        curve: const Interval(0.65, 1.0, curve: Curves.easeOut),
      ),
    );

    _loadCurrentWallpaper();
    _loadSettings();
    _ensureBackgroundWorkerAndAutoSync();
  }

  @override
  void didUpdateWidget(covariant HomeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshSignal != oldWidget.refreshSignal) {
      _loadSettings();
      _loadCurrentWallpaper();
    }
  }

  Future<void> _ensureBackgroundWorkerAndAutoSync() async {
    try {
      // Background sync needs a Pinterest account. Guests use bundled art only.
      final guest = await AuthService.isGuest();
      final token = await AuthService.getToken();
      if (guest || token == null) return;
      await ImageUtils.getScreenResolution();
      await WallpaperWorker.registerPeriodicSync();
    } catch (e) {
      debugPrint('HomeScreen: Error initializing background worker: $e');
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _animController.dispose();
    _burstAnimController.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final freq = await Settings.getSyncFrequency();
    final target = await Settings.getScreenTarget();
    final dailyTime = await Settings.getDailySyncTime();
    if (mounted) {
      setState(() {
        _syncFrequency = freq;
        _screenTarget = target;
        _dailySyncTime = dailyTime;
      });
    }
  }

  Future<void> _loadStarterBoardsForEmptyState(ApiService api) async {
    if (_isGuest || _isLoadingStarterBoards) return;
    setState(() => _isLoadingStarterBoards = true);
    try {
      final data = await api.getBoards();
      final curated = List<Map<String, dynamic>>.from(data['curated_boards'] ?? []);
      if (mounted) {
        setState(() {
          _starterBoards = curated;
          _isLoadingStarterBoards = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingStarterBoards = false);
    }
  }

  Future<void> _activateStarterBoard(String boardId) async {
    setState(() => _selectingStarterBoardId = boardId);
    HapticEngine.confirm();
    try {
      final token = await AuthService.getToken();
      if (token == null) {
        if (mounted) setState(() => _selectingStarterBoardId = null);
        return;
      }
      final api = ApiService(token);
      await api.setBoard(boardId, 'mobile');
      if (!mounted) return;
      widget.onNeedsBoardChanged?.call(false);
      await _loadCurrentWallpaper();
      if (mounted) {
        AppToast.show(
          context,
          message: 'Starter board activated! Loading wallpapers...',
          icon: Icons.layers_rounded,
          triggerHaptic: false,
        );
      }
    } catch (e) {
      if (mounted) {
        AppToast.show(
          context,
          message: 'Could not select starter board: $e',
          type: AppToastType.error,
        );
      }
    } finally {
      if (mounted) setState(() => _selectingStarterBoardId = null);
    }
  }

  Future<void> _loadCurrentWallpaper() async {
    setState(() {
      _isLoadingPreview = true;
      _errorMessage = null;
      _errorCode = null;
    });

    try {
      // Starter-pack (guest) mode: use bundled wallpapers, no network at all.
      if (await AuthService.isGuest()) {
        await _loadLocalStarterPack();
        return;
      }

      final token = await AuthService.getToken();
      if (token == null) {
        _logout();
        return;
      }

      final freq = await Settings.getSyncFrequency();
      final currentHour = DateTime.now().hour;
      final api = ApiService(token);
      final data = await api.getWallpaper(frequency: freq, hour: currentHour);
      final currentImg = data['image_url'] as String?;
      final currentPin = data['pin_id'] as String?;

      List<Map<String, dynamic>> loadedPins = [];
      try {
        loadedPins = await api.getBoardPins();
      } catch (_) {}

      if (loadedPins.isEmpty && currentImg != null) {
        loadedPins = [
          {
            'id': currentPin ?? 'current',
            'image_url': currentImg,
            'title': data['title'] ?? 'Pinterest Wallpaper',
          }
        ];
      }

      final now = DateTime.now();
      final currentInterval = Settings.getIntervalKey(now, freq);
      final lastInterval = await Settings.getLastSyncIntervalKey();
      final localActivePinId = await Settings.getActivePinId();
      final localActiveImageUrl = await Settings.getActiveImageUrl();

      String? effectivePinId = currentPin;
      String? effectiveImageUrl = currentImg;

      if (lastInterval == currentInterval && localActivePinId != null) {
        final existsOnBoard = loadedPins.any(
            (p) => p['id'] == localActivePinId || p['image_url'] == localActiveImageUrl);
        if (existsOnBoard) {
          effectivePinId = localActivePinId;
          if (localActiveImageUrl != null) {
            effectiveImageUrl = localActiveImageUrl;
          }
        }
      }

      int activeIdx = 0;
      if (effectivePinId != null && loadedPins.isNotEmpty) {
        final found = loadedPins.indexWhere(
            (p) => p['id'] == effectivePinId || p['image_url'] == effectiveImageUrl);
        if (found != -1) activeIdx = found;
      } else if (currentPin != null && loadedPins.isNotEmpty) {
        final found = loadedPins.indexWhere(
            (p) => p['id'] == currentPin || p['image_url'] == currentImg);
        if (found != -1) activeIdx = found;
      }

      if (!mounted) return;
      setState(() {
        _currentImageUrl = effectiveImageUrl ?? currentImg;
        _currentPinId = effectivePinId ?? currentPin;
        _currentDate = data['date'];
        _totalPins = data['total_pins'] ?? loadedPins.length;
        _flaggedCount = data['flagged_count'] as int?;
        _unflaggedCount = data['unflagged_count'] as int?;
        _isUnflaggedCycle = data['is_unflagged_cycle'] as bool? ?? false;
        _isCuratedBoard = data['is_curated_board'] as bool? ?? false;
        _pins = loadedPins;
        _activeWallpaperIndex = activeIdx;
        _currentIndex = activeIdx;
        _isLoadingPreview = false;
        _errorMessage = null;
        _errorCode = null;
      });

      widget.onNeedsBoardChanged?.call(false);

      if (_pageController.hasClients) {
        _pageController.jumpToPage(activeIdx);
      } else {
        _pageController = PageController(
          viewportFraction: 0.76,
          initialPage: activeIdx,
        );
      }
    } on UnauthorizedException {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Session expired. Please log in again.';
        _errorCode = 'auth_expired';
        _currentImageUrl = null;
        _pins = [];
        _totalPins = null;
        _isLoadingPreview = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _errorCode = e.code;
        _currentImageUrl = null;
        _pins = [];
        _totalPins = null;
        _isLoadingPreview = false;
      });
      if (e.code == 'no_board_selected') {
        widget.onNeedsBoardChanged?.call(true);
        final token = await AuthService.getToken();
        if (token != null) {
          await _loadStarterBoardsForEmptyState(ApiService(token));
        }
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Failed to load wallpaper preview.';
        _errorCode = 'unknown';
        _currentImageUrl = null;
        _pins = [];
        _totalPins = null;
        _isLoadingPreview = false;
      });
    }
  }

  /// Load the 8 wallpapers bundled in the app. Used when no account is linked.
  Future<void> _loadLocalStarterPack() async {
    final pins = LocalCatalog.pins();
    final savedPinId = await Settings.getActivePinId();
    final savedImageUrl = await Settings.getActiveImageUrl();

    int activeIdx = 0;
    final found = pins.indexWhere((p) =>
        p['id'] == savedPinId || p['image_url'] == savedImageUrl);
    if (found != -1) activeIdx = found;

    for (final p in pins) {
      p['is_flagged'] = p['id'] == pins[activeIdx]['id'];
    }

    if (!mounted) return;
    setState(() {
      _isGuest = true;
      _isCuratedBoard = true;
      _pins = pins;
      _totalPins = pins.length;
      _flaggedCount = 1;
      _unflaggedCount = pins.length - 1;
      _isUnflaggedCycle = false;
      _currentPinId = pins[activeIdx]['id'] as String?;
      _currentImageUrl = pins[activeIdx]['image_url'] as String?;
      _currentDate = null;
      _activeWallpaperIndex = activeIdx;
      _currentIndex = activeIdx;
      _isLoadingPreview = false;
      _errorMessage = null;
      _errorCode = null;
    });

    widget.onNeedsBoardChanged?.call(false);

    if (_pageController.hasClients) {
      _pageController.jumpToPage(activeIdx);
    } else {
      _pageController = PageController(
        viewportFraction: 0.76,
        initialPage: activeIdx,
      );
    }
  }

  Future<void> _applyPinAsWallpaper(
    Map<String, dynamic> pin, {
    String? target,
    bool notify = true,
  }) async {
    final effectiveTarget = target ?? _screenTarget;
    if (target != null && target != _screenTarget) {
      await Settings.setScreenTarget(target);
      if (mounted) setState(() => _screenTarget = target);
    }

    setState(() => _isApplyingPin = true);
    HapticEngine.pop();

    try {
      final success = await WallpaperService.setWallpaperFromUrl(
        pin['image_url'],
        target: effectiveTarget,
      );
      if (!mounted) return;

      if (success) {
        final pinId = pin['id'] as String?;
        final imageUrl = pin['image_url'] as String?;

        final pinIdx = _pins.indexWhere((p) =>
            (pinId != null && p['id'] == pinId) ||
            (imageUrl != null && p['image_url'] == imageUrl));
        final effectiveIdx = pinIdx != -1 ? pinIdx : _currentIndex;

        setState(() {
          _activeWallpaperIndex = effectiveIdx;
          _currentIndex = effectiveIdx;
          _currentImageUrl = imageUrl;
          _currentPinId = pinId;
          if (pinIdx != -1) {
            _pins[pinIdx]['is_flagged'] = true;
          }
          _flaggedCount = _pins.where((p) => p['is_flagged'] == true).length;
          _unflaggedCount = _pins.where((p) => p['is_flagged'] != true).length;
        });

        if (_pageController.hasClients &&
            _pageController.page?.round() != effectiveIdx) {
          _pageController.animateToPage(
            effectiveIdx,
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutCubic,
          );
        }

        if (pinId != null) await Settings.setActivePinId(pinId);
        if (imageUrl != null) await Settings.setActiveImageUrl(imageUrl);

        final freq = await Settings.getSyncFrequency();
        final now = DateTime.now();
        final intervalKey = Settings.getIntervalKey(now, freq);
        await Settings.setLastSyncIntervalKey(intervalKey);

        if (pinId != null && pinId != 'current') {
          try {
            final token = await AuthService.getToken();
            if (token != null) {
              final api = ApiService(token);
              await api.setActiveWallpaper(
                pinId,
                frequency: freq,
                hour: now.hour,
                intervalKey: intervalKey,
              );
            }
          } catch (_) {}
        }

        HapticEngine.successBurst();
        _burstAnimController.forward(from: 0.0);

        if (notify) {
          AppToast.show(
            context,
            message: 'Wallpaper set to ${Settings.getScreenTargetDisplayString(effectiveTarget)}!',
            icon: Icons.wallpaper_rounded,
            triggerHaptic: false,
          );
        }

        Future.delayed(const Duration(milliseconds: 950), () {
          if (mounted) AdService.instance.maybeShowInterstitialAfterSuccess();
        });
      }
    } catch (e) {
      if (!mounted) return;
      AppToast.show(
        context,
        message: 'Failed to set wallpaper: $e',
        type: AppToastType.error,
      );
    } finally {
      if (mounted) setState(() => _isApplyingPin = false);
    }
  }

  Future<void> _syncNow() async {
    setState(() => _isSyncing = true);
    HapticEngine.pop();

    try {
      // Starter-pack mode: rotate locally, no account or network needed.
      if (_isGuest) {
        if (_pins.isEmpty) return;
        final nextIdx = (_currentIndex + 1) % _pins.length;
        final nextPin = _pins[nextIdx];
        setState(() => _currentIndex = nextIdx);
        if (_pageController.hasClients) {
          _pageController.animateToPage(
            nextIdx,
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOutCubic,
          );
        }
        await _applyPinAsWallpaper(nextPin, notify: false);
        if (!mounted) return;
        HapticEngine.successBurst();
        _burstAnimController.forward(from: 0.0);
        AppToast.show(
          context,
          message: 'Starter wallpaper applied!',
          icon: Icons.autorenew_rounded,
          triggerHaptic: false,
        );
        return;
      }

      await WallpaperService.syncWallpaper(target: _screenTarget);
      if (!mounted) return;

      HapticEngine.successBurst();
      _burstAnimController.forward(from: 0.0);

      AppToast.show(
        context,
        message: 'Synced for ${Settings.getScreenTargetDisplayString(_screenTarget)}!',
        icon: Icons.autorenew_rounded,
        triggerHaptic: false,
      );

      await _loadCurrentWallpaper();
      Future.delayed(const Duration(milliseconds: 950), () {
        if (mounted) AdService.instance.maybeShowInterstitialAfterSuccess();
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      AppToast.show(
        context,
        message: e.message,
        type: AppToastType.error,
      );
      await _loadCurrentWallpaper();
    } catch (e) {
      if (!mounted) return;
      AppToast.show(
        context,
        message: 'Sync failed: $e',
        type: AppToastType.error,
      );
      await _loadCurrentWallpaper();
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  Future<void> _skipNow() async {
    if (_pins.isEmpty) return;
    if (_pins.length == 1) {
      AppToast.show(
        context,
        message: 'Only 1 wallpaper in this board. Add more pins to rotate!',
        type: AppToastType.info,
      );
      return;
    }

    setState(() => _isSyncing = true);
    HapticEngine.confirm();

    try {
      final nextIdx = (_currentIndex + 1) % _pins.length;
      final nextPin = _pins[nextIdx];

      setState(() => _currentIndex = nextIdx);
      if (_pageController.hasClients) {
        _pageController.animateToPage(
          nextIdx,
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOutCubic,
        );
      }

      await _applyPinAsWallpaper(nextPin, notify: false);

      try {
        final token = await AuthService.getToken();
        if (token != null) {
          await ApiService(token).skipWallpaper();
        }
      } catch (_) {}
    } finally {
      if (mounted) setState(() => _isSyncing = false);
    }
  }

  Future<void> _logout() async {
    await AuthService.clearAll();
    await WallpaperWorker.cancelAll();
    try {
      await Clipboard.setData(const ClipboardData(text: ''));
    } catch (_) {}

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  Future<void> _toggleThemeQuickly() async {
    final current = PinterestTheme.themePreferenceNotifier.value;
    String nextMode;
    switch (current) {
      case 'system':
        nextMode = 'light';
        break;
      case 'light':
        nextMode = 'dark';
        break;
      case 'dark':
        nextMode = 'amoled';
        break;
      default:
        nextMode = 'system';
    }
    await Settings.setThemeMode(nextMode);
    PinterestTheme.applyThemePreference(nextMode);
    HapticEngine.pop();

    if (mounted) {
      AppToast.show(
        context,
        message: 'Theme: ${Settings.getThemeModeDisplayString(nextMode)}',
        type: AppToastType.info,
        icon: Icons.palette_rounded,
        duration: const Duration(milliseconds: 1400),
        triggerHaptic: false,
      );
    }
  }

  void _openBoards() {
    if (widget.onOpenBoardsTab != null) {
      widget.onOpenBoardsTab!();
    } else {
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const DashboardScreen()))
          .then((_) => _loadCurrentWallpaper());
    }
  }

  void _showSetWallpaperSheet(Map<String, dynamic> pin) {
    HapticEngine.pop();
    showModalBottomSheet(
      context: context,
      backgroundColor: PinterestTheme.getSurfaceElevated(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(PinterestTheme.radiusLg)),
      ),
      builder: (sheetContext) {
        final bottomNavPadding = MediaQuery.of(sheetContext).padding.bottom;
        return SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 16, 20, bottomNavPadding + 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: PinterestTheme.getHairline(sheetContext),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Set as Wallpaper',
                  style: GoogleFonts.inter(
                    color: PinterestTheme.getInk(sheetContext),
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Choose where to apply this wallpaper on your phone',
                  style: GoogleFonts.inter(
                    color: PinterestTheme.getMute(sheetContext),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 16),
                _buildTargetTile(sheetContext, Icons.devices_rounded, 'Home & Lock Screens',
                    'Apply to both screens', 'both', pin),
                const SizedBox(height: 10),
                _buildTargetTile(sheetContext, Icons.home_rounded, 'Home Screen Only',
                    'Keep your current lock screen', 'home', pin),
                const SizedBox(height: 10),
                _buildTargetTile(sheetContext, Icons.lock_outline_rounded, 'Lock Screen Only',
                    'Keep your current home screen', 'lock', pin),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildTargetTile(
    BuildContext ctx,
    IconData icon,
    String title,
    String subtitle,
    String target,
    Map<String, dynamic> pin,
  ) {
    final isCurrent = _screenTarget == target;
    return BouncyTap(
      onTap: () {
        Navigator.pop(ctx);
        _applyPinAsWallpaper(pin, target: target);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isCurrent
              ? PinterestTheme.primary.withOpacity(0.1)
              : PinterestTheme.getSurfaceCard(ctx),
          borderRadius: BorderRadius.circular(PinterestTheme.radiusMd),
          border: Border.all(
            color: isCurrent ? PinterestTheme.primary : PinterestTheme.getHairlineSoft(ctx),
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: isCurrent ? PinterestTheme.primary : PinterestTheme.getInk(ctx),
              size: 22,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.inter(
                      color: PinterestTheme.getInk(ctx),
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: GoogleFonts.inter(
                      color: PinterestTheme.getMute(ctx),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            if (isCurrent)
              const Icon(Icons.check_circle_rounded, color: PinterestTheme.primary, size: 20),
          ],
        ),
      ),
    );
  }

  List<Map<String, dynamic>> get _filteredPins {
    switch (_activeFilter) {
      case ExploreFilter.unseen:
        return _pins.where((p) => p['is_flagged'] != true).toList();
      case ExploreFilter.shown:
        return _pins.where((p) => p['is_flagged'] == true).toList();
      case ExploreFilter.all:
        return _pins;
    }
  }

  @override
  Widget build(BuildContext context) {
    final surfaceSoft = PinterestTheme.getSurfaceSoft(context);
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return Scaffold(
      backgroundColor: surfaceSoft,
      body: SafeArea(
        bottom: false,
        child: FadeTransition(
          opacity: CurvedAnimation(parent: _animController, curve: Curves.easeOut),
          child: Column(
            children: [
              _buildMagazineHeader(context),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _loadCurrentWallpaper,
                  color: PinterestTheme.primary,
                  backgroundColor: PinterestTheme.getCanvas(context),
                  child: _buildScrollContent(context, bottomInset),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMagazineHeader(BuildContext context) {
    final inkColor = PinterestTheme.getInk(context);
    final muteColor = PinterestTheme.getMute(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 14, 10),
      child: Row(
        children: [
          BouncyTap(
            onTap: _openBoards,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.asset(
                'assets/logo.png',
                width: 38,
                height: 38,
                fit: BoxFit.cover,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: RichText(
                    maxLines: 1,
                    text: TextSpan(
                      style: GoogleFonts.inter(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                      children: [
                        TextSpan(
                            text: 'Pinterest ',
                            style: TextStyle(color: inkColor)),
                        const TextSpan(
                          text: 'Auto Wallpaper',
                          style: TextStyle(color: PinterestTheme.primary),
                        ),
                      ],
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: _openBoards,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _isCuratedBoard
                            ? 'Starter Pack • ${Settings.getFrequencyShortString(_syncFrequency, dailyTime: _dailySyncTime)}'
                            : 'Pinterest Sync • ${Settings.getFrequencyShortString(_syncFrequency, dailyTime: _dailySyncTime)}',
                        style: GoogleFonts.inter(
                          color: muteColor,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(Icons.chevron_right_rounded, size: 14, color: muteColor),
                    ],
                  ),
                ),
              ],
            ),
          ),
          ValueListenableBuilder<String>(
            valueListenable: PinterestTheme.themePreferenceNotifier,
            builder: (context, pref, _) {
              IconData themeIcon;
              switch (pref) {
                case 'light':
                  themeIcon = Icons.light_mode_rounded;
                  break;
                case 'dark':
                  themeIcon = Icons.dark_mode_rounded;
                  break;
                case 'amoled':
                  themeIcon = Icons.contrast_rounded;
                  break;
                default:
                  themeIcon = Icons.brightness_auto_rounded;
              }
              return _headerCircleButton(
                context,
                icon: themeIcon,
                onTap: _toggleThemeQuickly,
              );
            },
          ),
          const SizedBox(width: 8),
          _headerCircleButton(
            context,
            icon: Icons.play_circle_outline_rounded,
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const OnboardingScreen(isReviewMode: true),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _headerCircleButton(
    BuildContext context, {
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return BouncyTap(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: PinterestTheme.getSurfaceCard(context),
          shape: BoxShape.circle,
          border: Border.all(color: PinterestTheme.getHairlineSoft(context)),
        ),
        child: Icon(icon, size: 19, color: PinterestTheme.getInk(context)),
      ),
    );
  }

  Widget _buildScrollContent(BuildContext context, double bottomInset) {
    if (_isLoadingPreview) {
      return ListView(
        padding: EdgeInsets.fromLTRB(16, 8, 16, bottomInset + 104),
        children: [
          const ShimmerBox(height: 310, borderRadius: 24),
          const SizedBox(height: 18),
          const ShimmerBox(height: 46, borderRadius: 999),
          const SizedBox(height: 18),
          Row(
            children: const [
              Expanded(child: ShimmerBox(height: 220)),
              SizedBox(width: 10),
              Expanded(child: ShimmerBox(height: 220)),
            ],
          ),
        ],
      );
    }

    if (_pins.isEmpty && _currentImageUrl == null) {
      return ListView(
        padding: EdgeInsets.fromLTRB(16, 12, 16, bottomInset + 104),
        children: [_buildEmptyOrErrorGuide(context)],
      );
    }

    final filtered = _filteredPins;
    final firstBatch = filtered.take(6).toList();
    final remainingBatch = filtered.length > 6 ? filtered.sublist(6) : <Map<String, dynamic>>[];

    return CustomScrollView(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: [
        // 1. Backdrops-style Peek Carousel
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: PeekWallpaperCarousel(
              controller: _pageController,
              pins: _pins,
              currentIndex: _currentIndex,
              activeWallpaperIndex: _activeWallpaperIndex,
              currentDate: _currentDate,
              fallbackImageUrl: _currentImageUrl,
              screenTarget: _screenTarget,
              isApplyingPin: _isApplyingPin,
              onPageChanged: (idx) => setState(() => _currentIndex = idx),
              onTapPin: (pin) => _openPinPreview(pin),
              onSetWallpaper: _showSetWallpaperSheet,
              burstController: _burstAnimController,
              burstScale: _burstScaleAnimation,
              burstFade: _burstFadeAnimation,
            ),
          ),
        ),

        // 2. Quick Action & Stats Pills Row
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
            child: _buildQuickActionRow(context),
          ),
        ),

        // 3. Backdrops-style Filter Pills (All Pins | Unseen | Shown)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: _buildFilterPillsBar(context),
          ),
        ),

        // 4. First 6 Pins in 2-column Grid
        if (filtered.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: Center(
                child: Text(
                  _activeFilter == ExploreFilter.unseen
                      ? 'All pins in this board have been shown! Switch to "All Pins" or sync to cycle.'
                      : 'No shown pins yet. Tap any wallpaper to apply it!',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    color: PinterestTheme.getMute(context),
                    fontSize: 13.5,
                  ),
                ),
              ),
            ),
          )
        else ...[
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            sliver: _buildPinsSliverGrid(firstBatch, 0),
          ),

          // 5. Below-the-fold Editorial Ad Window
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(14, 14, 14, 14),
              child: AdBannerWidget(style: AdWindowStyle.feedInlineCard),
            ),
          ),

          // 6. Remaining Pins
          if (remainingBatch.isNotEmpty)
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              sliver: _buildPinsSliverGrid(remainingBatch, firstBatch.length),
            ),
        ],

        // Bottom clearance so floating pill nav bar never covers content
        SliverToBoxAdapter(
          child: SizedBox(height: bottomInset + 104),
        ),
      ],
    );
  }

  SliverGrid _buildPinsSliverGrid(List<Map<String, dynamic>> items, int indexOffset) {
    return SliverGrid(
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        childAspectRatio: 0.68,
      ),
      delegate: SliverChildBuilderDelegate(
        (context, idx) {
          final pin = items[idx];
          final isActive = _currentPinId != null &&
              pin['id']?.toString() == _currentPinId;
          return PinGridCard(
            pin: pin,
            index: indexOffset + idx,
            isActive: isActive,
            heroPrefix: 'explore',
            onTap: () => _openPinPreview(pin),
            onQuickSet: () => _showSetWallpaperSheet(pin),
          );
        },
        childCount: items.length,
      ),
    );
  }

  void _openPinPreview(Map<String, dynamic> pin) {
    final pinId = pin['id']?.toString() ?? '0';
    final isActive = _currentPinId != null && pinId == _currentPinId;
    showWallpaperPreviewModal(
      context: context,
      pin: pin,
      heroTag: 'pin_explore_$pinId',
      isActive: isActive,
      currentScreenTarget: _screenTarget,
      onApplyTarget: (target) => _applyPinAsWallpaper(pin, target: target),
    );
  }

  Widget _buildQuickActionRow(BuildContext context) {
    final isBusy = _isSyncing || _isApplyingPin;
    final unseen = _unflaggedCount ??
        _pins.where((p) => p['is_flagged'] != true).length;
    final total = _totalPins ?? _pins.length;

    return Row(
      children: [
        Expanded(
          child: BouncyTap(
            onTap: isBusy ? null : _skipNow,
            child: Container(
              height: 44,
              decoration: BoxDecoration(
                color: PinterestTheme.getSurfaceCard(context),
                borderRadius: BorderRadius.circular(PinterestTheme.radiusFull),
                border: Border.all(color: PinterestTheme.getHairlineSoft(context)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.skip_next_rounded,
                      size: 19, color: PinterestTheme.getInk(context)),
                  const SizedBox(width: 6),
                  Text(
                    'Next',
                    style: GoogleFonts.inter(
                      color: PinterestTheme.getInk(context),
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 2,
          child: BouncyTap(
            onTap: isBusy ? null : _syncNow,
            child: Container(
              height: 44,
              decoration: BoxDecoration(
                color: PinterestTheme.primary,
                borderRadius: BorderRadius.circular(PinterestTheme.radiusFull),
                boxShadow: [
                  BoxShadow(
                    color: PinterestTheme.primary.withOpacity(0.28),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (_isSyncing)
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  else
                    const Icon(Icons.autorenew_rounded,
                        size: 18, color: Colors.white),
                  const SizedBox(width: 7),
                  Text(
                    _isSyncing ? 'Syncing...' : 'Sync Now',
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        BouncyTap(
          onTap: widget.onOpenGalleryTab ?? _openBoards,
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 13),
            decoration: BoxDecoration(
              color: PinterestTheme.getSurfaceCard(context),
              borderRadius: BorderRadius.circular(PinterestTheme.radiusFull),
              border: Border.all(color: PinterestTheme.getHairlineSoft(context)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _isUnflaggedCycle ? Icons.replay_rounded : Icons.auto_awesome_rounded,
                  size: 14,
                  color: PinterestTheme.primary,
                ),
                const SizedBox(width: 5),
                Text(
                  '$unseen/$total',
                  style: GoogleFonts.inter(
                    color: PinterestTheme.getInk(context),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFilterPillsBar(BuildContext context) {
    return Row(
      children: [
        _filterChip(context, ExploreFilter.all, Icons.apps_rounded, 'All Pins'),
        const SizedBox(width: 8),
        _filterChip(context, ExploreFilter.unseen, Icons.fiber_new_rounded, 'Unseen'),
        const SizedBox(width: 8),
        _filterChip(context, ExploreFilter.shown, Icons.history_rounded, 'Shown'),
      ],
    );
  }

  Widget _filterChip(
    BuildContext context,
    ExploreFilter filter,
    IconData icon,
    String label,
  ) {
    final isSelected = _activeFilter == filter;
    final isDark = PinterestTheme.isDark(context);

    return Expanded(
      child: BouncyTap(
        enableHaptic: false,
        onTap: () {
          HapticEngine.tick();
          setState(() => _activeFilter = filter);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          height: 40,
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
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: isSelected ? Colors.white : PinterestTheme.getMute(context),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: GoogleFonts.inter(
                  color: isSelected ? Colors.white : PinterestTheme.getInk(context),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyOrErrorGuide(BuildContext context) {
    if (_errorCode == 'no_board_selected') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: PinterestTheme.cardDecoration(context: context, soft: true),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: PinterestTheme.primary.withOpacity(0.14),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.auto_awesome_rounded,
                        color: PinterestTheme.primary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pick a Board to Start',
                            style: GoogleFonts.inter(
                              color: PinterestTheme.getInk(context),
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'New to Pinterest? Choose a ready-made starter pack below!',
                            style: GoogleFonts.inter(
                              color: PinterestTheme.getMute(context),
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (_isLoadingStarterBoards)
                  const ShimmerBox(height: 160)
                else if (_starterBoards.isNotEmpty)
                  SizedBox(
                    height: 178,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      itemCount: _starterBoards.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (ctx, i) {
                        final board = _starterBoards[i];
                        final boardId = board['id'] as String;
                        final isChoosing = _selectingStarterBoardId == boardId;
                        return BouncyTap(
                          onTap: _selectingStarterBoardId != null
                              ? null
                              : () => _activateStarterBoard(boardId),
                          child: Container(
                            width: 152,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: PinterestTheme.getHairline(context),
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(17),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Image.network(
                                    board['cover_image_url'] ?? '',
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) =>
                                        const ShimmerBox(borderRadius: 0),
                                  ),
                                  Container(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          Colors.transparent,
                                          Colors.black.withOpacity(0.84),
                                        ],
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    top: 8,
                                    left: 8,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: PinterestTheme.primary,
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                      child: Text(
                                        board['category'] ?? 'Starter',
                                        style: GoogleFonts.inter(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    left: 10,
                                    right: 10,
                                    bottom: 10,
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          board['name'] ?? '',
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: GoogleFonts.inter(
                                            color: Colors.white,
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          isChoosing
                                              ? 'Activating...'
                                              : '${board['pin_count'] ?? 0} walls • Tap to use',
                                          style: GoogleFonts.inter(
                                            color: Colors.white70,
                                            fontSize: 10.5,
                                          ),
                                        ),
                                      ],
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
                const SizedBox(height: 16),
                BouncyTap(
                  onTap: _openBoards,
                  child: Container(
                    width: double.infinity,
                    height: 46,
                    decoration: BoxDecoration(
                      color: PinterestTheme.primary,
                      borderRadius: BorderRadius.circular(PinterestTheme.radiusFull),
                    ),
                    child: Center(
                      child: Text(
                        'Browse All Boards',
                        style: GoogleFonts.inter(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    if (_errorCode == 'no_pins_found') {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: PinterestTheme.cardDecoration(context: context, soft: true),
        child: Column(
          children: [
            const Icon(Icons.collections_bookmark_rounded,
                color: PinterestTheme.primary, size: 44),
            const SizedBox(height: 14),
            Text(
              'No Wallpapers in Board',
              style: GoogleFonts.inter(
                color: PinterestTheme.getInk(context),
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Save some aesthetic pins to this Pinterest board or switch to one of our preselected Starter Boards.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                color: PinterestTheme.getMute(context),
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => launchExternalUrl(
                      context,
                      Uri.parse('https://www.pinterest.com'),
                    ),
                    icon: const Icon(Icons.open_in_new_rounded, size: 16),
                    label: const Text('Open Pinterest'),
                    style: PinterestTheme.primaryButtonStyle(context: context),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _openBoards,
                    style: PinterestTheme.secondaryButtonStyle(context: context),
                    child: const Text('Switch Board'),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    if (_errorCode == 'auth_expired') {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: PinterestTheme.cardDecoration(context: context, soft: true),
        child: Column(
          children: [
            const Icon(Icons.lock_clock_rounded, color: PinterestTheme.primary, size: 46),
            const SizedBox(height: 14),
            Text(
              'Session Expired',
              style: GoogleFonts.inter(
                color: PinterestTheme.getInk(context),
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Reconnect your Pinterest account to resume syncing wallpapers.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(color: PinterestTheme.getMute(context), fontSize: 13),
            ),
            const SizedBox(height: 18),
            ElevatedButton(
              onPressed: _logout,
              style: PinterestTheme.primaryButtonStyle(context: context),
              child: const Text('Log In Again'),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: PinterestTheme.cardDecoration(context: context, soft: true),
      child: Column(
        children: [
          Icon(Icons.collections_bookmark_outlined,
              color: PinterestTheme.getMute(context), size: 44),
          const SizedBox(height: 14),
          Text(
            _errorMessage ?? 'No wallpaper loaded yet',
            textAlign: TextAlign.center,
            style: GoogleFonts.inter(
              color: PinterestTheme.getInk(context),
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _loadCurrentWallpaper,
            icon: const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Try Again'),
            style: PinterestTheme.secondaryButtonStyle(context: context),
          ),
        ],
      ),
    );
  }
}
