extends RefCounted
## Rewarded ads. STUB: no ad network is wired yet (AdMob comes later, built on the Mac). Every
## "watch an ad" in the game goes through show_rewarded(), which for now grants the reward at once
## after a short pause, as if the ad had been watched to the end. Replace the body of
## show_rewarded() with the AdMob rewarded ad call when the plugin is in.
##
## Placements (AdMob rewarded units to create later): "revive" (CONTINUE? after a sink),
## "double_gold" (x2 on the game over card).

## STUB: seconds the fake ad takes before the reward
const STUB_DELAY := 0.4


## Shows a rewarded ad for `placement`, then calls done(true) when the reward is earned or
## done(false) when the ad failed or was closed early.
static func show_rewarded(tree: SceneTree, placement: String, done: Callable) -> void:
	# STUB: no real ad, the reward is always earned
	print("[ads] STUB rewarded ad: ", placement)
	tree.create_timer(STUB_DELAY, true, false, true).timeout.connect(func() -> void: done.call(true))
