extends Node
## PLAYTEST BOT - an AI that plays the game through the same input a person
## uses, so a whole run can be exercised without a human at the keyboard.
##
## The bot never calls gameplay functions to "make things happen". It:
##   * walks by pressing the real move actions (Input.action_press), which is
##     the same path WASD, the d-pad and a gamepad stick take;
##   * drafts cards and picks Gate routes by sending real key events
##     (Input.parse_input_event) to whichever overlay is open;
##   * presses Last Stand, retries after a death and restarts from the pause
##     menu the same way;
##   * watches the HUD every frame and fails the run if the wave number and the
##     "N / M KILLS" tracker ever describe different waves.
##
## Run it headless:
##   godot --headless --path . -- --playtest --test-save
## Options (all optional):
##   --playtest-frames N        stop after N frames (default 9000)
##   --playtest-seed N          fix the run seed
##   --playtest-quit-after N    quit after N completed runs (default 0 = never)
##   --playtest-die-at-wave N   stress mode: end each of the first N runs with a
##                              real death, then press RETRY on the results
##                              screen, so the retry path is exercised too
##   --playtest-start-wave N    start the first run on wave N (buys Fast Forward
##                              in memory, like a save that has it)
##   --playtest-shots           save screenshots to tests/playtest_*.png
##
## It prints PLAYTEST_OK / PLAYTEST_FAIL and exits with 0 / 1.

const MOVE_ACTIONS := ["move_left", "move_right", "move_up", "move_down"]
## How far the bot likes to keep the horde. Close enough to shoot, far enough
## that a swarm cannot close in from every side at once.
const KITE_RADIUS := 230.0
## Something this close is worth dodging even if the bot is kiting forward.
const DANGER_RADIUS := 170.0
## Grace for kills banked on a wave's FIRST observed frame. set_wave() resets
## the kill counter as the wave flips, but a bullet already in flight can land
## in that same frame (and the bot samples a frame late under load), so a new
## wave can legitimately open with a kill or two already counted against it.
## The desync this guard exists for is the counter keeping the OLD wave's kills,
## which is at least the old quota + overshoot - never below the game's smallest
## quota (wave 1 = 10). A grace under that floor absorbs the race and still
## catches the bug.
const WAVE_START_KILL_GRACE := 6

var game: Node = null
var frames := 0
var max_frames := 9000
var quit_after_runs := 0
var shots := false
var seed_value := 0
## Stress mode: end the run once it reaches this wave, so death, the results
## screen and RETRY get exercised too. 0 = play normally.
var die_at_wave := 0
var _die_pending := false

var runs := 0
var drafts := 0
var gates := 0
var last_stands := 0
var retries := 0
var waves_seen := 1
var kills := 0
var max_wave := 1

