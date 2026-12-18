# Google Play release build (Mac)

`tools/build_play_aab.sh` makes the signed bundle: it adds the AdMob, Play Billing and
notification plugins, exports with gradle, signs, and leaves the repo as it was.

- `tools/build_play_aab.sh` : Google's TEST ads. For internal and closed testing.
- `tools/build_play_aab.sh --live-ads` : real ad units. For the public release only.

Build in a clean clone, never in the old `Desktop/rockskippin` folder. Open or import the project
once first; after a change of the WebP settings delete `.godot/imported` before that.

## Downloads (folder `downloads` next to the clone)
| File | From |
| --- | --- |
| `admob/android-template.zip` | poingstudios/godot-admob-plugin v5.1.0, `android-template-v4.7.2.zip` |
| `billing/billing.zip` | godot-sdk-integrations/godot-google-play-billing 3.3.0 |
| `notify/notify.zip` | godot-mobile-plugins/godot-notification-scheduler v6.0, Android zip |
| `godot/android_source.zip` | `templates/android_source.zip` in the Godot 4.7.2 export templates |
| `jdk/jdk-17*` | Temurin JDK 17, unpacked |

Android SDK: `~/Library/Android/sdk`.

## Upload key
Outside the repo: `~/RockSkippin-keys/rockskippin-upload.keystore`, alias `rockskippin-upload`. The
password is in the macOS Keychain (service `rockskippin-upload-key`). Back up both. Play App Signing
is on, so Google can reset a lost upload key, but that takes days.

## Every release
Raise `version/code` and `version/name` in `export_presets.cfg` and `config/version` in
`project.godot`. `scripts/test_grant.gd` must have `GOLD := 0` (the script checks it).

## The opening
Android 12+ always shows its own first screen: one colour and an icon, never a picture. It is kept to
the game's icon on the sky colour of `art/ui/boot_splash.png` (`tools/android_res/values/opening.xml`),
and leaves as soon as the app can draw.
`tools/android_src/OpeningCover.java` then shows the boot picture as a native view until the game loop
runs and fades into the menu, so there is no black gap while the engine loads. The picture is made from
`boot_splash.png` at build time. If its sky colour changes, change `opening_sky` too.
`OUT_DIR=<folder> tools/build_play_aab.sh` builds a test copy without replacing `build/`.
