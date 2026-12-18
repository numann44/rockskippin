# App Store build (Mac)

`tools/build_ios.sh` makes the App Store build: it adds the native iOS plugins, exports the Xcode
project from Godot, archives it with Xcode and uploads it to App Store Connect, then leaves the repo
as it was.

- `tools/build_ios.sh` : Google's TEST ads. For TestFlight.
- `tools/build_ios.sh --live-ads` : real ad units. For the App Store release.
- `--no-upload` : only builds the .ipa (in `build/ios/export`).

Build in a clean clone, never in the old `Desktop/rockskippin` folder. Open the project once in
Godot 4.7.2 first (so `.godot/imported` exists), with the iOS export templates installed
(Editor > Manage Export Templates).

## Accounts and ids
| What | Value |
| --- | --- |
| Apple team | `GQU8DJVA7W` |
| Bundle id | `com.rockskippin.game` (App ID registered, In-App Purchase on) |
| App Store Connect app | "Rock Skippin: Stone Skipping", Apple ID `6849085473`, SKU `rockskippin-ios` |
| AdMob iOS app id | `ca-app-pub-8171881453195652~1673511331` (units: `scripts/ads.gd`) |
| In-app purchases | `no_ads` (non-consumable), `dia_30`, `dia_70`, `dia_200`, `dia_450`, `dia_1000` (consumable) |

Xcode must be signed in to the developer account (Xcode > Settings > Accounts). Signing is
automatic: Xcode makes the distribution certificate and the App Store profile itself
(`-allowProvisioningUpdates`).

## Downloads (folder `downloads` next to the clone)
| File | From |
| --- | --- |
| `admob/ios-template.zip` | poingstudios/godot-admob-plugin v5.1.0, `ios-template-v4.7.2.zip` |
| `iap/ios-in-app-purchase.zip` | hrk4649/godot_ios_plugin_iap, a build with `setAutoFinish` (0.4.0+ / AssetLib "Godot iOS plugin for In-App purchase"). If the release zip is older, build it from source with its `generate_static_library.sh` + `archive_plugin.sh` |

The purchase plugin's releases do not fit Godot 4.7.2 with `setAutoFinish`: 0.4.0 (Godot 4.7) has
no `setAutoFinish`, 0.5.0 is built for Godot 4.8. Build it from source at commit `d469dc0` (4.7 with
`setAutoFinish`): in `godot_ios_plugin_iap`, `script/build.sh -i -G 4.7.2` then
`script/build.sh -i -Ht 900` (needs `scons`, e.g. in a Python venv), then
`./generate_static_library.sh`, and zip `ios/plugins/ios-in-app-purchase/` holding the two
`bin/*.xcframework`, `ios-in-app-purchase.gdip` and `LICENSE`.

Godot's iOS export template (`ios.zip`) goes in the export templates folder for 4.7.2.stable. To
keep the user's editor settings untouched, run the script with `GODOT=` pointing at a wrapper
that starts Godot with its own `HOME`, as the Android build does.
| `notify/notify-ios.zip` | godot-mobile-plugins/godot-notification-scheduler v6.0, iOS zip |
| `firebase/godotx_firebase.zip` | godot-x/firebase release 3.1.0 or newer (top folder `godotx_firebase/` with `addons/`, `ios/`, `android/`) |

Firebase needs the Firebase branch merged first (`scripts/analytics.gd`,
`firebase/GoogleService-Info.plist`); `docs/ios-firebase.md` has the background. The script does
the Firebase wiring itself, so no editor clicks are needed (they would be undone anyway: the
script restores `project.godot` and `export_presets.cfg` at the end).

## What the script does
1. Unzips the plugins: AdMob iOS libraries into `addons/admob/ios/bin`, the purchase plugin into
   `ios/plugins/ios-in-app-purchase/`, the notification plugin into `addons/` (+ `ios/`),
   Firebase's addon into `addons/godotx_firebase` and only its `firebase_core` and
   `firebase_analytics` iOS plugins into `ios/plugins/` (no Crashlytics, no Messaging).
2. Adds to `project.godot` (temporarily): the AdMob iOS app id and the enabled editor plugins
   (notifications, AdMob, Firebase).
