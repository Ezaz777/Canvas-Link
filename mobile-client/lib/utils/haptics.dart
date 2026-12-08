import 'dart:async';
import 'package:flutter/services.dart';
import 'settings.dart';

/// Semantic haptic feedback engine tuned for tactile "pop & click" interactions.
class HapticEngine {
  HapticEngine._();

  static Future<void> init() async {
    await Settings.getHapticsEnabled();
  }

  static bool get _enabled => Settings.hapticsEnabledCache;

  /// Crisp light tick for carousel snaps, dot changes, and filter chip selections.
  static void tick() {
    if (!_enabled) return;
    try {
      HapticFeedback.selectionClick();
    } catch (_) {}
  }

  /// Satisfying spring pop for nav bar switches, buttons, cards, and modals.
  static void pop() {
    if (!_enabled) return;
    try {
      HapticFeedback.lightImpact();
    } catch (_) {}
  }

  /// Rhythmic double-click confirmation for activating boards or toggling schedule.
  static void confirm() {
    if (!_enabled) return;
    try {
      HapticFeedback.mediumImpact();
      Timer(const Duration(milliseconds: 50), () {
        if (_enabled) HapticFeedback.lightImpact();
      });
    } catch (_) {}
  }

  /// Celebratory multi-stage haptic burst when a wallpaper is applied.
  static void successBurst() {
    if (!_enabled) return;
    try {
      HapticFeedback.heavyImpact();
      Timer(const Duration(milliseconds: 60), () {
        if (_enabled) HapticFeedback.mediumImpact();
      });
      Timer(const Duration(milliseconds: 120), () {
        if (_enabled) HapticFeedback.lightImpact();
      });
    } catch (_) {}
  }

  /// Subtle error / boundary nudge.
  static void warning() {
    if (!_enabled) return;
    try {
      HapticFeedback.heavyImpact();
    } catch (_) {}
  }
}
