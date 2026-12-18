package com.godot.game;

import android.app.Activity;
import android.os.Handler;
import android.os.Looper;
import android.view.View;
import android.view.ViewGroup;
import android.widget.ImageView;

import androidx.core.splashscreen.SplashScreen;

/**
 * The game's opening picture, shown from the first frame the app may draw until the game itself
 * runs. Without it the player sees a black gap after Android's icon screen while the engine loads. Framed like Godot's boot splash (cover), which appears unseen under it.
 * Wired into GodotApp by tools/build_play_aab.sh.
 */
final class OpeningCover {
	/** After the game loop starts: time for the first real frame to reach the screen */
	private static final long FIRST_FRAME_MS = 250;
	private static final long FADE_MS = 300;
	/** Android's icon screen into the picture */
	private static final long SPLASH_FADE_MS = 100;
	/** Never stay longer than this, whatever happens */
	private static final long LIMIT_MS = 15000;

	private static boolean gameStarted = false;

	private final Handler handler = new Handler(Looper.getMainLooper());
	private ImageView cover;

	void show(Activity activity, SplashScreen splash) {
		// Android's icon screen goes as soon as the app can draw, with a short dissolve into the picture
		splash.setOnExitAnimationListener(provider ->
				provider.getView().animate().alpha(0f).setDuration(SPLASH_FADE_MS).withEndAction(provider::remove).start());
		if (gameStarted) {
			return;
		}
		cover = new ImageView(activity);
		cover.setImageResource(R.drawable.opening);
		cover.setScaleType(ImageView.ScaleType.CENTER_CROP);
		cover.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_NO);
		activity.addContentView(cover, new ViewGroup.LayoutParams(
				ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT));
		handler.postDelayed(this::hide, LIMIT_MS);
	}

	/** The game loop has started (called on the render thread) */
	void onGameStarted() {
		gameStarted = true;
		handler.postDelayed(this::hide, FIRST_FRAME_MS);
	}

	private void hide() {
		final ImageView v = cover;
		if (v == null) {
			return;
		}
		cover = null;
		handler.removeCallbacksAndMessages(null);
		v.animate().alpha(0f).setDuration(FADE_MS).withEndAction(() -> {
			if (v.getParent() instanceof ViewGroup) {
				((ViewGroup) v.getParent()).removeView(v);
			}
			v.setImageDrawable(null);
		}).start();
	}
}
