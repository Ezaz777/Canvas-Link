import { Env } from '../index';
import { PinterestPin } from '../services/pinterest';

export interface CuratedBoardRow {
  id: string;
  name: string;
  description: string;
  category: string;
  cover_image_url: string;
  preview_urls: string;
  sort_order: number;
  is_active: number;
}

export interface CuratedPinRow {
  id: string;
  board_id: string;
  title: string | null;
  image_url: string;
  fallback_url: string | null;
  sort_order: number;
}

export function isCuratedBoardId(boardId: string | null | undefined): boolean {
  return Boolean(boardId && boardId.startsWith('curated_'));
}

let schemaEnsured = false;

const SEED_BOARDS: Array<{
  id: string;
  name: string;
  description: string;
  category: string;
  cover: string;
  previews: string[];
  sortOrder: number;
  pins: Array<{ id: string; title: string; image: string; fallback: string }>;
}> = [
  {
    id: 'curated_amoled_cosmos',
    name: 'AMOLED Cosmos & Void',
    description: 'Deep blacks, starry nebulas, and cosmic horizons crafted for OLED screens.',
    category: 'AMOLED',
    cover: 'https://images.unsplash.com/photo-1462331940025-496dfbfc7564?auto=format&fit=crop&w=1080&h=1920&q=85',
    previews: [
      'https://images.unsplash.com/photo-1462331940025-496dfbfc7564?auto=format&fit=crop&w=480&h=720&q=80',
      'https://images.unsplash.com/photo-1534796636912-3b95b3ab5986?auto=format&fit=crop&w=480&h=720&q=80',
      'https://images.unsplash.com/photo-1451187580459-43490279c0fa?auto=format&fit=crop&w=480&h=720&q=80',
    ],
    sortOrder: 1,
    pins: [
      { id: 'cp_cosmos_1', title: 'Deep Nebula Drift', image: 'https://images.unsplash.com/photo-1462331940025-496dfbfc7564?auto=format&fit=crop&w=1080&h=1920&q=85', fallback: 'https://images.unsplash.com/photo-1462331940025-496dfbfc7564?auto=format&fit=crop&w=720&h=1280&q=80' },
      { id: 'cp_cosmos_2', title: 'Midnight Starfield', image: 'https://images.unsplash.com/photo-1534796636912-3b95b3ab5986?auto=format&fit=crop&w=1080&h=1920&q=85', fallback: 'https://images.unsplash.com/photo-1534796636912-3b95b3ab5986?auto=format&fit=crop&w=720&h=1280&q=80' },
      { id: 'cp_cosmos_3', title: 'Orbital Horizon', image: 'https://images.unsplash.com/photo-1451187580459-43490279c0fa?auto=format&fit=crop&w=1080&h=1920&q=85', fallback: 'https://images.unsplash.com/photo-1451187580459-43490279c0fa?auto=format&fit=crop&w=720&h=1280&q=80' },
      { id: 'cp_cosmos_4', title: 'Obsidian Peak Night', image: 'https://images.unsplash.com/photo-1519681393784-d120267933ba?auto=format&fit=crop&w=1080&h=1920&q=85', fallback: 'https://images.unsplash.com/photo-1519681393784-d120267933ba?auto=format&fit=crop&w=720&h=1280&q=80' },
      { id: 'cp_cosmos_5', title: 'Void Texture', image: 'https://images.unsplash.com/photo-1550684848-fac1c5b4e853?auto=format&fit=crop&w=1080&h=1920&q=85', fallback: 'https://images.unsplash.com/photo-1550684848-fac1c5b4e853?auto=format&fit=crop&w=720&h=1280&q=80' },
    ],
  },
  {
    id: 'curated_minimal_abstract',
    name: 'Minimal & Abstract 3D',
    description: 'Silky gradients, sculptural 3D forms, and clean geometric architecture.',
    category: 'Minimal',
    cover: 'https://images.unsplash.com/photo-1618005182384-a83a8bd57fbe?auto=format&fit=crop&w=1080&h=1920&q=85',
    previews: [
      'https://images.unsplash.com/photo-1618005182384-a83a8bd57fbe?auto=format&fit=crop&w=480&h=720&q=80',
      'https://images.unsplash.com/photo-1579546929518-9e396f3cc809?auto=format&fit=crop&w=480&h=720&q=80',
      'https://images.unsplash.com/photo-1557683316-973673baf926?auto=format&fit=crop&w=480&h=720&q=80',
    ],
    sortOrder: 2,
    pins: [
      { id: 'cp_min_1', title: 'Liquid Silk Flow', image: 'https://images.unsplash.com/photo-1618005182384-a83a8bd57fbe?auto=format&fit=crop&w=1080&h=1920&q=85', fallback: 'https://images.unsplash.com/photo-1618005182384-a83a8bd57fbe?auto=format&fit=crop&w=720&h=1280&q=80' },
      { id: 'cp_min_2', title: 'Pastel Prism Wash', image: 'https://images.unsplash.com/photo-1579546929518-9e396f3cc809?auto=format&fit=crop&w=1080&h=1920&q=85', fallback: 'https://images.unsplash.com/photo-1579546929518-9e396f3cc809?auto=format&fit=crop&w=720&h=1280&q=80' },
      { id: 'cp_min_3', title: 'Cobalt Mesh Aura', image: 'https://images.unsplash.com/photo-1557683316-973673baf926?auto=format&fit=crop&w=1080&h=1920&q=85', fallback: 'https://images.unsplash.com/photo-1557683316-973673baf926?auto=format&fit=crop&w=720&h=1280&q=80' },
      { id: 'cp_min_4', title: 'Monochrome Geometry', image: 'https://images.unsplash.com/photo-1794929467226-900111bf0e25?auto=format&fit=crop&w=1080&h=1920&q=85', fallback: 'https://images.unsplash.com/photo-1794929467226-900111bf0e25?auto=format&fit=crop&w=720&h=1280&q=80' },
      { id: 'cp_min_5', title: 'Curved Arch Shadow', image: 'https://images.unsplash.com/photo-1777816923922-f7264ace3c90?auto=format&fit=crop&w=1080&h=1920&q=85', fallback: 'https://images.unsplash.com/photo-1777816923922-f7264ace3c90?auto=format&fit=crop&w=720&h=1280&q=80' },
      { id: 'cp_min_6', title: 'Cube Lattice 3D', image: 'https://images.unsplash.com/photo-1779105001086-cf2dc2016b6e?auto=format&fit=crop&w=1080&h=1920&q=85', fallback: 'https://images.unsplash.com/photo-1779105001086-cf2dc2016b6e?auto=format&fit=crop&w=720&h=1280&q=80' },
    ],
  },
  {
    id: 'curated_nature_alpine',
    name: 'Alpine & Wild Nature',
    description: 'Crisp mountain peaks, misty pine forests, and tranquil coastal horizons.',
    category: 'Nature 4K',
    cover: 'https://images.unsplash.com/photo-1506744038136-46273834b3fb?auto=format&fit=crop&w=1080&h=1920&q=85',
    previews: [
      'https://images.unsplash.com/photo-1506744038136-46273834b3fb?auto=format&fit=crop&w=480&h=720&q=80',
      'https://images.unsplash.com/photo-1519681393784-d120267933ba?auto=format&fit=crop&w=480&h=720&q=80',
      'https://images.unsplash.com/photo-1470071459604-3b5ec3a7fe05?auto=format&fit=crop&w=480&h=720&q=80',
    ],
    sortOrder: 3,
    pins: [
      { id: 'cp_nat_1', title: 'Yosemite Valley Mist', image: 'https://images.unsplash.com/photo-1506744038136-46273834b3fb?auto=format&fit=crop&w=1080&h=1920&q=85', fallback: 'https://images.unsplash.com/photo-1506744038136-46273834b3fb?auto=format&fit=crop&w=720&h=1280&q=80' },
      { id: 'cp_nat_2', title: 'Alpine Ridge Dawn', image: 'https://images.unsplash.com/photo-1506905925346-21bda4d32df4?auto=format&fit=crop&w=1080&h=1920&q=85', fallback: 'https://images.unsplash.com/photo-1506905925346-21bda4d32df4?auto=format&fit=crop&w=720&h=1280&q=80' },
      { id: 'cp_nat_3', title: 'Starlit Peaks', image: 'https://images.unsplash.com/photo-1519681393784-d120267933ba?auto=format&fit=crop&w=1080&h=1920&q=85', fallback: 'https://images.unsplash.com/photo-1519681393784-d120267933ba?auto=format&fit=crop&w=720&h=1280&q=80' },
      { id: 'cp_nat_4', title: 'Misty Pine Summit', image: 'https://images.unsplash.com/photo-1470071459604-3b5ec3a7fe05?auto=format&fit=crop&w=1080&h=1920&q=85', fallback: 'https://images.unsplash.com/photo-1470071459604-3b5ec3a7fe05?auto=format&fit=crop&w=720&h=1280&q=80' },
      { id: 'cp_nat_5', title: 'Emerald Lake Reflection', image: 'https://images.unsplash.com/photo-1493246507139-91e8fad9978e?auto=format&fit=crop&w=1080&h=1920&q=85', fallback: 'https://images.unsplash.com/photo-1493246507139-91e8fad9978e?auto=format&fit=crop&w=720&h=1280&q=80' },
      { id: 'cp_nat_6', title: 'Golden Forest Canopy', image: 'https://images.unsplash.com/photo-1511497584788-876760111969?auto=format&fit=crop&w=1080&h=1920&q=85', fallback: 'https://images.unsplash.com/photo-1511497584788-876760111969?auto=format&fit=crop&w=720&h=1280&q=80' },
      { id: 'cp_nat_7', title: 'Coastal Tide', image: 'https://images.unsplash.com/photo-1507525428034-b723cf961d3e?auto=format&fit=crop&w=1080&h=1920&q=85', fallback: 'https://images.unsplash.com/photo-1507525428034-b723cf961d3e?auto=format&fit=crop&w=720&h=1280&q=80' },
    ],
  },
  {
    id: 'curated_cyber_night',
    name: 'Neon Streets & Night',
    description: 'Electric Tokyo nights, glowing light trails, and moody urban bokeh.',
    category: 'Urban',
    cover: 'https://images.unsplash.com/photo-1782307873132-2c713c11c1a6?auto=format&fit=crop&w=1080&h=1920&q=85',
    previews: [
      'https://images.unsplash.com/photo-1782307873132-2c713c11c1a6?auto=format&fit=crop&w=480&h=720&q=80',
      'https://images.unsplash.com/photo-1748739550781-44dbf5fe0cdd?auto=format&fit=crop&w=480&h=720&q=80',
      'https://images.unsplash.com/photo-1514565131-fce0801e5785?auto=format&fit=crop&w=480&h=720&q=80',
    ],
    sortOrder: 4,
    pins: [
      { id: 'cp_urb_1', title: 'Tokyo Neon Rain', image: 'https://images.unsplash.com/photo-1782307873132-2c713c11c1a6?auto=format&fit=crop&w=1080&h=1920&q=85', fallback: 'https://images.unsplash.com/photo-1782307873132-2c713c11c1a6?auto=format&fit=crop&w=720&h=1280&q=80' },
      { id: 'cp_urb_2', title: 'Shinjuku Light Trails', image: 'https://images.unsplash.com/photo-1748739550781-44dbf5fe0cdd?auto=format&fit=crop&w=1080&h=1920&q=85', fallback: 'https://images.unsplash.com/photo-1748739550781-44dbf5fe0cdd?auto=format&fit=crop&w=720&h=1280&q=80' },
      { id: 'cp_urb_3', title: 'Midnight City Bokeh', image: 'https://images.unsplash.com/photo-1514565131-fce0801e5785?auto=format&fit=crop&w=1080&h=1920&q=85', fallback: 'https://images.unsplash.com/photo-1514565131-fce0801e5785?auto=format&fit=crop&w=720&h=1280&q=80' },
      { id: 'cp_urb_4', title: 'Neon Reflections', image: 'https://images.unsplash.com/photo-1557683316-973673baf926?auto=format&fit=crop&w=1080&h=1920&q=85', fallback: 'https://images.unsplash.com/photo-1557683316-973673baf926?auto=format&fit=crop&w=720&h=1280&q=80' },
      { id: 'cp_urb_5', title: 'Cyber Grid', image: 'https://images.unsplash.com/photo-1518770660439-4636190af475?auto=format&fit=crop&w=1080&h=1920&q=85', fallback: 'https://images.unsplash.com/photo-1518770660439-4636190af475?auto=format&fit=crop&w=720&h=1280&q=80' },
    ],
  },
  {
    id: 'curated_dark_aesthetics',
    name: 'Dark Studio & Tech',
    description: 'Sleek dark surfaces, supercars, circuits, and moody contrast textures.',
    category: 'Aesthetic',
    cover: 'https://images.unsplash.com/photo-1503376780353-7e6692767b70?auto=format&fit=crop&w=1080&h=1920&q=85',
    previews: [
      'https://images.unsplash.com/photo-1503376780353-7e6692767b70?auto=format&fit=crop&w=480&h=720&q=80',
      'https://images.unsplash.com/photo-1550684848-fac1c5b4e853?auto=format&fit=crop&w=480&h=720&q=80',
      'https://images.unsplash.com/photo-1518770660439-4636190af475?auto=format&fit=crop&w=480&h=720&q=80',
    ],
    sortOrder: 5,
    pins: [
      { id: 'cp_dark_1', title: 'Stealth Coupe', image: 'https://images.unsplash.com/photo-1503376780353-7e6692767b70?auto=format&fit=crop&w=1080&h=1920&q=85', fallback: 'https://images.unsplash.com/photo-1503376780353-7e6692767b70?auto=format&fit=crop&w=720&h=1280&q=80' },
      { id: 'cp_dark_2', title: 'Matte Slate Flow', image: 'https://images.unsplash.com/photo-1550684848-fac1c5b4e853?auto=format&fit=crop&w=1080&h=1920&q=85', fallback: 'https://images.unsplash.com/photo-1550684848-fac1c5b4e853?auto=format&fit=crop&w=720&h=1280&q=80' },
      { id: 'cp_dark_3', title: 'Silicon Macro', image: 'https://images.unsplash.com/photo-1518770660439-4636190af475?auto=format&fit=crop&w=1080&h=1920&q=85', fallback: 'https://images.unsplash.com/photo-1518770660439-4636190af475?auto=format&fit=crop&w=720&h=1280&q=80' },
      { id: 'cp_dark_4', title: 'Dark Curve Arch', image: 'https://images.unsplash.com/photo-1777816923922-f7264ace3c90?auto=format&fit=crop&w=1080&h=1920&q=85', fallback: 'https://images.unsplash.com/photo-1777816923922-f7264ace3c90?auto=format&fit=crop&w=720&h=1280&q=80' },
      { id: 'cp_dark_5', title: 'Night Traffic Rush', image: 'https://images.unsplash.com/photo-1748739550781-44dbf5fe0cdd?auto=format&fit=crop&w=1080&h=1920&q=85', fallback: 'https://images.unsplash.com/photo-1748739550781-44dbf5fe0cdd?auto=format&fit=crop&w=720&h=1280&q=80' },
    ],
  },
];

