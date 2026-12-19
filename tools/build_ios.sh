#!/bin/bash
# Builds the App Store version on the Mac and (by default) uploads it to App Store Connect.
#
#   tools/build_ios.sh [--live-ads] [--no-upload]
#
# Run it in a clean clone whose .godot/imported is up to date (open the project once in Godot
# 4.7.2 first). It wires the native iOS plugins in, exports the Xcode project, archives it with
# Xcode (automatic signing, team GQU8DJVA7W) and uploads it, then puts project.godot and
# export_presets.cfg back the way they were. Without --live-ads the build shows Google's TEST ads
# (TestFlight); the App Store release needs --live-ads. --no-upload leaves the .ipa in build/ios.
#
# Needs, next to the clone in ../downloads (see docs/ios-build.md):
#   admob/ios-template.zip       poingstudios/godot-admob-plugin v5.1.0, ios-template-v4.7.2.zip
#   iap/ios-in-app-purchase.zip  hrk4649/godot_ios_plugin_iap (StoreKit 2, with setAutoFinish)
#   notify/notify-ios.zip        godot-mobile-plugins/godot-notification-scheduler v6.0 (iOS)
#   firebase/godotx_firebase.zip godot-x/firebase 3.1.0 or newer (only Core + Analytics are used)
# Xcode signed in to the Apple ID of the developer account (Xcode > Settings > Accounts).
set -euo pipefail
cd "$(dirname "$0")/.."
REPO=$PWD
DL=${DOWNLOADS:-$(dirname "$REPO")/downloads}
GODOT=${GODOT:-/Applications/Godot.app/Contents/MacOS/Godot}
TEAM=GQU8DJVA7W
ADMOB_IOS_APP_ID='ca-app-pub-8171881453195652~1673511331'
OUT=$REPO/build/ios

FEATURES=""
UPLOAD=1
for a in "$@"; do
	case "$a" in
		--live-ads) FEATURES="live_ads" ;;
		--no-upload) UPLOAD=0 ;;
		*) echo "unknown option $a"; exit 1 ;;
	esac
done

[ -z "$(git status --porcelain -- project.godot export_presets.cfg)" ] || { echo "project.godot or export_presets.cfg has local changes"; exit 1; }
grep -q '^const GOLD := 0$' scripts/test_grant.gd || { echo "test_grant.gd: GOLD must be 0"; exit 1; }
trap 'git -C "$REPO" checkout -q -- project.godot export_presets.cfg' EXIT