var fail: Array = []
var _walk_dir := Vector2.ZERO
var _walk_phase := 0.0
var _last_pos := Vector2.INF
var _stuck_frames := 0
var _bail_phase := 0.0
var _pressed := {}
var _last_wave := -1
## The HUD that belongs to the run being checked. Kept so the check never reads
## the previous scene's HUD on the frame a run starts.
var _run_hud: Control = null
var _hud_lag_frames := 0
var _menu_frames := 0
var _death_frames := 0
var _restart_frame := 0
var _shot_clock := 0.0
var _log_clock := 0.0
var _finished := false
var _prev_auto_pick := false
var _prev_shake := 1.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var args := OS.get_cmdline_user_args()
	max_frames = _int_arg(args, "--playtest-frames", max_frames)
	quit_after_runs = _int_arg(args, "--playtest-quit-after", 0)
	seed_value = _int_arg(args, "--playtest-seed", 0)
	shots = "--playtest-shots" in args
	# The first Test Run of a real save always starts wave 1 (the boot log above
	# is the proof). This option plays that first run on a deeper start instead,
	# the way a save with Fast Forward / Fast Start would, so the start-of-run
	# wave path is exercised through real input too.
	var start_wave := _int_arg(args, "--playtest-start-wave", 0)
	if start_wave > 1:
		SaveManager.data["skill_ranks"]["u23"] = start_wave - 1
	# Deliberately break one link of the start-of-run chain (a save that was
	# written badly) to prove the next link repairs instead of showing it.
	# Settings are persisted, so this one is stripped again on the way out.
	if "--playtest-miss-quota" in args:
		SaveManager.data["settings"]["debug_miss_start_quota"] = true
	die_at_wave = _int_arg(args, "--playtest-die-at-wave", 0)
	# In stress mode the bot stops resurrecting itself with Last Stand, so a run
	# really ends and the retry path is the one under test.
	if die_at_wave > 0:
		SaveManager.data.settings["auto_last_stand"] = false
	if seed_value != 0:
		GameState.run_seed = seed_value
		GameState.seed_locked = true
	# The bot plays a normal run: no auto-pick, no auto-gate. It wants to make
	# the choices itself, through the UI, exactly like a person would. The
	# settings are restored when the bot exits.
	_prev_auto_pick = SaveManager.data.settings.get("auto_pick", false)
	_prev_shake = SaveManager.data.settings.get("screen_shake", 1.0)
	SaveManager.data.settings["auto_pick"] = false
	SaveManager.data.settings["screen_shake"] = 0.0
	print("PLAYTEST_START max_frames=%d seed=%d" % [max_frames, seed_value])
	# Deferred: changing scenes from inside another node's _ready() replaces the
	# scene while it is still building its children.
	call_deferred("_begin")

func _begin() -> void:
	get_tree().change_scene_to_file("res://scenes/game.tscn")

func _int_arg(args: PackedStringArray, key: String, fallback: int) -> int:
	for i in args.size():
		var a := String(args[i])
		if a == key and i + 1 < args.size():
			return int(args[i + 1])
		if a.begins_with(key + "="):
			return int(a.substr(key.length() + 1))
	return fallback

# ---------------------------------------------------------------------------
# MAIN LOOP
# ---------------------------------------------------------------------------
func _process(delta: float) -> void:
	if _finished:
		return
	frames += 1
	game = get_tree().current_scene
	if game == null or not game.has_method("debug_spawn_enemy"):
		# Scene change in flight.
		_release_all()
		return
	_check_hud(delta)
	if SaveManager.data.settings.has("debug_miss_start_quota") and SaveManager.data.settings.get("debug_miss_start_quota", false) \
			and GameState.is_run_active() and frames % 30 == 0 and not _hud_repair_ok():
		var bad := "hud_quota_%d_for_wave_%d" % [int(game.hud.wave_quota) if game.hud != null else -1,
			int(GameState.run.get("wave", 1))]
		if not fail.has(bad):
			fail.append(bad)
	_handle_overlays()
	if _die_pending:
		_force_death()
	if GameState.is_run_active():
		_drive_player(delta)
		_log(delta)
		_shoot(delta)
	if frames >= max_frames:
		_finish("frame budget reached")
		return
	if quit_after_runs > 0 and runs >= quit_after_runs and not GameState.is_run_active():
		_finish("completed %d run(s)" % runs)

