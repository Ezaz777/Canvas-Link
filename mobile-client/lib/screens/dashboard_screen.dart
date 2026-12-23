import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import '../utils/haptics.dart';
import '../utils/local_catalog.dart';
import '../utils/pinterest_theme.dart';
import '../utils/url_utils.dart';
import '../widgets/ad_banner_widget.dart';
import '../widgets/app_image.dart';
import '../widgets/app_toast.dart';
import '../widgets/premium_motion.dart';
import 'login_screen.dart';

class DashboardScreen extends StatefulWidget {
  final bool embeddedInShell;
  final VoidCallback? onBoardChanged;
  final int refreshSignal;

  const DashboardScreen({
    super.key,
    this.embeddedInShell = false,
    this.onBoardChanged,
    this.refreshSignal = 0,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  List<dynamic> _personalBoards = [];
  List<dynamic> _curatedBoards = [];
  Map<String, dynamic> _selectedBoards = {};
  bool _isGuest = false;

  @override
  void initState() {
    super.initState();
    _loadBoards();
  }

  @override
  void didUpdateWidget(covariant DashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshSignal != oldWidget.refreshSignal) {
      _loadBoards();
    }
  }

  Future<void> _loadBoards() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final token = await AuthService.getToken();
      final guest = await AuthService.isGuest();

      // Starter-pack (guest) mode: show the bundled pack, no network.
      if (token == null && guest) {
        if (!mounted) return;
        setState(() {
          _isGuest = true;
          _personalBoards = [];
          _curatedBoards = [LocalCatalog.starterBoard()];
          _selectedBoards = {
            'mobile': LocalCatalog.starterBoardId,
            'desktop': null,
            'fallback': null,
          };
          _isLoading = false;
          _errorMessage = null;
        });
        return;
      }

      if (token == null) {
        _logout();
        return;
      }

      final api = ApiService(token);
      final data = await api.getBoards();

      if (!mounted) return;
      setState(() {
        _personalBoards = data['items'] ?? [];
        _curatedBoards = data['curated_boards'] ?? [];
        _selectedBoards = data['selected_boards'] ?? {};
        _isLoading = false;
      });
    } on UnauthorizedException {
      _logout();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
        _isLoading = false;
      });
    }
  }

  Future<void> _setBoard(String? boardId, String deviceType) async {
    HapticEngine.confirm();
    try {
      final token = await AuthService.getToken();
      if (token == null) {
        if (mounted) {
          AppToast.show(
            context,
            message: boardId == LocalCatalog.starterBoardId
                ? 'Starter pack is already active. Connect Pinterest to pick your own board.'
                : 'Connect your Pinterest account to choose this board.',
            type: AppToastType.info,
            icon: Icons.link_rounded,
            triggerHaptic: false,
          );
        }
        return;
      }

      final api = ApiService(token);
      await api.setBoard(boardId, deviceType);

      if (!mounted) return;
      setState(() {
        _selectedBoards[deviceType] = boardId;
        if (boardId == null) {
          _selectedBoards['fallback'] = null;
        }
      });

      widget.onBoardChanged?.call();

      final deviceName = deviceType == 'mobile' ? 'Mobile' : 'PC';
      final isDeactivated = boardId == null;
      AppToast.show(
        context,
        message: isDeactivated
            ? 'Board removed from $deviceName.'
            : 'Board activated for $deviceName!',
        type: isDeactivated ? AppToastType.info : AppToastType.success,
        icon: isDeactivated
            ? Icons.remove_circle_outline_rounded
            : Icons.layers_rounded,
        triggerHaptic: false,
      );
    } catch (e) {
      if (mounted) {
        AppToast.show(
          context,
          message: 'Failed to update board: $e',
          type: AppToastType.error,
        );
      }
    }
  }

  void _logout() async {
    await AuthService.clearAll();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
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
                onRefresh: _loadBoards,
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
      child: Row(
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
                  'Boards',
                  style: GoogleFonts.inter(
                    color: PinterestTheme.getInk(context),
                    fontWeight: FontWeight.w800,
                    fontSize: 20,
                    letterSpacing: -0.5,
                  ),
                ),
                Text(
                  'Link your Pinterest boards or pick a curated pack',
                  style: GoogleFonts.inter(
                    color: PinterestTheme.getMute(context),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          BouncyTap(
            onTap: _loadBoards,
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
    );
  }

  Widget _buildBody(BuildContext context, double bottomInset) {
    if (_isLoading) {
      return ListView(
        padding: EdgeInsets.fromLTRB(16, 8, 16, bottomInset + 104),
        children: const [
          ShimmerBox(height: 120),
          SizedBox(height: 12),
          ShimmerBox(height: 180),
          SizedBox(height: 12),
          ShimmerBox(height: 180),
        ],
      );
    }

    if (_errorMessage != null) {
      return ListView(
        padding: EdgeInsets.fromLTRB(24, 48, 24, bottomInset + 104),
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: PinterestTheme.cardDecoration(context: context, soft: true),
            child: Column(
              children: [
                const Icon(Icons.error_outline_rounded,
                    color: PinterestTheme.error, size: 44),
                const SizedBox(height: 12),
                Text(
                  'Failed to load boards',
                  style: GoogleFonts.inter(
                    color: PinterestTheme.getInk(context),
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _errorMessage!,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    color: PinterestTheme.getMute(context),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: _loadBoards,
                  style: PinterestTheme.primaryButtonStyle(context: context),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return ListView(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      padding: EdgeInsets.fromLTRB(16, 6, 16, bottomInset + 104),
      children: [
        // Starter-pack (guest) banner: easy path to connect Pinterest
        if (_isGuest) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(16),
            decoration: PinterestTheme.cardDecoration(context: context, soft: true),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'You are using the Starter Pack',
                  style: GoogleFonts.inter(
                    color: PinterestTheme.getInk(context),
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'The app works offline with bundled wallpapers. Connect Pinterest to sync your own boards.',
                  style: GoogleFonts.inter(
                    color: PinterestTheme.getMute(context),
                    fontSize: 12.5,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 42,
                  child: ElevatedButton.icon(
                    onPressed: () async {
                      await AuthService.setGuestMode(false);
                      if (!mounted) return;
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(builder: (_) => const LoginScreen()),
                        (route) => false,
                      );
                    },
                    icon: const Icon(Icons.link_rounded, size: 17),
                    label: const Text('Connect Pinterest'),
                    style: PinterestTheme.primaryButtonStyle(context: context, height: 42),
                  ),
                ),
              ],
            ),
          ),
        ],

        // Section 1: Personal Pinterest Boards
        _sectionHeader(
          context,
          title: 'My Pinterest Boards',
          subtitle: _personalBoards.isEmpty
              ? 'No personal boards yet on Pinterest'
              : '${_personalBoards.length} boards synced from your account',
        ),
        const SizedBox(height: 10),

        if (_personalBoards.isEmpty)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: PinterestTheme.cardDecoration(context: context, soft: true),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: PinterestTheme.primary.withOpacity(0.12),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.collections_bookmark_rounded,
                        color: PinterestTheme.primary,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'New to Pinterest? Pick any Preselected Starter Board below right away—or create your own board on Pinterest anytime.',
                        style: GoogleFonts.inter(
                          color: PinterestTheme.getBody(context),
                          fontSize: 12.5,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                BouncyTap(
                  onTap: () => launchExternalUrl(
                    context,
                    Uri.parse('https://www.pinterest.com'),
                  ),
                  child: Container(
                    height: 40,
                    decoration: BoxDecoration(
                      color: PinterestTheme.getSecondaryBg(context),
                      borderRadius: BorderRadius.circular(PinterestTheme.radiusFull),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.open_in_new_rounded,
                            size: 16, color: PinterestTheme.getInk(context)),
                        const SizedBox(width: 6),
                        Text(
                          'Create a Board on Pinterest',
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
            ),
          )
        else
          ...List.generate(_personalBoards.length, (i) {
            return _buildPersonalBoardCard(
              context,
              Map<String, dynamic>.from(_personalBoards[i] as Map),
              i,
            );
          }),

        // Framed Ad Window between Personal & Starter Boards
        const AdBannerWidget(
          style: AdWindowStyle.adaptiveBanner,
          margin: EdgeInsets.symmetric(vertical: 16),
        ),

        // Section 2: Preselected Curated Starter Boards (Database-backed)
        if (_curatedBoards.isNotEmpty) ...[
          _sectionHeader(
            context,
            title: 'Starter Boards',
            subtitle: 'Preselected curated packs ready in 1 tap',
            badgeText: 'DATABASE',
          ),
          const SizedBox(height: 10),
          ...List.generate(_curatedBoards.length, (i) {
            return _buildCuratedBoardCard(
              context,
              Map<String, dynamic>.from(_curatedBoards[i] as Map),
              i,
            );
          }),
        ],
      ],
    );
  }

  Widget _sectionHeader(
    BuildContext context, {
    required String title,
    required String subtitle,
    String? badgeText,
  }) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    title,
                    style: GoogleFonts.inter(
                      color: PinterestTheme.getInk(context),
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                  if (badgeText != null) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: PinterestTheme.primary.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        badgeText,
                        style: GoogleFonts.inter(
                          color: PinterestTheme.primary,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: GoogleFonts.inter(
                  color: PinterestTheme.getMute(context),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPersonalBoardCard(
    BuildContext context,
    Map<String, dynamic> board,
    int index,
  ) {
    final boardId = board['id'] as String;
    final boardName = board['name'] as String? ?? 'Untitled Board';
    final pinCount = board['pin_count'] as int?;
    final isMobile = _selectedBoards['mobile'] == boardId ||
        (_selectedBoards['mobile'] == null && _selectedBoards['fallback'] == boardId);
    final isDesktop = _selectedBoards['desktop'] == boardId ||
        (_selectedBoards['desktop'] == null && _selectedBoards['fallback'] == boardId);

    return StaggeredEntrance(
      index: index,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: PinterestTheme.getSurfaceCard(context),
          borderRadius: BorderRadius.circular(PinterestTheme.radiusMd),
          border: Border.all(
            color: isMobile
                ? PinterestTheme.primary
                : PinterestTheme.getHairlineSoft(context),
            width: isMobile ? 1.5 : 1.0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    boardName,
                    style: GoogleFonts.inter(
                      color: PinterestTheme.getInk(context),
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (pinCount != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: PinterestTheme.getCanvas(context),
                      borderRadius: BorderRadius.circular(PinterestTheme.radiusFull),
                      border: Border.all(color: PinterestTheme.getHairlineSoft(context)),
                    ),
                    child: Text(
                      '$pinCount pins',
                      style: GoogleFonts.inter(
                        color: PinterestTheme.getMute(context),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            _deviceButtonsRow(context, boardId, isMobile, isDesktop),
          ],
        ),
      ),
    );
  }

  Widget _buildCuratedBoardCard(
    BuildContext context,
    Map<String, dynamic> board,
    int index,
  ) {
    final boardId = board['id'] as String;
    final boardName = board['name'] as String? ?? 'Starter Board';
    final description = board['description'] as String? ?? '';
    final category = board['category'] as String? ?? 'Curated';
    final pinCount = board['pin_count'] as int? ?? 0;
    final previews = List<String>.from(board['preview_urls'] ?? []);

    final isMobile = _selectedBoards['mobile'] == boardId ||
        (_selectedBoards['mobile'] == null && _selectedBoards['fallback'] == boardId);
    final isDesktop = _selectedBoards['desktop'] == boardId ||
        (_selectedBoards['desktop'] == null && _selectedBoards['fallback'] == boardId);

    return StaggeredEntrance(
      index: index,
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(
          color: PinterestTheme.getSurfaceCard(context),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isMobile
                ? PinterestTheme.primary
                : PinterestTheme.getHairlineSoft(context),
            width: isMobile ? 1.8 : 1.0,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 3-Thumbnail Collage Preview Strip
              if (previews.isNotEmpty) ...[
                SizedBox(
                  height: 98,
                  child: Row(
                    children: List.generate(
                      previews.length.clamp(0, 3),
                      (idx) => Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(right: idx < 2 ? 6 : 0),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: AppImage(
                              url: previews[idx],
                              fit: BoxFit.cover,
                              cacheWidth: 400,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(
                      color: PinterestTheme.primary.withOpacity(0.14),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      category,
                      style: GoogleFonts.inter(
                        color: PinterestTheme.primary,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '$pinCount wallpapers',
                    style: GoogleFonts.inter(
                      color: PinterestTheme.getMute(context),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                boardName,
                style: GoogleFonts.inter(
                  color: PinterestTheme.getInk(context),
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (description.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  description,
                  style: GoogleFonts.inter(
                    color: PinterestTheme.getMute(context),
                    fontSize: 12.5,
                    height: 1.35,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              _deviceButtonsRow(context, boardId, isMobile, isDesktop),
            ],
          ),
        ),
      ),
    );
  }

  Widget _deviceButtonsRow(
    BuildContext context,
    String boardId,
    bool isMobile,
    bool isDesktop,
  ) {
    return Row(
      children: [
        Expanded(
          child: BouncyTap(
            enableHaptic: false,
            onTap: () => _setBoard(isMobile ? null : boardId, 'mobile'),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              height: 40,
              decoration: BoxDecoration(
                color: isMobile
                    ? PinterestTheme.primary
                    : PinterestTheme.getSecondaryBg(context),
                borderRadius: BorderRadius.circular(PinterestTheme.radiusFull),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    isMobile ? Icons.check_circle_rounded : Icons.smartphone_rounded,
                    size: 16,
                    color: isMobile ? Colors.white : PinterestTheme.getInk(context),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    isMobile ? 'Mobile Active' : 'Use on Mobile',
                    style: GoogleFonts.inter(
                      color: isMobile ? Colors.white : PinterestTheme.getInk(context),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: BouncyTap(
            enableHaptic: false,
            onTap: () => _setBoard(isDesktop ? null : boardId, 'desktop'),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              height: 40,
              decoration: BoxDecoration(
                color: isDesktop
                    ? PinterestTheme.primary
                    : PinterestTheme.getSecondaryBg(context),
                borderRadius: BorderRadius.circular(PinterestTheme.radiusFull),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    isDesktop ? Icons.check_circle_rounded : Icons.monitor_rounded,
                    size: 16,
                    color: isDesktop ? Colors.white : PinterestTheme.getInk(context),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    isDesktop ? 'PC Active' : 'Use on PC',
                    style: GoogleFonts.inter(
                      color: isDesktop ? Colors.white : PinterestTheme.getInk(context),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
