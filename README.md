# Pinterest Auto Wallpaper 🖼️✨

> A seamless, cross-platform wallpaper synchronization system that brings your favorite Pinterest boards right to your screens every single day.

Pinterest Auto Wallpaper ensures that your desktop and mobile devices are always kept fresh with your curated Pinterest inspiration. Simply link your account, pick a board, and let the system handle the rest quietly in the background!

## 🌟 Features

- **Automated Daily Sync**: Automatically fetches and sets a new wallpaper from your Pinterest boards every day.
- **Cross-Platform**: Support for both Android smartphones and Windows PCs.
- **Secure Authentication**: Uses modern OAuth flows to securely link your Pinterest account without ever exposing your credentials.
- **Battery & Resource Friendly**: Background tasks are intelligently scheduled using modern OS APIs (WorkManager on Android, native schedulers on PC) to avoid draining your battery or hogging CPU.

---

## 🏗️ Project Architecture

This repository is organized into three distinct, decoupled components:

### 1. 📱 Mobile Client (`/mobile-client`)
The Android companion application built using **Flutter**.
- **Tech Stack**: Flutter, Dart.
- **Key Packages**: `workmanager` (for background fetching), `wallpaper_manager_plus` (for setting the wallpaper), and `flutter_secure_storage`.
- **CI/CD**: Fully automated GitHub Actions workflow (`build-android.yml`) that builds and uploads the release APK on every push.

### 2. 💻 PC Client (`/pc-client`)
The desktop synchronization utility built using **Python**.
- **Tech Stack**: Python.
- **Key Modules**: Custom API clients, background schedulers (`scheduler.py`), and a standalone executable builder (`build.bat` via PyInstaller).
- Runs silently on boot to keep your desktop environment feeling fresh.

### 3. ☁️ Backend (`/backend`)
The high-performance edge API built on **Cloudflare Workers**.
- **Tech Stack**: TypeScript, Cloudflare Workers, Hono/Express (Node.js ecosystem).
- Safely handles the Pinterest OAuth exchange flow, secure token management, and curates API responses for the clients.

---

## 🚀 Getting Started

### Prerequisites
- Node.js & NPM (for Backend)
- Flutter SDK & Android Studio (for Mobile Client)
- Python 3.9+ (for PC Client)

### Setup Instructions

**Backend**
1. Navigate to the backend directory: `cd backend`
2. Install dependencies: `npm install`
3. Add your Pinterest API keys to your `wrangler.toml` or environment secrets.
4. Deploy to your Cloudflare account: `npx wrangler deploy`

**Mobile Client**
1. Navigate to the mobile directory: `cd mobile-client`
2. Fetch packages: `flutter pub get`
3. Ensure your local `local.properties` contains any required API/Backend URLs.
4. Run on your device: `flutter run --release`

**PC Client**
1. Navigate to the PC directory: `cd pc-client`
2. Install Python requirements: `pip install -r requirements.txt`
3. Execute locally: `python main.py`
4. Build Executable: Run `build.bat` to create a standalone `.exe`.

## 📱 Google Play release checklist

- **Starter Pack (no account needed)**: On the login screen tap **Continue Without Pinterest**. The app opens with 8 built-in wallpapers and works fully offline. Reviewers can use every feature this way.
- **App access in Play Console**: In *App content → App access*, choose "All functionality is available without special access" and add the instruction: "Tap Continue Without Pinterest on the login screen. The app works with the built-in Starter Pack, no account needed."
- **Version code**: Every upload needs a higher `version` build number in `mobile-client/pubspec.yaml` (for example `1.0.2+11`, then `+12`).
- **Signing**: Add GitHub secrets `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`. Without them the workflow builds debug-signed files, which Play Console rejects.
- **Ads (optional)**: By default the app uses Google's test ad IDs, so it shows test ads and earns nothing. It is safe and allowed. For real ads, add GitHub repository variables `ADMOB_APP_ID`, `ADMOB_BANNER_ID`, `ADMOB_INTERSTITIAL_ID`, `ADMOB_REWARDED_ID` from your AdMob account. For local builds, pass the unit IDs with `--dart-define` and replace the App ID in `android/app/src/main/AndroidManifest.xml`.
- **Privacy**: Play Console needs a privacy policy URL and a Data safety form (the app uses the network, AdMob ads, and stores the Pinterest login token on the device).
- **Pinterest login security**: OAuth states are stored in the D1 table `oauth_states` and checked once on `/auth/callback` (15-minute limit). The backend creates this table on first login, so no manual migration is needed.


## 📄 License & Access
Copyright © 2026 Pinterest Auto Wallpaper. All rights reserved.
This software and associated documentation files are proprietary and confidential. Unauthorized copying, modification, distribution, or commercial use without prior written consent is strictly prohibited. For licensing inquiries and access options, contact the maintainers.
