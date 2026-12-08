/**
 * Wallpaper Engine route.
 *
 * GET /api/get-wallpaper — The core endpoint. Validates subscription,
 *     fetches board pins, selects one deterministically based on date + userId,
 *     and returns the original-resolution image URL.
 */

import { IRequest } from 'itty-router';
import { extractBearerToken, verifyToken } from '../middleware/auth';
import { decrypt, encrypt } from '../utils/crypto';
import { getSeededIndex, getTodayDateString, selectNextPin } from '../utils/sync';
import { refreshAccessToken, getBoardPins, deletePin } from '../services/pinterest';
import { verifyGooglePlayProductPurchase } from '../services/googlePlay';
import {
  isCuratedBoardId,
  listCuratedBoards,
  curatedBoardExists,
  getCuratedBoardPins,
} from '../db/curated';
import { Env } from '../index';

interface UserRow {
  id: string;
  encrypted_refresh_token: string;
  board_id: string | null;
  mobile_board_id: string | null;
  desktop_board_id: string | null;
  subscription_status: string;
  skip_offset: number;
}

interface TokenCacheEntry {
  accessToken: string;
  expiresAt: number;
}

interface PinsCacheEntry {
  pins: any[];
  expiresAt: number;
}

// In-memory cache across Cloudflare Worker warm invocations
const tokenCache = new Map<string, TokenCacheEntry>();
const pinsCache = new Map<string, PinsCacheEntry>();

async function getValidAccessToken(
  userId: string,
  encryptedRefreshToken: string,
  env: Env,
  forceRefresh: boolean = false
): Promise<string> {
  const now = Date.now();
  const cached = tokenCache.get(userId);
  if (!forceRefresh && cached && cached.expiresAt > now) {
    return cached.accessToken;
  }

  const refreshToken = await decrypt(encryptedRefreshToken, env.ENCRYPTION_KEY);
  const tokenData = await refreshAccessToken(
    refreshToken,
    env.PINTEREST_APP_ID,
    env.PINTEREST_APP_SECRET
  );

  tokenCache.set(userId, {
    accessToken: tokenData.access_token,
    expiresAt: now + 50 * 60 * 1000, // Cache for 50 minutes (valid for 30 days)
  });

  if (tokenData.refresh_token && tokenData.refresh_token !== refreshToken) {
    const newEncryptedToken = await encrypt(tokenData.refresh_token, env.ENCRYPTION_KEY);
    await env.DB.prepare(
      'UPDATE users SET encrypted_refresh_token = ?, updated_at = datetime(\'now\') WHERE id = ?'
    ).bind(newEncryptedToken, userId).run();
  }

  return tokenData.access_token;
}

async function getCachedBoardPins(
  userId: string,
  encryptedRefreshToken: string,
  boardId: string,
  env: Env
): Promise<any[]> {
  // Curated starter boards live directly in D1 and do not require Pinterest API calls
  if (isCuratedBoardId(boardId)) {
    return getCuratedBoardPins(boardId, env);
  }

  const now = Date.now();
  const cached = pinsCache.get(boardId);
  if (cached && cached.expiresAt > now && cached.pins.length > 0) {
    return cached.pins;
  }

  let accessToken = await getValidAccessToken(userId, encryptedRefreshToken, env);
  try {
    const pins = await getBoardPins(accessToken, boardId);
    pinsCache.set(boardId, {
      pins,
      expiresAt: now + 5 * 60 * 1000, // Cache board pins for 5 minutes
    });
    return pins;
  } catch (err: any) {
    // If Pinterest token expired or returned 401, refresh once
    accessToken = await getValidAccessToken(userId, encryptedRefreshToken, env, true);
    const pins = await getBoardPins(accessToken, boardId);
    pinsCache.set(boardId, {
      pins,
      expiresAt: Date.now() + 5 * 60 * 1000,
    });
    return pins;
  }
}

