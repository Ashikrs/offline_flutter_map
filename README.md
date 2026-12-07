# Offline State Maps — Flutter + GetX MVC + Node.js

**Status:** source-code starter. The archive intentionally does **not** contain the actual Kerala `.mbtiles` file, because a real state map must be generated from live OSM data. The Flutter UI has not been compiled in this environment (Flutter SDK not installed here). The Node.js files passed `node --check`.

## Features

- Discover state packs available on the backend; download them to app documents.
- Show download progress and cancel a download.
- Verify the complete MBTiles file using file size and SHA-256 before installation.
- Render the archive directly from device storage using MapLibre Native; no HTTP tile requests or local HTTP server required during offline viewing.
- Download glyph PBF files once so the starter's place/road labels do not require a network request. Detailed multilingual font shaping requires additional fonts (see below).
- Store the installed map catalog locally. Previously installed states can be opened while the backend is unreachable, including after an app restart.
- Prevent the camera target from moving outside the selected state's approximate bounding box.
- GetX controller/service separation; add more states by extending `backend/states.json` and placing matching `.mbtiles` files under `backend/maps/`.

## Requirements

- Flutter **3.44+** and Dart **3.12+**, Android API 24+, iOS 15.5+ for this `maplibre_gl` release.
- Android builds need JDK 21. See `https://pub.dev/packages/maplibre_gl` for up-to-date setup.
- Node.js 20+ (22 recommended).
- For building map files: `osmium-tool`, `curl`, latest compatible Java/Planetiler. Recent Planetiler releases may require JDK 25.

## Install Flutter project

This download contains Dart code, pubspec, and backend, **not** generated Flutter platform runner files. To set it up:

1. Unzip this project, open a terminal in its root.
2. Run `flutter create --project-name offline_state_maps --platforms=android,ios .` to create native Android/iOS runner files.
3. Run `flutter pub get`.
4. In the app module's `android/app/build.gradle.kts`, ensure `minSdk = 24` (or later), and make sure your JDK and iOS deployment target meet MapLibre's minimums.
5. For Android emulator local HTTP tests, copy `setup/android_debug_AndroidManifest.xml` to `android/app/src/debug/AndroidManifest.xml` to enable cleartext **only for the debug build**. Use HTTPS in production.
6. For iOS simulator local HTTP testing, see `setup/ios_local_http.md` and add a development-only ATS exception. Prefer `NSAllowsLocalNetworking` for development URLs and HTTPS in production. Test on your actual target OS.

## Build a real Kerala archive

Download sources:
- https://download.geofabrik.de/asia/india/southern-zone.html
- https://github.com/onthegomap/planetiler/releases/latest

Get the latest `planetiler.jar` into the `scripts/` directory. Then:

```bash
cd scripts
./build_kerala.sh
```

This downloads the **Southern Zone** OSM extract, uses `osmium` to extract Kerala, and converts it to `backend/maps/kerala.mbtiles` using Planetiler's OpenMapTiles profile. For the first lab test the extraction is by a rectangle around Kerala, which also contains some Tamil Nadu/Karnataka data. For a **strict Kerala-only** clip, supply a valid Kerala administrative polygon as `scripts/kerala.geojson` before executing the script. Prefer a polygon downloaded from an authoritative source and verify its license/boundary alignment. `osmium extract -p kerala.geojson -s complete_ways` preserves referenced geometry, so minor features at the edge can extend beyond the boundary. Clip finished vector tiles if you need *zero* outside-area features.

Planetiler's default OpenMapTiles profile typically generates native tiles to z14. The app permits overzoom to z19 for inspection, but overzoom does **not** invent missing features. For genuine zoom-15/16 feature density, customize the Planetiler profile and its per-layer min/max zoom and filtering; the size can grow sharply. Keep a full city test before committing to all-state z16.

## Prepare glyph assets

Open another terminal:

```bash
cd backend
npm install
npm run glyphs
```

