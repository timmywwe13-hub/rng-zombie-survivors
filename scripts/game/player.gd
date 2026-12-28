extends Node2D
## PLAYER - movement, auto-target aim/fire, i-frames, regeneration, orbiting
## blades and shockwave pulses. All the numbers come from GameState.stats.

signal fire_requested(origin: Vector2, directions: Array, stats: Dictionary)
signal orbit_damage_requested(origin: Vector2, radius: float, damage: float)
signal shockwave_requested(origin: Vector2, radius: float, damage: float)

const PLAYER_DRAW_RADIUS := 17.0

var target: Node2D = null
var velocity := Vector2.ZERO
var aim_angle := -PI * 0.5
var fire_cooldown := 0.0
var invincible_timer := 0.0
var flash_timer := 0.0
var muzzle_timer := 0.0
var glow_timer := 0.0
var regen_accum := 0.0
var orbit_angle := 0.0
var walk_phase := 0.0
var orbit_tick := 0.0
var shockwave_timer := Balance.SHOCKWAVE_INTERVAL
var shake_trauma := 0.0
var dead := false
## v1.8 S4: knocked down, awaiting a teammate. Not dead, not able to act.
var downed := false
var external_move_enabled := false
var external_move := Vector2.ZERO
## Direction from the on-screen touch stick (zero when not touching).
var touch_move := Vector2.ZERO
## v2.2 co-op guest: the host owns the gun, the blades, the shockwave, regen
## and damage. The local body only walks and aims.
var coop_no_sim := false

var _pulses: Array = []
var _camera: Camera2D
var _redraw_clock := 0.0

func _ready() -> void:
	z_index = 20
	_camera = $Camera2D
	_camera.limit_left = int(-Balance.ARENA_SIZE.x * 0.5)
	_camera.limit_right = int(Balance.ARENA_SIZE.x * 0.5)
	_camera.limit_top = int(-Balance.ARENA_SIZE.y * 0.5)
	_camera.limit_bottom = int(Balance.ARENA_SIZE.y * 0.5)
	_camera.position_smoothing_enabled = true
	_camera.position_smoothing_speed = Balance.CAMERA_SMOOTHING
	_camera.enabled = true
	GameState.player_died.connect(_on_died)
	GameState.player_downed.connect(_on_downed)
	GameState.player_revived.connect(_on_revived_id)
	GameState.second_wind_used.connect(_on_revived)
	GameState.stats_changed.connect(_on_stats_changed)
	GameState.wave_changed.connect(_on_wave_changed)

func _on_died() -> void:
	# v1.8 S4: runtime reachable only when the whole party is out, because a
	# lone survivor going down now downs instead of ending the run.
	dead = true
	AudioManager.play("death", 0.7)
	add_trauma(0.9)


## Downed is not dead: the body is still here, still drawn, and the survivor
## is still in the run. Movement stops (crawling is a no-op), firing stops, and
## nothing aggros them.
func _on_downed(id: int) -> void:
	if id != GameState.local_id:
		return
	downed = true
	target = null
	add_trauma(0.9)
	queue_redraw()


func _on_revived_id(id: int) -> void:
	if id != GameState.local_id:
		return
	downed = false
	invincible_timer = maxf(invincible_timer, 1.5)
	glow_timer = 1.2
	add_trauma(0.7)

func _on_revived(_left: int) -> void:
	dead = false
	invincible_timer = maxf(invincible_timer, 1.5)
	glow_timer = 1.2
	add_trauma(0.7)

func _on_stats_changed() -> void:
	pass

func _on_wave_changed(_w: int, _q: int) -> void:
	# Auto-collect is handled by Game; this just keeps the pulse timer alive.
	pass

func set_target(z: Node2D) -> void:
	target = z

func add_trauma(amount: float) -> void:
	shake_trauma = clampf(shake_trauma + amount, 0.0, 1.0)

func level_glow() -> void:
	glow_timer = maxf(glow_timer, 1.4)

