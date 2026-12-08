import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/auth_service.dart';
import '../utils/haptics.dart';
import '../utils/pinterest_theme.dart';
import '../utils/settings.dart';
import '../widgets/premium_motion.dart';
import 'login_screen.dart';
import 'main_shell_screen.dart';

/// Animated sliding walkthrough following DESIGN.md's photography-first
/// warm-cream/charcoal + Pinterest Red palette while preserving the dynamic
/// waterfall, side-peeking carousel, fanned starter boards, and live theme preview.
class OnboardingScreen extends StatefulWidget {
  final bool isReviewMode;

  const OnboardingScreen({super.key, this.isReviewMode = false});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with TickerProviderStateMixin {
  final PageController _pageController = PageController();
  late final AnimationController _waterfallController;
  late final AnimationController _sideFloatController;
  int _currentPage = 0;
  String _selectedTheme = 'system';

  static const int _totalPages = 4;

  static const List<String> _wallpapers = [
    'assets/wallpapers/tokyo_neon.jpg',
    'assets/wallpapers/alpine_dawn.jpg',
    'assets/wallpapers/cosmos_nebula.jpg',
    'assets/wallpapers/ghibli_anime.jpg',
    'assets/wallpapers/neo_seoul.jpg',
    'assets/wallpapers/brutalist_arch.jpg',
    'assets/wallpapers/nordic_cozy.jpg',
    'assets/wallpapers/sahara_4k.jpg',
  ];

  @override
  void initState() {
    super.initState();
    _waterfallController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    )..repeat();

    _sideFloatController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat(reverse: true);

    _loadInitialThemeChoice();
  }

  Future<void> _loadInitialThemeChoice() async {
    final saved = await Settings.getThemeMode();
    if (!mounted) return;
    setState(() {
      _selectedTheme = saved;
    });
  }

  @override
  void dispose() {
    _pageController.dispose();
    _waterfallController.dispose();
    _sideFloatController.dispose();
    super.dispose();
  }

  void _onPageChanged(int index) {
    HapticEngine.tick();
    setState(() => _currentPage = index);
  }