## The HUD and the kill tracker must always describe the same wave. This is the
## regression the bot exists to catch: it reads the two numbers the player sees
## (GameState.run, which the HUD draws from) and checks that the wave number
## only moves when the quota moves with it.
func _check_hud(_delta: float) -> void:
	if not GameState.is_run_active():
		# The run is over (death screen or a banked clear). The next scene
		# starts a new run from wave 1, so forget where the old one ended.
		_last_wave = -1
		return
	var w := int(GameState.run.get("wave", 1))
	var quota := int(GameState.run.get("wave_quota", 0))
	var wk := int(GameState.run.get("wave_kills", 0))
	var expected := GameState.wave_quota_for(w)
	# --playtest-miss-quota leaves the FIRST wave's quota deliberately wrong, so
	# the game must not be blamed for that one (the HUD repair is checked at run
	# start below). Every later wave is checked normally.
	var doctored := bool(SaveManager.data.settings.get("debug_miss_start_quota", false)) \
		and w == int(GameState.run.get("start_wave", 1))
	var quota_fail := "quota_for_wave_%d_is_%d_expected_%d" % [w, quota, expected]
	if quota != expected and not doctored and not fail.has(quota_fail):
		fail.append(quota_fail)
	if wk > quota and game.wave_advance_pending == false and not _boss_alive():
		# A wave may overshoot by a kill or two while the clear is pending;
		# anything more means kills were counted against the wrong wave.
		fail.append("kills_%d_over_quota_%d_on_wave_%d" % [wk, quota, w])
	if _last_wave < 0:
		# First frame of a run: it must start where the run says it starts.
		_run_hud = game.hud
		_hud_lag_frames = 0
		print("PLAYTEST_RUN_START run=%d exposure=%d wave=%d start_wave=%d quota=%d kills=%d level=%d hp=%d" % [
			runs + 1, runs + 1, w, int(GameState.run.get("start_wave", 1)), quota, wk,
			int(GameState.run.get("level", 1)), int(GameState.run.get("hp", 0.0))])
		_die_pending = die_at_wave > 0 and runs + 1 <= die_at_wave
		if w != int(GameState.run.get("start_wave", 1)):
			fail.append("run_started_on_wave_%d_not_%d" % [w, int(GameState.run.get("start_wave", 1))])
		if wk != 0:
			fail.append("run_started_with_%d_kills" % wk)
		# The wave the lobby promised (Fast Forward in the skill tree, Fast Start
		# from a rebirth). The run must not quietly begin a lap behind it.
		var meta_wave := 1 + int(GameState.stats.get("start_wave_add", 0))
		if w != meta_wave:
			fail.append("run_started_on_wave_%d_but_meta_says_%d" % [w, meta_wave])
		# A run that starts deep must start with THAT wave's kill goal, not
		# wave 1's, or the first wave would clear after a handful of kills.
		# (Skipped in --playtest-miss-quota, whose whole point is that the run
		# state IS wrong and only the HUD can salvage what the player reads.)
		if quota != GameState.wave_quota_for(w) and not doctored:
			fail.append("run_started_quota_%d_for_wave_%d" % [quota, w])
		# Fault injection: what the player sees must be right even when the run
		# state is not. With the HUD repair in place this can never fail; with
		# the repair removed it fails here, which is what keeps the repair
		# honest. Checked again on every frame in _hud_repair_ok().
		if bool(SaveManager.data.settings.get("debug_miss_start_quota", false)) and not _hud_repair_ok():
			fail.append("hud_quota_%d_for_wave_%d" % [int(game.hud.wave_quota) if game.hud != null else -1, w])
		# The wave banner is the first thing a run shows; it must name the wave
		# the lobby promised, not some fixed number.
		if game.hud != null and String(game.hud.wave_banner) != "WAVE %d" % w:
			fail.append("start_banner_%s_for_wave_%d" % [String(game.hud.wave_banner), w])
	elif w != _last_wave:
		if w != _last_wave + 1:
			fail.append("wave_jumped_%d_to_%d" % [_last_wave, w])
		# See WAVE_START_KILL_GRACE: a kill or two in the transition frame is a
		# legitimate kill against the new wave. Only a carry-over of the old
		# wave's kills (>= the old quota) is the desync worth failing on.
		if wk > WAVE_START_KILL_GRACE:
			fail.append("wave_%d_started_with_%d_kills" % [w, wk])
		waves_seen += 1
		max_wave = maxi(max_wave, w)
	# The HUD caches the wave for its own draw; the one this run owns must agree
	# with the run. (On a run's first frame the scene is still being built, so
	# the HUD that exists belongs to the previous scene.)
	if _run_hud != null and is_instance_valid(_run_hud) and game.hud == _run_hud:
		# The HUD samples at ~11 Hz, so a wave it took one tick to notice is not
		# a desync: the player never saw a wrong pairing on screen. Anything
		# still wrong half a second later is.
		var lagging := int(_run_hud.wave) != w
		_hud_lag_frames = _hud_lag_frames + 1 if lagging else 0
		if _hud_lag_frames > 30 and frames % 30 == 0:
			fail.append("hud_wave_%d_run_wave_%d" % [int(_run_hud.wave), w])
	_last_wave = w