func _physics_process(delta: float) -> void:
	if dead or not GameState.is_run_active():
		velocity = velocity.move_toward(Vector2.ZERO, 2600.0 * delta)
		_update_camera_shake(delta)
		queue_redraw()
		return
	# Downed: no movement, no firing, but the body stays where it fell so a
	# teammate can find it and the camera keeps following.
	if downed:
		velocity = velocity.move_toward(Vector2.ZERO, 2600.0 * delta)
		_update_camera_shake(delta)
		queue_redraw()
		return
	var stats: Dictionary = GameState.stats
	var dir := _read_move_input()
	var max_speed := float(stats.get("move_speed", Balance.BASE_STATS.move_speed))
	if dir.length() > 0.05:
		velocity = velocity.move_toward(dir.normalized() * max_speed, Balance.PLAYER_ACCELERATION * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, Balance.PLAYER_FRICTION * delta)
	global_position += velocity * delta
	walk_phase += delta * (2.0 + velocity.length() * 0.055)
	var half := Balance.ARENA_SIZE * 0.5 - Vector2(Balance.ARENA_WALL_MARGIN, Balance.ARENA_WALL_MARGIN)
	global_position.x = clampf(global_position.x, -half.x, half.x)
	global_position.y = clampf(global_position.y, -half.y, half.y)

	# Timers.
	invincible_timer = maxf(0.0, invincible_timer - delta)
	if invincible_timer > 0.0 and fmod(invincible_timer, 0.16) < 0.06:
		modulate.a = 0.58
	else:
		modulate.a = 1.0
	flash_timer = maxf(0.0, flash_timer - delta)
	muzzle_timer = maxf(0.0, muzzle_timer - delta)
	glow_timer = maxf(0.0, glow_timer - delta)
	fire_cooldown -= delta

	# Aim + auto fire.
	if target != null and is_instance_valid(target) and target.get("alive"):
		var to_target: Vector2 = target.global_position - global_position
		var target_dist := to_target.length()
		# Do not spin the aim when a zombie is standing on top of the player;
		# hold the last angle until the target is at a readable distance again.
		if target_dist >= Balance.AIM_MIN_TARGET_DISTANCE:
			aim_angle = to_target.angle()
		if not coop_no_sim and target_dist <= float(stats.get("range", 450.0)):
			if fire_cooldown <= 0.0:
				_fire(stats, aim_angle)
				fire_cooldown = 1.0 / maxf(0.2, float(stats.get("fire_rate", 2.0)))
	else:
		target = null
		if velocity.length() > 30.0:
			aim_angle = lerp_angle(aim_angle, velocity.angle(), 0.22)
	if fire_cooldown < -0.25:
		fire_cooldown = 0.0

	# Regeneration (batched so the HUD doesn't update every frame).
	var regen := float(stats.get("hp_regen", 0.0))
	if not coop_no_sim and regen > 0.0 and float(GameState.run.get("hp", 0.0)) < float(GameState.run.get("max_hp", 1.0)):
		regen_accum += regen * delta
		if regen_accum >= 0.5:
			# hp_regen already carries the healing multipliers; applying them
			# again here made regen pay the penalty twice.
			GameState.heal_player(regen_accum, false)
			regen_accum = 0.0

	# Orbiting blades.
	var blades := 0 if coop_no_sim else int(stats.get("orbit", 0))
	if blades > 0:
		orbit_angle += delta * (1.7 + 0.08 * blades)
		orbit_tick -= delta
		if orbit_tick <= 0.0:
			orbit_tick = Balance.ORBIT_TICK
			var saw := bool(stats.get("evolve_sawblade", false))
			var dmg := float(stats.damage) * Balance.ORBIT_DPS_FRACTION * float(blades) * Balance.ORBIT_TICK
			# v1.7 balance: blades were the one damage source that could never
			# crit, so they fell off a cliff in any crit build. They now roll the
			# same crit the gun does instead of being silently excluded.
			var orb_crit := (GameState.sim_rng.randf() if GameState.sim_rng != null else randf()) < float(stats.get("crit_chance", 0.0))
			if orb_crit:
				dmg *= float(stats.get("crit_mult", 1.0))
			var reach := Balance.ORBIT_RADIUS + blades * 3.0
			if saw:
				dmg *= Balance.SAWBLADE_DAMAGE_MULT
				reach += Balance.SAWBLADE_RADIUS_BONUS
			orbit_damage_requested.emit(global_position, reach, dmg)

	# Shockwave pulse.
	if not coop_no_sim and float(stats.get("shockwave", 0.0)) > 0.0:
		shockwave_timer -= delta
		if shockwave_timer <= 0.0:
			var rank := float(stats.get("shockwave", 1.0))
			shockwave_timer = maxf(0.7, Balance.SHOCKWAVE_INTERVAL - Balance.SHOCKWAVE_RANK_INTERVAL_CUT * (rank - 1.0))
			var radius := Balance.SHOCKWAVE_BASE_RADIUS + float(stats.shockwave) * 22.0
			var dmg := float(stats.damage) * float(stats.shockwave) * Balance.SHOCKWAVE_DAMAGE_FRACTION
			shockwave_requested.emit(global_position, radius, dmg)
			_pulses.append({"r": 10.0, "target": radius, "life": 0.45})
			add_trauma(0.12)

	for p in _pulses:
		p["life"] = float(p.life) - delta
		p["r"] = move_toward(float(p.r), float(p.target), float(p.target) / 0.35 * delta)
	_pulses = _pulses.filter(func(p): return float(p.life) > 0.0)

	_update_camera_shake(delta)
	# 30 Hz is plenty for a body that mostly just rotates its aim.
	_redraw_clock += delta / maxf(0.01, Engine.time_scale)
	if _redraw_clock >= 0.033:
		_redraw_clock = 0.0
		queue_redraw()

