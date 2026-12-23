/// WallpaperSync — Wallpaper Service
/// Handles the full wallpaper sync pipeline for the mobile client.

import 'dart:io';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:async_wallpaper/async_wallpaper.dart';
import '../utils/settings.dart';
import 'api_service.dart';
import 'auth_service.dart';

class WallpaperService {
  static const MethodChannel _nativeChannel = MethodChannel('com.wallpapersync.app/wallpaper');

  /// Resolves the screen target string ('both', 'home', 'lock').
  static Future<String> _resolveTarget({String? target}) async {
    if (target != null && (target == 'home' || target == 'lock' || target == 'both')) {
      return target;
    }
    return await Settings.getScreenTarget();
  }

  /// Full wallpaper sync pipeline:
  /// 1. Load auth token
  /// 2. Fetch wallpaper URL from backend based on frequency & current hour
  /// 3. Download the image
  /// 4. Set as wallpaper via native WallpaperManager (Home, Lock, or Both based on settings)
  ///
  /// Returns true on success, throws on failure.
  static Future<bool> syncWallpaper({String? target, int? frequency, int? hour}) async {
    // 1. Get auth token
    final token = await AuthService.getToken();
    if (token == null) {
      throw UnauthorizedException('No auth token found. Please log in again.');
    }

    final freq = frequency ?? await Settings.getSyncFrequency();
    final now = DateTime.now();
    final currentHour = hour ?? now.hour;

    // 2. Fetch wallpaper URL from backend for this interval
    final api = ApiService(token);
    final data = await api.getWallpaper(frequency: freq, hour: currentHour);
    final imageUrl = data['image_url'] as String?;

    if (imageUrl == null || imageUrl.isEmpty) {
      throw ApiException('No wallpaper image found in response.', 404);
    }

    print('WallpaperSync: Got wallpaper URL for pin ${data['pin_id']} (hour: $currentHour, freq: ${freq}h)');

    // 3. Download the image
    final imagePath = await _downloadImage(imageUrl);
    if (imagePath == null) {
      throw ApiException(
          'Failed to download wallpaper image. Please check your internet connection.',
          500);
    }

    // 4. Set as wallpaper (Home, Lock, or Both)
    final resolvedTarget = await _resolveTarget(target: target);
    final bool result = await _applyToDevice(imagePath, resolvedTarget);
    
    if (!result) {
      throw ApiException(
          'Failed to set wallpaper on device. Check wallpaper permissions.',
          500);
    }

    // Record last sync date, interval key, and active pin
    if (data['date'] != null) {
      await Settings.setLastSyncDate(data['date'] as String);
    }
    final intervalKey = Settings.getIntervalKey(now, freq);
    await Settings.setLastSyncIntervalKey(intervalKey);

    final pinId = data['pin_id'] as String?;
    if (pinId != null) {
      await Settings.setActivePinId(pinId);
    }
    await Settings.setActiveImageUrl(imageUrl);

    print('WallpaperSync: Wallpaper applied successfully for interval $intervalKey!');
    return true;
  }

  /// Applies a wallpaper that is bundled inside the app (starter pack).
  /// Works fully offline, with no account and no network.
  static Future<bool> setWallpaperFromAsset(String assetPath,
      {String? target}) async {
    final data = await rootBundle.load(assetPath);
    final tempDir = await getTemporaryDirectory();
    final filePath =
        '${tempDir.path}/wallpaper_asset_${DateTime.now().millisecondsSinceEpoch}.jpg';
    final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    await File(filePath).writeAsBytes(bytes, flush: true);

    final resolvedTarget = await _resolveTarget(target: target);
    final bool result = await _applyToDevice(filePath, resolvedTarget);
    if (!result) {
      throw ApiException('Failed to set wallpaper on device.', 500);
    }
    return true;
  }

  /// Instantly downloads and applies a specific image as the wallpaper.
  /// Bypasses the daily backend sync logic. Asset paths are applied offline.
  static Future<bool> setWallpaperFromUrl(String url, {String? target}) async {
    if (url.startsWith('assets/')) {
      return setWallpaperFromAsset(url, target: target);
    }
    print('WallpaperSync: Setting manual wallpaper...');
    final imagePath = await _downloadImage(url);
    if (imagePath == null) {
      throw ApiException('Failed to download image from Pinterest.', 500);
    }

    final resolvedTarget = await _resolveTarget(target: target);
    final bool result = await _applyToDevice(imagePath, resolvedTarget);
    
    if (!result) {
      throw ApiException('Failed to set wallpaper on device.', 500);
    }
    return true;
  }

