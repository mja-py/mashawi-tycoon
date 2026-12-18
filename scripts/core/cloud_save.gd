extends Node
## Online saves behind Google sign-in (web only). The browser side is web/static/cloud.js
## (`window.godotCloud`); this node mirrors its state, sends every save the game writes, and
## decides what to do with the save already stored online when a player signs in:
##   nothing online          -> this device's save is stored
##   nothing on this device  -> the online save is adopted
##   both, the same save     -> nothing
##   both, different saves   -> `conflict` is emitted and the player chooses (HUD)
## It never merges two saves and never overwrites either without that choice.

signal changed
## {"cloud": {day, money, saved_at}, "local": {day, money, saved_at}}: ask the player.
signal conflict(choice: Dictionary)
## The online save was adopted on this device (the title's Continue now opens it).
signal adopted

var available := false
## off | signed_out | signing_in | signed_in | error
var status := "off"
var player := ""
var remote := {}
var loaded := false
## The saved_at of the save this device last stored online (0 when none): see `_reconcile`.
var synced := 0.0
var _callback: JavaScriptObject
## The remote save (its saved_at) this session has already dealt with: adopted, kept, or asked.
var _settled := -1.0
## Two different saves and the player has not chosen yet: nothing is sent until they do.
var _undecided := false

func _ready() -> void:
	if not OS.has_feature("web"):
		return
	_callback = JavaScriptBridge.create_callback(_on_notify)
	JavaScriptBridge.get_interface("window").godotCloudNotify = _callback
	var now: Variant = JavaScriptBridge.eval("window.godotCloud ? window.godotCloud.snapshot() : ''")
	if now is String and now != "":
		_read(now)
	Game.saved.connect(_on_saved)

func signed_in() -> bool:
	return status == "signed_in"

func sign_in() -> void:
	if available:
		JavaScriptBridge.eval("window.godotCloud.prompt('%s')" % ("ar" if Loc.is_rtl() else "en"))

func sign_out() -> void:
	if available:
		JavaScriptBridge.eval("window.godotCloud.signOut()")

func _on_notify(args: Array) -> void:
	if not args.is_empty() and args[0] is String:
		_read(args[0])

func _read(text: String) -> void:
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		return
	var was_in := signed_in()
	available = bool(parsed.get("available", false))
	status = String(parsed.get("status", "off"))
	player = String(parsed.get("name", ""))
	loaded = bool(parsed.get("loaded", false))
	synced = float(parsed.get("synced", 0.0))
	remote = parsed["remote"] if parsed.get("remote") is Dictionary else {}
	if was_in and not signed_in():
		_settled = -1.0
		_undecided = false
	changed.emit()
	if signed_in() and loaded:
		_reconcile()

## Compare the online save with this device's, once per remote save.
func _reconcile() -> void:
	var local := Game.save_stamp()
	if remote.is_empty():
		if _settled != 0.0:
			_settled = 0.0
			if not local.is_empty():
				push_local()
		return
	var stamp := float(remote.get("saved_at", 0.0))
	# an absolute test: is_equal_approx scales with the value, and these are Unix times
	if absf(stamp - _settled) < 0.5:
		return
	_settled = stamp
	if local.is_empty():
		use_cloud()
	elif absf(float(local["saved_at"]) - stamp) > 0.5:
		if synced > 0.0 and absf(stamp - synced) < 0.5 and float(local["saved_at"]) > stamp:
			# The stored save is the one this device sent last, and this device has played on since (offline, or
			# a send that failed): it is simply ahead. Store it; there is nothing for the player to choose.
			push_local()
			return
		_undecided = true
		conflict.emit({"cloud": remote, "local": local})

## Take the online save onto this device (the player's choice, or nothing was here).
func use_cloud() -> bool:
	var text: Variant = JavaScriptBridge.eval("window.godotCloud.remoteText()")
	if not text is String or not Game.adopt_save(text):
		return false
	_undecided = false
	adopted.emit()
	return true

## Store this device's save online (the player's choice, or nothing was there).
func push_local() -> void:
	_undecided = false
	var text := Game.save_text()
	if text != "":
		_on_saved(text)

func _on_saved(text: String) -> void:
	if not signed_in() or not loaded or _undecided:
		return
	var stamp := Game.save_stamp()
	if stamp.is_empty():
		return
	# what this device just wrote is the save both sides now hold
	_settled = float(stamp["saved_at"])
	var cloud := JavaScriptBridge.get_interface("godotCloud")
	if cloud:
		cloud.push(text, float(stamp["saved_at"]), int(stamp["day"]), float(stamp["money"]))