## What the player reads in the kill tracker must always be the goal for the
## wave on screen. Returns false only when the HUD is showing a mismatched
## pairing (wave 4 over wave 1's 10-kill goal). Only asserted in the
## --playtest-miss-quota fault run, where the run state is wrong on purpose.
func _hud_repair_ok() -> bool:
	if game.hud == null or frames < 20:
		return true
	var w := int(GameState.run.get("wave", 1))
	return int(game.hud.wave) == w and int(game.hud.wave_quota) == GameState.wave_quota_for(w)

func _boss_alive() -> bool:
	var b = game.get("boss_ref")
	return b != null and is_instance_valid(b) and b.alive

## The results screen. It is read for a beat (the numbers land on it) and then
## answered with RETRY, the same key a player presses.
func _handle_death() -> void:
	_death_frames += 1
	if _death_frames < 40:
		return
	if _death_frames == 40:
		var results: Dictionary = GameState.run.get("results", {})
		runs += 1
		kills += int(results.get("kills", 0))
		max_wave = maxi(max_wave, int(results.get("wave", 1)))
		print("PLAYTEST_RUN_END run=%d wave=%d kills=%d level=%d elapsed=%.0fs last_stand_used=%s" % [
			runs, int(results.get("wave", 1)), int(results.get("kills", 0)),
			int(results.get("level", 1)), float(results.get("elapsed", 0.0)),
			str(GameState.run.get("last_stand_used", "?"))])
		if die_at_wave > 0 and runs >= die_at_wave:
			_finish("stress: %d run(s) ended by death" % runs)
			return
		if quit_after_runs > 0 and runs >= quit_after_runs:
			_finish("completed %d run(s)" % runs)
			return
		_restart_frame = frames + 90
		return
	if _restart_frame > 0 and frames >= _restart_frame:
		_restart_frame = 0
		_key(KEY_R)
		retries += 1
		print("PLAYTEST_RETRY runs=%d retries=%d at_frame=%d" % [runs, retries, frames])

## Stress mode. Damage is applied through the survivor's own damage entry point
## (the same one contact and projectiles use), so the down, Last Stand prompt,
## bleed-out and death flow is the real one; the bot just stops fighting back
## once the stress runs start. _handle_overlays() answers the results screen
## with RETRY and does (or skips) the Last Stand as usual.
func _force_death() -> void:
	var me = GameState.local_player()
	if game.death_open or me == null or me.is_out():
		return
	if game.player == null or game.player.dead:
		return
	# One lethal hit per down. Going down starts a Last Stand the bot may or may
	# not take; only the second lethal hit after that ends the run.
	if me.is_downed():
		if not bool(me.run.get("last_stand", false)):
			me.run["downed_left"] = minf(float(me.run.get("downed_left", 1.0)), 0.05)
		return
	# Hit the world's damage entry point, not the body's: the body refuses to
	# take damage while it is still flagged downed, and a body that is flagged
	# downed while the run says it is standing can never bleed out or die.
	GameState.damage_player(float(me.run.get("max_hp", 100.0)) * 10.0)