  /// Applies wallpaper to device natively via WallpaperManager stream, with fallback to plugin.
  static Future<bool> _applyToDevice(String filePath, String target) async {
    // 1. Try native MethodChannel (100% crash-free, stream-based, background thread)
    try {
      final result = await _nativeChannel.invokeMethod('setWallpaper', {
        'filePath': filePath,
        'location': target,
      });
      if (result == true) {
        print('WallpaperSync: Wallpaper set successfully via native channel ($target)');
        return true;
      }
    } catch (e) {
      print('WallpaperSync: Native channel invocation exception: $e. Trying fallback...');
    }

    // 2. Fallback to async_wallpaper plugin (used in headless background WorkManager isolates)
    try {
      final WallpaperTarget wpTarget;
      if (target == 'home') {
        wpTarget = WallpaperTarget.home;
      } else if (target == 'lock') {
        wpTarget = WallpaperTarget.lock;
      } else {
        wpTarget = WallpaperTarget.both;
      }

      final result = await AsyncWallpaper.applyWallpaper(
        StaticWallpaperRequest(
          source: WallpaperSource.filePath(filePath),
          target: wpTarget,
          strategy: WallpaperApplyStrategy.direct,
        ),
      );

      if (result.status == WallpaperOperationStatus.applied ||
          result.status == WallpaperOperationStatus.previewOpened) {
        return true;
      }
      if (target == 'both' &&
          (result.home?.status == WallpaperTargetStatus.applied ||
              result.lock?.status == WallpaperTargetStatus.applied)) {
        return true;
      }

      throw ApiException(
        result.errorMessage ?? 'Failed to apply wallpaper (${result.status.name}).',
        500,
      );
    } catch (err) {
      if (err is ApiException) rethrow;
      print('WallpaperSync: Fallback plugin also failed: $err');
      throw ApiException('Error applying wallpaper: $err', 500);
    }
  }

  /// Download an image from URL to a temporary file with retry fallbacks.
  static Future<String?> _downloadImage(String url) async {
    final candidateUrls = <String>[url];

    // Build fallback URLs for Pinterest CDN variants
    if (url.contains('/originals/')) {
      candidateUrls.add(url.replaceAll('/originals/', '/1200x/'));
      candidateUrls.add(url.replaceAll('/originals/', '/736x/'));
      candidateUrls.add(url.replaceAll('/originals/', '/600x/'));
    } else if (url.contains('/1200x/')) {
      candidateUrls.add(url.replaceAll('/1200x/', '/736x/'));
      candidateUrls.add(url.replaceAll('/1200x/', '/600x/'));
    }

    final headers = {
      'User-Agent':
          'Mozilla/5.0 (Linux; Android 10; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36',
      'Accept': 'image/webp,image/apng,image/*,*/*;q=0.8',
    };

    // Try at most two variants, each with a hard timeout, so a slow CDN can
    // never keep the "Applying..." spinner running for minutes.
    for (final candidate in candidateUrls.take(2)) {
      try {
        final response = await http
            .get(Uri.parse(candidate), headers: headers)
            .timeout(const Duration(seconds: 20));
        if (response.statusCode == 200 && response.bodyBytes.isNotEmpty) {
          final tempDir = await getTemporaryDirectory();
          
          // Clean up old cached wallpapers to save space
          try {
            final files = tempDir.listSync();
            for (var file in files) {
              if (file.path.contains('wallpaper_')) {
                file.deleteSync();
              }
            }
          } catch (_) {}

          final timestamp = DateTime.now().millisecondsSinceEpoch;
          final filePath = '${tempDir.path}/wallpaper_download_$timestamp.jpg';
          final file = File(filePath);
          await file.writeAsBytes(response.bodyBytes);
          return filePath;
        }
      } catch (e) {
        print('WallpaperSync: Download attempt failed for $candidate: $e');
      }
    }

    return null;
  }
}
