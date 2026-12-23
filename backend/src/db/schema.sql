-- Wallpaper Sync D1 Database Schema
-- Run: npx wrangler d1 execute wallpaper-sync-db --file=src/db/schema.sql

CREATE TABLE IF NOT EXISTS users (
    id TEXT PRIMARY KEY,
    pinterest_user_id TEXT UNIQUE,
    pinterest_username TEXT,
    encrypted_refresh_token TEXT NOT NULL,
    board_id TEXT,
    mobile_board_id TEXT,
    desktop_board_id TEXT,
    stripe_customer_id TEXT UNIQUE,
    subscription_status TEXT NOT NULL DEFAULT 'inactive',
    skip_offset INTEGER NOT NULL DEFAULT 0,
    created_at TEXT NOT NULL DEFAULT (datetime('now')),
    updated_at TEXT NOT NULL DEFAULT (datetime('now'))
);

-- Index for fast lookups by Pinterest user ID
CREATE INDEX IF NOT EXISTS idx_users_pinterest_user_id ON users(pinterest_user_id);

-- Index for Stripe webhook lookups
CREATE INDEX IF NOT EXISTS idx_users_stripe_customer_id ON users(stripe_customer_id);

-- Short-lived OAuth states (single-use, checked on /auth/callback)
CREATE TABLE IF NOT EXISTS oauth_states (
    state TEXT PRIMARY KEY,
    created_at TEXT NOT NULL DEFAULT (datetime('now'))
);

-- Board Wallpaper State & Priority Flagging Queue
CREATE TABLE IF NOT EXISTS board_wallpaper_state (
    user_id TEXT NOT NULL,
    board_id TEXT NOT NULL,
    flagged_pins TEXT NOT NULL DEFAULT '[]',
    active_pin_id TEXT,
    active_interval_key TEXT,
    updated_at TEXT NOT NULL DEFAULT (datetime('now')),
    PRIMARY KEY (user_id, board_id)
);

-- Preselected Curated Starter Boards (for users without personal Pinterest boards)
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
);

-- Pins belonging to Preselected Curated Starter Boards
CREATE TABLE IF NOT EXISTS curated_pins (
    id TEXT PRIMARY KEY,
    board_id TEXT NOT NULL,
    title TEXT,
    image_url TEXT NOT NULL,
    fallback_url TEXT,
    sort_order INTEGER NOT NULL DEFAULT 0,
    created_at TEXT NOT NULL DEFAULT (datetime('now')),
    FOREIGN KEY (board_id) REFERENCES curated_boards(id) ON DELETE CASCADE
);

CREATE INDEX IF NOT EXISTS idx_curated_pins_board_id ON curated_pins(board_id);