`npm run glyphs` fetches seven starter glyph ranges for `Noto Sans Regular` once into `backend/glyphs/Noto Sans Regular/`. These files are then served by **your Node backend**, and copied into the phone during map download. The mobile map style references these files with `file://` URLs, not external servers. The prototype uses `name_en` in preference to `name` where available. To produce high-quality Malayalam/Tamil/Hindi names with correct complex shaping, supply appropriate Noto-script font faces and sufficient glyph coverage, then test on Android and iOS. Don't assume downloading a Latin glyph stack correctly shapes Malayalam.

## Start Node.js backend

```bash
cd backend
npm start
```

Check `http://localhost:3000/health` and `http://localhost:3000/api/states`.

The `/api/states` response lists only archives currently present under `backend/maps/`; includes their size, SHA-256 and download endpoint. Download API is `/maps/kerala.mbtiles`. The backend serves byte ranges for future resumable downloads.

## Run Flutter

Android emulator:

```bash
flutter run --dart-define=MAP_API_BASE_URL=http://10.0.2.2:3000
```

iOS simulator (backend on the same Mac):

```bash
flutter run --dart-define=MAP_API_BASE_URL=http://localhost:3000
```

Android/iOS **physical phone**, both devices on same Wi-Fi (replace LAN IP):

```bash
flutter run --dart-define=MAP_API_BASE_URL=http://192.168.1.50:3000
```

Tap **Download**, then **Open offline**. Disable both Wi-Fi and mobile data, force close app, relaunch; the installed catalog still lets you open the map.

## File structure

```text
lib/
  main.dart
  models/state_map.dart
  services/offline_map_service.dart
  controllers/offline_map_controller.dart
  utils/map_style_builder.dart
  views/state_list_page.dart
  views/offline_map_page.dart
backend/
  server.js
  states.json
  maps/<state-id>.mbtiles
  glyphs/Noto Sans Regular/*.pbf
scripts/
  build_kerala.sh
  fetch_glyphs.mjs
```

## Important limitations and production next steps

1. **Appearance:** The included style is a lightweight OpenMapTiles-compatible demo showing roads, buildings, waterways, parks, places and POI names. For the *maximum visual detail* and attractive cartography, replace it with a complete offline-compatible OpenMapTiles style, including sprite PNG/JSON and all glyph ranges.
2. **Strict state shape:** The camera bound is a rectangle (W/S/E/N), not Kerala's coastal polygon. Use the actual state boundary to clip the tiles and to reject location/search interactions outside it. A rectangular crop alone is not equivalent to state-level enforcement.
3. **Maps for other states:** Update `backend/states.json`, create the corresponding MBTiles, then download selected packs. No India-wide archive is loaded by the app.
4. **Map updates:** The app shows Update when the manifest SHA differs from the locally installed version. Avoid updating while the map is open, and in production use versioned pack filenames plus atomic switching and retention of the previous version until validation.
5. **Resuming:** This sample supports cancellation but **does not** implement byte-range resume; it restarts interrupted downloads. For large state packs, implement Range/206, ETag-aware resume, Wi-Fi preferences, free-space checks, and notifications/foreground services as appropriate.
6. **Check attribution and licensing:** OSM ODbL attribution is required, and font/cartographic assets carry their own licenses. Check redistribution/attribution obligations, especially if distributing map extracts to a large user base.
7. **Offline GPS and routes:** Map rendering is offline. GPS can function without data, but this starter does not provide tracking, routing, geocoding or address search. Add a separate offline search index and GraphHopper/Valhalla-style offline routing data if needed.
8. **Security:** Production distribution should use HTTPS with authentication, signature/checksum verification, authorization by state/district, and device storage controls. SHA-256 alone only detects corruption unless the digest itself comes from a trusted channel.
9. **No platform compile done:** Run `flutter analyze` and integration tests with the versions in your local toolchain; any plugin/platform regressions should be evaluated there.
