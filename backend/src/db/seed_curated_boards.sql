-- Seed Preselected Curated Starter Boards & Pins for New Users
-- Run: npx wrangler d1 execute wallpaper-sync-db --file=src/db/seed_curated_boards.sql

INSERT OR REPLACE INTO curated_boards (id, name, description, category, cover_image_url, preview_urls, sort_order, is_active) VALUES
(
  'curated_amoled_cosmos',
  'AMOLED Cosmos & Void',
  'Deep blacks, starry nebulas, and cosmic horizons crafted for OLED screens.',
  'AMOLED',
  'https://images.unsplash.com/photo-1462331940025-496dfbfc7564?auto=format&fit=crop&w=1080&h=1920&q=85',
  '["https://images.unsplash.com/photo-1462331940025-496dfbfc7564?auto=format&fit=crop&w=480&h=720&q=80","https://images.unsplash.com/photo-1534796636912-3b95b3ab5986?auto=format&fit=crop&w=480&h=720&q=80","https://images.unsplash.com/photo-1451187580459-43490279c0fa?auto=format&fit=crop&w=480&h=720&q=80"]',
  1,
  1
),
(
  'curated_minimal_abstract',
  'Minimal & Abstract 3D',
  'Silky gradients, sculptural 3D forms, and clean geometric architecture.',
  'Minimal',
  'https://images.unsplash.com/photo-1618005182384-a83a8bd57fbe?auto=format&fit=crop&w=1080&h=1920&q=85',
  '["https://images.unsplash.com/photo-1618005182384-a83a8bd57fbe?auto=format&fit=crop&w=480&h=720&q=80","https://images.unsplash.com/photo-1579546929518-9e396f3cc809?auto=format&fit=crop&w=480&h=720&q=80","https://images.unsplash.com/photo-1557683316-973673baf926?auto=format&fit=crop&w=480&h=720&q=80"]',
  2,
  1
),
(
  'curated_nature_alpine',
  'Alpine & Wild Nature',
  'Crisp mountain peaks, misty pine forests, and tranquil coastal horizons.',
  'Nature 4K',
  'https://images.unsplash.com/photo-1506744038136-46273834b3fb?auto=format&fit=crop&w=1080&h=1920&q=85',
  '["https://images.unsplash.com/photo-1506744038136-46273834b3fb?auto=format&fit=crop&w=480&h=720&q=80","https://images.unsplash.com/photo-1519681393784-d120267933ba?auto=format&fit=crop&w=480&h=720&q=80","https://images.unsplash.com/photo-1470071459604-3b5ec3a7fe05?auto=format&fit=crop&w=480&h=720&q=80"]',
  3,
  1
),
(
  'curated_cyber_night',
  'Neon Streets & Night',
  'Electric Tokyo nights, glowing light trails, and moody urban bokeh.',
  'Urban',
  'https://images.unsplash.com/photo-1782307873132-2c713c11c1a6?auto=format&fit=crop&w=1080&h=1920&q=85',
  '["https://images.unsplash.com/photo-1782307873132-2c713c11c1a6?auto=format&fit=crop&w=480&h=720&q=80","https://images.unsplash.com/photo-1748739550781-44dbf5fe0cdd?auto=format&fit=crop&w=480&h=720&q=80","https://images.unsplash.com/photo-1514565131-fce0801e5785?auto=format&fit=crop&w=480&h=720&q=80"]',
  4,
  1
),
(
  'curated_dark_aesthetics',
  'Dark Studio & Tech',
  'Sleek dark surfaces, supercars, circuits, and moody contrast textures.',
  'Aesthetic',
  'https://images.unsplash.com/photo-1503376780353-7e6692767b70?auto=format&fit=crop&w=1080&h=1920&q=85',
  '["https://images.unsplash.com/photo-1503376780353-7e6692767b70?auto=format&fit=crop&w=480&h=720&q=80","https://images.unsplash.com/photo-1550684848-fac1c5b4e853?auto=format&fit=crop&w=480&h=720&q=80","https://images.unsplash.com/photo-1518770660439-4636190af475?auto=format&fit=crop&w=480&h=720&q=80"]',
  5,
  1
);