func _update_camera_shake(delta: float) -> void:
	if _camera == null:
		return
	shake_trauma = maxf(0.0, shake_trauma - Balance.CAMERA_SHAKE_DECAY * delta)
	var scale_shake := float(GameState.get_setting("screen_shake", 1.0))
	if GameState.reduced_motion():
		# v1.7 access pass: the master motion switch wins over the slider.
		scale_shake = 0.0
	elif bool(GameState.get_setting("low_end_mode", false)):
		scale_shake = minf(scale_shake, 0.25)
	var power := Balance.CAMERA_SHAKE_MAX_OFFSET * shake_trauma * shake_trauma * scale_shake
	_camera.offset = Vector2(randf_range(-power, power), randf_range(-power, power))

## v1.8 S6: public because the arena has to report it to the host when this
## player is a guest. Read-only; the input itself still comes from _read_move_input.
func read_move_input() -> Vector2:
	return _read_move_input()


## The direction the local player is asking for this frame, whatever the source
## (keyboard, gamepad, touch stick, or the external driver used by the AI
## playtest bot). The bot reads this back to prove its input reached the body.
func current_move_input() -> Vector2:
	return _read_move_input()


func _read_move_input() -> Vector2:
	if external_move_enabled:
		return external_move
	if touch_move.length() > 0.08:
		return touch_move.limit_length(1.0)
	# Actions are the public input surface: a key or a gamepad button mapped to
	# them (see project.godot) moves the survivor, and a test can press the same
	# action through Input.action_press without touching this file.
	var v := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if v.length_squared() > 0.0:
		return v.limit_length(1.0)
	var x := 0.0
	var y := 0.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		y += 1.0
	var pad := Vector2(
		Input.get_joy_axis(0, JOY_AXIS_LEFT_X),
		Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
	)
	if pad.length() > 0.22:
		x += pad.x
		y += pad.y
	var out := Vector2(x, y)
	return out.normalized() if out.length() > 1.0 else out

