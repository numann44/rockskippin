package com.godot.game;

import android.app.Activity;
import android.os.Bundle;
import android.util.Log;

import com.google.firebase.analytics.FirebaseAnalytics;

import org.godotengine.godot.Dictionary;
import org.godotengine.godot.Godot;
import org.godotengine.godot.plugin.GodotPlugin;
import org.godotengine.godot.plugin.UsedByGodot;

import java.util.Map;

/**
 * Google Analytics for Firebase, for scripts/analytics.gd (singleton "RockSkippinAnalytics").
 *
 * Firebase starts on its own when the app starts (FirebaseInitProvider reads the project's ids from
 * tools/android_res/values/firebase.xml), which is before the ad consent form, as Google asks.
 * The consent form passes the player's choice to Analytics itself (consent mode in AdMob).
 * Wired in by tools/build_play_aab.sh (manifest entry and the firebase-analytics dependency).
 */
public class AnalyticsPlugin extends GodotPlugin {
	private static final String TAG = "RockSkippinAnalytics";

	private FirebaseAnalytics analytics;

	public AnalyticsPlugin(Godot godot) {
		super(godot);
	}

	@Override
	public String getPluginName() {
		return "RockSkippinAnalytics";
	}

	private FirebaseAnalytics analytics() {
		if (analytics == null) {
			Activity activity = getActivity();
			if (activity != null) {
				analytics = FirebaseAnalytics.getInstance(activity.getApplicationContext());
			}
		}
		return analytics;
	}

	/** One event; numbers stay numbers, anything else is sent as text. */
	@UsedByGodot
	public void logEvent(String name, Dictionary params) {
		FirebaseAnalytics fa = analytics();
		if (fa == null) {
			return;
		}
		Bundle bundle = new Bundle();
		if (params != null) {
			for (Map.Entry<String, Object> e : params.entrySet()) {
				Object v = e.getValue();
				if (v instanceof Double || v instanceof Float) {
					bundle.putDouble(e.getKey(), ((Number) v).doubleValue());
				} else if (v instanceof Number) {
					bundle.putLong(e.getKey(), ((Number) v).longValue());
				} else if (v instanceof Boolean) {
					bundle.putLong(e.getKey(), ((Boolean) v) ? 1L : 0L);
				} else if (v != null) {
					bundle.putString(e.getKey(), String.valueOf(v));
				}
			}
		}
		try {
			fa.logEvent(name, bundle);
		} catch (RuntimeException ex) {
			Log.w(TAG, "logEvent failed: " + name, ex);
		}
	}
}
