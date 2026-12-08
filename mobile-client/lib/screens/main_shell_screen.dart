import 'package:flutter/material.dart';
import '../widgets/floating_nav_bar.dart';
import 'board_screen.dart';
import 'dashboard_screen.dart';
import 'home_screen.dart';
import 'settings_tab_screen.dart';

/// Persistent navigation shell hosting Explore, Gallery, Boards, and Settings
/// above a Backdrops-style floating pill navigation bar.
class MainShellScreen extends StatefulWidget {
  final int initialIndex;

  const MainShellScreen({super.key, this.initialIndex = 0});

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  late int _currentIndex;
  bool _needsBoard = false;
  int _exploreRefreshSignal = 0;
  int _galleryRefreshSignal = 0;
  int _boardsRefreshSignal = 0;
  int _settingsRefreshSignal = 0;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
  }

  void _selectTab(int index) {
    if (index == _currentIndex) {
      // Tapping active tab refreshes it softly
      setState(() {
        if (index == 0) _exploreRefreshSignal++;
        if (index == 1) _galleryRefreshSignal++;
        if (index == 2) _boardsRefreshSignal++;
        if (index == 3) _settingsRefreshSignal++;
      });
      return;
    }
    setState(() {
      _currentIndex = index;
      if (index == 3) _settingsRefreshSignal++;
    });
  }

  void _onBoardChanged() {
    setState(() {
      _exploreRefreshSignal++;
      _galleryRefreshSignal++;
    });
  }

  void _onWallpaperAppliedFromGallery() {
    setState(() {
      _exploreRefreshSignal++;
    });
  }

  void _onSettingsChanged() {
    setState(() {
      _exploreRefreshSignal++;
      _galleryRefreshSignal++;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          IndexedStack(
            index: _currentIndex,
            children: [
              HomeScreen(
                refreshSignal: _exploreRefreshSignal,
                onOpenBoardsTab: () => _selectTab(2),
                onOpenGalleryTab: () => _selectTab(1),
                onOpenSettingsTab: () => _selectTab(3),
                onNeedsBoardChanged: (needs) {
                  if (mounted && _needsBoard != needs) {
                    setState(() => _needsBoard = needs);
                  }
                },
              ),
              BoardScreen(
                embeddedInShell: true,
                refreshSignal: _galleryRefreshSignal,
                onOpenBoardsTab: () => _selectTab(2),
                onWallpaperApplied: _onWallpaperAppliedFromGallery,
              ),
              DashboardScreen(
                embeddedInShell: true,
                refreshSignal: _boardsRefreshSignal,
                onBoardChanged: _onBoardChanged,
              ),
              SettingsTabScreen(
                refreshSignal: _settingsRefreshSignal,
                onSettingsChanged: _onSettingsChanged,
              ),
            ],
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: FloatingNavBar(
              currentIndex: _currentIndex,
              onTap: _selectTab,
              items: [
                const NavDestinationItem(
                  icon: Icons.explore_outlined,
                  activeIcon: Icons.explore_rounded,
                  label: 'Explore',
                ),
                const NavDestinationItem(
                  icon: Icons.grid_view_outlined,
                  activeIcon: Icons.grid_view_rounded,
                  label: 'Gallery',
                ),
                NavDestinationItem(
                  icon: Icons.layers_outlined,
                  activeIcon: Icons.layers_rounded,
                  label: 'Boards',
                  showDot: _needsBoard,
                ),
                const NavDestinationItem(
                  icon: Icons.tune_outlined,
                  activeIcon: Icons.tune_rounded,
                  label: 'Settings',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