func _fire(stats: Dictionary, base_angle: float) -> void:
	var count := int(stats.get("projectiles", 1))
	var spread := deg_to_rad(Balance.SPREAD_DEGREES)
	var dirs: Array = []
	for i in count:
		var offset := (float(i) - (float(count) - 1.0) * 0.5) * spread
		dirs.append(Vector2.from_angle(base_angle + offset))
	var muzzle := global_position + Vector2.from_angle(aim_angle) * 42.0
	fire_requested.emit(muzzle, dirs, stats)
	muzzle_timer = 0.06
	AudioManager.play("shoot", randf_range(0.92, 1.08), -3.0)

func try_take_damage(amount: float) -> bool:
	if dead or not GameState.is_run_active() or invincible_timer > 0.0:
		return false
	invincible_timer = maxf(0.08, float(GameState.stats.get("invincibility", 0.5)))
	flash_timer = 0.18
	var actual := GameState.damage_player(amount)
	if actual > 0.0:
		AudioManager.play("hurt", randf_range(0.9, 1.1))
		add_trauma(minf(0.55, 0.2 + actual * 0.012))
	return true

func _draw() -> void:
	var stats: Dictionary = GameState.stats
	var flash := flash_timer > 0.0
	# "Kael the Scrap Paladin" palette; the hit flash flips it to hot red.
	var armor := Color("#ff5c5c") if flash else Color("#5a6472")
	var armor_dark := Color("#ff3b30") if flash else Color("#3a424e")
	var armor_light := Color("#ffd0d0") if flash else Color("#8b97a8")
	var visor := Color("#ffd0d0") if flash else Color("#ff9a3c")
	var visor_glow := Color(1.0, 0.82, 0.82, 0.16) if flash else Color(1.0, 0.62, 0.24, 0.18)
	var reactor := Color("#ffd0d0") if flash else Color("#ffb347")
	var reactor_hot := Color(1.0, 1.0, 0.9, 1.0) if not flash else Color.WHITE
	var trim := Color("#ff9a9a") if flash else Color("#c44b2b")
	var metal := Color("#ff9a9a") if flash else Color("#4a525e")
	var metal_light := Color("#ffd0d0") if flash else Color("#a3adc0")
	var aim := Vector2.from_angle(aim_angle)
	# Ground glow + shadow.
	draw_circle(Vector2.ZERO, 42.0, Color(armor.r, armor.g, armor.b, 0.06))
	draw_set_transform(Vector2(2, 10), 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, 28.0, Color(0.0, 0.0, 0.0, 0.38))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Level-up glow.
	if glow_timer > 0.0:
		var a := clampf(glow_timer / 1.4, 0.0, 1.0)
		draw_circle(Vector2.ZERO, 44.0 + (1.0 - a) * 54.0, Color(0.4, 1.0, 0.6, a * 0.10))
		draw_arc(Vector2.ZERO, 40.0, 0, TAU, 40, Color(0.5, 1.0, 0.65, a * 0.7), 3.0)
	# Shield (the run shield reads as a hexagonal energy barrier around Kael).
	if not GameState.run.is_empty() and float(GameState.run.get("shield", 0.0)) > 0.0:
		_draw_hex_ring(Vector2.ZERO, 39.0, Color(0.42, 0.72, 1.0, 0.78), 3.0)
		_draw_hex_ring(Vector2.ZERO, 43.0, Color(0.42, 0.72, 1.0, 0.16), 8.0)
	# Auto-target line.
	if target != null and is_instance_valid(target) and target.get("alive"):
		var to: Vector2 = target.global_position - global_position
		if to.length() < float(stats.get("range", 450.0)) and to.length() >= Balance.AIM_MIN_TARGET_DISTANCE:
			draw_line(aim * 38.0, to, Color(1.0, 0.55, 0.3, 0.12), 1.0)
			draw_circle(to, 5.0, Color(1.0, 0.55, 0.3, 0.35))
	# ---------------------------------------------------------------
	# The character is drawn facing local -Y, then rotated toward the aim.
	# Local +Y is the back, -Y is forward. Kael is a heavy mech-knight:
	# wide riveted pauldrons, a glowing reactor chest core, riot shield
	# on the left arm, war hammer on the right.
	# ---------------------------------------------------------------
	var bob := Vector2(0, sin(walk_phase) * 1.1)
	draw_set_transform(bob + velocity * 0.010, aim_angle + PI * 0.5, Vector2.ONE)
	var step := sin(walk_phase) * 1.5
	# Back exhaust vents — two stacks puffing behind the shoulders.
	for side in [-1.0, 1.0]:
		var ex: float = side * 11.0
		draw_rect(Rect2(Vector2(ex - 3.0, 6.0), Vector2(6.0, 11.0)), armor_dark)
		draw_rect(Rect2(Vector2(ex - 2.0, 6.0), Vector2(4.0, 9.0)), metal)
		draw_rect(Rect2(Vector2(ex - 1.2, 5.0 + step * 0.2), Vector2(2.4, 3.0)), Color(0.3, 0.3, 0.32, 0.6))
	# Legs: chunky armored boots, slight walk cycle.
	for side in [-1.0, 1.0]:
		var leg_y := 12.0 + (step if side > 0.0 else -step) * 0.6
		draw_rect(Rect2(Vector2(side * 5.5 - 4.0, leg_y), Vector2(8.0, 10.0)), armor_dark)
		draw_rect(Rect2(Vector2(side * 5.5 - 3.0, leg_y), Vector2(6.0, 8.0)), armor)
		draw_rect(Rect2(Vector2(side * 5.5 - 4.5, leg_y + 8.0), Vector2(9.0, 4.0)), metal)
	# Torso: broad armored chest plate with layered segments.
	_draw_ellipse(Vector2(0, 2.0), 15.0, 17.5, 0.0, armor_dark, armor_dark, 1.6)
	_draw_ellipse(Vector2(0, 0.0), 13.5, 16.0, 0.0, armor, armor_dark, 1.4)
	# Chest plate split + rivet line down the center.
	draw_line(Vector2(0, -13.0), Vector2(0, 13.0), armor_dark, 1.6)
	for i in 4:
		draw_circle(Vector2(0, -9.0 + float(i) * 6.0), 1.4, armor_light)
	# Reactor core: glowing amber hexagon set into the chest.
	_draw_hex(Vector2(0, 1.0), 6.5, reactor)
	_draw_hex(Vector2(0, 1.0), 4.5, reactor_hot)
	draw_circle(Vector2(0, 1.0), 10.0, Color(reactor.r, reactor.g, reactor.b, 0.18))
	# Collar / neck guard.
	draw_colored_polygon(PackedVector2Array([
		Vector2(-9.0, -12.0), Vector2(0, -16.0), Vector2(9.0, -12.0),
		Vector2(6.0, -9.0), Vector2(-6.0, -9.0),
	]), armor_dark)
	draw_line(Vector2(-6.0, -9.5), Vector2(6.0, -9.5), trim, 2.0)
	# Helmet: rounded dome with a horizontal amber visor slit.
	draw_circle(Vector2(0, -22.0), 11.5, armor_dark)
	draw_circle(Vector2(0, -22.5), 10.2, armor)
	_draw_ellipse(Vector2(0, -21.0), 7.5, 8.2, 0.0, armor_dark, armor_dark, 1.0)
	# Visor slit — a wide glowing bar across the face.
	draw_rect(Rect2(-7.0, -23.5, 14.0, 3.4), Color(0.12, 0.10, 0.12))
	draw_rect(Rect2(-6.2, -23.0, 12.4, 2.4), visor)
	draw_rect(Rect2(-5.0, -22.6, 10.0, 1.6), reactor_hot)
	draw_circle(Vector2(0, -22.0), 12.5, visor_glow)
	# Helmet crest: a raised ridge down the top.
	draw_colored_polygon(PackedVector2Array([
		Vector2(-2.0, -32.5), Vector2(2.0, -32.5), Vector2(3.0, -26.0), Vector2(-3.0, -26.0),
	]), trim)
	# Seasonal cosmetic: Winterfest perches a small Santa hat on the helmet.
	if String(Seasonal.active().get("player_cosmetic", "")) == "santa":
		draw_colored_polygon(PackedVector2Array([
			Vector2(-9.5, -29.0), Vector2(-1.5, -40.5), Vector2(6.5, -36.0),
			Vector2(9.5, -29.0),
		]), Color("#d90429"))
		draw_line(Vector2(-10.2, -28.8), Vector2(10.2, -28.8), Color("#f8f9fa"), 3.2)
		draw_circle(Vector2(6.5, -36.0), 2.6, Color("#f8f9fa"))
	# Pauldrons: wide, layered, riveted shoulder plates.
	for side in [-1.0, 1.0]:
		var px: float = side * 15.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(px - side * 4.0, -10.0), Vector2(px + side * 9.0, -6.0),
			Vector2(px + side * 8.0, 6.0), Vector2(px - side * 5.0, 8.0),
		]), armor_dark)
		draw_colored_polygon(PackedVector2Array([
			Vector2(px - side * 3.0, -8.0), Vector2(px + side * 7.5, -4.5),
			Vector2(px + side * 6.5, 5.0), Vector2(px - side * 4.0, 6.5),
		]), armor)
		# Rivet studs along the pauldron edge.
		for r in 3:
			draw_circle(Vector2(px + side * (5.0 - float(r) * 2.6), -5.0 + float(r) * 4.0), 1.3, metal_light)
		# Rust-red trim stripe on the top edge.
		draw_line(Vector2(px - side * 2.0, -9.0), Vector2(px + side * 8.0, -5.0), trim, 1.6)
	# Left arm (screen left) holding the riot shield.
	draw_line(Vector2(-14.0, -2.0), Vector2(-22.0, 2.0), armor_dark, 6.0)
	draw_line(Vector2(-14.0, -2.0), Vector2(-22.0, 2.0), armor, 3.0)
	# Riot shield: a tall hexagonal plate with a boss in the center.
	var shield_c := Vector2(-23.0, 4.0)
	_draw_hex(shield_c, 12.0, armor_dark)
	_draw_hex(shield_c, 10.0, armor)
	_draw_hex(shield_c, 4.0, metal_light)
	draw_circle(shield_c, 3.0, trim)
	draw_arc(shield_c, 12.0, 0, TAU, 24, trim, 1.4)
	# Right arm (screen right) swinging the war hammer.
	var recoil := Vector2(0, 2.4 if muzzle_timer > 0.0 else 0.0)
	draw_line(Vector2(14.0, -2.0), Vector2(20.0 + recoil.x, -18.0 + recoil.y), armor_dark, 6.0)
	draw_line(Vector2(14.0, -2.0), Vector2(20.0 + recoil.x, -18.0 + recoil.y), armor, 3.0)
	# War hammer: haft + blocky head with an amber energy edge.
	var haft_base := Vector2(20.0 + recoil.x, -18.0 + recoil.y)
	var haft_top := Vector2(20.0 + recoil.x, -40.0 + recoil.y)
	draw_line(haft_base, haft_top, metal, 4.0)
	draw_line(haft_base, haft_top, metal_light, 1.6)
	# Hammer head.
	var hh := Vector2(20.0 + recoil.x, -42.0 + recoil.y)
	draw_rect(Rect2(hh + Vector2(-8.0, -5.0), Vector2(16.0, 10.0)), metal)
	draw_rect(Rect2(hh + Vector2(-6.5, -4.0), Vector2(13.0, 8.0)), armor_dark)
	# Glowing energy edge on the striking face.
	draw_rect(Rect2(hh + Vector2(6.5, -5.0), Vector2(2.0, 10.0)), reactor)
	draw_rect(Rect2(hh + Vector2(7.0, -4.0), Vector2(1.2, 8.0)), reactor_hot)
	# Gauntlet hands.
	draw_circle(Vector2(-22.0, 2.0), 3.4, armor_dark)
	draw_circle(Vector2(-22.0, 2.0), 2.4, armor_light)
	draw_circle(Vector2(20.0 + recoil.x, -18.0 + recoil.y), 3.4, armor_dark)
	draw_circle(Vector2(20.0 + recoil.x, -18.0 + recoil.y), 2.4, armor_light)
	# Muzzle flash: an amber impact burst at the hammer head when firing.
	if muzzle_timer > 0.0:
		var m := hh + Vector2(8.0, 0.0)
		var f := clampf(muzzle_timer / 0.06, 0.0, 1.0)
		draw_circle(m, 16.0 * f, Color(1.0, 0.7, 0.3, 0.18))
		draw_colored_polygon(PackedVector2Array([
			m + Vector2(0, -13), m + Vector2(4, -3), m + Vector2(14, 0),
			m + Vector2(4, 3), m + Vector2(0, 13), m + Vector2(-4, 3),
			m + Vector2(-14, 0), m + Vector2(-4, -3),
		]), Color(1.0, 0.82, 0.45, 0.95))
		draw_circle(m, 4.5, Color(1.0, 0.95, 0.85, 1.0))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Orbiting blades (world space, independent of facing).
	var blades := int(stats.get("orbit", 0))
	var saw := bool(stats.get("evolve_sawblade", false))
	var orbit_reach := Balance.ORBIT_RADIUS + blades * 3.0 + (Balance.SAWBLADE_RADIUS_BONUS if saw else 0.0)
	for i in blades:
		var a := orbit_angle + TAU * float(i) / maxf(1.0, float(blades))
		var p := Vector2.from_angle(a) * orbit_reach
		var blade_col := Color("#ffd166") if saw else Color("#c0eb75")
		draw_circle(p, 9.0, Color(blade_col.r, blade_col.g, blade_col.b, 0.12))
		draw_set_transform(p, a, Vector2.ONE)
		draw_colored_polygon(PackedVector2Array([
			Vector2(0, -11), Vector2(5, 0), Vector2(0, 11), Vector2(-5, 0),
		]), blade_col)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Shockwave rings.
	for p in _pulses:
		var alpha := clampf(float(p.life) / 0.45, 0.0, 1.0)
		draw_arc(Vector2.ZERO, float(p.r), 0, TAU, 48, Color(0.82, 0.72, 1.0, alpha * 0.6), 3.0)

func _draw_ellipse(center: Vector2, rx: float, ry: float, rot: float, fill: Color,
		outline: Color, width: float = 1.4, segments: int = 22) -> void:
	var pts := PackedVector2Array()
	for i in segments:
		var a := TAU * float(i) / float(segments)
		var p := Vector2(cos(a) * rx, sin(a) * ry).rotated(rot)
		pts.append(center + p)
	draw_colored_polygon(pts, fill)
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, outline, width)


## Filled hexagon centered at `c` with circumradius `r` (pointy-top).
func _draw_hex(c: Vector2, r: float, fill: Color) -> void:
	var pts := PackedVector2Array()
	for i in 6:
		var a := PI * 0.5 + TAU * float(i) / 6.0
		pts.append(c + Vector2.from_angle(a) * r)
	draw_colored_polygon(pts, fill)


## Hexagonal ring (outline only) centered at `c` with circumradius `r`.
func _draw_hex_ring(c: Vector2, r: float, color: Color, width: float) -> void:
	var pts := PackedVector2Array()
	for i in 6:
		var a := PI * 0.5 + TAU * float(i) / 6.0
		pts.append(c + Vector2.from_angle(a) * r)
	pts.append(pts[0])
	draw_polyline(pts, color, width)
