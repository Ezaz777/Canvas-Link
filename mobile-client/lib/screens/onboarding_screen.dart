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

/// Animated PhoneWalls-inspired sliding walkthrough showcasing all features
/// of the new update: opposing waterfall gallery, peek carousel & floating nav,
/// database starter boards, and a live Light / Dark / AMOLED theme preview.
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
  String _selectedTheme = 'dark';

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
      _selectedTheme = (saved == 'light' || saved == 'dark' || saved == 'amoled')
          ? saved
          : 'dark';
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
    final isSlide4 = _currentPage == 3;
    final isLightSlide4 = isSlide4 && _selectedTheme == 'light';

    final bgColor = isSlide4
        ? (_selectedTheme == 'light'
            ? const Color(0xFFF6F6F3)
            : _selectedTheme == 'amoled'
                ? const Color(0xFF000000)
                : const Color(0xFF121215))
        : const Color(0xFF090A0D);

    final inkColor = isLightSlide4 ? const Color(0xFF111114) : Colors.white;
    final muteColor = isLightSlide4 ? const Color(0xFF62625B) : Colors.white70;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 320),
      color: bgColor,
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
                _buildSlide1Waterfall(),
                _buildSlide2PeekAndNav(),
                _buildSlide3StarterBoards(),
                _buildSlide4MakeItYours(bgColor, inkColor, muteColor),
              ],
            ),

            // Top Segmented Progress Bars + Skip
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
                            height: 3.5,
                            decoration: BoxDecoration(
                              color: isDoneOrActive
                                  ? (isLightSlide4 ? Colors.black87 : Colors.white)
                                  : (isLightSlide4
                                      ? Colors.black.withOpacity(0.18)
                                      : Colors.white.withOpacity(0.28)),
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
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: isLightSlide4
                                ? Colors.black.withOpacity(0.06)
                                : Colors.black.withOpacity(0.35),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Image.asset('assets/logo.png', width: 16, height: 16),
                              const SizedBox(width: 6),
                              Text(
                                'What’s New',
                                style: GoogleFonts.inter(
                                  color: inkColor,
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
                                  horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: isLightSlide4
                                    ? Colors.black.withOpacity(0.06)
                                    : Colors.black.withOpacity(0.35),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                widget.isReviewMode ? 'Close' : 'Skip',
                                style: GoogleFonts.inter(
                                  color: inkColor,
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

            // Bottom Tactile Action Bar
            Positioned(
              left: 20,
              right: 20,
              bottom: MediaQuery.of(context).padding.bottom + 20,
              child: Row(
                children: [
                  if (_currentPage > 0) ...[
                    BouncyTap(
                      onTap: _prevPage,
                      child: Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: isLightSlide4
                              ? Colors.black.withOpacity(0.08)
                              : Colors.white.withOpacity(0.14),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isLightSlide4
                                ? Colors.black.withOpacity(0.08)
                                : Colors.white.withOpacity(0.18),
                          ),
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
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 240),
                        height: 54,
                        decoration: BoxDecoration(
                          color: isLightSlide4 ? const Color(0xFF141416) : Colors.white,
                          borderRadius:
                              BorderRadius.circular(PinterestTheme.radiusFull),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.28),
                              blurRadius: 18,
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
                              color: isLightSlide4 ? Colors.white : const Color(0xFF0E0E10),
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.2,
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
  // SLIDE 1: 3-Column Opposing Vertical Wallpaper Waterfall (PhoneWalls style)
  // ===========================================================================
  Widget _buildSlide1Waterfall() {
    final col1 = [_wallpapers[0], _wallpapers[1], _wallpapers[2], _wallpapers[3]];
    final col2 = [_wallpapers[4], _wallpapers[5], _wallpapers[6], _wallpapers[7]];
    final col3 = [_wallpapers[2], _wallpapers[7], _wallpapers[0], _wallpapers[4]];

    return Stack(
      fit: StackFit.expand,
      children: [
        // 3 opposing scrolling columns
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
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

        // Smooth top + deep bottom scrim
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.black.withOpacity(0.45),
                Colors.transparent,
                Colors.black.withOpacity(0.55),
                const Color(0xFF090A0D),
              ],
              stops: const [0.0, 0.22, 0.58, 0.86],
            ),
          ),
        ),

        // Copy above CTA
        Positioned(
          left: 24,
          right: 24,
          bottom: MediaQuery.of(context).padding.bottom + 98,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: PinterestTheme.primary.withOpacity(0.9),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  'NEW DESIGN UPDATE',
                  style: GoogleFonts.inter(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Wallpapers for\nyour aesthetic.',
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  height: 1.08,
                  letterSpacing: -1.0,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Auto-synced from your Pinterest boards or ready-made curated packs—with silky motion and tactile haptics.',
                style: GoogleFonts.inter(
                  color: Colors.white70,
                  fontSize: 14,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // SLIDE 2: Side-Gliding Peek Carousel & Floating Nav Bar Showcase
  // ===========================================================================
  Widget _buildSlide2PeekAndNav() {
    return Container(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0.0, -0.25),
          radius: 1.1,
          colors: [Color(0xFF28131A), Color(0xFF0B0C10)],
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 60, 24, 94),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Side-animated floating carousel + side pills filling upper area naturally
              Expanded(
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox(
                      width: MediaQuery.of(context).size.width - 48,
                      child: AnimatedBuilder(
                        animation: _sideFloatController,
                        builder: (context, _) {
                          final t = _sideFloatController.value;
                          final slideX = math.sin(t * math.pi) * 14.0 - 7.0;
                          final pillSlideLeft = -10.0 + (t * 14.0);
                          final pillSlideRight = 10.0 - (t * 14.0);

                          return Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                height: 280,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    Transform.translate(
                                      offset: Offset(-136 + slideX * 0.6, 14),
                                      child: Transform.scale(
                                        scale: 0.85,
                                        child: _miniShowcaseCard(_wallpapers[1]),
                                      ),
                                    ),
                                    Transform.translate(
                                      offset: Offset(136 + slideX * 0.6, 14),
                                      child: Transform.scale(
                                        scale: 0.85,
                                        child: _miniShowcaseCard(_wallpapers[2]),
                                      ),
                                    ),
                                    Transform.translate(
                                      offset: Offset(slideX, 0),
                                      child: Container(
                                        width: 190,
                                        height: 268,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(26),
                                          border: Border.all(
                                            color: PinterestTheme.primary,
                                            width: 2,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: PinterestTheme.primary
                                                  .withOpacity(0.35),
                                              blurRadius: 28,
                                              offset: const Offset(0, 12),
                                            ),
                                          ],
                                        ),
                                        child: ClipRRect(
                                          borderRadius: BorderRadius.circular(24),
                                          child: Image.asset(
                                            _wallpapers[0],
                                            fit: BoxFit.cover,
                                          ),
                                        ),
                                      ),
                                    ),
                                    // Floating side badge (left)
                                    Positioned(
                                      left: 4 + pillSlideLeft,
                                      top: 26,
                                      child: _floatingGlassBadge(
                                        Icons.swipe_rounded,
                                        'Peek Carousel',
                                        PinterestTheme.primary,
                                      ),
                                    ),
                                    // Floating side badge (right)
                                    Positioned(
                                      right: 4 + pillSlideRight,
                                      bottom: 34,
                                      child: _floatingGlassBadge(
                                        Icons.vibration_rounded,
                                        'Pop Haptics',
                                        const Color(0xFF10B981),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 18),
                              // Animated mini Floating Pill Nav Bar
                              Container(
                                margin: const EdgeInsets.symmetric(horizontal: 6),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 10),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.08),
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(
                                      color: Colors.white.withOpacity(0.14)),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceAround,
                                  children: [
                                    _miniNavPill(Icons.explore_rounded, 'Explore',
                                        t < 0.33),
                                    _miniNavPill(Icons.grid_view_rounded,
                                        'Gallery', t >= 0.33 && t < 0.66),
                                    _miniNavPill(Icons.layers_rounded, 'Boards',
                                        t >= 0.66),
                                    _miniNavPill(
                                        Icons.tune_rounded, 'Settings', false),
                                  ],
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Peek, swipe,\nand navigate fast.',
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  height: 1.08,
                  letterSpacing: -0.9,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Browse your active wallpaper in a side-peeking carousel, filter unseen pins, and jump to Gallery, Boards, or Settings from the floating pill bar.',
                style: GoogleFonts.inter(
                  color: Colors.white70,
                  fontSize: 13.5,
                  height: 1.42,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // SLIDE 3: Preselected Starter Boards & Auto-Rotation
  // ===========================================================================
  Widget _buildSlide3StarterBoards() {
    return Container(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0.2, -0.3),
          radius: 1.1,
          colors: [Color(0xFF132238), Color(0xFF090B10)],
        ),
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 60, 24, 94),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox(
                      width: MediaQuery.of(context).size.width - 48,
                      child: AnimatedBuilder(
                        animation: _sideFloatController,
                        builder: (context, _) {
                          final t = _sideFloatController.value;
                          final fanOffset = math.sin(t * math.pi) * 10.0;

                          return Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                height: 280,
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    Transform.translate(
                                      offset: Offset(-86 - fanOffset, 16),
                                      child: Transform.rotate(
                                        angle: -0.14,
                                        child: _starterDeckCard(
                                          'AMOLED Void',
                                          'AMOLED',
                                          _wallpapers[2],
                                        ),
                                      ),
                                    ),
                                    Transform.translate(
                                      offset: Offset(86 + fanOffset, 16),
                                      child: Transform.rotate(
                                        angle: 0.14,
                                        child: _starterDeckCard(
                                          'Alpine 4K',
                                          'Nature',
                                          _wallpapers[1],
                                        ),
                                      ),
                                    ),
                                    Transform.translate(
                                      offset: Offset(0, -fanOffset * 0.6),
                                      child: _starterDeckCard(
                                        'Neon Streets',
                                        'Curated',
                                        _wallpapers[4],
                                        highlight: true,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 18),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 9),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.08),
                                  borderRadius: BorderRadius.circular(99),
                                  border: Border.all(
                                      color: Colors.white.withOpacity(0.14)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.autorenew_rounded,
                                        color: Color(0xFF38BDF8), size: 17),
                                    const SizedBox(width: 8),
                                    Text(
                                      t < 0.5
                                          ? 'Auto-Rotate: Every 6 Hours'
                                          : 'Daily Sync: 8:00 AM',
                                      style: GoogleFonts.inter(
                                        color: Colors.white,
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
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'No boards yet?\nStart in one tap.',
                style: GoogleFonts.inter(
                  color: Colors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  height: 1.08,
                  letterSpacing: -0.9,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Brand-new Pinterest account? Pick any preselected Starter Board from our database and enjoy automatic wallpaper rotation right away.',
                style: GoogleFonts.inter(
                  color: Colors.white70,
                  fontSize: 13.5,
                  height: 1.42,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // SLIDE 4: "Make it yours." Live Interactive Light / Dark / AMOLED Switcher
  // ===========================================================================
  Widget _buildSlide4MakeItYours(
    Color bgColor,
    Color inkColor,
    Color muteColor,
  ) {
    final isLight = _selectedTheme == 'light';
    final isAmoled = _selectedTheme == 'amoled';

    final cardBg = isLight
        ? Colors.white
        : isAmoled
            ? const Color(0xFF0E0E10)
            : const Color(0xFF1E1F24);
    final chipBg = isLight
        ? const Color(0xFFEBEBE6)
        : isAmoled
            ? const Color(0xFF1A1A1E)
            : const Color(0xFF2B2C33);

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 62, 20, 96),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Live Interactive Mini App Preview
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 280),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: isLight
                        ? Colors.black.withOpacity(0.08)
                        : Colors.white.withOpacity(0.1),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(isLight ? 0.08 : 0.45),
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
                              inkColor,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _miniPreviewTile(
                              _wallpapers[1],
                              'Alpine Dawn',
                              inkColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),

            Text(
              'Make it yours.',
              style: GoogleFonts.inter(
                color: inkColor,
                fontSize: 30,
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
            const SizedBox(height: 16),

            // 3-Way Interactive Theme Pill Toggle
            AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: chipBg,
                borderRadius: BorderRadius.circular(99),
              ),
              child: Row(
                children: [
                  _themeChoicePill('light', 'Light', isLight),
                  _themeChoicePill('dark', 'Dark', isLight),
                  _themeChoicePill('amoled', 'AMOLED', isLight),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _themeChoicePill(String mode, String label, bool isLightCanvas) {
    final isSelected = _selectedTheme == mode;
    final pillFill = isSelected
        ? (mode == 'light'
            ? Colors.white
            : mode == 'amoled'
                ? Colors.black
                : const Color(0xFF2E3038))
        : Colors.transparent;

    final dotColor = mode == 'light'
        ? Colors.amber
        : mode == 'dark'
            ? const Color(0xFF818CF8)
            : Colors.black;

    return Expanded(
      child: BouncyTap(
        enableHaptic: false,
        onTap: () => _applyLiveTheme(mode),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          height: 44,
          decoration: BoxDecoration(
            color: pillFill,
            borderRadius: BorderRadius.circular(99),
            border: isSelected && mode == 'amoled'
                ? Border.all(color: Colors.white24)
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: dotColor,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isLightCanvas ? Colors.black26 : Colors.white38,
                  ),
                ),
              ),
              const SizedBox(width: 7),
              Text(
                label,
                style: GoogleFonts.inter(
                  color: isSelected
                      ? (mode == 'light' ? Colors.black : Colors.white)
                      : (isLightCanvas ? Colors.black54 : Colors.white70),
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

  Widget _miniShowcaseCard(String assetPath) {
    return Container(
      width: 150,
      height: 215,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withOpacity(0.16)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(19),
        child: Opacity(
          opacity: 0.72,
          child: Image.asset(assetPath, fit: BoxFit.cover),
        ),
      ),
    );
  }

  Widget _floatingGlassBadge(IconData icon, String label, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.68),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: accent.withOpacity(0.55)),
        boxShadow: [
          BoxShadow(
            color: accent.withOpacity(0.25),
            blurRadius: 12,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: accent, size: 14),
          const SizedBox(width: 6),
          Text(
            label,
            style: GoogleFonts.inter(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniNavPill(IconData icon, String label, bool active) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 240),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: active ? PinterestTheme.primary.withOpacity(0.25) : Colors.transparent,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 16,
            color: active ? const Color(0xFFFF6B7E) : Colors.white54,
          ),
          if (active) ...[
            const SizedBox(width: 4),
            Text(
              label,
              style: GoogleFonts.inter(
                color: Colors.white,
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
    String title,
    String tag,
    String assetPath, {
    bool highlight = false,
  }) {
    return Container(
      width: 158,
      height: 225,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: highlight ? const Color(0xFF38BDF8) : Colors.white24,
          width: highlight ? 2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.45),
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
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withOpacity(0.8),
                  ],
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

  Widget _miniPreviewTile(String asset, String title, Color ink) {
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

    // Duplicate list twice so looping wraps seamlessly with zero pop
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