export async function ensureCuratedSchemaAndSeed(env: Env): Promise<void> {
  if (schemaEnsured) return;

  await env.DB.prepare(`
    CREATE TABLE IF NOT EXISTS curated_boards (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      description TEXT NOT NULL DEFAULT '',
      category TEXT NOT NULL DEFAULT 'Curated',
      cover_image_url TEXT NOT NULL,
      preview_urls TEXT NOT NULL DEFAULT '[]',
      sort_order INTEGER NOT NULL DEFAULT 0,
      is_active INTEGER NOT NULL DEFAULT 1,
      created_at TEXT NOT NULL DEFAULT (datetime('now'))
    )
  `).run();

  await env.DB.prepare(`
    CREATE TABLE IF NOT EXISTS curated_pins (
      id TEXT PRIMARY KEY,
      board_id TEXT NOT NULL,
      title TEXT,
      image_url TEXT NOT NULL,
      fallback_url TEXT,
      sort_order INTEGER NOT NULL DEFAULT 0,
      created_at TEXT NOT NULL DEFAULT (datetime('now'))
    )
  `).run();

  const existing = await env.DB.prepare(
    'SELECT COUNT(*) as cnt FROM curated_boards'
  ).first<{ cnt: number }>();

  if (!existing || existing.cnt === 0) {
    for (const board of SEED_BOARDS) {
      await env.DB.prepare(`
        INSERT OR REPLACE INTO curated_boards (id, name, description, category, cover_image_url, preview_urls, sort_order, is_active)
        VALUES (?, ?, ?, ?, ?, ?, ?, 1)
      `).bind(
        board.id,
        board.name,
        board.description,
        board.category,
        board.cover,
        JSON.stringify(board.previews),
        board.sortOrder
      ).run();

      for (let i = 0; i < board.pins.length; i++) {
        const pin = board.pins[i];
        await env.DB.prepare(`
          INSERT OR REPLACE INTO curated_pins (id, board_id, title, image_url, fallback_url, sort_order)
          VALUES (?, ?, ?, ?, ?, ?)
        `).bind(pin.id, board.id, pin.title, pin.image, pin.fallback, i + 1).run();
      }
    }
  }

  schemaEnsured = true;
}

