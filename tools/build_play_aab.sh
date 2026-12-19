#!/bin/bash
# Builds the signed Google Play bundle (AAB) on the Mac.
#
#   tools/build_play_aab.sh [--live-ads]
#
# Run it in a clean clone whose .godot/imported is up to date. It wires the native plugins in,
# exports with gradle, signs with the upload key and puts project.godot and export_presets.cfg
# back the way they were. Without --live-ads the build uses Google's TEST ads (closed testing);
# the public release needs --live-ads.
#
# Needs, next to the clone in ../downloads (see docs/release-build.md):
#   admob/android-template.zip   poingstudios/godot-admob-plugin v5.1.0, android-template-v4.7.2.zip
#   billing/billing.zip          godot-sdk-integrations/godot-google-play-billing 3.3.0
#   notify/notify.zip            godot-mobile-plugins/godot-notification-scheduler v6.0 (Android)
#   godot/android_source.zip     from the Godot 4.7.2 export templates
#   jdk/jdk-17*                  Temurin JDK 17, unpacked
# The upload key is outside the repo; its password is read from the macOS Keychain and is never
# printed or passed on a command line.
set -euo pipefail
cd "$(dirname "$0")/.."
REPO=$PWD
DL=${DOWNLOADS:-$(dirname "$REPO")/downloads}
GODOT=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}
SDK=${ANDROID_HOME:-$HOME/Library/Android/sdk}
KEYSTORE=${KEYSTORE:-$HOME/RockSkippin-keys/rockskippin-upload.keystore}
KEY_ALIAS=rockskippin-upload
KEY_SERVICE=rockskippin-upload-key
ADMOB_APP_ID='ca-app-pub-8171881453195652~9611711100'
JAVA_HOME=$(echo "$DL"/jdk/jdk-17*/Contents/Home)
export JAVA_HOME

FEATURES=""
[ "${1:-}" = "--live-ads" ] && FEATURES="live_ads"

[ -z "$(git status --porcelain -- project.godot export_presets.cfg)" ] || { echo "project.godot or export_presets.cfg has local changes"; exit 1; }
grep -q '^const GOLD := 0$' scripts/test_grant.gd || { echo "test_grant.gd: GOLD must be 0"; exit 1; }
trap 'git -C "$REPO" checkout -q -- project.godot export_presets.cfg' EXIT

# Native plugins (git ignores these folders)
mkdir -p addons/admob/android/bin addons/admob/ios/bin
unzip -qo "$DL/admob/android-template.zip" -d addons/admob/android/bin
# The AdMob editor plugin downloads its iOS libraries when this marker is missing; not needed here
[ -f addons/admob/ios/bin/package.gd ] || printf 'const VERSION := "5.1.0"\n' > addons/admob/ios/bin/package.gd
unzip -qo "$DL/billing/billing.zip" -d addons
TMP=$(mktemp -d)
unzip -qo "$DL/notify/notify.zip" -d "$TMP"
cp -R "$TMP/res/addons/NotificationSchedulerPlugin" "$TMP/res/addons/GMPShared" addons/

# Godot's gradle project
VERSION=$("$GODOT" --version | cut -d. -f1-4)
rm -rf android/build
mkdir -p android/build
unzip -qo "$DL/godot/android_source.zip" -d android/build
touch android/build/.gdignore
printf '%s' "$VERSION" > android/.build_version
chmod +x android/build/gradlew
cp -R tools/android_res/drawable* tools/android_res/values android/build/res/

# The opening: the boot picture as a native view, so it is there before the engine is
mkdir -p android/build/res/drawable-nodpi
cwebp -quiet -q 92 art/ui/boot_splash.png -o android/build/res/drawable-nodpi/opening.webp
cp tools/android_src/OpeningCover.java android/build/src/main/java/com/godot/game/
# Google Analytics for Firebase (scripts/analytics.gd); its ids are in tools/android_res/values/firebase.xml
cp tools/android_src/AnalyticsPlugin.java android/build/src/main/java/com/godot/game/

python3 - "$FEATURES" "$ADMOB_APP_ID" <<'PY'
import glob, re, sys
features, app_id = sys.argv[1:]

# Permissions the notification plugin adds and Google Play restricts: not needed
targets = [p for p in ("android/build/AndroidManifest.xml", "android/build/src/main/AndroidManifest.xml") if glob.glob(p)]
assert targets, "AndroidManifest.xml not found in the build template"
s = open(targets[0]).read()
assert "xmlns:tools" in s
rm = "".join('    <uses-permission android:name="android.permission.%s" tools:node="remove" />\n' % p
             for p in ("SCHEDULE_EXACT_ALARM", "REQUEST_IGNORE_BATTERY_OPTIMIZATIONS"))
i = s.index("<application")
i = s.rindex("\n", 0, i) + 1
s = s[:i] + rm + s[i:]
# The Analytics plugin (tools/android_src/AnalyticsPlugin.java) as a Godot v2 plugin
assert s.count("</application>") == 1
s = s.replace("</application>", '''    <meta-data android:name="org.godotengine.plugin.v2.RockSkippinAnalytics" android:value="com.godot.game.AnalyticsPlugin" />
    </application>''')
