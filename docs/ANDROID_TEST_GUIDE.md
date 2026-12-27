# Android Physical-Device Test Guide (Phone-Only Workflow)

Target device: **Redmi Note 7 Pro (Snapdragon 675 / Adreno 612 / Android 10 / ARM64 / ~5.5 GiB RAM)**.

> **Important:** None of these Android build or runtime tests have been executed yet. Do not assume Adreno 612 compatibility or WebView stability until physically tested on the device.

---

## 1. Testing the Godot 4 Android Benchmark APK

### Option A — Build via GitHub Actions (Recommended for Phone-Only)
1. Push this repository to GitHub (`bgmarifgh/AFTERLANE-Engine-Benchmark`).
2. Open the repo in your mobile browser → **Actions** tab → **Build Godot 4 Android Debug APK** → **Run workflow**.
3. Wait for the workflow to finish (it runs GDScript `--check-only` validation, exports the APK, verifies the signature with `apksigner`, and prints APK size/SHA-256/`aapt2` metadata in the run summary).
4. Download the **`godot-android-debug-apk`** artifact (zip) → extract `afterlane-godot-debug.apk` (also contains `apk-build-info.txt` and `export.log`).
5. Allow installing unknown apps for your browser/file manager on Android 10 and install the APK.
6. Note the APK size from Android *App Info → Storage*.
7. Run the Phase 3 tests following [`GODOT_OPTIMIZATION_REPORT.md`](GODOT_OPTIMIZATION_REPORT.md) and [`BENCHMARK_PROTOCOL.md`](BENCHMARK_PROTOCOL.md).


### Option B — Local Desktop Setup (If You Ever Use a PC)
- Install **Godot `4.4.1-stable`**.
- Install matching **Export Templates** (`Project → Export → Manage Templates` or download `Godot_v4.4.1-stable_export_templates.tpz` from official GitHub Releases).
- Install **JDK 17** (Temurin / OpenJDK 17).
- Install Android SDK packages via `sdkmanager`:
  ```bash
  sdkmanager \
    "platform-tools" \
    "platforms;android-34" \
    "build-tools;34.0.0" \
    "ndk;23.2.8568313" \
    "cmake;3.10.2.4988404"
  ```
- Set `Java SDK Path` and `Android SDK Path` inside **Editor → Editor Settings → Export → Android**.
- Export using the preconfigured **`Android Benchmark`** preset in `godot/export_presets.cfg`.

### Known Risk to Watch on Redmi Note 7 Pro
- Android 10 MIUI firmware ships older Adreno 612 drivers. This project selects **`gl_compatibility` (OpenGL ES 3.0)** deliberately, NOT Vulkan `mobile` — however, **compatibility is NOT yet verified physically**. Record any black screen, shader glitch, freeze, or crash verbatim in `DECISION_LOG.md`.

---

## 2. Testing Three.js & Babylon.js WebGL 2 Prototypes

### Option A — Open Directly via GitHub Pages (Recommended — Zero PC / Zero Termux)
1. Enable **Settings → Pages → Build and deployment → Source: GitHub Actions** (one-time).
2. After **Deploy Web Benchmarks to GitHub Pages** succeeds in the **Actions** tab, open in **Chrome for Android**:
   - Launcher: `https://bgmarifgh.github.io/AFTERLANE-Engine-Benchmark/`
   - Three.js: `https://bgmarifgh.github.io/AFTERLANE-Engine-Benchmark/threejs/`
   - Babylon.js: `https://bgmarifgh.github.io/AFTERLANE-Engine-Benchmark/babylonjs/`
3. Rotate your phone to **landscape** and tap **`FS`** (Fullscreen) to hide Chrome's address bar for consistent viewport dimensions.
4. Tap **`2m Run`** to begin the `2-minute` warm-up (`W 1:59`) followed automatically by the `5-minute` frame recording (`R 4:59`), then tap **`JSON`** to download the measured report.

### Option B — Download Built Artifacts from GitHub Actions
1. Run **Build Web Prototypes** in the **Actions** tab.
2. Download `threejs-dist` and/or `babylonjs-dist`.
3. Extract locally and serve over HTTP (do **not** open `index.html` via `file://`, as ES modules require HTTP).

### Option C — Run Locally in Termux (Optional)
1. Install Termux (from F-Droid) and Node.js:
   ```bash
   pkg update && pkg install nodejs-lts git
   ```
2. Inside `threejs/` or `babylonjs/`:
   ```bash
   npm ci
   npm run build
   npm run preview -- --host 127.0.0.1 --port 4173
   ```
3. Open `http://127.0.0.1:4173` in **Chrome for Android** (also test **fullscreen / Add to Home Screen** if desired, noting exact browser version).

### Option D — Testing Inside an Actual Android WebView
- Chrome browser results **do NOT guarantee identical WebView performance**. If you later evaluate wrapping a WebGL 2 engine inside an Android app, wrap the built `dist/` bundle in a minimal WebView shell (`WebSettings.javaScriptEnabled = true`, hardware acceleration ON) and rerun the exact same protocol separately, labeling runs as `WebView` vs `Chrome`.

### Checking WebGL 2 Support on the Phone
1. Open the prototype: the HUD prints the active renderer string (`WebGL 2`) or displays a clear error if WebGL 2 failed to initialize.
2. Check Chrome `chrome://gpu` for exact Adreno 612 WebGL 2 hardware acceleration status and driver version.

---

## 3. Recording Android Memory & Temperature Without a PC
- **Memory:** Android *Settings → Developer Options → Running services / Memory* (or Chrome `performance.memory` where supported — note Chromium may restrict exact precision). Record `N/A` if a metric is unavailable.
- **Temperature:** Check battery/SoC temperature via Android dialer/diagnostics or a trusted lightweight monitor before (`0m`), mid (`10m`), and end (`20m`).
- **Battery Drain:** Unplug phone, fix brightness manually at `50%`, note starting and ending `%` across the 20-minute continuous run.
