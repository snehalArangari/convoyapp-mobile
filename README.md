# ConvoyApp (Android)

Flutter client for the ConvoyApp backend: a group riding in several vehicles sees everyone live on one map and talks
walkie-talkie style. Android only for now (minSdk 24 / Android 7.0); the code is platform-neutral so iOS can be added
with `flutter create --platforms ios .` plus the iOS permission strings and background modes.

| | |
|---|---|
| Flutter | **3.50.2** stable (Dart 3.14.2) |
| Android | minSdk 24, targetSdk 36, compileSdk 37, AGP 9.3, Gradle 9.5, JDK 17+ (21 used) |
| State / navigation | Riverpod 3, go_router 18 |
| Network | dio 5 (bearer auth, single-flight token refresh, retry once on 401), web_socket_channel |
| Map / location | flutter_map + OpenStreetMap tiles (no key, no billing), geolocator, flutter_foreground_task (location + microphone service) |
| Voice | livekit_client 2.15 |

## 1. Setup (Windows, as on the dev machine)

1. Flutter SDK at `D:\dev\flutter`, Android SDK at `D:\dev\android-sdk` (cmdline-tools, platforms 36/37, build-tools,
   NDK 28.2), `JAVA_HOME` = JDK 17 or newer. `flutter doctor` must show the Flutter and Android toolchain green.
2. `flutter pub get`
3. Copy `config/dev.example.json` to `config/dev.json` and fill it in (git-ignored).

### Configuration (`--dart-define` / `--dart-define-from-file`)

| Key | Example | Notes |
|---|---|---|
| `API_BASE_URL` | `https://api.example.com` | no `/api/v1`. Emulator -> PC: `http://10.0.2.2:8080`; phone -> PC: `http://<PC Wi-Fi IP>:8080` |
| `WS_BASE_URL` | `wss://api.example.com` | optional, derived from `API_BASE_URL` (http->ws, https->wss) |
| `MOCK_MODE` | `true` | fake backend + simulated riders, no server needed |
| `LOG_LEVEL` | `debug` / `info` / `warn` | default: debug builds `debug`, release builds `warn` |

**Release builds only allow `https://` / `wss://`** (cleartext is enabled only in the debug network config).

Maps: OpenStreetMap tiles via flutter_map, so no key or billing account is needed. The public OSM tile server
(`tile.openstreetmap.org`, set in `lib/features/live_map/map_tiles.dart`) is for light use only and requires the
"© OpenStreetMap contributors" attribution shown on the map; before a public launch point `osmTileUrl` at a hosted
tile provider (MapTiler, Stadia, Thunderforest...).

## 2. Run

```powershell
# no backend at all: simulated convoy, any phone number, OTP 123456
flutter run --dart-define-from-file=config/mock.json

# against the local backend (phone and PC on the same Wi-Fi)
flutter run --dart-define-from-file=config/dev.json
```

In the `flutter run` window: `r` hot reload, `R` restart, `q` quit.

### Against the local backend

* Backend running on the PC (port 8080). OTPs are printed in the backend console as `[DEV OTP] ...`.
* Emulator: `API_BASE_URL=http://10.0.2.2:8080`. Real phone: the PC's Wi-Fi IP and a Windows Firewall rule for 8080
  (admin PowerShell: `New-NetFirewallRule -DisplayName "ConvoyApp backend 8080" -Direction Inbound -Protocol TCP -LocalPort 8080 -Action Allow -Profile Private`).
* Voice: the backend hands out `LIVEKIT_URL`; it must be reachable from the phone (`ws://<PC IP>:7880` for a LiveKit
  server on the PC, never `localhost`), or use LiveKit Cloud.

### Connecting a phone (USB debugging)

Settings -> About phone -> tap Build number 7x (Vivo: Settings -> System management -> About phone -> Software
information -> Software version) -> Developer options -> USB debugging ON -> connect -> USB mode **File transfer**
(not USB tethering) -> accept "Allow USB debugging?". `adb devices` must list the phone as `device`.
Android 11+ can also use **Wireless debugging** (`adb pair <ip:port> <code>`, then `adb connect <ip:port>`).

## 3. Build

```powershell
flutter build apk --debug --dart-define-from-file=config/dev.json                      # quick, large (all ABIs, debug)
flutter build apk --release --split-per-abi --dart-define-from-file=config/prod.json   # share with testers
```

`--split-per-abi` produces one APK per CPU type; almost every current phone uses `app-arm64-v8a-release.apk`.

### Builds on GitHub (recommended - no local memory needed)