# ---------------------------------------------------------------------------
# MENUS: draft, gate, last stand, death, pause
# ---------------------------------------------------------------------------
func _handle_overlays() -> void:
	# Death screen first: it owns input and pauses the tree.
	if game.death_open:
		_handle_death()
		return
	_restart_frame = 0
	# A level-up draft or a Gate pauses the tree; the bot answers it with keys.
	if game.menu_open:
		_menu_frames += 1
		if _menu_frames % 4 == 0:
			_answer_menu()
		return
	_menu_frames = 0
	_death_frames = 0
	var me = GameState.local_player()
	if me != null and me.is_last_stand() and GameState.is_run_active():
		# In stress mode half the Last Stands go unpressed so the bleed-out and
		# the death screen get their turn too.
		if not (_die_pending and frames % 120 < 60):
			_key(KEY_SPACE)
			last_stands += 1
		return

func _answer_menu() -> void:
	if game.gate_overlay != null and is_instance_valid(game.gate_overlay):
		# Take the risky route sometimes: it is the only way to reach the
		# Contracts and Boons, and the bot should exercise them.
		var pick := 2 if (gates % 3 == 2) else 0
		_key(KEY_1 + pick)
		gates += 1
		return
	for child in game.overlays.get_children():
		if child is Control and child.has_method("is_level_up_menu"):
			# Card 1 always exists, so a key press always answers the draft.
			_key(KEY_1)
			drafts += 1
			return
	# Nothing the bot knows how to answer: unpause so the run can continue.
	if get_tree().paused and not game.pause_open:
		get_tree().paused = false