# --- native plugins (git ignores these folders)
mkdir -p addons/admob/ios/bin ios/plugins
unzip -qo "$DL/admob/ios-template.zip" -d addons/admob/ios/bin
[ -f addons/admob/ios/bin/package.gd ] || printf 'const VERSION := "5.1.0"\n' > addons/admob/ios/bin/package.gd
TMP=$(mktemp -d)
unzip -qo "$DL/iap/ios-in-app-purchase.zip" -d "$TMP/iap"
cp -R "$TMP"/iap/ios/plugins/ios-in-app-purchase ios/plugins/
unzip -qo "$DL/notify/notify-ios.zip" -d "$TMP/notify"
# The release zip holds a Godot project folder ("res"): take its addons and ios plugin folders
NROOT=$(dirname "$(find "$TMP/notify" -type d -name NotificationSchedulerPlugin -path '*addons*' | head -1)")
cp -R "$NROOT"/* addons/
[ -d "$NROOT/../ios" ] && cp -R "$NROOT/../ios/." ios/
# Firebase: the editor addon plus the Core and Analytics iOS plugins (not Crashlytics/Messaging)
[ -f firebase/GoogleService-Info.plist ] || { echo "firebase/GoogleService-Info.plist missing (merge the Firebase branch first)"; exit 1; }
unzip -qo "$DL/firebase/godotx_firebase.zip" -d "$TMP/firebase"
FROOT=$(dirname "$(dirname "$(find "$TMP/firebase" -type d -name godotx_firebase -path '*addons*' | head -1)")")
cp -R "$FROOT/addons/godotx_firebase" addons/
FB_PLUGINS=""
for p in firebase_core firebase_analytics; do
	cp -R "$FROOT/ios/plugins/$p" ios/plugins/
	GDIP=$(ls ios/plugins/$p/*.gdip | head -1)
	NAME=$(sed -n 's/^name *= *"\{0,1\}\([^"]*\)"\{0,1\} *$/\1/p' "$GDIP" | head -1)
	[ -n "$NAME" ] || { echo "no name= in $GDIP"; exit 1; }
	FB_PLUGINS="$FB_PLUGINS $NAME"
done

python3 - "$FEATURES" "$ADMOB_IOS_APP_ID" "$FB_PLUGINS" <<'PY'
import re, sys
features, app_id, fb_plugins = sys.argv[1:]

s = open("project.godot").read()
assert "[editor_plugins]" not in s and "[admob]" not in s
s += """
[admob]

general/android/enabled=false
general/ios/enabled=true
general/ios/app_id="%s"

[editor_plugins]

enabled=PackedStringArray("res://addons/NotificationSchedulerPlugin/plugin.cfg", "res://addons/admob/plugin.cfg", "res://addons/godotx_firebase/plugin.cfg")
""" % app_id
open("project.godot", "w").write(s)

s = open("export_presets.cfg").read()
head, ios = s.split('[preset.1]', 1)
assert 'platform="iOS"' in ios
def put(block, key, value):
    block, n = re.subn(r"(?m)^%s=.*$" % re.escape(key), lambda m: "%s=%s" % (key, value), block)
    assert n == 1, (key, n)
    return block
ios = put(ios, "custom_features", '"%s"' % features)
extra = ["plugins/IOSInAppPurchase=true"]
extra += ["plugins/%s=true" % n for n in fb_plugins.split()]
extra += ['firebase/ios_config_file="res://firebase/GoogleService-Info.plist"',
          "firebase/enable_core=true", "firebase/enable_analytics=true",
          "firebase/privacy_safe_defaults=false"]
ios = ios.rstrip("\n") + "\n" + "\n".join(extra) + "\n"
open("export_presets.cfg", "w").write(head + "[preset.1]" + ios)
PY

# --- Xcode project
rm -rf "$OUT"
mkdir -p "$OUT"
"$GODOT" --headless --path "$REPO" --export-release iOS "$OUT/RockSkippin.ipa"
PROJ="$OUT/RockSkippin.xcodeproj"
PLIST="$OUT/RockSkippin/RockSkippin-Info.plist"
[ -d "$PROJ" ] && [ -f "$PLIST" ] || { echo "export failed: no Xcode project"; exit 1; }

# Google's ad network id (SKAdNetwork), unless the AdMob plugin already added the list
PB=/usr/libexec/PlistBuddy
if ! "$PB" -c "Print :SKAdNetworkItems" "$PLIST" > /dev/null 2>&1; then
	"$PB" -c "Add :SKAdNetworkItems array" "$PLIST"
	i=0
	for id in cstr6suwn9; do
		"$PB" -c "Add :SKAdNetworkItems:$i dict" "$PLIST"
		"$PB" -c "Add :SKAdNetworkItems:$i:SKAdNetworkIdentifier string $id.skadnetwork" "$PLIST"
		i=$((i + 1))
	done
fi
"$PB" -c "Print :GADApplicationIdentifier" "$PLIST" | grep -q "$ADMOB_IOS_APP_ID" || { echo "GADApplicationIdentifier missing"; exit 1; }
"$PB" -c "Print :NSUserTrackingUsageDescription" "$PLIST" > /dev/null || { echo "ATT text missing"; exit 1; }

# --- privacy manifests
# App Store review rejects (ITMS-91064) any PrivacyInfo.xcprivacy that has an NSPrivacyTrackingDomains
# key while NSPrivacyTracking is not true, even an empty array. Some SDK resource bundles (Firebase,
# GoogleUtilities, nanopb, promises) ship exactly that. Drop the key where it is empty and tracking is off.
fix_privacy() {
	find "$1" -name "*.xcprivacy" -print0 | while IFS= read -r -d '' f; do
		if "$PB" -c "Print :NSPrivacyTrackingDomains" "$f" > /dev/null 2>&1; then
			tracking=$("$PB" -c "Print :NSPrivacyTracking" "$f" 2>/dev/null || echo false)
			count=$("$PB" -c "Print :NSPrivacyTrackingDomains" "$f" | grep -Evc '^(Array \{|\})$' || true)
			if [ "$tracking" != "true" ]; then
				if [ "$count" = "0" ]; then
					"$PB" -c "Delete :NSPrivacyTrackingDomains" "$f"
					echo "privacy: removed empty tracking domains from $f"
				else
					echo "privacy: $f lists tracking domains but NSPrivacyTracking is not true"; exit 1
				fi
			fi
		fi
	done
}
check_privacy() {
	bad=0
	while IFS= read -r -d '' f; do
		tracking=$("$PB" -c "Print :NSPrivacyTracking" "$f" 2>/dev/null || echo missing)
		domains=-1
		if "$PB" -c "Print :NSPrivacyTrackingDomains" "$f" > /dev/null 2>&1; then
			domains=$("$PB" -c "Print :NSPrivacyTrackingDomains" "$f" | grep -Evc '^(Array \{|\})$' || true)
		fi
		# Apple (ITMS-91064): domains need tracking true, and tracking true needs at least one domain
		if [ "$domains" != "-1" ] && [ "$tracking" != "true" ]; then
			echo "privacy: tracking domains without NSPrivacyTracking true: $f"; bad=1
		fi
		if [ "$tracking" = "true" ] && [ "$domains" -lt 1 ]; then
			echo "privacy: NSPrivacyTracking true without tracking domains: $f"; bad=1
		fi
		echo "privacy: ok tracking=$tracking domains=$domains $f"
	done < <(find "$1" -name "*.xcprivacy" -print0)
	[ $bad = 0 ] || exit 1
}
fix_privacy "$OUT"
check_privacy "$OUT"

# --- archive + upload (automatic signing with the account signed in to Xcode)
# The archive is made unsigned: automatic signing would want a development profile, which needs a
# registered iPhone. -exportArchive then signs it for the App Store (distribution certificate and
# App Store profile, made by Xcode with -allowProvisioningUpdates).
cat > "$OUT/ExportOptions.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>method</key><string>app-store-connect</string>
	<key>teamID</key><string>$TEAM</string>
	<key>signingStyle</key><string>automatic</string>
	<key>destination</key><string>$([ $UPLOAD = 1 ] && echo upload || echo export)</string>
	<key>uploadSymbols</key><true/>
	<key>manageAppVersionAndBuildNumber</key><false/>
</dict>
</plist>
EOF
xcodebuild -project "$PROJ" -scheme RockSkippin -configuration Release -destination 'generic/platform=iOS' \
	-archivePath "$OUT/RockSkippin.xcarchive" -allowProvisioningUpdates DEVELOPMENT_TEAM=$TEAM \
	CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY= archive | tail -5
# the built app must not carry an invalid privacy manifest either (resource bundles copied from SDKs)
check_privacy "$OUT/RockSkippin.xcarchive/Products/Applications"
xcodebuild -exportArchive -archivePath "$OUT/RockSkippin.xcarchive" -exportOptionsPlist "$OUT/ExportOptions.plist" \
	-exportPath "$OUT/export" -allowProvisioningUpdates | tail -5
if [ $UPLOAD = 1 ]; then
	echo "Uploaded. It shows in App Store Connect > TestFlight after Apple's processing (10-30 min)."
else
	ls -l "$OUT"/export/*.ipa
fi
