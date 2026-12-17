# Reminder notifications

Local notifications only: the phone plans and shows them, nothing leaves the device (no server,
no push service, no data collected). Approved by the user 2026-12-17.

- What and when: `scripts/reminders.gd` (rules at the top of the file, 9 themes / 35 lines).
- Sending: `scripts/notify.gd`, a facade over the Notification Scheduler plugin with a stub for
  desktop, tests and the cloud test APKs (they show nothing).
- Game side (`scripts/main.gd`, section "reminders"): plan on background / close
  (`_plan_reminders`), cancel all on launch / resume (`_reminders_opened`), the permission
  question once after the 2nd daily gift COLLECT (`_maybe_ask_reminders`), SETTINGS switch
  REMINDERS (`_toggle_reminders`; after a "no" it opens the phone's app settings).
- Save section `notify`: enabled, asked, gift_claims, launch hours, last shown line, planned ids.
- Tests: `tests/reminders_check.gd` (headless), `tests/capture_reminders.gd` (SETTINGS shots).

## Building with the real plugin (Mac, with the AdMob / billing step)
1. Plugin: godot-mobile-plugins/godot-notification-scheduler **v6.0** (MIT, Godot 4.7, one plugin
   for Android and iOS; singleton `NotificationSchedulerPlugin`). Install it into `addons/` from the
   GitHub release (or AssetLib / its GMP menu), enable it in Project Settings > Plugins, and for
   iOS also in the iOS export preset's plugin list. Same addon version for both platforms.
2. Android uses the gradle build (already needed for AdMob / billing).
3. Status bar icon: the white silhouette `ic_stat_skip` (art pack 49, source in
   `tools/android_res/source/`) is ready in `tools/android_res/drawable-{mdpi,hdpi,xhdpi,xxhdpi,xxxhdpi}/`
   (24/36/48/72/96 px, white on transparent). After installing the Android build template, copy
   those folders into `android/build/res/`. Without it Android drops every notification ("no valid
   small icon").
4. Remove the two permissions the plugin adds that the game does not need (Google Play restricts
   them; a few minutes of drift is fine for a reminder). In `android/build/AndroidManifest.xml`,
   inside `<manifest>` (with `xmlns:tools="http://schemas.android.com/tools"`):

   ```xml
   <uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM" tools:node="remove" />
   <uses-permission android:name="android.permission.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS" tools:node="remove" />
   ```

   Kept: POST_NOTIFICATIONS (Android 13+ question), RECEIVE_BOOT_COMPLETED (plans survive a
   restart), WAKE_LOCK.
5. Add the plugin to the LICENSES window (`scripts/licenses.gd`, "OTHERS": Notification Scheduler
   plugin, MIT, Godot Mobile Plugins).
6. Test on a phone: switch the phone clock is NOT a test (the game's day guard ignores it). Use a
   debug build and the stub-free path: close the game, wait for the 10:30 / evening slot, or plan a
   test notice from a debug console with `Notify.schedule(99, 60, "Test", "One minute")`.

## Store forms
- Play data safety and the App Store privacy label do not change (no data collected or shared).
- The privacy policy may say: "The game can show local reminders (daily gift, missions). They are
  planned on your device and can be turned off in SETTINGS or in your phone's settings."
