import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/ad_service.dart';
import '../services/auth_service.dart';
import '../utils/haptics.dart';
import '../utils/pinterest_theme.dart';
import '../utils/settings.dart';
import '../widgets/ad_banner_widget.dart';
import '../widgets/app_toast.dart';
import '../widgets/premium_motion.dart';
import '../workers/wallpaper_worker.dart';
import 'login_screen.dart';
import 'onboarding_screen.dart';

class SettingsTabScreen extends StatefulWidget {
  final VoidCallback? onSettingsChanged;
  final int refreshSignal;

  const SettingsTabScreen({
    super.key,
    this.onSettingsChanged,
    this.refreshSignal = 0,
  });

  @override
  State<SettingsTabScreen> createState() => _SettingsTabScreenState();
}

class _SettingsTabScreenState extends State<SettingsTabScreen> {
  int _syncFrequency = 24;
  TimeOfDay _dailySyncTime = const TimeOfDay(hour: 8, minute: 0);
  String _screenTarget = 'both';
  bool _hapticsEnabled = true;
  DateTime? _adFreeUntil;
  bool _isGuest = false;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void didUpdateWidget(covariant SettingsTabScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.refreshSignal != oldWidget.refreshSignal) {
      _loadAll();
    }
  }

  Future<void> _loadAll() async {
    final results = await Future.wait([
      Settings.getSyncFrequency(),
      Settings.getDailySyncTime(),
      Settings.getScreenTarget(),
      Settings.getHapticsEnabled(),
      Settings.getAdFreeUntil(),
      AuthService.isGuest(),
    ]);
    if (!mounted) return;
    setState(() {
      _syncFrequency = results[0] as int;
      _dailySyncTime = results[1] as TimeOfDay;
      _screenTarget = results[2] as String;
      _hapticsEnabled = results[3] as bool;
      _adFreeUntil = results[4] as DateTime?;
      _isGuest = results[5] as bool;
    });
  }

  Future<void> _setFrequency(int freq) async {
    HapticEngine.confirm();
    await Settings.setSyncFrequency(freq);
    // Guests have no account, so there is no background sync to register.
    if (!_isGuest && !(await AuthService.isGuest())) {
      await WallpaperWorker.registerPeriodicSync(forceUpdate: true);
    }
    if (!mounted) return;
    setState(() => _syncFrequency = freq);
    widget.onSettingsChanged?.call();
    AppToast.show(
      context,
      message:
          'Rotation: ${Settings.getFrequencyDisplayString(freq, dailyTime: _dailySyncTime)}',
      icon: Icons.autorenew_rounded,
      triggerHaptic: false,
    );
  }

  Future<void> _pickDailyTime() async {
    HapticEngine.pop();
    final picked = await showTimePicker(
      context: context,
      initialTime: _dailySyncTime,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: PinterestTheme.primary,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      await Settings.setDailySyncTime(picked.hour, picked.minute);
      if (!_isGuest && !(await AuthService.isGuest())) {
        await WallpaperWorker.registerPeriodicSync(forceUpdate: true);
      }
      if (!mounted) return;
      HapticEngine.confirm();
      setState(() => _dailySyncTime = picked);
      widget.onSettingsChanged?.call();
    }
  }

  Future<void> _setScreenTarget(String target) async {
    HapticEngine.pop();
    await Settings.setScreenTarget(target);
    if (!mounted) return;
    setState(() => _screenTarget = target);
    widget.onSettingsChanged?.call();
  }

  Future<void> _setTheme(String mode) async {
    HapticEngine.pop();
    await Settings.setThemeMode(mode);
    PinterestTheme.applyThemePreference(mode);
    if (mounted) setState(() {});
  }

  Future<void> _toggleHaptics(bool val) async {
    await Settings.setHapticsEnabled(val);
    if (!mounted) return;
    setState(() => _hapticsEnabled = val);
    if (val) HapticEngine.confirm();
  }

  Future<void> _activateAdFreePass() async {
    HapticEngine.pop();
    await AdService.instance.showRewardedAdForPass(
      onGranted: () async {
        final until = await Settings.getAdFreeUntil();
        if (!mounted) return;
        HapticEngine.successBurst();
        setState(() => _adFreeUntil = until);
        AppToast.show(
          context,
          message: '24-Hour Ad-Free Pass activated! Enjoy.',
          icon: Icons.card_giftcard_rounded,
          triggerHaptic: false,
        );
      },
      onNotReady: () {
        if (!mounted) return;
        AppToast.show(
          context,
          message: 'Ad is still loading—please try again in a few seconds.',
          type: AppToastType.info,
        );
      },
    );
  }

  Future<void> _logout() async {
    HapticEngine.confirm();
    await AuthService.clearAll();
    await WallpaperWorker.cancelAll();
    try {
      await Clipboard.setData(const ClipboardData(text: ''));
    } catch (_) {}
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  String _formatRemainingAdFree() {
    if (_adFreeUntil == null) return '';
    final diff = _adFreeUntil!.difference(DateTime.now());
    if (diff.isNegative) return '';
    final hours = diff.inHours;
    final mins = diff.inMinutes.remainder(60);
    return '${hours}h ${mins}m remaining';
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final adFreeActive = _adFreeUntil != null && _adFreeUntil!.isAfter(DateTime.now());

    return Scaffold(
      backgroundColor: PinterestTheme.getSurfaceSoft(context),
      body: SafeArea(
        bottom: false,
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(16, 10, 16, bottomInset + 104),
          children: [
            Text(
              'Schedule & Settings',
              style: GoogleFonts.inter(
                color: PinterestTheme.getInk(context),
                fontSize: 20,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            ),
            Text(
              'Customize auto-rotation, theme, haptics, and ad preferences',
              style: GoogleFonts.inter(
                color: PinterestTheme.getMute(context),
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 18),

            // 1. Appearance (Light | Dark | AMOLED | System)
            _sectionLabel(context, 'Appearance'),
            const SizedBox(height: 8),
            ValueListenableBuilder<String>(
              valueListenable: PinterestTheme.themePreferenceNotifier,
              builder: (context, activePref, _) {
                return Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: PinterestTheme.getSurfaceCard(context),
                    borderRadius: BorderRadius.circular(PinterestTheme.radiusFull),
                    border: Border.all(color: PinterestTheme.getHairlineSoft(context)),
                  ),
                  child: Row(
                    children: [
                      _themeSeg(context, 'system', 'Auto', activePref),
                      _themeSeg(context, 'light', 'Light', activePref),
                      _themeSeg(context, 'dark', 'Dark', activePref),
                      _themeSeg(context, 'amoled', 'AMOLED', activePref),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 20),

            // 2. Wallpaper Screen Target
            _sectionLabel(context, 'Apply Wallpapers To'),
            const SizedBox(height: 8),
            Row(
              children: [
                _targetCard(context, 'both', Icons.devices_rounded, 'Both'),
                const SizedBox(width: 8),
                _targetCard(context, 'home', Icons.home_rounded, 'Home'),
                const SizedBox(width: 8),
                _targetCard(context, 'lock', Icons.lock_outline_rounded, 'Lock'),
              ],
            ),
            const SizedBox(height: 20),

            // 3. Auto-Rotation Frequency
            _sectionLabel(context, 'Auto-Rotation Frequency'),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: PinterestTheme.cardDecoration(context: context, soft: true),
              child: Column(
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: Settings.availableFrequencies.map((freq) {
                      final isSelected = _syncFrequency == freq;
                      final label = freq == 0
                          ? 'Off'
                          : freq == 24
                              ? 'Daily'
                              : 'Every ${freq}h';
                      return BouncyTap(
                        enableHaptic: false,
                        onTap: () => _setFrequency(freq),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? PinterestTheme.primary
                                : PinterestTheme.getCanvas(context),
                            borderRadius:
                                BorderRadius.circular(PinterestTheme.radiusFull),
                            border: Border.all(
                              color: isSelected
                                  ? Colors.transparent
                                  : PinterestTheme.getHairlineSoft(context),
                            ),
                          ),
                          child: Text(
                            label,
                            style: GoogleFonts.inter(
                              color: isSelected
                                  ? Colors.white
                                  : PinterestTheme.getInk(context),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  if (_syncFrequency == 24) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: PinterestTheme.primary.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                            color: PinterestTheme.primary.withOpacity(0.25)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.access_time_filled_rounded,
                              color: PinterestTheme.primary, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Daily Change Time',
                                  style: GoogleFonts.inter(
                                    color: PinterestTheme.getMute(context),
                                    fontSize: 11.5,
                                  ),
                                ),
                                Text(
                                  Settings.formatTimeOfDayDisplay(
                                    _dailySyncTime.hour,
                                    _dailySyncTime.minute,
                                  ),
                                  style: GoogleFonts.inter(
                                    color: PinterestTheme.getInk(context),
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          BouncyTap(
                            onTap: _pickDailyTime,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 7),
                              decoration: BoxDecoration(
                                color: PinterestTheme.primary,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                'Change',
                                style: GoogleFonts.inter(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 4. Tactile Haptics & Interactive Guide
            _sectionLabel(context, 'Experience & Guide'),
            const SizedBox(height: 8),
            Container(
              decoration: PinterestTheme.cardDecoration(context: context, soft: true),
              child: Column(
                children: [
                  SwitchListTile.adaptive(
                    value: _hapticsEnabled,
                    activeColor: PinterestTheme.primary,
                    title: Text(
                      'Tactile Pop & Click Haptics',
                      style: GoogleFonts.inter(
                        color: PinterestTheme.getInk(context),
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      'Crisp haptic feedback on swipes, pills, and wallpaper apply',
                      style: GoogleFonts.inter(
                        color: PinterestTheme.getMute(context),
                        fontSize: 12,
                      ),
                    ),
                    onChanged: _toggleHaptics,
                  ),
                  Divider(
                    height: 1,
                    color: PinterestTheme.getHairlineSoft(context),
                  ),
                  ListTile(
                    leading: const Icon(Icons.play_circle_fill_rounded,
                        color: PinterestTheme.primary),
                    title: Text(
                      'Replay Animated App Guide',
                      style: GoogleFonts.inter(
                        color: PinterestTheme.getInk(context),
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      'Preview the new update walkthrough & live theme switcher',
                      style: GoogleFonts.inter(
                        color: PinterestTheme.getMute(context),
                        fontSize: 12,
                      ),
                    ),
                    trailing: Icon(Icons.chevron_right_rounded,
                        color: PinterestTheme.getMute(context)),
                    onTap: () {
                      HapticEngine.pop();
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const OnboardingScreen(isReviewMode: true),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 5. AdMob Support & 24-Hour Ad-Free Pass
            _sectionLabel(context, 'Keep It 100% Free'),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: PinterestTheme.cardDecoration(context: context, soft: true),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.favorite_rounded,
                          color: PinterestTheme.primary, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          adFreeActive
                              ? 'Ad-Free Pass Active (${_formatRemainingAdFree()})'
                              : 'All features unlocked forever • Supported by light ads',
                          style: GoogleFonts.inter(
                            color: PinterestTheme.getInk(context),
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (!adFreeActive) ...[
                    const SizedBox(height: 12),
                    BouncyTap(
                      onTap: _activateAdFreePass,
                      child: Container(
                        width: double.infinity,
                        height: 42,
                        decoration: BoxDecoration(
                          color: PinterestTheme.getCanvas(context),
                          borderRadius:
                              BorderRadius.circular(PinterestTheme.radiusFull),
                          border: Border.all(color: PinterestTheme.primary),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.card_giftcard_rounded,
                                color: PinterestTheme.primary, size: 17),
                            const SizedBox(width: 7),
                            Text(
                              'Watch 1 Short Ad for 24h Ad-Free',
                              style: GoogleFonts.inter(
                                color: PinterestTheme.primary,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const AdBannerWidget(style: AdWindowStyle.adaptiveBanner),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 6. Sign Out
            BouncyTap(
              onTap: _logout,
              child: Container(
                height: 48,
                decoration: BoxDecoration(
                  color: PinterestTheme.error.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(PinterestTheme.radiusFull),
                  border: Border.all(color: PinterestTheme.error.withOpacity(0.28)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.logout_rounded,
                        color: PinterestTheme.error, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      _isGuest ? 'Exit Starter Pack & Connect Pinterest' : 'Sign Out of Pinterest',
                      style: GoogleFonts.inter(
                        color: PinterestTheme.error,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(BuildContext context, String text) {
    return Text(
      text.toUpperCase(),
      style: GoogleFonts.inter(
        color: PinterestTheme.getMute(context),
        fontSize: 11,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.9,
      ),
    );
  }

  Widget _themeSeg(
    BuildContext context,
    String mode,
    String label,
    String activePref,
  ) {
    final isSelected = activePref == mode;
    return Expanded(
      child: BouncyTap(
        enableHaptic: false,
        onTap: () => _setTheme(mode),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          height: 36,
          decoration: BoxDecoration(
            color: isSelected
                ? PinterestTheme.primary
                : Colors.transparent,
            borderRadius: BorderRadius.circular(PinterestTheme.radiusFull),
          ),
          child: Center(
            child: Text(
              label,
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

  Widget _targetCard(
    BuildContext context,
    String target,
    IconData icon,
    String label,
  ) {
    final isSelected = _screenTarget == target;
    return Expanded(
      child: BouncyTap(
        enableHaptic: false,
        onTap: () => _setScreenTarget(target),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: isSelected
                ? PinterestTheme.primary.withOpacity(0.12)
                : PinterestTheme.getSurfaceCard(context),
            borderRadius: BorderRadius.circular(PinterestTheme.radiusMd),
            border: Border.all(
              color: isSelected
                  ? PinterestTheme.primary
                  : PinterestTheme.getHairlineSoft(context),
              width: isSelected ? 1.5 : 1.0,
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                size: 22,
                color: isSelected
                    ? PinterestTheme.primary
                    : PinterestTheme.getInk(context),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                style: GoogleFonts.inter(
                  color: isSelected
                      ? PinterestTheme.primary
                      : PinterestTheme.getInk(context),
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
}