export async function listCuratedBoards(env: Env): Promise<Array<{
  id: string;
  name: string;
  description: string;
  category: string;
  cover_image_url: string;
  preview_urls: string[];
  pin_count: number;
  is_curated: boolean;
}>> {
  await ensureCuratedSchemaAndSeed(env);

  const boardsResult = await env.DB.prepare(`
    SELECT b.id, b.name, b.description, b.category, b.cover_image_url, b.preview_urls, b.sort_order,
           (SELECT COUNT(*) FROM curated_pins p WHERE p.board_id = b.id) AS pin_count
    FROM curated_boards b
    WHERE b.is_active = 1
    ORDER BY b.sort_order ASC, b.name ASC
  `).all<CuratedBoardRow & { pin_count: number }>();

  return (boardsResult.results || []).map((row) => {
    let previews: string[] = [];
    try {
      previews = JSON.parse(row.preview_urls || '[]');
    } catch (_) {
      previews = [];
    }
    return {
      id: row.id,
      name: row.name,
      description: row.description,
      category: row.category,
      cover_image_url: row.cover_image_url,
      preview_urls: previews,
      pin_count: row.pin_count || 0,
      is_curated: true,
    };
  });
}

export async function curatedBoardExists(boardId: string, env: Env): Promise<boolean> {
  await ensureCuratedSchemaAndSeed(env);
  const row = await env.DB.prepare(
    'SELECT id FROM curated_boards WHERE id = ? AND is_active = 1'
  ).bind(boardId).first<{ id: string }>();
  return Boolean(row);
}

export async function getCuratedBoardPins(boardId: string, env: Env): Promise<PinterestPin[]> {
  await ensureCuratedSchemaAndSeed(env);
  const result = await env.DB.prepare(`
    SELECT id, board_id, title, image_url, fallback_url, sort_order
    FROM curated_pins
    WHERE board_id = ?
    ORDER BY sort_order ASC, id ASC
  `).bind(boardId).all<CuratedPinRow>();

  return (result.results || []).map((row) => ({
    id: row.id,
    title: row.title,
    description: null,
    media_type: 'image',
    media: {
      media_type: 'image',
      images: {
        orig: { url: row.image_url, width: 1080, height: 1920 },
        '1200x': { url: row.image_url, width: 1080, height: 1920 },
        '736x': { url: row.fallback_url || row.image_url, width: 720, height: 1280 },
      },
    },
  }));
}