3. In the iOS preset switches on `plugins/IOSInAppPurchase`, the two Firebase plugins (names read
   from their `.gdip` files), `firebase/ios_config_file`, Core + Analytics on and
   `firebase/privacy_safe_defaults=false`; and `live_ads` with `--live-ads`.
4. Exports the Xcode project to `build/ios` (the preset has "export project only").
5. Adds Google's SKAdNetwork id to Info.plist if the AdMob plugin did not, and checks that
   `GADApplicationIdentifier` and the tracking question text are there.
6. `xcodebuild archive`, then `-exportArchive` with upload to App Store Connect.

If the link step reports duplicate symbols from GoogleUtilities, nanopb, PromisesObjC or
FBLPromises (AdMob and Firebase both ship them), remove the duplicate framework from the Firebase
`.gdip` file's linked list in `ios/plugins/firebase_core/` and run the script again.

## Every release
Raise `version/code` and `version/name` in BOTH presets (Android and iOS: `application/version`
and `application/short_version`) and `config/version` in `project.godot`. The iOS
`application/short_version` is the App Store version (1.0 for the first release) and must match the
version prepared in App Store Connect; `application/version` is the build number. `scripts/test_grant.gd`
must have `GOLD := 0` (the script checks it). App Store build numbers must go up with each upload.

## What the iOS preset already has
- iPhone only, portrait, iOS 15+, full screen, status bar hidden.
- App icon `art/ui/app_icon/icon_ios_1024.png` (no alpha, Apple's rule). Launch screen: the boot
  picture on its sky colour.
- `NSUserTrackingUsageDescription` (the text of Apple's tracking question). The question itself is
  shown by Google's consent SDK (UMP) once the "IDFA explainer" message is published in AdMob
  (Privacy & messaging); nothing else in code.
- ITMS-91064 (builds 48 and 49 rejected at "Submit for Review", not at upload): Apple rejects a
  manifest where `NSPrivacyTracking` is true but no `NSPrivacyTrackingDomains` are listed, and one
  that lists domains while `NSPrivacyTracking` is false. The app's root manifest had tracking true
  and no domains. It now says tracking false (`privacy/tracking_enabled=false`): the app itself
  contacts no tracking domain; the AdMob SDK does, under ATT, and Google's own manifest declares no
  tracking domains. Listing Google's ad domains would make iOS block them whenever the player
  declines ATT, which would stop ads for those players. Tracking is still declared in App Store
  Connect "App Privacy" and in the collected data types below. `build_ios.sh` checks both rules on
  every manifest in the project and in the archived app, and removes empty SDK domain arrays.
- Privacy manifest (`PrivacyInfo.xcprivacy`, made by Godot): NSPrivacyTracking false (see above); device id + advertising
  data (third-party advertising, tracking), product interaction (analytics + advertising),
  coarse location (advertising), crash / performance / other diagnostics and purchase history (analytics); none linked
  to the player. Keep the App Store Connect "App Privacy" answers the same.
- Export compliance: Godot writes `ITSAppUsesNonExemptEncryption = false` (only HTTPS is used).

## Test on a phone (TestFlight)
- Purchases: an App Store sandbox tester (App Store Connect > Users and Access > Sandbox) signs in
  on the iPhone under Settings > Developer / App Store > Sandbox Account. Buy each pack once, then
  delete and reinstall the game and press RESTORE PURCHASES: NO ADS must come back, diamonds must
  not be given twice.
- Ads: TestFlight builds without `--live-ads` show Google's test ads. Check the EU consent form with
  a VPN or the UMP debug geography, and the tracking question on first launch.
- Notifications: allow them after the 2nd daily gift, background the game, check the reminder.
- Analytics: see `docs/ios-firebase.md` (DebugView with `-FIRDebugEnabled`).

## Before "Submit for Review" (App Store Connect)
- Each in-app purchase needs a review screenshot (the SHOP screen) and must be added to the same
  version submission (the first in-app purchases go with the first app version).
- Screenshots: iPhone 6.9" (1320 x 2868 or 1290 x 2796), 1 to 10.
- App Privacy answers, age rating questionnaire, category Games > Arcade / Casual, support URL,
  privacy URL `https://numann44.github.io/privacy.html`, copyright line.
- Review notes: the game needs no login; purchases can be tested in the shop (diamond icon on the
  menu).
