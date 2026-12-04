#!/usr/bin/env bash
set -euo pipefail

PS4='+ $(date +%H:%M:%S.%3N) '
set -x

# ---- caches (manual; no auto-detection) ----
CACHE_DIR="$PROJECT_ROOT/.cache"
DEX_CACHE="$CACHE_DIR/classes.dex"   # for --cachedJava
BASE_CACHE="$CACHE_DIR/base.apk"     # for --cachedapk
mkdir -p "$CACHE_DIR"

# clangd looks for compile_commands.json in the project root
ln -sf build/compile_commands.json "$PROJECT_ROOT/compile_commands.json"

# ---- Stage the APK contents ----
rm -rf "$PROJECT_ROOT/apk"
mkdir -p "$PROJECT_ROOT/apk/lib/$ANDROID_ABI"

cp "$PROJECT_ROOT/build/libmain.so"     "$PROJECT_ROOT/apk/lib/$ANDROID_ABI/"
cp "$PROJECT_ROOT/build/sdl/libSDL3.so" "$PROJECT_ROOT/apk/lib/$ANDROID_ABI/libSDL3.so"
#cp "$PROJECT_ROOT/build/SDL_image/libSDL3_image.so" "$PROJECT_ROOT/apk/lib/$ANDROID_ABI/libSDL3_image.so"
#cp "$PROJECT_ROOT/build/SDL_ttf/libSDL3_ttf.so" "$PROJECT_ROOT/apk/lib/$ANDROID_ABI/libSDL3_ttf.so"

# ---- classes.dex: reuse cache if --cachedJava and cache exists ----
if [[ "${CACHED_JAVA:-0}" == "1" && -f "$DEX_CACHE" ]]; then
    echo ">> --cachedJava: reusing cached classes.dex"
    cp "$DEX_CACHE" "$PROJECT_ROOT/apk/classes.dex"
else
    echo ">> compiling SDL Java shim -> classes.dex"
    mkdir -p "$PROJECT_ROOT/apk/classes"
    javac --release 17 -classpath "$PLAT/android.jar" \
          -d "$PROJECT_ROOT/apk/classes" \
          "$SDL_JAVA"/*.java
    "$BT/d8" --lib "$PLAT/android.jar" --min-api "$MIN_SDK" \
             --output "$PROJECT_ROOT/apk" \
             $(find "$PROJECT_ROOT/apk/classes" -name '*.class')
    cp "$PROJECT_ROOT/apk/classes.dex" "$DEX_CACHE"   # refresh cache
fi

# ---- base.apk: reuse cache if --cachedapk and cache exists ----
if [[ "${CACHED_APK:-0}" == "1" && -f "$BASE_CACHE" ]]; then
    echo ">> --cachedapk: reusing cached base.apk"
    cp "$BASE_CACHE" "$PROJECT_ROOT/apk/base.apk"
else
    echo ">> aapt2 link: building base.apk"
    "$BT/aapt2" link -o "$PROJECT_ROOT/apk/base.apk" \
      -I "$PLAT/android.jar" \
      --manifest "$PROJECT_ROOT/AndroidManifest.xml" \
      --min-sdk-version "$MIN_SDK" --target-sdk-version "$TARGET_SDK" \
      -A "$PROJECT_ROOT/app/assets"
    # cache the PRISTINE aapt2 output, before lib/dex are zipped in
    cp "$PROJECT_ROOT/apk/base.apk" "$BASE_CACHE"
fi

# ---- Extract the package name directly from base.apk ----
PKG_NAME=$("$BT/aapt2" dump packagename "$PROJECT_ROOT/apk/base.apk")
APK_OUT="$PROJECT_ROOT/apk/${PKG_NAME}.apk"

# ---- Add the native libraries AND the dex to base.apk ----
(cd "$PROJECT_ROOT/apk" && zip -r base.apk lib)
(cd "$PROJECT_ROOT/apk" && zip -u base.apk classes.dex)

# ---- Align ----
"$BT/zipalign" -f -p 4 "$PROJECT_ROOT/apk/base.apk" "$PROJECT_ROOT/apk/aligned.apk"

# ---- Sign ----
"$BT/apksigner" sign --ks "$KEYSTORE" --ks-pass pass:android \
  --out "$APK_OUT" "$PROJECT_ROOT/apk/aligned.apk"

echo "Built $APK_OUT (package: $PKG_NAME)"

# ---- Install & Launch ----
adb install -r "$APK_OUT"
adb shell am force-stop "$PKG_NAME"
adb shell am start -n "$PKG_NAME/org.libsdl.app.SDLActivity"