export function registerWallpaperRoutes(router: any) {
  /**
   * GET /api/get-wallpaper
   * Returns the wallpaper URL. Supports frequency (1, 6, 12, 24 hours) and local hour cycling.
   */
  router.get('/api/get-wallpaper', async (request: IRequest, env: Env) => {
    // 1. Authenticate
    const token = extractBearerToken(request as unknown as Request);
    if (!token) {
      return Response.json(
        { error: 'Missing authorization token' },
        { status: 401 }
      );
    }

    let userId: string;
    try {
      const auth = await verifyToken(token, env.JWT_SECRET);
      userId = auth.userId;
    } catch {
      return Response.json(
        { error: 'Invalid or expired token' },
        { status: 401 }
      );
    }

    // 2. Fetch user
    const user = await env.DB.prepare(
      'SELECT id, encrypted_refresh_token, board_id, mobile_board_id, desktop_board_id, subscription_status, skip_offset FROM users WHERE id = ?'
    ).bind(userId).first<UserRow>();

    if (!user) {
      return Response.json({ error: 'User not found' }, { status: 404 });
    }

    const isPro = true; // 100% free for all users

    const url = new URL(request.url);
    const deviceType = url.searchParams.get('device_type');
    const frequencyParam = parseInt(url.searchParams.get('frequency') || '24', 10);
    const hourParam = parseInt(url.searchParams.get('hour') || '-1', 10);
    const currentHour = (hourParam >= 0 && hourParam <= 23) ? hourParam : new Date().getUTCHours();

    let targetBoardId: string | null = null;
    if (deviceType === 'mobile') {
      targetBoardId = user.mobile_board_id || (user.desktop_board_id ? null : user.board_id);
    } else if (deviceType === 'desktop') {
      targetBoardId = user.desktop_board_id || (user.mobile_board_id ? null : user.board_id);
    } else {
      targetBoardId = user.board_id || user.mobile_board_id || user.desktop_board_id;
    }

    if (!targetBoardId) {
      return Response.json(
        {
          error: 'No board selected',
          code: 'no_board_selected',
          message: deviceType === 'desktop'
            ? 'No Pinterest board is selected for PC. Please select a board in the Pinterest Auto Wallpaper settings.'
            : 'No Pinterest board is selected for Mobile. Please open Your Boards in the app to pick a board.',
        },
        { status: 400 }
      );
    }

    try {
      // 3. Fetch board pins with in-memory caching and token reuse (blazing fast, no rate-limits)
      const pins = await getCachedBoardPins(userId, user.encrypted_refresh_token, targetBoardId, env);

      if (pins.length === 0) {
        return Response.json(
          {
            error: 'No image pins found',
            code: 'no_pins_found',
            message: 'Your selected Pinterest board has no saved wallpapers or images. Please open Pinterest and save some image pins to this board!',
          },
          { status: 404 }
        );
      }

      // 4. Ensure priority state table exists
      await env.DB.prepare(`
        CREATE TABLE IF NOT EXISTS board_wallpaper_state (
          user_id TEXT NOT NULL,
          board_id TEXT NOT NULL,
          flagged_pins TEXT NOT NULL DEFAULT '[]',
          active_pin_id TEXT,
          active_interval_key TEXT,
          updated_at TEXT NOT NULL DEFAULT (datetime('now')),
          PRIMARY KEY (user_id, board_id)
        )
      `).run();

      const today = getTodayDateString();
      const freq = (frequencyParam > 0 && frequencyParam <= 24) ? frequencyParam : 24;
      const intervalIndex = Math.floor(currentHour / freq);
      // intervalKey is purely time-based. skip_offset only affects the selection
      // algorithm seed, NOT the interval identity — otherwise manual selections
      // via set-active-wallpaper get ignored after a skip.
      const intervalKey = `${today}_int${intervalIndex}`;

      const state = await env.DB.prepare(
        'SELECT user_id, board_id, flagged_pins, active_pin_id, active_interval_key FROM board_wallpaper_state WHERE user_id = ? AND board_id = ?'
      ).bind(userId, targetBoardId).first<{
        user_id: string;
        board_id: string;
        flagged_pins: string;
        active_pin_id: string | null;
        active_interval_key: string | null;
      }>();

      let currentFlagged: string[] = [];
      try {
        if (state?.flagged_pins) {
          currentFlagged = JSON.parse(state.flagged_pins);
        }
      } catch (_) {
        currentFlagged = [];
      }

      let selectedPin: any = null;
      let isUnflaggedCycle = false;
      let unflaggedPinId: string | null = null;

      // Check if current interval is already active and pin still exists on board
      if (state && state.active_interval_key === intervalKey && state.active_pin_id) {
        selectedPin = pins.find(p => String(p.id) === String(state.active_pin_id));
      }

      // If no active pin for this interval, run the smart priority flagging algorithm:
      // - Prioritizes new/unflagged pins over all flagged pins
      // - Never repeats flagged pins until all pins have been shown
      // - Unflags pins one-by-one (FIFO) once all have been shown
      if (!selectedPin) {
        const seed = (user.skip_offset || 0) + intervalIndex;
        const result = selectNextPin(pins, currentFlagged, seed);
        selectedPin = result.selectedPin;
        currentFlagged = result.flaggedPinIds;
        isUnflaggedCycle = result.isUnflaggedCycle;
        unflaggedPinId = result.unflaggedPinId;

        await env.DB.prepare(`
          INSERT INTO board_wallpaper_state (user_id, board_id, flagged_pins, active_pin_id, active_interval_key, updated_at)
          VALUES (?, ?, ?, ?, ?, datetime('now'))
          ON CONFLICT (user_id, board_id) DO UPDATE SET
            flagged_pins = excluded.flagged_pins,
            active_pin_id = excluded.active_pin_id,
            active_interval_key = excluded.active_interval_key,
            updated_at = datetime('now')
        `).bind(userId, targetBoardId, JSON.stringify(currentFlagged), String(selectedPin.id), intervalKey).run();
      }

      const activeFlaggedSet = new Set(currentFlagged.map(id => String(id)));
      const flaggedCount = pins.filter(p => activeFlaggedSet.has(String(p.id))).length;
      const unflaggedCount = Math.max(0, pins.length - flaggedCount);

      // 6. Extract the best resolution URL
      // Uncompressed native 4K orig master served to all users
      const images = selectedPin.media?.images || {};
      const originalUrl = images.orig?.url || images['1200x']?.url || images['736x']?.url || (Object.values(images)[0] as any)?.url;

      if (!originalUrl) {
        return Response.json(
          { error: 'Selected pin has no original image URL' },
          { status: 500 }
        );
      }

      return Response.json({
        image_url: originalUrl,
        pin_id: selectedPin.id,
        title: selectedPin.title || null,
        date: today,
        interval_key: intervalKey,
        total_pins: pins.length,
        flagged_count: flaggedCount,
        unflagged_count: unflaggedCount,
        is_unflagged_cycle: isUnflaggedCycle,
        unflagged_pin_id: unflaggedPinId,
        is_curated_board: isCuratedBoardId(targetBoardId),
        board_id: targetBoardId,
        is_pro: isPro,
      });
    } catch (err: any) {
      console.error('Wallpaper engine error:', err);
      return Response.json(
        { error: 'Failed to fetch wallpaper', details: err.message },
        { status: 500 }
      );
    }
  });

  /**
   * POST /api/set-board
   * Allows the user to set which Pinterest board to sync wallpapers from.
   */
  router.post('/api/set-board', async (request: IRequest, env: Env) => {
    const token = extractBearerToken(request as unknown as Request);
    if (!token) {
      return Response.json({ error: 'Missing authorization token' }, { status: 401 });
    }

    let userId: string;
    try {
      const auth = await verifyToken(token, env.JWT_SECRET);
      userId = auth.userId;
    } catch {
      return Response.json({ error: 'Invalid or expired token' }, { status: 401 });
    }

    const body = await (request as unknown as Request).json() as { board_id?: string | null, device_type?: string };
    const boardId = (body.board_id && body.board_id.trim() !== '' && body.board_id !== 'null') ? body.board_id.trim() : null;
    const deviceType = body.device_type || 'all';

    if (boardId && isCuratedBoardId(boardId)) {
      const exists = await curatedBoardExists(boardId, env);
      if (!exists) {
        return Response.json(
          { error: 'Curated board not found', code: 'board_not_found' },
          { status: 404 }
        );
      }
    }

    if (deviceType === 'mobile') {
      await env.DB.prepare(
        `UPDATE users SET 
          mobile_board_id = ?, 
          board_id = NULL,
          updated_at = datetime('now') 
         WHERE id = ?`
      ).bind(boardId, userId).run();
    } else if (deviceType === 'desktop') {
      await env.DB.prepare(
        `UPDATE users SET 
          desktop_board_id = ?, 
          board_id = NULL,
          updated_at = datetime('now') 
         WHERE id = ?`
      ).bind(boardId, userId).run();
    } else {
      await env.DB.prepare(
        `UPDATE users SET 
          board_id = NULL, 
          mobile_board_id = ?, 
          desktop_board_id = ?, 
          updated_at = datetime('now') 
         WHERE id = ?`
      ).bind(boardId, boardId, userId).run();
    }

    pinsCache.clear();
    return Response.json({ success: true, board_id: boardId, device_type: deviceType });
  });

  /**
   * POST /api/skip-wallpaper
   * Increments the user's skip_offset by 1 to manually cycle to the next wallpaper.
   */
  router.post('/api/skip-wallpaper', async (request: IRequest, env: Env) => {
    const token = extractBearerToken(request as unknown as Request);
    if (!token) {
      return Response.json({ error: 'Missing authorization token' }, { status: 401 });
    }

    let userId: string;
    try {
      const auth = await verifyToken(token, env.JWT_SECRET);
      userId = auth.userId;
    } catch {
      return Response.json({ error: 'Invalid or expired token' }, { status: 401 });
    }

    try {
      await env.DB.prepare(
        'UPDATE users SET skip_offset = skip_offset + 1, updated_at = datetime(\'now\') WHERE id = ?'
      ).bind(userId).run();

      return Response.json({ success: true, message: 'Wallpaper skipped' });
    } catch (err: any) {
      console.error('Failed to skip wallpaper:', err);
      return Response.json({ error: 'Failed to skip wallpaper', details: err.message }, { status: 500 });
    }
  });

  /**
   * POST /api/set-active-wallpaper
   * Flags a pin as seen/used and sets it as the active wallpaper for the board.
   */
  router.post('/api/set-active-wallpaper', async (request: IRequest, env: Env) => {
    const token = extractBearerToken(request as unknown as Request);
    if (!token) {
      return Response.json({ error: 'Missing authorization token' }, { status: 401 });
    }

    let userId: string;
    try {
      const auth = await verifyToken(token, env.JWT_SECRET);
      userId = auth.userId;
    } catch {
      return Response.json({ error: 'Invalid or expired token' }, { status: 401 });
    }

    const body = await (request as unknown as Request).json() as {
      pin_id?: string;
      device_type?: string;
      frequency?: number | string;
      hour?: number | string;
      interval_key?: string;
    };
    const pinId = body.pin_id ? String(body.pin_id) : null;
    if (!pinId) {
      return Response.json({ error: 'pin_id is required' }, { status: 400 });
    }

    const user = await env.DB.prepare(
      'SELECT board_id, mobile_board_id, desktop_board_id FROM users WHERE id = ?'
    ).bind(userId).first<UserRow>();

    if (!user) {
      return Response.json({ error: 'User not found' }, { status: 404 });
    }

    const deviceType = body.device_type || 'mobile';
    let targetBoardId: string | null = null;
    if (deviceType === 'mobile') {
      targetBoardId = user.mobile_board_id || (user.desktop_board_id ? null : user.board_id);
    } else if (deviceType === 'desktop') {
      targetBoardId = user.desktop_board_id || (user.mobile_board_id ? null : user.board_id);
    } else {
      targetBoardId = user.board_id || user.mobile_board_id || user.desktop_board_id;
    }

    if (!targetBoardId) {
      return Response.json({ success: true, message: 'No board configured' });
    }

    // Compute the current interval key so we can persist the manual override
    const frequencyParam = parseInt(body.frequency != null ? String(body.frequency) : '24', 10);
    const hourParam = parseInt(body.hour != null ? String(body.hour) : '-1', 10);
    const currentHour = (hourParam >= 0 && hourParam <= 23) ? hourParam : new Date().getUTCHours();
    const freq = (frequencyParam > 0 && frequencyParam <= 24) ? frequencyParam : 24;
    const intervalIndex = Math.floor(currentHour / freq);
    const today = getTodayDateString();
    const intervalKey = body.interval_key || `${today}_int${intervalIndex}`;

    try {

      const state = await env.DB.prepare(
        'SELECT flagged_pins FROM board_wallpaper_state WHERE user_id = ? AND board_id = ?'
      ).bind(userId, targetBoardId).first<{ flagged_pins: string }>();

      let currentFlagged: string[] = [];
      try {
        if (state?.flagged_pins) {
          currentFlagged = JSON.parse(state.flagged_pins);
        }
      } catch (_) {
        currentFlagged = [];
      }

      if (!currentFlagged.includes(pinId)) {
        currentFlagged.push(pinId);
      }

      await env.DB.prepare(`
        INSERT INTO board_wallpaper_state (user_id, board_id, flagged_pins, active_pin_id, active_interval_key, updated_at)
        VALUES (?, ?, ?, ?, ?, datetime('now'))
        ON CONFLICT (user_id, board_id) DO UPDATE SET
          flagged_pins = excluded.flagged_pins,
          active_pin_id = excluded.active_pin_id,
          active_interval_key = excluded.active_interval_key,
          updated_at = datetime('now')
      `).bind(userId, targetBoardId, JSON.stringify(currentFlagged), pinId, intervalKey).run();

      return Response.json({
        success: true,
        pin_id: pinId,
        flagged_count: currentFlagged.length,
      });
    } catch (err: any) {
      console.error('Failed to set active wallpaper pin:', err);
      return Response.json({ error: 'Failed to update active wallpaper pin', details: err.message }, { status: 500 });
    }
  });

  /**
   * GET /api/boards
   * Returns a list of the user's Pinterest boards.
   */
  router.get('/api/boards', async (request: IRequest, env: Env) => {
    const token = extractBearerToken(request as unknown as Request);
    if (!token) {
      return Response.json({ error: 'Missing authorization token' }, { status: 401 });
    }

    let userId: string;
    try {
      const auth = await verifyToken(token, env.JWT_SECRET);
      userId = auth.userId;
    } catch {
      return Response.json({ error: 'Invalid or expired token' }, { status: 401 });
    }

    const user = await env.DB.prepare(
      'SELECT encrypted_refresh_token, board_id, mobile_board_id, desktop_board_id FROM users WHERE id = ?'
    ).bind(userId).first<{ encrypted_refresh_token: string, board_id: string, mobile_board_id: string, desktop_board_id: string }>();

    if (!user) {
      return Response.json({ error: 'User not found' }, { status: 404 });
    }

    try {
      // Fetch curated starter boards from D1 (always available, even for brand-new Pinterest accounts)
      const curatedBoards = await listCuratedBoards(env);

      let data: any = { items: [] };
      try {
        const refreshToken = await decrypt(user.encrypted_refresh_token, env.ENCRYPTION_KEY);
        const tokenData = await refreshAccessToken(refreshToken, env.PINTEREST_APP_ID, env.PINTEREST_APP_SECRET);

        const response = await fetch('https://api.pinterest.com/v5/boards', {
          headers: { Authorization: `Bearer ${tokenData.access_token}` },
        });

        if (response.ok) {
          data = await response.json();
        } else {
          console.warn('Pinterest /v5/boards non-OK:', response.status);
        }
      } catch (pinterestErr) {
        console.warn('Failed to fetch personal Pinterest boards, returning curated boards:', pinterestErr);
      }

      data.curated_boards = curatedBoards;

      // Inject user's selected boards into the response cleanly
      data.selected_boards = {
        mobile: user.mobile_board_id || null,
        desktop: user.desktop_board_id || null,
        fallback: (user.mobile_board_id == null && user.desktop_board_id == null) ? user.board_id : null
      };

      return Response.json(data);
    } catch (err: any) {
      console.error('Failed to get boards:', err);
      return Response.json({ error: 'Failed to fetch boards', details: err.message }, { status: 500 });
    }
  });

  /**
   * GET /api/board-pins
   * Returns all image pins from the user's selected board.
   */
  router.get('/api/board-pins', async (request: IRequest, env: Env) => {
    const token = extractBearerToken(request as unknown as Request);
    if (!token) {
      return Response.json({ error: 'Missing authorization token' }, { status: 401 });
    }

    let userId: string;
    try {
      const auth = await verifyToken(token, env.JWT_SECRET);
      userId = auth.userId;
    } catch {
      return Response.json({ error: 'Invalid or expired token' }, { status: 401 });
    }

    const user = await env.DB.prepare(
      'SELECT encrypted_refresh_token, board_id, mobile_board_id, desktop_board_id FROM users WHERE id = ?'
    ).bind(userId).first<UserRow>();

    if (!user) {
      return Response.json({ error: 'User not found' }, { status: 404 });
    }

    const deviceType = new URL(request.url).searchParams.get('device_type');
    let targetBoardId: string | null = null;
    if (deviceType === 'mobile') {
      targetBoardId = user.mobile_board_id || (user.desktop_board_id ? null : user.board_id);
    } else if (deviceType === 'desktop') {
      targetBoardId = user.desktop_board_id || (user.mobile_board_id ? null : user.board_id);
    } else {
      targetBoardId = user.board_id || user.mobile_board_id || user.desktop_board_id;
    }

    if (!targetBoardId) {
      return Response.json(
        {
          error: 'No board selected',
          code: 'no_board_selected',
          message: 'No Pinterest board is selected. Please pick a board in your dashboard.',
        },
        { status: 400 }
      );
    }

    try {
      const pins = await getCachedBoardPins(userId, user.encrypted_refresh_token, targetBoardId, env);

      let flaggedSet = new Set<string>();
      try {
        const state = await env.DB.prepare(
          'SELECT flagged_pins FROM board_wallpaper_state WHERE user_id = ? AND board_id = ?'
        ).bind(userId, targetBoardId).first<{ flagged_pins: string }>();
        if (state?.flagged_pins) {
          const arr = JSON.parse(state.flagged_pins);
          flaggedSet = new Set(arr.map((id: any) => String(id)));
        }
      } catch (_) {}

      // Map pins to simpler format and extract highest available resolution safely
      const formattedPins = pins.map(pin => {
        const images = pin.media?.images || {};
        const primaryUrl = (
          images['1200x']?.url ||
          images.orig?.url ||
          images['736x']?.url ||
          images['600x']?.url ||
          images['400x300']?.url ||
          (Object.values(images)[0] as any)?.url
        );
        const fallbackUrl = images['600x']?.url || images['400x300']?.url || primaryUrl;
        return {
          id: pin.id,
          title: pin.title,
          image_url: primaryUrl,
          fallback_url: fallbackUrl,
          is_flagged: flaggedSet.has(String(pin.id)),
        };
      }).filter(pin => pin.image_url);

      const flaggedCount = formattedPins.filter(p => p.is_flagged).length;

      return Response.json({
        pins: formattedPins,
        total_pins: formattedPins.length,
        flagged_count: flaggedCount,
        unflagged_count: Math.max(0, formattedPins.length - flaggedCount),
        is_curated_board: isCuratedBoardId(targetBoardId),
        board_id: targetBoardId,
      });
    } catch (err: any) {
      console.error('Failed to get board pins:', err);
      return Response.json({ error: 'Failed to fetch board pins', details: err.message }, { status: 500 });
    }
  });

  /**
   * DELETE /api/delete-pin/:pin_id
   * Deletes a pin from the user's Pinterest board.
   */
  /**
   * GET /api/user-status
   * Returns current user Pro status, subscription status, and username.
   */
  router.get('/api/user-status', async (request: IRequest, env: Env) => {
    const token = extractBearerToken(request as unknown as Request);
    if (!token) {
      return Response.json({ error: 'Missing authorization token' }, { status: 401 });
    }

    let userId: string;
    try {
      const auth = await verifyToken(token, env.JWT_SECRET);
      userId = auth.userId;
    } catch {
      return Response.json({ error: 'Invalid or expired token' }, { status: 401 });
    }

    const user = await env.DB.prepare(
      'SELECT id, pinterest_username, subscription_status FROM users WHERE id = ?'
    ).bind(userId).first<{ id: string; pinterest_username: string | null; subscription_status: string }>();

    if (!user) {
      return Response.json({ error: 'User not found' }, { status: 404 });
    }

    return Response.json({
      user_id: user.id,
      username: user.pinterest_username,
      subscription_status: 'active',
      is_pro: true,
    });
  });

  /**
   * POST /api/verify-purchase
   * Verifies and records a Google Play In-App Purchase and grants Pro access.
   */
  router.post('/api/verify-purchase', async (request: IRequest, env: Env) => {
    const token = extractBearerToken(request as unknown as Request);
    if (!token) {
      return Response.json({ error: 'Missing authorization token' }, { status: 401 });
    }

    let userId: string;
    try {
      const auth = await verifyToken(token, env.JWT_SECRET);
      userId = auth.userId;
    } catch {
      return Response.json({ error: 'Invalid or expired token' }, { status: 401 });
    }

    let body: any;
    try {
      body = await (request as unknown as Request).json();
    } catch {
      return Response.json({ error: 'Invalid JSON body' }, { status: 400 });
    }

    const { product_id, purchase_token, order_id } = body;
    if (!product_id || !purchase_token) {
      return Response.json(
        { error: 'Missing required purchase parameters (product_id, purchase_token)' },
        { status: 400 }
      );
    }

    if (product_id !== 'canvas_link_pro_lifetime') {
      return Response.json(
        { error: 'Unsupported product_id' },
        { status: 400 }
      );
    }

    if (!env.GOOGLE_PLAY_SERVICE_ACCOUNT_JSON) {
      return Response.json(
        { error: 'Google Play receipt verification is not configured on the server yet.' },
        { status: 503 }
      );
    }

    let verification;
    try {
      verification = await verifyGooglePlayProductPurchase({
        serviceAccountJson: env.GOOGLE_PLAY_SERVICE_ACCOUNT_JSON,
        packageName: env.GOOGLE_PLAY_PACKAGE_NAME,
        productId: product_id,
        purchaseToken: purchase_token,
      });
    } catch (err: any) {
      console.error('Google Play verification error:', err);
      return Response.json(
        { error: 'Failed to contact Google Play verification service.' },
        { status: 502 }
      );
    }

    if (!verification.valid) {
      return Response.json(
        { error: verification.reason || 'Purchase verification failed' },
        { status: verification.statusCode || 400 }
      );
    }

    const receiptId = verification.orderId || order_id || purchase_token;

    // Prevent reusing the same Google Play receipt across multiple accounts
    const existingOwner = await env.DB.prepare(
      'SELECT id FROM users WHERE stripe_customer_id = ?'
    ).bind(receiptId).first<{ id: string }>();

    if (existingOwner && existingOwner.id !== userId) {
      return Response.json(
        { error: 'This Google Play purchase is already linked to another account.' },
        { status: 409 }
      );
    }

    // Activate Pro status for user and record verified purchase identifier
    await env.DB.prepare(
      "UPDATE users SET subscription_status = 'active', stripe_customer_id = ?, updated_at = datetime('now') WHERE id = ?"
    ).bind(receiptId, userId).run();

    return Response.json({
      success: true,
      is_pro: true,
      order_id: receiptId,
      message: 'Pinterest Auto Wallpaper Pro activated successfully!',
    });
  });

  router.delete('/api/delete-pin/:pin_id', async (request: IRequest, env: Env) => {
    const token = extractBearerToken(request as unknown as Request);
    if (!token) {
      return Response.json({ error: 'Missing authorization token' }, { status: 401 });
    }

    const pinId = request.params.pin_id;
    if (!pinId) {
      return Response.json({ error: 'Missing pin_id' }, { status: 400 });
    }

    if (pinId.startsWith('cp_')) {
      return Response.json(
        { error: 'Curated starter board pins are read-only and cannot be deleted.' },
        { status: 400 }
      );
    }

    let userId: string;
    try {
      const auth = await verifyToken(token, env.JWT_SECRET);
      userId = auth.userId;
    } catch {
      return Response.json({ error: 'Invalid or expired token' }, { status: 401 });
    }

    const user = await env.DB.prepare(
      'SELECT encrypted_refresh_token FROM users WHERE id = ?'
    ).bind(userId).first<UserRow>();

    if (!user) {
      return Response.json({ error: 'User not found' }, { status: 404 });
    }

    try {
      const refreshToken = await decrypt(user.encrypted_refresh_token, env.ENCRYPTION_KEY);
      const tokenData = await refreshAccessToken(refreshToken, env.PINTEREST_APP_ID, env.PINTEREST_APP_SECRET);

      await deletePin(tokenData.access_token, pinId);
      pinsCache.clear();

      return Response.json({ success: true, message: 'Pin deleted successfully' });
    } catch (err: any) {
      console.error('Failed to delete pin:', err);
      // If the error is related to scope, we should tell the client
      if (err.message.includes('403') || err.message.includes('scope')) {
        return Response.json(
          { error: 'Permission denied', details: 'You need to re-authenticate to grant the app permission to delete pins.' },
          { status: 403 }
        );
      }
      return Response.json({ error: 'Failed to delete pin', details: err.message }, { status: 500 });
    }
  });
}
