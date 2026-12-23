/// WallpaperSync — API Service
/// Handles all HTTP communication with the Cloudflare Workers backend.

import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import '../utils/settings.dart';

class ApiService {
  static const String baseUrl = 'https://wallpaper-sync-api.canvaslink.workers.dev';

  /// Every request has a hard timeout so a dead network can never leave the
  /// app stuck on a loading spinner.
  static const Duration _requestTimeout = Duration(seconds: 12);

  final String? _token;

  ApiService(this._token);

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

  Future<http.Response> _send(Future<http.Response> request) async {
    try {
      return await request.timeout(_requestTimeout);
    } on TimeoutException {
      throw ApiException(
        'The connection timed out. Please check your internet connection and try again.',
        408,
      );
    }
  }

  /// Fetch wallpaper URL from the backend.
  /// Supports frequency and hour parameters for interval cycling.
  Future<Map<String, dynamic>> getWallpaper({int? frequency, int? hour}) async {
    final freq = frequency ?? 24;
    final currentHour = hour ?? DateTime.now().hour;
    final url = '$baseUrl/api/get-wallpaper?device_type=mobile&frequency=$freq&hour=$currentHour';

    http.Response? response;
    // Transient retry loop (up to 2 attempts) to handle momentary network blips
    for (int attempt = 0; attempt < 2; attempt++) {
      try {
        response = await _send(http.get(Uri.parse(url), headers: _headers));
        if (response.statusCode == 200 || response.statusCode == 401 || response.statusCode == 400 || response.statusCode == 404) {
          break;
        }
      } on ApiException {
        if (attempt == 1) rethrow;
      } catch (e) {
        if (attempt == 1) rethrow;
      }
      await Future.delayed(const Duration(milliseconds: 400));
    }

    if (response == null) {
      throw ApiException('Failed to connect to server. Please check your internet connection.', 500);
    }

    if (response.statusCode == 401) {
      throw UnauthorizedException('Session expired. Please log in again.');
    }

    if (response.statusCode != 200) {
      try {
        final body = jsonDecode(response.body);
        throw ApiException(
          body['message'] ?? body['error'] ?? 'Failed to fetch wallpaper',
          response.statusCode,
          body['code'] ?? body['error'],
        );
      } catch (e) {
        if (e is ApiException) rethrow;
        throw ApiException(
          'Failed to fetch wallpaper (Server error ${response.statusCode})',
          response.statusCode,
        );
      }
    }

    return jsonDecode(response.body);
  }

  /// Set or deactivate the user's Pinterest board ID.
  /// Pass null to deactivate the board for the specified device.
  Future<void> setBoard(String? boardId, [String deviceType = 'mobile']) async {
    final response = await _send(http.post(
      Uri.parse('$baseUrl/api/set-board'),
      headers: _headers,
      body: jsonEncode({'board_id': boardId, 'device_type': deviceType}),
    ));

    if (response.statusCode != 200) {
      try {
        final body = jsonDecode(response.body);
        throw ApiException(
          body['message'] ?? body['error'] ?? 'Failed to update board',
          response.statusCode,
          body['code'] ?? body['error'],
        );
      } catch (e) {
        if (e is ApiException) rethrow;
        throw ApiException(
          'Failed to update board (${response.statusCode})',
          response.statusCode,
        );
      }
    }
  }

  /// Delete a pin from the user's Pinterest board.
  Future<void> deletePin(String pinId) async {
    final response = await _send(http.delete(
      Uri.parse('$baseUrl/api/delete-pin/$pinId'),
      headers: _headers,
    ));

    if (response.statusCode == 401) {
      throw UnauthorizedException('Session expired. Please log in again.');
    }

    if (response.statusCode == 403) {
      throw UnauthorizedException(
          'Permission denied. Please re-authenticate to grant delete permissions.');
    }

    if (response.statusCode != 200) {
      final body = jsonDecode(response.body);
      throw ApiException(
        body['error'] ?? 'Failed to delete pin',
        response.statusCode,
      );
    }
  }

  /// Skip the current wallpaper and force the cycle forward.
  Future<void> skipWallpaper() async {
    final response = await _send(http.post(
      Uri.parse('$baseUrl/api/skip-wallpaper'),
      headers: _headers,
    ));

    if (response.statusCode == 401) {
      throw UnauthorizedException('Session expired. Please log in again.');
    }

    if (response.statusCode != 200) {
      final body = jsonDecode(response.body);
      throw ApiException(
        body['error'] ?? 'Failed to skip wallpaper',
        response.statusCode,
      );
    }
  }

