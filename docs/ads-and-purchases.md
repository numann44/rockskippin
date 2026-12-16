# Ads and purchases

- `scripts/ads.gd` - every ad (rewarded: revive, double_gold, shop_diamond; interstitial: game_over).
  Backend `scripts/ads_admob.gd` (Poing Studios AdMob plugin 5.1.0, vendored in `addons/admob`) when the
  native plugin is in the build, otherwise a stub. Google's consent form (UMP) runs before the SDK starts.
  Test ad units unless the export is a release with the custom feature `live_ads`.
- `scripts/ad_rules.gd` - when the game over interstitial may show (1 per 3 game overs, not on install day
  or in the first 15 runs, not on NEW BEST, not within 3 min of any full-screen ad, max 10/day, never with NO ADS).
- `scripts/store.gd` - purchases. Backend `scripts/store_play.gd` talks to the GodotGooglePlayBilling plugin
  singleton directly; stub otherwise. Every purchase is delivered once per token in `main._store_grant`
  (saved first), then consumed / acknowledged. NO ADS is restored from the owned-purchases query on launch.
- SETTINGS: PRIVACY opens `PRIVACY_URL` (main.gd; page source `legal/privacy-policy.html`), AD CHOICES
  appears where the consent SDK requires it and reopens the consent form.
- Tests: `tests/ads_store_check.gd`; screenshots `tests/capture_privacy_ads.gd`
  (`--privacy-options --ads-offline --store-offline` simulate EEA and offline).

## Building with the real plugins (Mac, not possible in the cloud container)
1. Godot 4.7.2 editor: Project Settings > Plugins: enable AdMob (downloads its Android/iOS libraries into
   `addons/admob/android|ios/bin`). Project Settings > AdMob > General > Android: enabled, app id
   `ca-app-pub-8171881453195652~9611711100` (iOS: `~1673511331`).
2. GodotGooglePlayBilling 3.3.0 release into `addons/GodotGooglePlayBilling/`, enable it.
3. Project > Install Android Build Template; Android SDK + JDK 17; export option `gradle_build/use_gradle_build`.
4. Store export preset: custom feature `live_ads`, AAB, release (upload) keystore kept outside the repo.
