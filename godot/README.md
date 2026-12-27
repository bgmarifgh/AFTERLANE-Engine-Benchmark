# Godot 4 Benchmark Prototype

- **Target Engine:** Godot `4.4.1-stable`
- **Renderer:** Compatibility (`gl_compatibility` / OpenGL ES 3.0)
- **Language:** GDScript
- **Instancing:** `MultiMeshInstance3D` (500 tree trunks, 500 tree canopies, 100 rocks)
- **Status:** **Scaffolded only — NOT yet built or physically tested on Redmi Note 7 Pro (Adreno 612, Android 10).**

> **Do not claim Adreno 612 / Android 10 compatibility until physical device logs are recorded in `../docs/DECISION_LOG.md`.**

## Setup Requirements (Official Toolchain)
- **Godot Editor / Headless Binary:** `4.4.1-stable` from `https://github.com/godotengine/godot/releases/tag/4.4.1-stable`
- **Export Templates:** `Godot_v4.4.1-stable_export_templates.tpz`
- **JDK:** OpenJDK / Temurin **17**
- **Android SDK / NDK:**
  ```bash
  sdkmanager \
    "platform-tools" \
    "platforms;android-34" \
    "build-tools;34.0.0" \
    "ndk;23.2.8568313" \
    "cmake;3.10.2.4988404"
  ```

## Building on a Phone (GitHub Actions)
Use `.github/workflows/godot-build.yml` from the repository **Actions** tab. It downloads official Godot binaries and export templates, creates an ephemeral **debug keystore** on the runner (never embeds private secrets), and uploads `godot-android-debug-apk`.

## Exported Benchmark Data
Press **Export JSON** inside the running prototype to write a measured frame-time report to `user://benchmark_run_<unix>.json`.