Every push to `main` runs `.github/workflows/android-release.yml` on GitHub's servers: analyze, tests, then a signed
release APK published as a GitHub Release (`v1.0.<run number>`, version code = run number, so it installs as an update).
Latest APK, always: `https://github.com/<owner>/<repo>/releases/latest/download/ConvoyApp.apk`.
A build can also be started by hand: **Actions -> Build Android app -> Run workflow**.

Signing: the release key lives **outside** this repo (`../convoyapp-signing/`, back it up - losing it means nobody can
update an installed app) and reaches the build only as 4 GitHub secrets (`ANDROID_KEYSTORE_BASE64`,
`ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`). Local release builds without those
environment variables are signed with the debug key and cannot update a GitHub-built install.

## 4. Tests

```powershell
flutter analyze      # strict analysis (strict casts/inference/raw types + extra lints)
flutter test         # 160 unit + widget tests
```

Covered: model/protocol parsing, dio repositories (mocked), auth interceptor refresh/retry, WebSocket manager
(backoff, ping, close codes, offline) with a manual clock, live-state reducer, mock convoy, update policy, location
sender (socket / REST / latest-only buffer), tracking controller, voice controller, and widget tests for OTP, join
trip, push-to-talk, riders sheet, alerts, settings. The Google Map itself is a platform view and is verified on device
(see `TESTING.md`).

## 5. Architecture

```
lib/
  core/        config, theme (large touch targets), dio + interceptors, errors -> friendly text, logger (redacts
               tokens, rounds coordinates in release), utils (geo, json, jwt, format)
  data/        api clients (auth, user, trip, location, voice), ws (protocol, socket manager, backoff, scheduler),
               storage (secure token store), mock (backend, convoy simulation, voice room)
  domain/      entities (User, Trip, LiveMember, LocationFix, ...)
  features/    auth, home, trip, live (live state), live_map (map, markers, sheet, alerts), tracking (permissions,
               foreground service, update policy, sender), voice (LiveKit room, controller, PTT), settings
```

* **Live state** = SNAPSHOT (rebuilt after every reconnect) + incremental events, folded by a pure reducer.
* **WebSocket**: fresh token before each connect, forced refresh on 401 / close 4001, exponential backoff with full
  jitter, PING every 25 s, reconnect after 70 s of silence, terminal on 4003 (removed / left), 4004 (trip ended),
  handshake 403.
* **Tracking** runs in the main isolate; the foreground service keeps the process alive with the screen locked and
  shows the notification with Stop. Adaptive rate: 2 s moving fast, 5 s slow, 15 s stopped (heartbeat); fixes worse
  than 100 m are skipped; socket first, REST fallback, only the latest fix buffered offline (dropped if > 55 s old).
* **Voice**: audio only, mic published muted, push-to-talk = unmute while held (150 ms minimum hold; optional tap
  mode), echo cancellation / noise suppression / AGC, Bluetooth/wired headsets preferred, token rotated 2 min before
  expiry (never mid-sentence), reconnect with backoff; voice failures never affect tracking.
* **Settings** (keep screen on, tap-to-talk) are stored with flutter_secure_storage (no extra dependency).

## 6. Known limitations

* **Swiping the app away from Recents stops sharing** (tracking lives in the app process; the notification is removed
  so it never claims to share when it is not). Locking the screen or switching apps is fine.
* **OEM battery savers** (Vivo, Xiaomi, Oppo/Realme/OnePlus, Samsung, Huawei) can still kill background apps. The app has
  a Settings -> Battery saver help screen with per-brand steps and the "Unrestricted battery" prompt; see
  https://dontkillmyapp.com for details.
* Android shows the green microphone indicator while connected to voice (the muted mic keeps running for instant
  push-to-talk). Switch `stopOnMute` to `true` in `livekit_voice_room.dart` to trade that for ~200 ms latency per press.
* The server-side `SPEAKING_*` events only fire on publish/unpublish; the UI relies on LiveKit's active-speaker
  detection and uses them as a fallback.
* A few-second reconnect every 15 min when the access token expires (server closes with 4001; the app refreshes and
  reconnects).
* No destination search (needs a geocoding service / package): pick on the map and type a name.
* Map tiles are not cached for offline use; with no network the map background is empty but riders and the list
  still update when data returns.
* Background location ("Allow all the time") needs Google Play's background-location declaration before publishing.
* Hindi / Marathi: strings are in `lib/l10n/app_en.arb`; add `app_hi.arb` / `app_mr.arb` with the same keys.