open(targets[0], "w").write(s)

# Firebase Analytics library (BoM keeps the Firebase libraries in step)
with open("android/build/build.gradle", "a") as f:
    f.write("""
dependencies {
    implementation platform('com.google.firebase:firebase-bom:35.3.0')
    implementation 'com.google.firebase:firebase-analytics'
}
""")

# The opening (tools/android_src/OpeningCover.java, tools/android_res/values/opening.xml)
def patch(path, old, new):
    t = open(path).read()
    assert t.count(old) == 1, (path, old, t.count(old))
    open(path, "w").write(t.replace(old, new))
patch("android/build/src/main/AndroidManifest.xml", "@style/GodotAppSplashTheme", "@style/OpeningTheme")
app = "android/build/src/main/java/com/godot/game/GodotApp.java"
patch(app, "\tprivate final Runnable updateWindowAppearance", "\tprivate final OpeningCover opening = new OpeningCover();\n\n\tprivate final Runnable updateWindowAppearance")
patch(app, "\t\tsuper.onCreate(savedInstanceState);\n", "\t\tsuper.onCreate(savedInstanceState);\n\t\topening.show(this, splashScreen);\n")
patch(app, "\t\tsuper.onGodotMainLoopStarted();\n", "\t\tsuper.onGodotMainLoopStarted();\n\t\topening.onGameStarted();\n")

# Use the build tools and NDK already on this Mac instead of downloading others (the NDK only
# strips libraries that Godot ships stripped)
s = open("android/build/config.gradle").read()
s, n = re.subn(r"(buildTools\s*: )'[^']*'", r"\1'36.0.0'", s); assert n == 1
s, n = re.subn(r"(ndkVersion\s*: )'[^']*'", r"\1'28.2.13676358'", s); assert n == 1
open("android/build/config.gradle", "w").write(s)

s = open("project.godot").read()
assert "[editor_plugins]" not in s and "[admob]" not in s
s += """
[admob]

general/android/enabled=true
general/android/app_id="%s"

[editor_plugins]

enabled=PackedStringArray("res://addons/GodotGooglePlayBilling/plugin.cfg", "res://addons/NotificationSchedulerPlugin/plugin.cfg", "res://addons/admob/plugin.cfg")
""" % app_id
open("project.godot", "w").write(s)

full = open("export_presets.cfg").read()
# only the Android preset (preset.0); the iOS preset follows as preset.1
s, rest = full.split("[preset.1]", 1) if "[preset.1]" in full else (full, None)
assert 'platform="Android"' in s
def put(key, value):
    global s
    s, n = re.subn(r"(?m)^%s=.*$" % re.escape(key), lambda m: "%s=%s" % (key, value), s)
    assert n == 1, (key, n)
put("gradle_build/use_gradle_build", "true")
put("gradle_build/export_format", "1")
put("package/signed", "false")  # signed below, so the password never reaches a command line
put("custom_features", '"%s"' % features)
assert "permissions/internet=" not in s
s = s.replace("version/code=", "permissions/internet=true\nversion/code=", 1)
open("export_presets.cfg", "w").write(s if rest is None else s + "[preset.1]" + rest)
PY

# Own editor settings, so the user's Godot setup stays as it is
# (Godot on macOS finds its settings through HOME)
GHOME=$(cd "$REPO/.." && pwd)/godot-home
SETTINGS="$GHOME/Library/Application Support/Godot"
mkdir -p "$SETTINGS"
cat > "$SETTINGS/editor_settings-4.7.tres" <<EOF
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "$JAVA_HOME"
export/android/android_sdk_path = "$SDK"
EOF

NAME=$(sed -n 's/^version\/name="\(.*\)"/\1/p' export_presets.cfg)
CODE=$(sed -n 's/^version\/code=//p' export_presets.cfg)
OUT="${OUT_DIR:-$REPO/build}/rockskippin-$NAME-$CODE${FEATURES:+-live-ads}.aab"
mkdir -p "$(dirname "$OUT")"
rm -f "$OUT"
HOME="$GHOME" GRADLE_USER_HOME="${GRADLE_USER_HOME:-$HOME/.gradle}" \
	"$GODOT" --headless --path "$REPO" --export-release Android "$OUT"
[ -s "$OUT" ] || { echo "export failed: no AAB"; exit 1; }

UPLOAD_PASS=$(security find-generic-password -s "$KEY_SERVICE" -w)
export UPLOAD_PASS
"$JAVA_HOME/bin/jarsigner" -keystore "$KEYSTORE" -storetype PKCS12 -storepass:env UPLOAD_PASS \
	-sigalg SHA256withRSA -digestalg SHA-256 "$OUT" "$KEY_ALIAS" > /dev/null
unset UPLOAD_PASS
"$JAVA_HOME/bin/jarsigner" -verify "$OUT" | grep -q 'jar verified' || { echo "signature check failed"; exit 1; }
ls -l "$OUT"