-- Seed pins for AMOLED Cosmos & Void
INSERT OR REPLACE INTO curated_pins (id, board_id, title, image_url, fallback_url, sort_order) VALUES
('cp_cosmos_1', 'curated_amoled_cosmos', 'Deep Nebula Drift', 'https://images.unsplash.com/photo-1462331940025-496dfbfc7564?auto=format&fit=crop&w=1080&h=1920&q=85', 'https://images.unsplash.com/photo-1462331940025-496dfbfc7564?auto=format&fit=crop&w=720&h=1280&q=80', 1),
('cp_cosmos_2', 'curated_amoled_cosmos', 'Midnight Starfield', 'https://images.unsplash.com/photo-1534796636912-3b95b3ab5986?auto=format&fit=crop&w=1080&h=1920&q=85', 'https://images.unsplash.com/photo-1534796636912-3b95b3ab5986?auto=format&fit=crop&w=720&h=1280&q=80', 2),
('cp_cosmos_3', 'curated_amoled_cosmos', 'Orbital Horizon', 'https://images.unsplash.com/photo-1451187580459-43490279c0fa?auto=format&fit=crop&w=1080&h=1920&q=85', 'https://images.unsplash.com/photo-1451187580459-43490279c0fa?auto=format&fit=crop&w=720&h=1280&q=80', 3),
('cp_cosmos_4', 'curated_amoled_cosmos', 'Obsidian Peak Night', 'https://images.unsplash.com/photo-1519681393784-d120267933ba?auto=format&fit=crop&w=1080&h=1920&q=85', 'https://images.unsplash.com/photo-1519681393784-d120267933ba?auto=format&fit=crop&w=720&h=1280&q=80', 4),
('cp_cosmos_5', 'curated_amoled_cosmos', 'Void Texture', 'https://images.unsplash.com/photo-1550684848-fac1c5b4e853?auto=format&fit=crop&w=1080&h=1920&q=85', 'https://images.unsplash.com/photo-1550684848-fac1c5b4e853?auto=format&fit=crop&w=720&h=1280&q=80', 5);

-- Seed pins for Minimal & Abstract 3D
INSERT OR REPLACE INTO curated_pins (id, board_id, title, image_url, fallback_url, sort_order) VALUES
('cp_min_1', 'curated_minimal_abstract', 'Liquid Silk Flow', 'https://images.unsplash.com/photo-1618005182384-a83a8bd57fbe?auto=format&fit=crop&w=1080&h=1920&q=85', 'https://images.unsplash.com/photo-1618005182384-a83a8bd57fbe?auto=format&fit=crop&w=720&h=1280&q=80', 1),
('cp_min_2', 'curated_minimal_abstract', 'Pastel Prism Wash', 'https://images.unsplash.com/photo-1579546929518-9e396f3cc809?auto=format&fit=crop&w=1080&h=1920&q=85', 'https://images.unsplash.com/photo-1579546929518-9e396f3cc809?auto=format&fit=crop&w=720&h=1280&q=80', 2),
('cp_min_3', 'curated_minimal_abstract', 'Cobalt Mesh Aura', 'https://images.unsplash.com/photo-1557683316-973673baf926?auto=format&fit=crop&w=1080&h=1920&q=85', 'https://images.unsplash.com/photo-1557683316-973673baf926?auto=format&fit=crop&w=720&h=1280&q=80', 3),
('cp_min_4', 'curated_minimal_abstract', 'Monochrome Geometry', 'https://images.unsplash.com/photo-1794929467226-900111bf0e25?auto=format&fit=crop&w=1080&h=1920&q=85', 'https://images.unsplash.com/photo-1794929467226-900111bf0e25?auto=format&fit=crop&w=720&h=1280&q=80', 4),
('cp_min_5', 'curated_minimal_abstract', 'Curved Arch Shadow', 'https://images.unsplash.com/photo-1777816923922-f7264ace3c90?auto=format&fit=crop&w=1080&h=1920&q=85', 'https://images.unsplash.com/photo-1777816923922-f7264ace3c90?auto=format&fit=crop&w=720&h=1280&q=80', 5),
('cp_min_6', 'curated_minimal_abstract', 'Cube Lattice 3D', 'https://images.unsplash.com/photo-1779105001086-cf2dc2016b6e?auto=format&fit=crop&w=1080&h=1920&q=85', 'https://images.unsplash.com/photo-1779105001086-cf2dc2016b6e?auto=format&fit=crop&w=720&h=1280&q=80', 6);

-- Seed pins for Alpine & Wild Nature
INSERT OR REPLACE INTO curated_pins (id, board_id, title, image_url, fallback_url, sort_order) VALUES
('cp_nat_1', 'curated_nature_alpine', 'Yosemite Valley Mist', 'https://images.unsplash.com/photo-1506744038136-46273834b3fb?auto=format&fit=crop&w=1080&h=1920&q=85', 'https://images.unsplash.com/photo-1506744038136-46273834b3fb?auto=format&fit=crop&w=720&h=1280&q=80', 1),
('cp_nat_2', 'curated_nature_alpine', 'Alpine Ridge Dawn', 'https://images.unsplash.com/photo-1506905925346-21bda4d32df4?auto=format&fit=crop&w=1080&h=1920&q=85', 'https://images.unsplash.com/photo-1506905925346-21bda4d32df4?auto=format&fit=crop&w=720&h=1280&q=80', 2),
('cp_nat_3', 'curated_nature_alpine', 'Starlit Peaks', 'https://images.unsplash.com/photo-1519681393784-d120267933ba?auto=format&fit=crop&w=1080&h=1920&q=85', 'https://images.unsplash.com/photo-1519681393784-d120267933ba?auto=format&fit=crop&w=720&h=1280&q=80', 3),
('cp_nat_4', 'curated_nature_alpine', 'Misty Pine Summit', 'https://images.unsplash.com/photo-1470071459604-3b5ec3a7fe05?auto=format&fit=crop&w=1080&h=1920&q=85', 'https://images.unsplash.com/photo-1470071459604-3b5ec3a7fe05?auto=format&fit=crop&w=720&h=1280&q=80', 4),
('cp_nat_5', 'curated_nature_alpine', 'Emerald Lake Reflection', 'https://images.unsplash.com/photo-1493246507139-91e8fad9978e?auto=format&fit=crop&w=1080&h=1920&q=85', 'https://images.unsplash.com/photo-1493246507139-91e8fad9978e?auto=format&fit=crop&w=720&h=1280&q=80', 5),
('cp_nat_6', 'curated_nature_alpine', 'Golden Forest Canopy', 'https://images.unsplash.com/photo-1511497584788-876760111969?auto=format&fit=crop&w=1080&h=1920&q=85', 'https://images.unsplash.com/photo-1511497584788-876760111969?auto=format&fit=crop&w=720&h=1280&q=80', 6),
('cp_nat_7', 'curated_nature_alpine', 'Coastal Tide', 'https://images.unsplash.com/photo-1507525428034-b723cf961d3e?auto=format&fit=crop&w=1080&h=1920&q=85', 'https://images.unsplash.com/photo-1507525428034-b723cf961d3e?auto=format&fit=crop&w=720&h=1280&q=80', 7);

