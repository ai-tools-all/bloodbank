#!/usr/bin/env bash
# Blood Bank Android APK Packager (zero Node, zero Java app code)
# Usage: bash tools/pack-apk.sh <app-dir> [output.apk]
# Reads <app-dir>/bloodbank.json (app_id, name, version_code, version_name),
# compiles arm64-v8a libapp.so via Blood 0.0.25 + NDK, generates classes.dex in pure Blood,
# links AndroidManifest.xml via aapt2, aligns to 16 KB pages, signs with apksigner, and verifies alignment.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_DIR="$(cd "${1:?usage: pack-apk.sh <app-dir> [output.apk]}" && pwd)"
MANIFEST_JSON="$APP_DIR/bloodbank.json"
[ -f "$MANIFEST_JSON" ] || { echo "error: missing $MANIFEST_JSON" >&2; exit 1; }

export ANDROID_HOME="${ANDROID_HOME:-$HOME/Library/Android/sdk}"
export ANDROID_NDK_HOME="${ANDROID_NDK_HOME:-$(ls -d "$ANDROID_HOME"/ndk/* 2>/dev/null | sort -V | tail -1)}"
if [ -z "${JAVA_HOME:-}" ]; then
  if [ -d "$HOME/.local/share/mise/installs/java/temurin-21.0.13.1+2.0.LTS" ]; then
    export JAVA_HOME="$HOME/.local/share/mise/installs/java/temurin-21.0.13.1+2.0.LTS"
  elif [ -d "$HOME/.local/share/mise/installs/java" ]; then
    export JAVA_HOME="$(ls -d "$HOME/.local/share/mise/installs/java"/* | sort -V | tail -1)"
  fi
fi
export PATH="$JAVA_HOME/bin:$PATH"

BUILD_TOOLS="$(ls -d "$ANDROID_HOME"/build-tools/* | sort -V | tail -1)"
PLATFORM="$(ls -d "$ANDROID_HOME"/platforms/android-* | sort -V | tail -1)"

read_json() {
  python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(d.get(sys.argv[2], ""))' "$MANIFEST_JSON" "$1"
}

APP_ID="$(read_json app_id)"
APP_NAME="$(read_json name)"
VERSION_CODE="$(read_json version_code)"
VERSION_NAME="$(read_json version_name)"
MANIFEST_PERMS=""
if [ -f "$APP_DIR/android-permissions.txt" ]; then
  while IFS= read -r perm; do
    [ -n "$perm" ] && MANIFEST_PERMS="${MANIFEST_PERMS}  <uses-permission android:name=\"${perm}\"/>
"
  done < "$APP_DIR/android-permissions.txt"
fi
EXTRA_PERMS="${MANIFEST_PERMS}${BLOOD_BANK_EXTRA_PERMS:-}"

OUT_APK="${2:-$ROOT/build/apks/${APP_ID}-v${VERSION_CODE}.apk}"
case "$OUT_APK" in
  /*) ;;
  *) OUT_APK="$PWD/$OUT_APK" ;;
esac
mkdir -p "$(dirname "$OUT_APK")"

cd "$ROOT/runtime"
python3 tools/names.py "$APP_DIR"
blood pkg lock >/dev/null

STAGE="$ROOT/runtime/build/stage_${APP_ID}_v${VERSION_CODE}"
rm -rf "$STAGE"
mkdir -p "$STAGE/lib/arm64-v8a"

blood build droid ${BLOOD_BANK_BUILD_FLAGS:---release --opt=z --lto=full} --emit cdylib --target android-arm64 -o "$STAGE/lib/arm64-v8a/libapp.so"
blood run tools/classes.blood -- "$STAGE/classes.dex" ${BLOOD_BANK_DEX_WANTS:-}

ICON_ATTR=""
AAPT_EXTRA=()
if [ -f "$APP_DIR/icon-192.png" ]; then
  ICON_ATTR='android:icon="@mipmap/icon"'
  rm -rf "$STAGE.res" "$STAGE.res.zip"
  mkdir -p "$STAGE.res/mipmap-xxxhdpi"
  cp "$APP_DIR/icon-192.png" "$STAGE.res/mipmap-xxxhdpi/icon.png"
  "$BUILD_TOOLS/aapt2" compile --dir "$STAGE.res" -o "$STAGE.res.zip"
  rm -rf "$STAGE.res"
  AAPT_EXTRA=(-R "$STAGE.res.zip")
fi

cat > "$STAGE/AndroidManifest.xml" <<EOF
<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android"
    package="${APP_ID}"
    android:versionCode="${VERSION_CODE}"
    android:versionName="${VERSION_NAME}">
  <uses-sdk android:minSdkVersion="28" android:targetSdkVersion="36"/>
  <uses-permission android:name="android.permission.INTERNET"/>
${EXTRA_PERMS}
  <application
      android:enableOnBackInvokedCallback="true"
      android:usesCleartextTraffic="true"
      android:label="${APP_NAME}"
      ${ICON_ATTR}
      android:extractNativeLibs="false"
      android:theme="@android:style/Theme.DeviceDefault.NoActionBar">
    <activity
        android:name="bone.Main"
        android:launchMode="singleTask"
        android:exported="true"
        android:configChanges="orientation|screenSize|screenLayout|smallestScreenSize|uiMode|keyboard|keyboardHidden|fontScale|density"
        android:windowSoftInputMode="adjustResize">
      <meta-data android:name="android.app.lib_name" android:value="app"/>
      <intent-filter>
        <action android:name="android.intent.action.MAIN"/>
        <category android:name="android.intent.category.LAUNCHER"/>
      </intent-filter>
    </activity>
  </application>
</manifest>
EOF

RAW_APK="$STAGE.raw"
rm -f "$RAW_APK" "$OUT_APK"
"$BUILD_TOOLS/aapt2" link ${AAPT_EXTRA[@]+"${AAPT_EXTRA[@]}"} -I "$PLATFORM/android.jar" --manifest "$STAGE/AndroidManifest.xml" -o "$RAW_APK"
rm -f "$STAGE.res.zip"
(cd "$STAGE" && zip -q0r "$RAW_APK" . -x AndroidManifest.xml)
"$BUILD_TOOLS/zipalign" -f -P 16 4 "$RAW_APK" "$OUT_APK"
rm -f "$RAW_APK"

KEYSTORE="${BLOOD_BANK_KEYSTORE:-$ROOT/build/bloodbank-debug.keystore}"
mkdir -p "$(dirname "$KEYSTORE")"
if [ ! -f "$KEYSTORE" ]; then
  keytool -genkeypair -keystore "$KEYSTORE" -storepass android -keypass android \
    -alias bloodbank -dname "CN=BloodBank,O=BloodBank" -keyalg RSA -keysize 2048 -validity 10000 2>/dev/null
fi
"$BUILD_TOOLS/apksigner" sign --ks "$KEYSTORE" --ks-pass pass:android --key-pass pass:android "$OUT_APK"
python3 -I "$ROOT/runtime/tools/pages.py" "$OUT_APK"
ls -lh "$OUT_APK"