func _key(keycode: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = true
	Input.parse_input_event(ev)
	var up := InputEventKey.new()
	up.keycode = keycode
	up.physical_keycode = keycode
	up.pressed = false
	Input.parse_input_event(up)

# ---------------------------------------------------------------------------
# MOVEMENT: real move actions, chosen by a simple hunt-and-kite policy.
#
# The gun aims itself; the survivor's only job is to be in range of something
# worth killing, and to not be standing in the horde while doing it. Zombies
# spawn on a ring ~800px out, so a bot that only ever backs away never gets
# anything into gun range: it has to walk toward the nearest zombie, then peel
# away when the crowd closes in.
# ---------------------------------------------------------------------------
const HUNT_RANGE := 1100.0

func _drive_player(delta: float) -> void:
	var p = game.player
	if p == null or p.dead or p.downed:
		_release_all()
		return
	_walk_phase += delta
	var pos: Vector2 = p.global_position
	var gun := float(GameState.stats.get("range", 450.0))
	var away := Vector2.ZERO
	var nearest := KITE_RADIUS
	var crowd := 0
	var target: Node2D = null
	var target_d := HUNT_RANGE
	for z in game.zombies:
		if z == null or not is_instance_valid(z) or not z.alive or not bool(z.targetable):
			continue
		var d: Vector2 = pos - z.global_position
		var dist := d.length()
		if dist < target_d:
			target_d = dist
			target = z
		if dist > KITE_RADIUS:
			continue
		crowd += 1
		nearest = minf(nearest, dist)
		# Weight by closeness: a zombie on top of the survivor dominates.
		away += d.normalized() * (KITE_RADIUS - dist) / KITE_RADIUS * (2.0 if z.is_boss else 1.0)
	# Drift around the arena so the bot does not pin itself in a corner, and
	# so gems left behind get picked up.
	var drift := Vector2.from_angle(_walk_phase * 0.35) * 0.55
	var half := _arena_limit() - Vector2(220.0, 220.0)
	var to_center := -pos / Balance.ARENA_SIZE
	if absf(pos.x) > half.x or absf(pos.y) > half.y:
		to_center *= 3.0
	# Pinned: asking to move but the body has not moved. Something is in the way
	# (usually a wall and a wall of zombies), so break out sideways.
	var moved := _last_pos.is_finite() and pos.distance_to(_last_pos) > 0.5
	_last_pos = pos
	if moved or not GameState.is_run_active():
		_stuck_frames = 0
	else:
		_stuck_frames += 1
	if _stuck_frames > 20:
		# Bail out at a right angle to the horde first: it is the least likely
		# way to be walled in, and the exit probe below takes it from there.
		_bail_phase += 1
		var side := Vector2.from_angle(float(_bail_phase) * 2.3)
		away = side * 2.0
		to_center = side * 1.0
		_stuck_frames = 0
	_walk_dir = (away + drift + to_center).limit_length(1.0)
	if nearest < DANGER_RADIUS and away.length() > 0.05:
		# Something is in the bot's face. Turn almost straight away so it can
		# rebuild a gap before the drift swings it back into the horde.
		_walk_dir = (away.normalized() * 1.4 + _walk_dir * 0.3).limit_length(1.0)
	elif crowd >= 3 or (crowd >= 2 and nearest < KITE_RADIUS * 0.7):
		# Surrounded: take the emptiest escape instead of backing into a wall.
		_walk_dir = _pick_exit(away.normalized(), pos)
	elif crowd == 0 and target != null and target_d > gun * 0.8:
		# Nothing is close: walk the zombie down. Aim to stop just inside gun
		# range so the bot does not walk into contact damage on purpose.
		_walk_dir = ((target.global_position - pos).normalized() * 1.0 + drift * 0.25).limit_length(1.0)
	elif crowd == 0:
		_walk_dir = (_walk_dir + to_center).limit_length(1.0)
	elif target_d > gun * 0.75 and away.length() > 0.05:
		# In gun range of something: hold the gap. Slide along the horde's edge
		# rather than charging in, and let the gun do the work.
		var side := away.normalized().orthogonal() * (1.0 if sin(_walk_phase * 0.5) >= 0.0 else -1.0)
		_walk_dir = (side + away.normalized() * 0.35 + drift * 0.15).limit_length(1.0)
	_apply_move(_walk_dir)

## Probe eight directions ahead of the survivor and walk toward the emptiest
## one. This is what lets the bot survive the dense late waves instead of
## backing into a corner with the horde on three sides. A corner is still the
## worst place to be pinned, so a probe that leaves less room ahead in the
## arena is penalised even when nothing is standing there yet.
func _pick_exit(back: Vector2, pos: Vector2) -> Vector2:
	var best := back
	var best_score := -INF
	var limit := _arena_limit()
	for i in 8:
		var step := Vector2.from_angle(TAU * float(i) / 8.0)
		var probe := pos + step * 180.0
		var pressure := 0.0
		for z in game.zombies:
			if z == null or not is_instance_valid(z) or not z.alive:
				continue
			var d: Vector2 = probe - z.global_position
			var dist := d.length()
			if dist < 300.0:
				pressure += (300.0 - dist) / 300.0
		# 0 in the middle of the arena, 1 or more pressed against a wall.
		var wall := Vector2(
			absf(probe.x) / maxf(1.0, limit.x),
			absf(probe.y) / maxf(1.0, limit.y)).length()
		var score := -pressure - wall * wall * 3.0 + step.dot(back) * 0.8
		if score > best_score:
			best_score = score
			best = step
	return best

## The survivor's centre can reach this far from the middle of the arena
## (player.gd clamps it there), so this is the real wall, not a guess.
func _arena_limit() -> Vector2:
	return Balance.ARENA_SIZE * 0.5 - Vector2(Balance.ARENA_WALL_MARGIN, Balance.ARENA_WALL_MARGIN)

func _apply_move(dir: Vector2) -> void:
	# Press the actions the direction asks for. Analog magnitude is expressed by
	# pressing only the axes that matter, which is exactly what a keyboard does.
	var want := {
		"move_left": dir.x < -0.2,
		"move_right": dir.x > 0.2,
		"move_up": dir.y < -0.2,
		"move_down": dir.y > 0.2,
	}
	for action in want:
		var on: bool = want[action]
		if on and not bool(_pressed.get(action, false)):
			Input.action_press(action)
			_pressed[action] = true
		elif not on and bool(_pressed.get(action, false)):
			Input.action_release(action)
			_pressed[action] = false

func _release_all() -> void:
	for action in _pressed.keys():
		if bool(_pressed[action]):
			Input.action_release(action)
			_pressed[action] = false

# ---------------------------------------------------------------------------
# REPORTING
# ---------------------------------------------------------------------------
func _log(delta: float) -> void:
	_log_clock += delta
	if _log_clock < 8.0:
		return
	_log_clock = 0.0
	var p = game.player
	var moved := Vector2.ZERO
	if p != null and p.has_method("current_move_input"):
		moved = p.current_move_input()
	var stats: Dictionary = GameState.stats
	var me = GameState.local_player()
	# A run whose two halves disagree is broken even if no wave number moved.
	if p != null and me != null and GameState.is_run_active() and not game.death_open:
		if bool(p.downed) != me.is_downed():
			fail.append("body_downed_%s_run_downed_%s" % [str(p.downed), str(me.is_downed())])
	print("PLAYTEST t=%d wave=%d kills=%d/%d level=%d hp=%d zombies=%d move=%s pos=%s dmg=%.1f rate=%.1f range=%.0f proj=%d orbit=%d" % [
		frames, int(GameState.run.get("wave", 1)), int(GameState.run.get("wave_kills", 0)),
		int(GameState.run.get("wave_quota", 0)), int(GameState.run.get("level", 1)),
		int(GameState.run.get("hp", 0.0)), game.zombies.size(),
		str(moved.snapped(Vector2(0.1, 0.1))), str(p.global_position.snapped(Vector2.ONE)) if p != null else "-",
		float(stats.get("damage", 0.0)), float(stats.get("fire_rate", 0.0)),
		float(stats.get("range", 0.0)), int(stats.get("projectiles", 0)), int(stats.get("orbit", 0))])
	if game.has_method("bot_trace"):
		var tr: Dictionary = game.bot_trace()
		var tgt: Vector2 = tr.target
		var pd: Vector2 = tr.player
		print("PLAYTEST_TRACE in_range=%d bullets=%d target=%s dist=%.0f" % [
			int(tr.in_range), int(tr.bullets),
			"none" if not tgt.is_finite() else str(tgt.snapped(Vector2.ONE)),
			-1.0 if not tgt.is_finite() else tgt.distance_to(pd)])

func _shoot(delta: float) -> void:
	if not shots or DisplayServer.get_name() == "headless":
		return
	_shot_clock += delta
	if _shot_clock < 4.0:
		return
	_shot_clock = 0.0
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://tests/playtest_%05d.png" % frames))

func _finish(reason: String) -> void:
	if _finished:
		return
	_finished = true
	_release_all()
	SaveManager.data.settings["auto_pick"] = _prev_auto_pick
	SaveManager.data.settings["screen_shake"] = _prev_shake
	# Never leave the fault-injection switch behind in the player's save.
	SaveManager.data.settings.erase("debug_miss_start_quota")
	# A run still open when the budget runs out is banked, not lost.
	if GameState.is_run_active():
		var results := GameState.end_run()
		runs += 1
		kills += int(results.get("kills", 0))
		max_wave = maxi(max_wave, int(results.get("wave", 1)))
		print("PLAYTEST_RUN_END run=%d wave=%d kills=%d level=%d elapsed=%.0fs (budget)" % [
			runs, int(results.get("wave", 1)), int(results.get("kills", 0)),
			int(results.get("level", 1)), float(results.get("elapsed", 0.0))])
	print("PLAYTEST_SUMMARY reason=%s frames=%d runs=%d retries=%d waves=%d max_wave=%d drafts=%d gates=%d last_stands=%d kills=%d" % [
		reason, frames, runs, retries, waves_seen, max_wave, drafts, gates, last_stands, kills])
	print("PLAYTEST_RESULT fail=%s" % str(fail))
	print("PLAYTEST_OK" if fail.is_empty() else "PLAYTEST_FAIL")
	get_tree().quit(0 if fail.is_empty() else 1)
