/// WallpaperSync — Authentication Service
/// Manages secure token storage using flutter_secure_storage.

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AuthService {
  static const _tokenKey = 'wallpaper_sync_jwt';
  static const _guestKey = 'wallpaper_sync_guest_mode';

  // In-memory copy so guest mode still works for this session if secure storage fails.
  static bool _guestMemory = false;
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      encryptedSharedPreferences: true,
      resetOnError: true,
    ),
  );

  /// Save the JWT token securely.
  static Future<void> saveToken(String token) async {
    try {
      await _storage.write(key: _tokenKey, value: token);
      // A real login replaces guest (starter pack) mode.
      _guestMemory = false;
      await _storage.delete(key: _guestKey);
    } catch (e) {
      print('AuthService: Error writing token: $e');
    }
  }

  /// Turn starter-pack (no account) mode on or off.
  static Future<void> setGuestMode(bool guest) async {
    _guestMemory = guest;
    try {
      if (guest) {
        await _storage.write(key: _guestKey, value: 'true');
      } else {
        await _storage.delete(key: _guestKey);
      }
    } catch (e) {
      print('AuthService: Error writing guest mode: $e');
    }
  }

  /// True when the user is using the bundled starter pack without an account.
  static Future<bool> isGuest() async {
    try {
      final stored = await _storage.read(key: _guestKey) == 'true';
      if (stored) _guestMemory = true;
      return _guestMemory || stored;
    } catch (e) {
      print('AuthService: Error reading guest mode: $e');
      return _guestMemory;
    }
  }

  /// Retrieve the stored JWT token.
  /// Returns null if not logged in or on KeyStore read error.
  static Future<String?> getToken() async {
    try {
      return await _storage.read(key: _tokenKey);
    } catch (e) {
      print('AuthService: Error reading token: $e');
      return null;
    }
  }

  /// Delete the stored token (logout).
  static Future<void> deleteToken() async {
    try {
      await _storage.delete(key: _tokenKey);
    } catch (e) {
      print('AuthService: Error deleting token: $e');
    }
  }

  /// Check if the user is logged in (has a stored token).
  static Future<bool> isLoggedIn() async {
    final token = await getToken();
    return token != null && token.isNotEmpty;
  }

  /// Clear all stored data.
  static Future<void> clearAll() async {
    _guestMemory = false;
    try {
      await _storage.deleteAll();
    } catch (e) {
      print('AuthService: Error clearing storage: $e');
    }
  }
}
