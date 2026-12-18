# Firebase Analytics on iOS (Mac)

`scripts/analytics.gd` uses the Godotx Firebase plugin on iOS (godot-x/firebase, release 3.1.0 or
newer, Godot 4.7). Only its iOS part and its editor plugin are used: Android has its own small plugin
(`tools/android_src/AnalyticsPlugin.java`, see `docs/release-build.md`), so Firebase stays OFF in the
Android preset.

Firebase project `rock-skippin`, iOS app `com.rockskippin.game`
(app id `1:1035555471240:ios:5571003707b2325ff0843d`), linked to the AdMob iOS app.
Config file: `res://firebase/GoogleService-Info.plist` (from the Firebase console, not a secret).

## Steps
`tools/build_ios.sh` (iOS PR) does these at build time. For reference, the keys: editor plugin
`res://addons/godotx_firebase/plugin.cfg`; iOS preset `firebase/ios_config_file`,
`firebase/privacy_safe_defaults=false`, and `plugins/<name>=true` for the `name=` of
`ios/plugins/firebase_core/firebase_core.gdip` and `ios/plugins/firebase_analytics/firebase_analytics.gdip`.

1. Download the release zip of godot-x/firebase into `../downloads/firebase/` and unzip it in a temp
   folder. Copy its `addons/` folder (the editor plugin) and its `ios/` folder (the `.gdip` files and
   `.xcframework`s: FirebaseCore, FirebaseAnalytics and their libraries) into the clone. Do not copy
   its `android/` folder.
2. Project Settings > Plugins: enable "Godotx Firebase" (or add it to `[editor_plugins]` at build
   time, like the AdMob plugin).
3. iOS export preset, Firebase section:
   - iOS Config File: `res://firebase/GoogleService-Info.plist`
   - Core: ON, Analytics: ON, Crashlytics: OFF, Messaging: OFF
   - Privacy-safe defaults: OFF (otherwise collection starts disabled and consent denied for every
     player; Google's consent form already passes an EEA player's choice to Analytics, and
     `analytics.gd` switches collection on at start).
4. Android export preset: leave every Firebase option OFF.
5. Export, open in Xcode, build. Linker errors about duplicate Google libraries (GoogleUtilities,
   nanopb, PromisesObjC) mean the AdMob and Firebase frameworks both ship one copy: keep one.

## Check on a phone
In Xcode: Product > Scheme > Edit Scheme > Run > Arguments, add `-FIRDebugEnabled`, run on a device,
play one run: the events (run_start, run_end, ...) appear in Firebase > Analytics > DebugView within a
minute. Remove the argument afterwards.

## App Store privacy label (App Privacy)
Check against Firebase's own data disclosure page when filling it in. In addition to what AdMob
already needs, Firebase Analytics adds the purpose "Analytics" to:
- Usage Data > Product Interaction (linked to the user: No, used for tracking: No)
- Identifiers > Device ID (the app instance ID; tracking only as for AdMob)
- Diagnostics > Other Diagnostic Data (no crash reporting is used)
Coarse location is not collected by Analytics on iOS (country comes from the IP address, which is not stored).
The privacy manifest of the Firebase frameworks is bundled with them.