  /// Report to the backend which pin was actually applied as wallpaper.
  /// This flags the pin as 'seen' and sets it as the active wallpaper.
  Future<void> setActiveWallpaper(
    String pinId, {
    String deviceType = 'mobile',
    int? frequency,
    int? hour,
    String? intervalKey,
  }) async {
    try {
      final freq = frequency ?? await Settings.getSyncFrequency();
      final now = DateTime.now();
      final currentHour = hour ?? now.hour;
      final key = intervalKey ?? Settings.getIntervalKey(now, freq);

      final response = await _send(http.post(
        Uri.parse('$baseUrl/api/set-active-wallpaper'),
        headers: _headers,
        body: jsonEncode({
          'pin_id': pinId,
          'device_type': deviceType,
          'frequency': freq,
          'hour': currentHour,
          'interval_key': key,
        }),
      ));

      if (response.statusCode == 401) {
        throw UnauthorizedException('Session expired. Please log in again.');
      }

      if (response.statusCode != 200) {
        final body = jsonDecode(response.body);
        print('ApiService: setActiveWallpaper failed: ${body['error']}');
      }
    } catch (e) {
      // Non-critical: don't crash the app if flagging fails,
      // but log it so we can debug
      if (e is UnauthorizedException) rethrow;
      print('ApiService: setActiveWallpaper error (non-fatal): $e');
    }
  }

  /// Get all pins + board metadata from the user's selected board.
  Future<Map<String, dynamic>> getBoardPinsPayload() async {
    final response = await _send(http.get(
      Uri.parse('$baseUrl/api/board-pins?device_type=mobile'),
      headers: _headers,
    ));

    if (response.statusCode == 401) {
      throw UnauthorizedException('Session expired. Please log in again.');
    }

    if (response.statusCode != 200) {
      try {
        final body = jsonDecode(response.body);
        throw ApiException(
          body['message'] ?? body['error'] ?? 'Failed to fetch board pins',
          response.statusCode,
          body['code'] ?? body['error'],
        );
      } catch (e) {
        if (e is ApiException) rethrow;
        throw ApiException(
          'Failed to fetch board pins (${response.statusCode})',
          response.statusCode,
        );
      }
    }

    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  /// Get all pins from the user's selected board.
  Future<List<Map<String, dynamic>>> getBoardPins() async {
    final data = await getBoardPinsPayload();
    return List<Map<String, dynamic>>.from(data['pins'] ?? []);
  }

  /// Get the user's Pinterest boards and selection state.
  Future<Map<String, dynamic>> getBoards() async {
    final response = await _send(http.get(
      Uri.parse('$baseUrl/api/boards'),
      headers: _headers,
    ));

    if (response.statusCode == 401) {
      throw UnauthorizedException('Session expired. Please log in again.');
    }

    if (response.statusCode != 200) {
      final body = jsonDecode(response.body);
      throw ApiException(
        body['error'] ?? 'Failed to fetch boards',
        response.statusCode,
      );
    }

    return jsonDecode(response.body);
  }

  /// Fetch user Pro status and profile from the backend.
  Future<Map<String, dynamic>> getUserStatus() async {
    final response = await _send(http.get(
      Uri.parse('$baseUrl/api/user-status'),
      headers: _headers,
    ));

    if (response.statusCode == 401) {
      throw UnauthorizedException('Session expired. Please log in again.');
    }

    if (response.statusCode != 200) {
      throw ApiException('Failed to fetch user status', response.statusCode);
    }

    return jsonDecode(response.body);
  }

  /// Verify a Google Play In-App Purchase with the backend.
  Future<Map<String, dynamic>> verifyPurchase({
    required String productId,
    required String purchaseToken,
    String? orderId,
  }) async {
    final response = await _send(http.post(
      Uri.parse('$baseUrl/api/verify-purchase'),
      headers: _headers,
      body: jsonEncode({
        'product_id': productId,
        'purchase_token': purchaseToken,
        'order_id': orderId,
      }),
    ));

    if (response.statusCode == 401) {
      throw UnauthorizedException('Session expired. Please log in again.');
    }

    if (response.statusCode != 200) {
      final body = jsonDecode(response.body);
      throw ApiException(
        body['error'] ?? 'Failed to verify purchase',
        response.statusCode,
      );
    }

    return jsonDecode(response.body);
  }

  /// Get the Pinterest OAuth URL for login.
  static String getAuthUrl() => '$baseUrl/auth/pinterest?client=mobile';
}

// =============================================================================
// Custom Exceptions
// =============================================================================

class ApiException implements Exception {
  final String message;
  final int statusCode;
  final String? code;

  ApiException(this.message, this.statusCode, [this.code]);

  @override
  String toString() => message;
}

class UnauthorizedException extends ApiException {
  UnauthorizedException(String message) : super(message, 401, 'unauthorized');
}
