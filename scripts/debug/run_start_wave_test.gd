extends Node
## End-to-end regression for the "it says wave 1 / X but it's really wave 4"
## report: a run must START on the wave the lobby promised.
##
## The test node stays on screen for the whole check (it never changes the
## current scene, so nothing it is waiting in gets freed). For each case it
## instantiates the REAL game.tscn as a child: Game._ready() then builds the run
## exactly as the lobby's PLAY button does, and the test reads back every number
## a player sees on the first screen:
##   * GameState.run.wave / start_wave / wave_quota / wave_kills,
##   * Game.wave and Game.wave_quota (the arena's mirror),
##   * the first HUD banner ("WAVE y") and the HUD tracker once it samples,
##   * after one cleared wave: the number moves to y+1 with a fresh quota.
## The "upgrades" are the real Fast Forward skill-tree node and the real Fast
## Start rebirth node, written to the in-memory save exactly as the tree's buy
## button writes them. No Souls are spent and nothing is written to disk.
##
## Run it headless:
##   godot --headless --path . res://tests/run_start_wave_test.tscn

const CASES := [
	{"name": "no upgrades", "skill": {}, "rebirth": {}, "expected": 1},
	{"name": "Fast Forward rank 1", "skill": {"u23": 1}, "rebirth": {}, "expected": 2},
	{"name": "Fast Forward rank 2", "skill": {"u23": 2}, "rebirth": {}, "expected": 3},
	{"name": "Fast Forward x2 + Fast Start", "skill": {"u23": 2}, "rebirth": {"rb_start_wave": 1}, "expected": 4},
]

var _fail: Array = []

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	for c in CASES:
		await _case(c)
	# One upgraded start that must also clear a wave and move the number, so a
	# tracker that is merely frozen on "WAVE 2" cannot pass.
	await _case(CASES[1], true)
	if _fail.is_empty():
		print("START_WAVE_OK")
	else:
		for f in _fail:
			print("START_WAVE_FAIL ", f)
		print("START_WAVE_FAILED %d" % _fail.size())
	get_tree().quit(0 if _fail.is_empty() else 1)

func _check(cond: bool, message: String) -> void:
	if not cond:
		_fail.append(message)

func _case(c: Dictionary, advance := false) -> void:
	SaveManager.data["skill_ranks"] = c.skill.duplicate()
	SaveManager.data["rebirth_upgrades"] = c.rebirth.duplicate()
	var promised := int(GameState.next_run_briefing().get("start_wave", 1))
	var game: Node = load("res://scenes/game.tscn").instantiate()
	get_tree().root.add_child(game)
	await _frames(3)
	var hud: Control = game.hud
	var w := int(GameState.run.get("wave", -1))
	var start_wave := int(GameState.run.get("start_wave", -1))
	var quota := int(GameState.run.get("wave_quota", -1))
	var kills := int(GameState.run.get("wave_kills", -1))
	print("START_WAVE_BOOT case=%s promised=%d run.wave=%d run.start_wave=%d quota=%d kills=%d game.wave=%d arena_quota=%d banner=%s" % [
		c.name, promised, w, start_wave, quota, kills, int(game.wave), int(game.wave_quota),
		String(hud.wave_banner) if hud != null else "<no hud>"])
	_check(promised == int(c.expected), "%s: lobby promised wave %d, expected %d" % [c.name, promised, int(c.expected)])
	_check(w == promised, "%s: run started on wave %d but the lobby promised %d" % [c.name, w, promised])
	_check(start_wave == w, "%s: run.start_wave %d != run.wave %d" % [c.name, start_wave, w])
	_check(kills == 0, "%s: run started with %d kills" % [c.name, kills])
	_check(int(game.wave) == w, "%s: arena wave %d != run wave %d" % [c.name, int(game.wave), w])
	_check(int(game.wave_quota) == quota, "%s: arena quota %d != run quota %d" % [c.name, int(game.wave_quota), quota])
	if hud != null:
		_check(String(hud.wave_banner) == "WAVE %d" % w, "%s: first banner read '%s', expected 'WAVE %d'" % [c.name, hud.wave_banner, w])
		# The HUD samples at ~11 Hz; give it a beat and then read the tracker.
		await _frames(20)
		_check(int(hud.wave) == w, "%s: HUD tracker wave %d != run wave %d" % [c.name, int(hud.wave), w])
		_check(int(hud.wave_quota) == quota, "%s: HUD tracker quota %d != run quota %d" % [c.name, int(hud.wave_quota), quota])
	if advance:
		game.debug_skip_wave()
		await _frames(20)
		var w2 := int(GameState.run.get("wave", -1))
		print("START_WAVE_ADVANCE from=%d to=%d quota=%d kills=%d hud=%d" % [
			w, w2, int(GameState.run.get("wave_quota", 0)), int(GameState.run.get("wave_kills", -1)),
			int(hud.wave) if hud != null else -1])
		_check(w2 == w + 1, "%s: wave did not advance %d -> %d" % [c.name, w, w2])
		_check(int(GameState.run.get("wave_kills", -1)) == 0, "%s: next wave inherited kills" % c.name)
		if hud != null:
			_check(int(hud.wave) == w2, "%s: HUD stuck at %d after advancing to %d" % [c.name, int(hud.wave), w2])
	game.queue_free()
	await _frames(2)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
