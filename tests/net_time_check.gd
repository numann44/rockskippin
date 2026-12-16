extends SceneTree
## The internet time request itself (scripts/net_time.gd): a refused address ends the wait quickly
## and reports no time; a reachable one returns a believable time. Needs network for the second.
## Run headless:
##   godot --headless --path . --script res://tests/net_time_check.gd
## Behind an HTTPS proxy (cloud sandbox), pass it and its CA:
##   ... -- --proxy=127.0.0.1:PORT --ca=/path/ca.crt --url=https://some-allowed-host/

const NetTime := preload("res://scripts/net_time.gd")

var fails := 0


func _ok(c: bool, what: String) -> void:
	print(("PASS  " if c else "FAIL  ") + what)
	if not c:
		fails += 1


func _make(url: String) -> Node:
	var n := NetTime.new()
	n.url = url
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--proxy="):
			var hp := a.get_slice("=", 1)
			n.test_proxy_host = hp.get_slice(":", 0)
			n.test_proxy_port = int(hp.get_slice(":", 1))
		elif a.begins_with("--ca="):
			var c := X509Certificate.new()
			if c.load(a.get_slice("=", 1)) == OK:
				n.test_tls = TLSOptions.client(c)
	root.add_child(n)
	return n


func _ask(n: Node) -> Array:
	var t0 := Time.get_ticks_msec()
	var got := []
	n.done.connect(func(ok: bool) -> void: got.append(ok), CONNECT_ONE_SHOT)
	n.check()
	while got.is_empty() and Time.get_ticks_msec() - t0 < 15000:
		await process_frame
	return [got[0] if not got.is_empty() else false, (Time.get_ticks_msec() - t0) / 1000.0]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var good_url := "https://registry.npmjs.org/"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--url="):
			good_url = a.get_slice("=", 1)
	var bad := _make("https://127.0.0.1:9/")
	var r: Array = await _ask(bad)
	_ok(not r[0] and r[1] <= NetTime.TIMEOUT + 1.5, "unreachable address: no time, wait ended after %.1f s" % r[1])
	_ok(bad.now_estimate(-1.0, Time.get_ticks_msec() / 1000.0) < 0.0, "unreachable address: nothing to use")
	var good := _make(good_url)
	r = await _ask(good)
	var est: float = good.now_estimate(-1.0, Time.get_ticks_msec() / 1000.0)
	var diff := absf(est - Time.get_unix_time_from_system())
	_ok(r[0] and diff < 30.0, "reachable address: real time read in %.1f s (%.0f s from this machine's clock)" % [r[1], diff])
	print("RESULT: %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)