  Future<void> _completeOnboarding() async {
    HapticEngine.confirm();
    await Settings.setHasSeenOnboarding(true);
    if (!mounted) return;

    if (widget.isReviewMode) {
      Navigator.of(context).pop();
      return;
    }

    final isLoggedIn = await AuthService.isLoggedIn();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => isLoggedIn ? const MainShellScreen() : const LoginScreen(),
      ),
    );
  }

  void _nextPage() {
    if (_currentPage < _totalPages - 1) {
      HapticEngine.pop();
      _pageController.nextPage(
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
      );
    } else {
      _completeOnboarding();
    }
  }

  void _prevPage() {
    if (_currentPage > 0) {
      HapticEngine.pop();
      _pageController.previousPage(
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _applyLiveTheme(String mode) async {
    HapticEngine.confirm();
    setState(() => _selectedTheme = mode);
    await Settings.setThemeMode(mode);
    PinterestTheme.applyThemePreference(mode);
  }

  @override
  Widget build(BuildContext context) {
    final surfaceSoft = PinterestTheme.getSurfaceSoft(context);
    final secondaryBg = PinterestTheme.getSecondaryBg(context);
    final hairline = PinterestTheme.getHairline(context);
    final inkColor = PinterestTheme.getInk(context);
    final isSlide1 = _currentPage == 0;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      color: surfaceSoft,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            // Full-bleed Slide Pages
            PageView(
              controller: _pageController,
              onPageChanged: _onPageChanged,
              physics: const BouncingScrollPhysics(),
              children: [
                _buildSlide1Waterfall(context),
                _buildSlide2PeekAndNav(context),
                _buildSlide3StarterBoards(context),
                _buildSlide4MakeItYours(context),
              ],
            ),

            // Top Segmented Progress Bars + Header Pill (DESIGN.md tokens)
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: List.generate(_totalPages, (idx) {
                        final isDoneOrActive = idx <= _currentPage;
                        return Expanded(
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 280),
                            margin: EdgeInsets.only(right: idx < _totalPages - 1 ? 6 : 0),
                            height: 4,
                            decoration: BoxDecoration(
                              color: isDoneOrActive
                                  ? PinterestTheme.primary
                                  : (isSlide1
                                      ? Colors.white.withOpacity(0.35)
                                      : hairline),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                          decoration: BoxDecoration(
                            color: isSlide1
                                ? Colors.black.withOpacity(0.55)
                                : PinterestTheme.getSurfaceCard(context),
                            borderRadius: BorderRadius.circular(PinterestTheme.radiusFull),
                            border: Border.all(
                              color: isSlide1
                                  ? Colors.white.withOpacity(0.18)
                                  : PinterestTheme.getHairlineSoft(context),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: Image.asset('assets/logo.png', width: 16, height: 16),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'What’s New',
                                style: GoogleFonts.inter(
                                  color: isSlide1 ? Colors.white : inkColor,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (_currentPage < _totalPages - 1 || widget.isReviewMode)
                          BouncyTap(
                            onTap: _completeOnboarding,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 13, vertical: 6),
                              decoration: BoxDecoration(
                                color: isSlide1
                                    ? Colors.black.withOpacity(0.55)
                                    : PinterestTheme.getSurfaceCard(context),
                                borderRadius:
                                    BorderRadius.circular(PinterestTheme.radiusFull),
                                border: Border.all(
                                  color: isSlide1
                                      ? Colors.white.withOpacity(0.18)
                                      : PinterestTheme.getHairlineSoft(context),
                                ),
                              ),
                              child: Text(
                                widget.isReviewMode ? 'Close' : 'Skip',
                                style: GoogleFonts.inter(
                                  color: isSlide1 ? Colors.white : inkColor,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // Bottom Tactile Action Bar matching DESIGN.md (Pinterest Red CTA + Secondary Back)
            Positioned(
              left: 20,
              right: 20,
              bottom: MediaQuery.of(context).padding.bottom + 18,
              child: Row(
                children: [
                  if (_currentPage > 0) ...[
                    BouncyTap(
                      onTap: _prevPage,
                      child: Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: secondaryBg,
                          shape: BoxShape.circle,
                          border: Border.all(color: hairline),
                        ),
                        child: Icon(
                          Icons.arrow_back_rounded,
                          color: inkColor,
                          size: 22,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: BouncyTap(
                      enableHaptic: false,
                      onTap: _nextPage,
                      child: Container(
                        height: 52,
                        decoration: BoxDecoration(
                          color: PinterestTheme.primary,
                          borderRadius:
                              BorderRadius.circular(PinterestTheme.radiusFull),
                          boxShadow: [
                            BoxShadow(
                              color: PinterestTheme.primary.withOpacity(0.32),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Center(
                          child: Text(
                            _currentPage == 0
                                ? 'Get Started'
                                : _currentPage == _totalPages - 1
                                    ? (widget.isReviewMode ? 'Done' : "Let's Go")
                                    : 'Continue',
                            style: GoogleFonts.inter(
                              color: Colors.white,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.1,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // SLIDE 1: 3-Column Opposing Vertical Wallpaper Waterfall + DESIGN.md Scrim
  // ===========================================================================
  Widget _buildSlide1Waterfall(BuildContext context) {
    final surfaceSoft = PinterestTheme.getSurfaceSoft(context);
    final inkColor = PinterestTheme.getInk(context);
    final muteColor = PinterestTheme.getMute(context);

    final col1 = [_wallpapers[0], _wallpapers[1], _wallpapers[2], _wallpapers[3]];
    final col2 = [_wallpapers[4], _wallpapers[5], _wallpapers[6], _wallpapers[7]];
    final col3 = [_wallpapers[2], _wallpapers[7], _wallpapers[0], _wallpapers[4]];

    return Stack(
      fit: StackFit.expand,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            children: [
              Expanded(
                child: _ScrollingColumn(
                  controller: _waterfallController,
                  images: col1,
                  scrollUp: true,
                  phaseOffset: 0.0,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ScrollingColumn(
                  controller: _waterfallController,
                  images: col2,
                  scrollUp: false,
                  phaseOffset: 0.25,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ScrollingColumn(
                  controller: _waterfallController,
                  images: col3,
                  scrollUp: true,
                  phaseOffset: 0.5,
                ),
              ),
            ],
          ),
        ),

        // Smooth fade into DESIGN.md surfaceSoft
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withOpacity(0.32),
                Colors.transparent,
                surfaceSoft.withOpacity(0.86),
                surfaceSoft,
              ],
              stops: const [0.0, 0.24, 0.62, 0.80],
            ),
          ),
        ),

        Positioned(
          left: 24,
          right: 24,
          bottom: MediaQuery.of(context).padding.bottom + 88,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: PinterestTheme.primary,
                  borderRadius: BorderRadius.circular(PinterestTheme.radiusFull),
                ),
                child: Text(
                  'NEW DESIGN UPDATE',
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Wallpapers for\nyour aesthetic.',
                style: GoogleFonts.inter(
                  color: inkColor,
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  height: 1.1,
                  letterSpacing: -1.0,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Auto-synced from your Pinterest boards or curated starter packs—with silky motion and tactile haptics.',
                style: GoogleFonts.inter(
                  color: muteColor,
                  fontSize: 14,
                  height: 1.42,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // SLIDE 2: Full-Height Peek Carousel & Floating Nav Bar (Zero Dead Space)
  // ===========================================================================
  Widget _buildSlide2PeekAndNav(BuildContext context) {
    final inkColor = PinterestTheme.getInk(context);
    final muteColor = PinterestTheme.getMute(context);
    final surfaceCard = PinterestTheme.getSurfaceCard(context);
    final hairlineSoft = PinterestTheme.getHairlineSoft(context);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 62, 0, 86),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final availH = constraints.maxHeight;
                  final availW = constraints.maxWidth;
                  final carouselH = (availH - 76).clamp(250.0, 420.0);
                  final centerW = (carouselH * 0.66).clamp(185.0, availW * 0.60);
                  final sideW = centerW * 0.84;
                  final sideH = carouselH * 0.86;
                  final sideOffsetX = centerW * 0.86;

                  return AnimatedBuilder(
                    animation: _sideFloatController,
                    builder: (context, _) {
                      final t = _sideFloatController.value;
                      final slideX = math.sin(t * math.pi) * 14.0 - 7.0;
                      final pillSlideLeft = -8.0 + (t * 14.0);
                      final pillSlideRight = 8.0 - (t * 14.0);

                      return Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: availW,
                            height: carouselH,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                // Left Peeking Neighbor
                                Transform.translate(
                                  offset: Offset(-sideOffsetX + slideX * 0.55, 8),
                                  child: _miniShowcaseCard(
                                    context,
                                    _wallpapers[1],
                                    sideW,
                                    sideH,
                                  ),
                                ),
                                // Right Peeking Neighbor
                                Transform.translate(
                                  offset: Offset(sideOffsetX + slideX * 0.55, 8),
                                  child: _miniShowcaseCard(
                                    context,
                                    _wallpapers[2],
                                    sideW,
                                    sideH,
                                  ),
                                ),
                                // Center Focused Card
                                Transform.translate(
                                  offset: Offset(slideX, 0),
                                  child: Container(
                                    width: centerW,
                                    height: carouselH - 8,
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(24),
                                      border: Border.all(
                                        color: PinterestTheme.primary,
                                        width: 2,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withOpacity(
                                              PinterestTheme.isDark(context)
                                                  ? 0.45
                                                  : 0.16),
                                          blurRadius: 24,
                                          offset: const Offset(0, 10),
                                        ),
                                      ],
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(22),
                                      child: Image.asset(
                                        _wallpapers[0],
                                        fit: BoxFit.cover,
                                      ),
                                    ),
                                  ),
                                ),
                                // Floating side badges
                                Positioned(
                                  left: 20 + pillSlideLeft,
                                  top: carouselH * 0.12,
                                  child: _floatingGlassBadge(
                                    context,
                                    Icons.swipe_rounded,
                                    'Peek Carousel',
                                    PinterestTheme.primary,
                                  ),
                                ),
                                Positioned(
                                  right: 20 + pillSlideRight,
                                  bottom: carouselH * 0.12,
                                  child: _floatingGlassBadge(
                                    context,
                                    Icons.vibration_rounded,
                                    'Pop Haptics',
                                    PinterestTheme.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          // Mini Floating Pill Nav Bar matching DESIGN.md
                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: 24),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 9),
                            decoration: BoxDecoration(
                              color: surfaceCard,
                              borderRadius:
                                  BorderRadius.circular(PinterestTheme.radiusFull),
                              border: Border.all(color: hairlineSoft),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceAround,
                              children: [
                                _miniNavPill(context, Icons.explore_rounded,
                                    'Explore', t < 0.33),
                                _miniNavPill(context, Icons.grid_view_rounded,
                                    'Gallery', t >= 0.33 && t < 0.66),
                                _miniNavPill(context, Icons.layers_rounded,
                                    'Boards', t >= 0.66),
                                _miniNavPill(context, Icons.tune_rounded,
                                    'Settings', false),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Peek, swipe,\nand navigate fast.',
                    style: GoogleFonts.inter(
                      color: inkColor,
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      height: 1.12,
                      letterSpacing: -0.9,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Browse your active wallpaper in a side-peeking carousel, filter unseen pins, and jump to Gallery, Boards, or Settings from one floating pill bar.',
                    style: GoogleFonts.inter(
                      color: muteColor,
                      fontSize: 13.5,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // SLIDE 3: Full-Height Fanned Starter Boards & Auto-Rotation (Zero Dead Space)
  // ===========================================================================
  Widget _buildSlide3StarterBoards(BuildContext context) {
    final inkColor = PinterestTheme.getInk(context);
    final muteColor = PinterestTheme.getMute(context);
    final surfaceCard = PinterestTheme.getSurfaceCard(context);
    final hairlineSoft = PinterestTheme.getHairlineSoft(context);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 62, 20, 86),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final availH = constraints.maxHeight;
                  final availW = constraints.maxWidth;
                  final deckH = (availH - 68).clamp(250.0, 415.0);
                  final cardH = (deckH - 22).clamp(225.0, 380.0);
                  final cardW = (cardH * 0.62).clamp(150.0, availW * 0.56);
                  final spreadX = (availW * 0.24).clamp(74.0, 112.0);

                  return AnimatedBuilder(
                    animation: _sideFloatController,
                    builder: (context, _) {
                      final t = _sideFloatController.value;
                      final fanOffset = math.sin(t * math.pi) * 10.0;

                      return Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: availW,
                            height: deckH,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                Transform.translate(
                                  offset: Offset(-spreadX - fanOffset, 16),
                                  child: Transform.rotate(
                                    angle: -0.12,
                                    child: _starterDeckCard(
                                      context,
                                      'AMOLED Void',
                                      'AMOLED',
                                      _wallpapers[2],
                                      width: cardW * 0.90,
                                      height: cardH * 0.92,
                                      topLabel: true,
                                    ),
                                  ),
                                ),
                                Transform.translate(
                                  offset: Offset(spreadX + fanOffset, 16),
                                  child: Transform.rotate(
                                    angle: 0.12,
                                    child: _starterDeckCard(
                                      context,
                                      'Alpine 4K',
                                      'Nature',
                                      _wallpapers[1],
                                      width: cardW * 0.90,
                                      height: cardH * 0.92,
                                      topLabel: true,
                                    ),
                                  ),
                                ),
                                Transform.translate(
                                  offset: Offset(0, -fanOffset * 0.5),
                                  child: _starterDeckCard(
                                    context,
                                    'Neon Streets',
                                    'Curated',
                                    _wallpapers[0],
                                    width: cardW,
                                    height: cardH,
                                    highlight: true,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 9),
                            decoration: BoxDecoration(
                              color: surfaceCard,
                              borderRadius:
                                  BorderRadius.circular(PinterestTheme.radiusFull),
                              border: Border.all(color: hairlineSoft),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.autorenew_rounded,
                                    color: PinterestTheme.primary, size: 17),
                                const SizedBox(width: 8),
                                Text(
                                  t < 0.5
                                      ? 'Auto-Rotate: Every 6 Hours'
                                      : 'Daily Sync: 8:00 AM',
                                  style: GoogleFonts.inter(
                                    color: inkColor,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'No boards yet?\nStart in one tap.',
                    style: GoogleFonts.inter(
                      color: inkColor,
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      height: 1.12,
                      letterSpacing: -0.9,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Brand-new Pinterest account? Pick any preselected Starter Board from our database and enjoy automatic wallpaper rotation right away.',
                    style: GoogleFonts.inter(
                      color: muteColor,
                      fontSize: 13.5,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // SLIDE 4: "Make it yours." Live Interactive Light / Dark / AMOLED Switcher
  // ===========================================================================
  Widget _buildSlide4MakeItYours(BuildContext context) {
    final isDark = PinterestTheme.isDark(context);
    final isAmoled = PinterestTheme.isAmoled(context);
    final inkColor = PinterestTheme.getInk(context);
    final muteColor = PinterestTheme.getMute(context);
    final cardBg = PinterestTheme.getCanvas(context);
    final chipBg = PinterestTheme.getSurfaceCard(context);
    final hairlineSoft = PinterestTheme.getHairlineSoft(context);

    final activeToggleValue = _selectedTheme == 'system'
        ? (isAmoled ? 'amoled' : isDark ? 'dark' : 'light')
        : _selectedTheme;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 62, 20, 88),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Live Interactive Mini App Preview matching DESIGN.md
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 280),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: hairlineSoft),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(isDark ? 0.45 : 0.08),
                      blurRadius: 24,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        RichText(
                          text: TextSpan(
                            style: GoogleFonts.inter(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                            ),
                            children: [
                              TextSpan(
                                  text: 'Auto ',
                                  style: TextStyle(color: inkColor)),
                              const TextSpan(
                                text: 'Wallpaper',
                                style: TextStyle(color: PinterestTheme.primary),
                              ),
                            ],
                          ),
                        ),
                        Row(
                          children: [
                            _miniIconCircle(Icons.search_rounded, chipBg, inkColor),
                            const SizedBox(width: 6),
                            _miniIconCircle(Icons.tune_rounded, chipBg, inkColor),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _miniChip('All Pins', PinterestTheme.primary, Colors.white),
                        const SizedBox(width: 6),
                        _miniChip('Unseen', chipBg, inkColor),
                        const SizedBox(width: 6),
                        _miniChip('Shown', chipBg, inkColor),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: Row(
                        children: [
                          Expanded(
                            child: _miniPreviewTile(
                              _wallpapers[3],
                              'Anime Sky',
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _miniPreviewTile(
                              _wallpapers[1],
                              'Alpine Dawn',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),

            Text(
              'Make it yours.',
              style: GoogleFonts.inter(
                color: inkColor,
                fontSize: 28,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.8,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Light, dark or true AMOLED black. Change it any time in Settings.',
              style: GoogleFonts.inter(
                color: muteColor,
                fontSize: 13.5,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 14),

            // 3-Way Interactive Theme Pill Toggle
            Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: chipBg,
                borderRadius: BorderRadius.circular(PinterestTheme.radiusFull),
                border: Border.all(color: hairlineSoft),
              ),
              child: Row(
                children: [
                  _themeChoicePill(context, 'light', 'Light', activeToggleValue),
                  _themeChoicePill(context, 'dark', 'Dark', activeToggleValue),
                  _themeChoicePill(context, 'amoled', 'AMOLED', activeToggleValue),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _themeChoicePill(
    BuildContext context,
    String mode,
    String label,
    String activeValue,
  ) {
    final isSelected = activeValue == mode;
    final isDark = PinterestTheme.isDark(context);

    final pillFill = isSelected
        ? PinterestTheme.getCanvas(context)
        : Colors.transparent;

    final dotColor = mode == 'light'
        ? const Color(0xFFF59E0B)
        : mode == 'dark'
            ? const Color(0xFF4F46E5)
            : const Color(0xFF000000);

    return Expanded(
      child: BouncyTap(
        enableHaptic: false,
        onTap: () => _applyLiveTheme(mode),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          height: 42,
          decoration: BoxDecoration(
            color: pillFill,
            borderRadius: BorderRadius.circular(PinterestTheme.radiusFull),
            border: isSelected
                ? Border.all(
                    color: PinterestTheme.primary.withOpacity(0.65),
                    width: 1.2,
                  )
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 11,
                height: 11,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isDark ? Colors.white38 : Colors.black26,
                  ),
                ),
              ),
              const SizedBox(width: 7),
              Text(
                label,
                style: GoogleFonts.inter(
                  color: isSelected
                      ? PinterestTheme.getInk(context)
                      : PinterestTheme.getMute(context),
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

  Widget _miniShowcaseCard(
    BuildContext context,
    String assetPath,
    double width,
    double height,
  ) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: PinterestTheme.getHairline(context)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: Opacity(
          opacity: PinterestTheme.isDark(context) ? 0.72 : 0.85,
          child: Image.asset(assetPath, fit: BoxFit.cover),
        ),
      ),
    );
  }

  Widget _floatingGlassBadge(
    BuildContext context,
    IconData icon,
    String label,
    Color accent,
  ) {
    final isDark = PinterestTheme.isDark(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.black.withOpacity(0.75)
            : Colors.white.withOpacity(0.94),
        borderRadius: BorderRadius.circular(PinterestTheme.radiusFull),
        border: Border.all(color: accent.withOpacity(0.55)),
        boxShadow: PinterestTheme.overlayShadow,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: accent, size: 14),
          const SizedBox(width: 6),
          Text(
            label,
            style: GoogleFonts.inter(
              color: PinterestTheme.getInk(context),
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniNavPill(
    BuildContext context,
    IconData icon,
    String label,
    bool active,
  ) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: active ? PinterestTheme.primary.withOpacity(0.14) : Colors.transparent,
        borderRadius: BorderRadius.circular(PinterestTheme.radiusFull),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 16,
            color: active ? PinterestTheme.primary : PinterestTheme.getMute(context),
          ),
          if (active) ...[
            const SizedBox(width: 4),
            Text(
              label,
              style: GoogleFonts.inter(
                color: PinterestTheme.primary,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _starterDeckCard(
    BuildContext context,
    String title,
    String tag,
    String assetPath, {
    required double width,
    required double height,
    bool highlight = false,
    bool topLabel = false,
  }) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: highlight
              ? PinterestTheme.primary
              : PinterestTheme.getHairline(context),
          width: highlight ? 2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(
                PinterestTheme.isDark(context) ? 0.45 : 0.16),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(assetPath, fit: BoxFit.cover),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: topLabel ? Alignment.bottomCenter : Alignment.topCenter,
                  end: topLabel ? Alignment.topCenter : Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withOpacity(0.78),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 10,
              right: 10,
              top: topLabel ? 10 : null,
              bottom: topLabel ? null : 10,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: PinterestTheme.primary,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      tag,
                      style: GoogleFonts.inter(
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniIconCircle(IconData icon, Color bg, Color ink) {
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
      child: Icon(icon, size: 14, color: ink),
    );
  }

  Widget _miniChip(String label, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: GoogleFonts.inter(
          color: fg,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _miniPreviewTile(String asset, String title) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(asset, fit: BoxFit.cover),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Colors.transparent, Colors.black.withOpacity(0.68)],
              ),
            ),
          ),
          Positioned(
            left: 10,
            right: 10,
            bottom: 10,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.inter(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Icon(Icons.favorite_border_rounded,
                    color: Colors.white, size: 15),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Seamless infinite opposing vertical scrolling column for Onboarding Slide 1.
class _ScrollingColumn extends StatelessWidget {
  final AnimationController controller;
  final List<String> images;
  final bool scrollUp;
  final double phaseOffset;

  const _ScrollingColumn({
    required this.controller,
    required this.images,
    required this.scrollUp,
    required this.phaseOffset,
  });

  @override
  Widget build(BuildContext context) {
    const double itemHeight = 195.0;
    const double itemGap = 8.0;
    const double stride = itemHeight + itemGap;
    final double cycleHeight = images.length * stride;

    final doubled = [...images, ...images, ...images];

    return ClipRect(
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, child) {
          final progress = (controller.value + phaseOffset) % 1.0;
          final rawOffset = progress * cycleHeight;
          final dy = scrollUp ? -rawOffset : -(cycleHeight - rawOffset);

          return Transform.translate(
            offset: Offset(0, dy),
            child: child,
          );
        },
        child: OverflowBox(
          maxHeight: double.infinity,
          alignment: Alignment.topCenter,
          child: Column(
            children: doubled
                .map(
                  (path) => Container(
                    height: itemHeight,
                    margin: const EdgeInsets.only(bottom: itemGap),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image.asset(
                        path,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
      ),
    );
  }
}