-- Seed pins for Neon Streets & Night
INSERT OR REPLACE INTO curated_pins (id, board_id, title, image_url, fallback_url, sort_order) VALUES
('cp_urb_1', 'curated_cyber_night', 'Tokyo Neon Rain', 'https://images.unsplash.com/photo-1782307873132-2c713c11c1a6?auto=format&fit=crop&w=1080&h=1920&q=85', 'https://images.unsplash.com/photo-1782307873132-2c713c11c1a6?auto=format&fit=crop&w=720&h=1280&q=80', 1),
('cp_urb_2', 'curated_cyber_night', 'Shinjuku Light Trails', 'https://images.unsplash.com/photo-1748739550781-44dbf5fe0cdd?auto=format&fit=crop&w=1080&h=1920&q=85', 'https://images.unsplash.com/photo-1748739550781-44dbf5fe0cdd?auto=format&fit=crop&w=720&h=1280&q=80', 2),
('cp_urb_3', 'curated_cyber_night', 'Midnight City Bokeh', 'https://images.unsplash.com/photo-1514565131-fce0801e5785?auto=format&fit=crop&w=1080&h=1920&q=85', 'https://images.unsplash.com/photo-1514565131-fce0801e5785?auto=format&fit=crop&w=720&h=1280&q=80', 3),
('cp_urb_4', 'curated_cyber_night', 'Neon Reflections', 'https://images.unsplash.com/photo-1557683316-973673baf926?auto=format&fit=crop&w=1080&h=1920&q=85', 'https://images.unsplash.com/photo-1557683316-973673baf926?auto=format&fit=crop&w=720&h=1280&q=80', 4),
('cp_urb_5', 'curated_cyber_night', 'Cyber Grid', 'https://images.unsplash.com/photo-1518770660439-4636190af475?auto=format&fit=crop&w=1080&h=1920&q=85', 'https://images.unsplash.com/photo-1518770660439-4636190af475?auto=format&fit=crop&w=720&h=1280&q=80', 5);

-- Seed pins for Dark Studio & Tech
INSERT OR REPLACE INTO curated_pins (id, board_id, title, image_url, fallback_url, sort_order) VALUES
('cp_dark_1', 'curated_dark_aesthetics', 'Stealth Coupe', 'https://images.unsplash.com/photo-1503376780353-7e6692767b70?auto=format&fit=crop&w=1080&h=1920&q=85', 'https://images.unsplash.com/photo-1503376780353-7e6692767b70?auto=format&fit=crop&w=720&h=1280&q=80', 1),
('cp_dark_2', 'curated_dark_aesthetics', 'Matte Slate Flow', 'https://images.unsplash.com/photo-1550684848-fac1c5b4e853?auto=format&fit=crop&w=1080&h=1920&q=85', 'https://images.unsplash.com/photo-1550684848-fac1c5b4e853?auto=format&fit=crop&w=720&h=1280&q=80', 2),
('cp_dark_3', 'curated_dark_aesthetics', 'Silicon Macro', 'https://images.unsplash.com/photo-1518770660439-4636190af475?auto=format&fit=crop&w=1080&h=1920&q=85', 'https://images.unsplash.com/photo-1518770660439-4636190af475?auto=format&fit=crop&w=720&h=1280&q=80', 3),
('cp_dark_4', 'curated_dark_aesthetics', 'Dark Curve Arch', 'https://images.unsplash.com/photo-1777816923922-f7264ace3c90?auto=format&fit=crop&w=1080&h=1920&q=85', 'https://images.unsplash.com/photo-1777816923922-f7264ace3c90?auto=format&fit=crop&w=720&h=1280&q=80', 4),
('cp_dark_5', 'curated_dark_aesthetics', 'Night Traffic Rush', 'https://images.unsplash.com/photo-1748739550781-44dbf5fe0cdd?auto=format&fit=crop&w=1080&h=1920&q=85', 'https://images.unsplash.com/photo-1748739550781-44dbf5fe0cdd?auto=format&fit=crop&w=720&h=1280&q=80', 5);
