# Building EDILAS

Use Godot 4.8 stable with its matching export templates. Set `GODOT_BIN` if the executable is outside your search path. Run `python3 tests/verify.py` for isolated game checks.

## Mac

Use `./export-local mac` on Apple Silicon. Set `GODOT_TEMPLATES` to the template directory for a custom installation. The Mac release retains the original playtest save directory. Use `--qa` for a separate save directory. The build uses a local ad hoc signature.

## Android

The local packaging script expects the Godot editor and release template, Android SDK build tools 36.1.0, current command-line tools and a JDK. Run `./export-android --tools /path/to/tools --keydir /path/to/private-directory --version-code 5 --version-name 1.2.1` with your own build paths and version. See the script for the required layout. Keep signing files outside the checkout. Choose a separate package ID for an independent build.

## Releases

Use a stable version tag such as `v1.0.0`. Attach `EDILAS-macOS.zip` and `EDILAS.apk` to the same release. Label the APK `android-v1` for version code 1. Increase the game version and Android version code for each release. Keep the package ID and signing identity consistent. For local-only builds, clear both fields in `updater/source.json`.

The official Android build checks release metadata at launch. The Update action downloads a newer APK and hands off to Android for confirmation. On Mac, Settings checks for a newer build and opens its GitHub release. Quit the game before replacing the app. Save files are stored separately.
