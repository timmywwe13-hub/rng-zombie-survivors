extends Node2D
## ZOMBIE - one scene reused by every type. All type stats live in
## Balance.ZOMBIE_TYPES and are scaled by the current wave here.
## Movement/collision is deliberately lightweight (no physics bodies), and the
## body is a single baked atlas quad from the Art cache rather than per-frame
## vector drawing, which is what keeps hundreds of zombies cheap to render.

const EntityArt := preload("res://scripts/game/entity_art.gd")

signal died(zombie)
signal escaped(zombie)
signal damaged(zombie, amount: float, is_crit: bool)
signal health_changed(zombie)
signal contact_player(damage: float, body: Node2D)
signal request_projectile(origin: Vector2, dir: Vector2, damage: float, speed: float)
signal slam_attack(pos: Vector2, radius: float, damage: float)
signal explosion_requested(pos: Vector2, radius: float, damage: float)
signal blocked(zombie: Node2D, hit_dir: Vector2)
signal erupted(pos: Vector2, radius: float)
signal lane_strike(pos: Vector2, telegraph: float, duration: float, damage: float, width: float)
signal aura_pulse(pos: Vector2, radius: float, haste: float, duration: float)
signal pack_call(pos: Vector2, count: int, pack_type: String)
signal censer_pulse(pos: Vector2, radius: float, damage: float)
signal ring_strike(pos: Vector2, inner: float, outer: float, band: float, telegraph: float, expand: float, damage: float)
signal summon_requested(type_key: String, count: int)
## v2.5 Absolute Zero: a frozen zombie that dies shatters into nearby bodies.
signal shatter_requested(pos: Vector2, damage: float, by_id: int)

var type_key := "walker"
var data: Dictionary = {}
var wave := 1
var elite := false
var is_boss := false
var is_golden := false
var alive := false
var last_hit_damage := 0.0
var last_hit_was_crit := false
var last_hit_source := ""
## Who landed the killing blow, as a run player id. 0 means \"the machine that
## is simulating\" - true for solo and for the host's own shots, and the
## default so a caller that knows nothing about parties stays correct.
var last_hitter := 0
var hidden_entity := false
var render_batched := false
var explosion_done := false
## v2.2 co-op guest: a mirror is painted from the host's snapshots. It never
## simulates, never deals damage, and lerps toward the host's position.
var mirror := false
var _mirror_target := Vector2.ZERO
var _mirror_has_target := false
var _mirror_frozen := false
var _mirror_burrowed := false
var _mirror_hidden := false
var _mirror_redraw_clock := 0.0

## Stable id for the whole run (v1.8 S3). Pooled nodes get a fresh one on
## every setup(), so this is the only identity worth sending over the wire.
var net_id := 0
var behavior := "chase"
var tick_phase := 0
var targetable := true
var display_name := "Walker"
var modifier := ""
var no_souls := false
var game: Node2D = null

var player: Node2D
var max_hp := 1.0
var hp := 1.0
var speed := 60.0
var contact_damage := 0.0
var xp_value := 1.0
var radius := 16.0
var color := Color("#7d935f")
var shape := "walker"

var shield_arc := 0.0
var shield_turn := 1.7
var facing := Vector2.DOWN
var blocked_this_hit := false

var burrowed := false
var burrow_timer := 0.0
var burrow_cooldown := 0.0
var burrow_target := Vector2.ZERO
var burrow_warn := 0.35
var erupt_damage := 0.0
var erupt_radius := 70.0

var aura_timer := 0.0
var scream_cooldown := 0.0
var haste_timer := 0.0
var haste_amount := 0.0

var lane_cooldown := 0.0
var slam_radius := 140.0
var slam_damage := 28.0
var slam_telegraph := 0.85
var summon_cooldown := 3.0
var volley_cooldown := 2.0
var has_hat := false

var knockback := Vector2.ZERO
var hit_flash := 0.0
var wobble_phase := 0.0
var time_alive := 0.0
var slow_timer := 0.0
var slow_amount := 0.0
## v2.5 status effects: Absolute Zero chill/freeze and Breach Volley marks.
var chill_stacks := 0
var chill_timer := 0.0
var frozen_timer := 0.0
var breach_timer := 0.0
var breach_vuln := 1.0
var shield_break_timer := 0.0
var burn_timer := 0.0
var burn_dps := 0.0
var burn_number_accum := 0.0
var burn_number_timer := 1.0
var burn_tick := 0.0

var spit_cooldown := 1.5
var slam_cooldown := 2.5
var telegraph_timer := 0.0
var telegraph_pos := Vector2.ZERO
var escape_timer := 0.0
var strafe_dir := 1.0
var contact_cooldown := 0.0
var redraw_clock := 0.0
var ai_rng: RandomNumberGenerator = null
var dash_state := "idle"
var dash_timer := 0.0
var dash_dir := Vector2.ZERO
var ward_timer := 0.0
var toll_cooldown := 3.0
var lane_volley_cooldown := 3.0
var ring_cooldown := 4.0
var phase := 1

func _ready() -> void:
	z_index = 5
	set_physics_process(false)

func setup(p_type: String, p_wave: int, p_elite: bool, p_player: Node2D, p_modifier: String = "", p_net_id := 0, p_rng: RandomNumberGenerator = null) -> void:
	net_id = p_net_id
	ai_rng = p_rng if p_rng != null else GameState.sim_rng
	type_key = p_type
	data = Balance.ZOMBIE_TYPES.get(type_key, Balance.ZOMBIE_TYPES["walker"])
	wave = maxi(1, p_wave)
	elite = p_elite
	player = p_player
	shape = String(data.get("shape", "walker"))
	behavior = String(data.get("behavior", "chase"))
	targetable = bool(data.get("targetable", true))
	display_name = String(data.get("name", type_key.capitalize()))
	modifier = p_modifier
	color = Balance.type_color(type_key)
	is_boss = bool(data.get("is_boss", false))
	is_golden = behavior == "golden"
	shield_arc = float(data.get("shield_arc", 0.0))
	shield_turn = float(data.get("shield_turn", 1.7))
	facing = Vector2.DOWN
	blocked_this_hit = false
	no_souls = false
	if elite:
		color = color.lerp(Color("#ffcf40"), 0.45)
	if modifier != "":
		var mod: Dictionary = Balance.ELITE_MODIFIERS.get(modifier, {})
		if not mod.is_empty():
			color = color.lerp(Color(mod.get("color", "#ffcf40")), 0.55)
			if modifier == "plated":
				shield_arc = maxf(shield_arc, float(mod.get("shield_arc", 2.4)))
	var hp_scale := Balance.hp_scale(wave)
	max_hp = float(data.hp) * hp_scale
	var spd_scale := Balance.speed_scale(wave)
	speed = float(data.speed) * spd_scale
	contact_damage = float(data.damage) * Balance.damage_scale(wave)
	xp_value = float(data.xp) * (Balance.ELITE_XP_MULT if elite else 1.0)
	xp_value *= 1.0 + Balance.XP_WAVE_SCALING * float(maxi(0, wave - 1))
	radius = float(data.radius) * (Balance.ELITE_RADIUS_MULT if elite else 1.0)
	if elite:
		max_hp *= Balance.ELITE_HP_MULT
		speed *= 1.03
	if is_golden:
		max_hp = float(data.hp) * pow(1.0 + Balance.HP_GROWTH_PER_WAVE * 0.5, float(wave - 1))
		speed = float(data.speed)
		xp_value = float(data.xp) * (1.0 + float(wave) * 0.08)
	if is_boss:
		max_hp = float(data.hp) * hp_scale
		speed = float(data.speed) * minf(1.25, spd_scale)
		radius = float(data.radius)
	# v1.8 S4: a party faces tougher bodies, not just more of them. Applied
	# after every per-type rule above so bosses, elites and golden zombies all
	# scale the same way. A solo run multiplies by exactly 1.0.
	max_hp = Balance.party_zombie_hp(max_hp, Balance.party_size())
	# Contract/Threat scaling is applied last, to every body, so the modifiers
	# read consistently on trash, elites and bosses.
	max_hp *= GameState.mod("enemy_hp")
	if elite:
		max_hp *= GameState.mod("elite_hp")
	if is_boss:
		max_hp *= GameState.mod("boss_hp")
	contact_damage *= GameState.mod("enemy_damage")
	speed *= GameState.mod("enemy_speed")
	if elite:
		speed *= GameState.mod("elite_speed")
	hp = max_hp
	knockback = Vector2.ZERO
	hit_flash = 0.0
	wobble_phase = ai_rng.randf() * TAU
	time_alive = 0.0
	slow_timer = 0.0
	slow_amount = 0.0
	chill_stacks = 0
	chill_timer = 0.0
	frozen_timer = 0.0
	breach_timer = 0.0
	breach_vuln = 1.0
	shield_break_timer = 0.0
	burn_timer = 0.0
	burn_dps = 0.0
	burn_number_accum = 0.0
	burn_number_timer = 1.0
	burn_tick = 0.0
	spit_cooldown = ai_rng.randf_range(0.7, 1.8)
	slam_cooldown = ai_rng.randf_range(2.0, 3.5)
	telegraph_timer = 0.0
	telegraph_pos = Vector2.ZERO
	escape_timer = GameState.golden_escape_seconds(float(data.get("escape_time", 7.0))) if is_golden else 0.0
	strafe_dir = 1.0 if ai_rng.randf() < 0.5 else -1.0
	contact_cooldown = 0.0
	redraw_clock = 0.0
	explosion_done = false
	burrowed = false
	burrow_timer = 0.0
	burrow_cooldown = ai_rng.randf_range(1.8, 3.4)
	burrow_target = Vector2.ZERO
	burrow_warn = float(data.get("burrow_telegraph", 0.35))
	erupt_radius = float(data.get("erupt_radius", 70.0))
	erupt_damage = float(data.get("erupt_damage", 0.0))
	aura_timer = 0.0
	scream_cooldown = ai_rng.randf_range(2.0, 4.0)
	haste_timer = 0.0
	haste_amount = 0.0
	lane_cooldown = ai_rng.randf_range(2.0, 3.0) * GameState.mod("boss_cooldown")
	slam_radius = float(data.get("slam_radius", Balance.BOSS_SLAM_RADIUS))
	slam_damage = float(data.get("slam_damage", Balance.BOSS_SLAM_DAMAGE))
	slam_telegraph = float(data.get("slam_telegraph", Balance.BOSS_SLAM_TELEGRAPH))
	summon_cooldown = float(data.get("summon_cooldown", 10.0)) + ai_rng.randf_range(0.0, 1.5)
	summon_cooldown *= GameState.mod("boss_cooldown")
	volley_cooldown = float(data.get("volley_cooldown", 3.0)) * GameState.mod("boss_cooldown")
	toll_cooldown = float(data.get("toll_cooldown", 5.0)) * GameState.mod("boss_cooldown")
	lane_volley_cooldown = float(data.get("lane_cooldown", 4.0)) * GameState.mod("boss_cooldown")
	ring_cooldown = float(data.get("ring_cooldown", 5.0)) * GameState.mod("boss_cooldown")
	phase = 1
	dash_state = "idle"
	dash_timer = 0.0
	ward_timer = 1.0
	# Event bosses keep their own silhouette (Krampus' horns, the Monarch's crown).
	# Only a season that asks for hats (Winterfest) dresses the horde.
	var hat_ok := String(data.get("event", "")).is_empty()
	has_hat = bool(Seasonal.active().get("hats", false)) and hat_ok and (is_boss or elite or ai_rng.randf() < 0.28)
	alive = true
	hidden_entity = false
	visible = true
	modulate = Color.WHITE
	set_physics_process(true)
	queue_redraw()

func effective_speed() -> float:
	if frozen_timer > 0.0:
		return 0.0
	var s := speed
	if slow_timer > 0.0:
		s *= maxf(0.15, 1.0 - slow_amount)
	if haste_timer > 0.0:
		s *= 1.0 + haste_amount
	if modifier == "frenzied" and hp < max_hp * 0.5:
		s *= 1.0 + float(Balance.ELITE_MODIFIERS.get("frenzied", {}).get("frenzy_speed", 0.45))
	return s

## Guest mirror mode: stop simulating, follow snapshots.
func set_mirror_mode(on: bool) -> void:
	mirror = on
	if on:
		set_physics_process(false)
		_mirror_redraw_clock = 0.0


## Guest: apply one entity packet from the host's snapshot.
func apply_net_state(pos: Vector2, hp_now: float, hp_max: float, flags: int, frozen: bool) -> void:
	_mirror_target = pos
	if not _mirror_has_target:
		_mirror_has_target = true
		global_position = pos
	_mirror_frozen = frozen
	hp = hp_now
	max_hp = maxf(1.0, hp_max)
	_mirror_burrowed = (flags & 16) != 0
	_mirror_hidden = (flags & 32) != 0
	var want_elite := (flags & 1) != 0
	if want_elite and not elite:
		elite = true
		_apply_mirror_look()
	visible = not _mirror_hidden


func _apply_mirror_look() -> void:
	# Mirror nodes are created with the right type/elite flags from setup();
	# this covers a late elite/golden flag change in a snapshot.
	var c := Balance.type_color(type_key)
	if elite:
		c = c.lerp(Color("#ffcf40"), 0.45)
	color = c
	queue_redraw()


func _process(delta: float) -> void:
	if not mirror:
		return
	if _mirror_has_target:
		var k := clampf(delta * 14.0, 0.0, 1.0)
		global_position = global_position.lerp(_mirror_target, k)
	_mirror_redraw_clock += delta
	if _mirror_redraw_clock >= 0.08:
		_mirror_redraw_clock = 0.0
		queue_redraw()


func _physics_process(delta: float) -> void:
	if mirror:
		return
	if not alive or not GameState.is_run_active():
		return
	if render_batched:
		_process_batched(delta)
		return
	# Above ~140 bodies the horde halves its update rate: each zombie moves on
	# every other physics tick with a doubled delta, so game time stays exact
	# while the per-frame script load drops by half. At 30 Hz updates the crowd
	# still reads as smooth.
	var stride := 1
	if game != null and is_instance_valid(game):
		stride = int(game.crowd_stride)
	if stride > 1:
		tick_phase = (tick_phase + 1) % stride
		if tick_phase != 0:
			return
		delta *= float(stride)
	time_alive += delta
	wobble_phase += delta * (6.0 if type_key == "runner" else 3.5)
	hit_flash = maxf(0.0, hit_flash - delta)
	slow_timer = maxf(0.0, slow_timer - delta)
	contact_cooldown = maxf(0.0, contact_cooldown - delta)
	if haste_timer > 0.0:
		haste_timer = maxf(0.0, haste_timer - delta)
		if haste_timer <= 0.0:
			haste_amount = 0.0
	if burn_timer > 0.0:
		burn_timer = maxf(0.0, burn_timer - delta)
		burn_tick -= delta
		if burn_tick <= 0.0:
			burn_tick = Balance.BURN_TICK_INTERVAL
			var tick_damage := burn_dps * Balance.BURN_TICK_INTERVAL
			_take_damage_internal(tick_damage, false, Vector2.ZERO, 0.0, true, "burn")
			if not alive:
				return
			# Fire damage is silent, so it reads as "does nothing". Show it as one
			# lump per second, and only on the burning bodies near the player.
			burn_number_accum += tick_damage
			burn_number_timer -= Balance.BURN_TICK_INTERVAL
			if burn_number_timer <= 0.0:
				burn_number_timer = Balance.BURN_NUMBER_INTERVAL
				if burn_number_accum >= 1.0 and _near_player(260.0):
					damaged.emit(self, burn_number_accum, false)
				burn_number_accum = 0.0
		if burn_timer <= 0.0:
			burn_dps = 0.0
	_tick_status(delta)
	if frozen_timer > 0.0:
		_redraw_if_due(delta)
		return
	if player == null or not is_instance_valid(player):
		return
	var to_player: Vector2 = player.global_position - global_position
	var dist := to_player.length()
	var dir := to_player / maxf(0.001, dist)
	if is_golden:
		# Golden zombies always run. They escape on a timer unless killed.
		var flee := -dir
		flee = flee.rotated(sin(time_alive * 2.0) * 0.35)
		_apply_move(flee * effective_speed(), delta)
		escape_timer -= delta
		if escape_timer <= 0.0:
			_escape()
			return
		_redraw_if_due(delta)
		return
	if behavior == "burrow":
		_process_burrow(dist, dir, delta)
		_redraw_if_due(delta)
		return
	if is_boss:
		if behavior == "boss_warden":
			_process_warden(dist, dir, delta)
		elif behavior == "boss_krampus":
			_process_krampus(dist, dir, delta)
		elif behavior == "boss_frost":
			_process_frost(dist, dir, delta)
		elif behavior == "boss_stag":
			_process_stag(dist, dir, delta)
		elif behavior == "boss_sovereign":
			_process_sovereign(dist, dir, delta)
		elif behavior == "boss_bellkeeper":
			_process_bellkeeper(dist, dir, delta)
		elif behavior == "boss_hollow_sun":
			_process_hollow_sun(dist, dir, delta)
		else:
			_process_boss(dist, dir, delta)
		_redraw_if_due(delta)
		return
	if behavior == "stalker":
		_process_stalker(dist, dir, delta)
		_update_shield_facing(delta)
		_contact_check(dist)
		_redraw_if_due(delta)
		return
	if behavior == "support" or behavior == "ward":
		_process_support(dist, dir, delta)
		_redraw_if_due(delta)
		return
	if behavior == "ranged":
		_process_ranged(dist, dir, delta)
	else:
		_apply_move(dir * effective_speed(), delta)
	_update_shield_facing(delta)
	_contact_check(dist)
	_redraw_if_due(delta)

## Batch-tier simulation: one cut-down branch that skips the decorative timers
## (wobble, burn tick and floating hit numbers) and the knockback math, while
## keeping movement, contact damage and every boss/spitter action intact. Those
## visuals are painted by the batch layer or hidden at this tier anyway.
func _process_batched(delta: float) -> void:
	var stride := 1
	if game != null and is_instance_valid(game):
		stride = int(game.crowd_stride)
	if stride > 1:
		tick_phase = (tick_phase + 1) % stride
		if tick_phase != 0:
			return
		delta *= float(stride)
	time_alive += delta
	hit_flash = maxf(0.0, hit_flash - delta)
	slow_timer = maxf(0.0, slow_timer - delta)
	contact_cooldown = maxf(0.0, contact_cooldown - delta)
	if haste_timer > 0.0:
		haste_timer = maxf(0.0, haste_timer - delta)
		if haste_timer <= 0.0:
			haste_amount = 0.0
	if burn_timer > 0.0:
		burn_timer = maxf(0.0, burn_timer - delta)
		burn_tick -= delta
		if burn_tick <= 0.0:
			burn_tick = Balance.BURN_TICK_INTERVAL
			_take_damage_internal(burn_dps * Balance.BURN_TICK_INTERVAL, false, Vector2.ZERO, 0.0, true, "burn")
			if not alive:
				return
	_tick_status(delta)
	if frozen_timer > 0.0:
		return
	if player == null or not is_instance_valid(player):
		return
	var to_player: Vector2 = player.global_position - global_position
	var dist := to_player.length()
	var dir := to_player / maxf(0.001, dist)
	if is_golden:
		var flee := -dir
		flee = flee.rotated(sin(time_alive * 2.0) * 0.35)
		_apply_move(flee * effective_speed(), delta)
		escape_timer -= delta
		if escape_timer <= 0.0:
			_escape()
		return
	if behavior == "burrow":
		_process_burrow(dist, dir, delta)
		return
	if is_boss:
		if behavior == "boss_warden":
			_process_warden(dist, dir, delta)
		elif behavior == "boss_krampus":
			_process_krampus(dist, dir, delta)
		elif behavior == "boss_frost":
			_process_frost(dist, dir, delta)
		elif behavior == "boss_stag":
			_process_stag(dist, dir, delta)
		elif behavior == "boss_sovereign":
			_process_sovereign(dist, dir, delta)
		else:
			_process_boss(dist, dir, delta)
		return
	if behavior == "stalker":
		_process_stalker(dist, dir, delta)
		_contact_check(dist)
		return
	if behavior == "support" or behavior == "ward":
		_process_support(dist, dir, delta)
		return
		return
	if behavior == "ranged":
		_process_ranged(dist, dir, delta)
	else:
		_apply_move(dir * effective_speed(), delta)
		_update_shield_facing(delta)
		_contact_check(dist)


func _process_ranged(dist: float, dir: Vector2, delta: float) -> void:
	var preferred := float(data.get("preferred_range", 300.0))
	var move_dir := Vector2.ZERO
	if dist < preferred * 0.72:
		move_dir = -dir
	elif dist > preferred * 1.08:
		move_dir = dir
	else:
		move_dir = dir.orthogonal() * strafe_dir * 0.55
	_apply_move(move_dir * effective_speed(), delta)
	spit_cooldown -= delta
	if spit_cooldown <= 0.0 and dist < float(data.get("ranged_range", 560.0)):
		spit_cooldown = float(data.get("ranged_cooldown", 2.4))
		var dmg := float(data.get("ranged_damage", 10.0)) * Balance.damage_scale(wave) * GameState.mod("enemy_damage")
		request_projectile.emit(global_position + dir * radius, dir, dmg, float(data.get("ranged_speed", 300.0)))

func _contact_check(dist: float) -> void:
	var touch_dist := radius + Balance.PLAYER_RADIUS + 3.0
	if dist > touch_dist:
		return
	if behavior == "exploder":
		_explode_self()
		return
	if contact_damage > 0.0 and contact_cooldown <= 0.0:
		# v1.8 S4: a downed survivor is no longer a target, so nothing bites
		# them while they wait to be revived. GameState.apply_hit() enforces it
		# too - this only avoids the pointless cooldown churn of the attempt.
		if _target_downed():
			return
		contact_cooldown = 0.25
		var hit_damage := contact_damage
		if modifier == "frenzied" and hp < max_hp * 0.5:
			hit_damage *= 1.0 + float(Balance.ELITE_MODIFIERS.get("frenzied", {}).get("frenzy_damage", 0.30))
		contact_player.emit(hit_damage, player)


## True when the survivor this zombie is chasing is down or out.
func _target_downed() -> bool:
	# v2.2: the body this zombie is chasing may be the remote survivor's. The
	# body node carries the survivor id; fall back to the local survivor for
	# the solo game where the body is the player node.
	var pid := int(player.get_meta("survivor_id", GameState.local_id)) if player != null and is_instance_valid(player) else GameState.local_id
	var p = GameState.player(pid)
	return p != null and (p.is_downed() or p.is_out())

func _update_shield_facing(delta: float) -> void:
	if shield_arc <= 0.0 or player == null or not is_instance_valid(player):
		return
	var to_player := player.global_position - global_position
	if to_player.length_squared() < 0.001:
		return
	var want := to_player.angle()
	var diff := wrapf(want - facing.angle(), -PI, PI)
	var step := clampf(diff, -shield_turn * delta, shield_turn * delta)
	facing = Vector2.from_angle(facing.angle() + step)

func _process_burrow(dist: float, dir: Vector2, delta: float) -> void:
	if burrowed:
		burrow_timer -= delta
		var to_target := burrow_target - global_position
		var step := minf(to_target.length(), speed * 1.6 * delta)
		if step > 0.0:
			global_position += to_target.normalized() * step
		_keep_out_of_player()
		if burrow_timer <= 0.0:
			_erupt()
		return
	burrow_cooldown -= delta
	if burrow_cooldown <= 0.0 and dist <= float(data.get("burrow_trigger", 280.0)):
		burrowed = true
		targetable = false
		burrow_timer = float(data.get("burrow_time", 1.15))
		burrow_warn = float(data.get("burrow_telegraph", 0.35))
		burrow_target = player.global_position
		AudioManager.play("boss_warning", 1.55, -12.0)
		queue_redraw()
		return
	_apply_move(dir * effective_speed(), delta)
	_contact_check(dist)

func _erupt() -> void:
	burrowed = false
	targetable = true
	burrow_cooldown = float(data.get("burrow_cooldown", 4.5))
	erupted.emit(global_position, erupt_radius)
	AudioManager.play("explosion", 1.35, -6.0)
	if player != null and is_instance_valid(player):
		if global_position.distance_to(player.global_position) <= erupt_radius + Balance.PLAYER_RADIUS:
			contact_player.emit(erupt_damage * Balance.damage_scale(wave) * GameState.mod("enemy_damage"), player)
	queue_redraw()

func _process_support(dist: float, dir: Vector2, delta: float) -> void:
	var preferred := float(data.get("preferred_range", 300.0))
	var move_dir := Vector2.ZERO
	if dist < preferred * 0.75:
		move_dir = -dir
	elif dist > preferred * 1.10:
		move_dir = dir
	else:
		move_dir = dir.orthogonal() * strafe_dir * 0.4
	_apply_move(move_dir * effective_speed(), delta)
	if type_key == "censer":
		ward_timer -= delta
		if ward_timer <= 0.0:
			ward_timer = 1.35
			censer_pulse.emit(global_position, float(data.get("aura_radius", 190.0)),
				float(data.get("aura_damage", 7.0)) * Balance.damage_scale(wave) * GameState.mod("enemy_damage"))
		return
	aura_timer -= delta
	if aura_timer <= 0.0:
		aura_timer = float(data.get("aura_tick", 0.5))
		aura_pulse.emit(global_position, float(data.get("aura_radius", 280.0)),
			float(data.get("aura_haste", 0.35)), 0.9)
	scream_cooldown -= delta
	if scream_cooldown <= 0.0:
		scream_cooldown = float(data.get("scream_cooldown", 6.0))
		pack_call.emit(global_position, int(data.get("pack_call", 3)), "")
		AudioManager.play("boss_warning", 1.75, -14.0)


func _process_stalker(dist: float, dir: Vector2, delta: float) -> void:
	match dash_state:
		"idle":
			var strafe := dir.orthogonal() * strafe_dir * 0.7
			var keep := Vector2.ZERO
			if dist < 240.0:
				keep = -dir
			elif dist > 360.0:
				keep = dir * 0.7
			_apply_move((keep + strafe) * effective_speed(), delta)
			dash_timer -= delta
			if dash_timer <= 0.0 and dist < 620.0:
				dash_state = "warn"
				dash_timer = float(data.get("dash_telegraph", 0.55))
				dash_dir = dir
				AudioManager.play("boss_warning", 1.75, -18.0)
				queue_redraw()
		"warn":
			dash_timer -= delta
			# Keep the painted lane pointed at the player until the very end.
			if dash_timer > 0.10:
				dash_dir = dash_dir.lerp(dir, clampf(delta * 7.0, 0.0, 1.0)).normalized()
			if dash_timer <= 0.0:
				dash_state = "dash"
				dash_timer = float(data.get("dash_time", 0.24))
				AudioManager.play("dash", 1.15, -8.0)
		"dash":
			dash_timer -= delta
			_apply_move(dash_dir * float(data.get("dash_speed", 720.0)) * GameState.mod("enemy_speed"), delta)
			_contact_check(dist)
			if dash_timer <= 0.0:
				dash_state = "idle"
				dash_timer = float(data.get("dash_cooldown", 3.2))
				queue_redraw()


func _process_bellkeeper(dist: float, dir: Vector2, delta: float) -> void:
	_apply_move(dir * effective_speed() * 0.58, delta)
	if max_hp > 0.0 and hp <= max_hp * 0.5:
		phase = 2
		ward_timer = minf(ward_timer, 1.0)
	toll_cooldown -= delta
	if toll_cooldown <= 0.0:
		toll_cooldown = (4.6 if phase == 1 else 3.4) * GameState.mod("boss_cooldown")
		var inner := 60.0 if phase == 1 else 90.0
		var outer := 540.0 if phase == 1 else 340.0
		ring_strike.emit(global_position, inner, outer, 42.0, 1.15,
			1.35, float(data.get("toll_damage", 22.0)) * Balance.damage_scale(wave) * GameState.mod("enemy_damage"))
		AudioManager.play("bell", 0.9, -4.0)
	summon_cooldown -= delta
	if summon_cooldown <= 0.0:
		summon_cooldown = (10.0 if phase == 1 else 7.5) * GameState.mod("boss_cooldown")
		summon_requested.emit("censer", 2 if phase == 1 else 3)
		AudioManager.play("boss_warning", 1.35, -10.0)
	if dist <= radius + Balance.PLAYER_RADIUS + 4.0 and contact_cooldown <= 0.0:
		contact_cooldown = 0.55
		contact_player.emit(contact_damage, player)


func _process_hollow_sun(dist: float, dir: Vector2, delta: float) -> void:
	var ratio := hp / maxf(1.0, max_hp)
	phase = 1 if ratio > 0.66 else (2 if ratio > 0.33 else 3)
	_apply_move(dir * effective_speed() * (0.55 + 0.08 * float(phase - 1)), delta)
	lane_volley_cooldown -= delta
	if lane_volley_cooldown <= 0.0:
		lane_volley_cooldown = (5.2 - 0.6 * float(phase)) * GameState.mod("boss_cooldown")
		# Three expanding rings, offset so the safe lane rotates between tolls.
		for k in 3:
			ring_strike.emit(global_position, 70.0 + 120.0 * float(k),
				460.0 + 120.0 * float(k), 34.0,
				0.65 + 0.30 * float(k), 1.10,
				float(data.get("sun_ring_damage", 18.0)) * Balance.damage_scale(wave) * GameState.mod("enemy_damage"))
		AudioManager.play("bell", 0.7, -3.0)
	volley_cooldown -= delta
	if volley_cooldown <= 0.0:
		volley_cooldown = (3.6 - 0.7 * float(phase)) * GameState.mod("boss_cooldown")
		var count := 8 + 4 * phase
		var dmg := float(data.get("sun_shot_damage", 10.0)) * Balance.damage_scale(wave) * GameState.mod("enemy_damage")
		for k in count:
			var a := TAU * float(k) / float(count) + time_alive * (0.35 + 0.12 * phase)
			request_projectile.emit(global_position, Vector2.from_angle(a), dmg, 280.0)
		AudioManager.play("shoot", 0.75, -8.0)
	summon_cooldown -= delta
	if summon_cooldown <= 0.0:
		summon_cooldown = (11.0 if phase < 3 else 8.0) * GameState.mod("boss_cooldown")
		summon_requested.emit("stalker", 2 if phase >= 2 else 1)
	if dist <= radius + Balance.PLAYER_RADIUS + 4.0 and contact_cooldown <= 0.0:
		contact_cooldown = 0.55
		contact_player.emit(contact_damage * (1.2 if phase == 3 else 1.0), player)

func _process_warden(dist: float, dir: Vector2, delta: float) -> void:
	_apply_move(dir * effective_speed() * 0.7, delta)
	lane_cooldown -= delta
	if lane_cooldown <= 0.0:
		lane_cooldown = float(data.get("lane_cooldown", 7.0)) * GameState.mod("boss_cooldown")
		lane_strike.emit(player.global_position,
			float(data.get("lane_telegraph", 1.5)),
			float(data.get("lane_duration", 3.0)),
			float(data.get("lane_damage", 16.0)) * Balance.damage_scale(wave) * GameState.mod("enemy_damage"),
			float(data.get("lane_width", 120.0)))
		AudioManager.play("boss_warning", 0.85, -10.0)
	if dist <= radius + Balance.PLAYER_RADIUS + 4.0 and contact_cooldown <= 0.0:
		contact_cooldown = 0.5
		contact_player.emit(contact_damage, player)

func _process_krampus(dist: float, dir: Vector2, delta: float) -> void:
	if telegraph_timer > 0.0:
		telegraph_timer -= delta
		if telegraph_timer <= 0.0:
			slam_attack.emit(telegraph_pos, slam_radius,
				slam_damage * Balance.damage_scale(wave) * GameState.mod("enemy_damage"))
		return
	_apply_move(dir * effective_speed() * 0.82, delta)
	slam_cooldown -= delta
	if slam_cooldown <= 0.0 and dist < 650.0:
		slam_cooldown = 4.2 * GameState.mod("boss_cooldown")
		telegraph_timer = slam_telegraph
		telegraph_pos = player.global_position
		AudioManager.play("boss_warning", 0.72, -3.0)
	summon_cooldown -= delta
	if summon_cooldown <= 0.0 and dist < 1100.0:
		summon_cooldown = float(data.get("summon_cooldown", 8.0)) * GameState.mod("boss_cooldown")
		pack_call.emit(global_position, int(data.get("summon_count", 4)), String(data.get("summon_type", "runner")))
		AudioManager.play("boss_warning", 1.35, -6.0)
	if dist <= radius + Balance.PLAYER_RADIUS + 4.0 and contact_cooldown <= 0.0:
		contact_cooldown = 0.4
		contact_player.emit(contact_damage, player)

func _process_frost(dist: float, dir: Vector2, delta: float) -> void:
	if telegraph_timer > 0.0:
		telegraph_timer -= delta
		if telegraph_timer <= 0.0:
			slam_attack.emit(telegraph_pos, slam_radius,
				slam_damage * Balance.damage_scale(wave) * GameState.mod("enemy_damage"))
		return
	_apply_move(dir * effective_speed() * 0.62, delta)
	lane_cooldown -= delta
	if lane_cooldown <= 0.0 and dist < 1000.0:
		lane_cooldown = float(data.get("lane_cooldown", 6.5)) * GameState.mod("boss_cooldown")
		lane_strike.emit(player.global_position,
			float(data.get("lane_telegraph", 1.4)),
			float(data.get("lane_duration", 2.6)),
			float(data.get("lane_damage", 18.0)) * Balance.damage_scale(wave) * GameState.mod("enemy_damage"),
			float(data.get("lane_width", 110.0)))
		AudioManager.play("boss_warning", 1.18, -8.0)
	volley_cooldown -= delta
	if volley_cooldown <= 0.0 and dist < 900.0:
		volley_cooldown = float(data.get("frost_volley_cooldown", 5.2)) * GameState.mod("boss_cooldown")
		var count := int(data.get("frost_volley", 3))
		var volley_damage := float(data.get("frost_volley_damage", 12.0)) * Balance.damage_scale(wave) * GameState.mod("enemy_damage")
		for i in count:
			var offset := (float(i) - float(count - 1) * 0.5) * 0.17
			request_projectile.emit(global_position + dir * radius, dir.rotated(offset),
				volley_damage, float(data.get("frost_volley_speed", 280.0)))
		AudioManager.play("boss_warning", 1.55, -12.0)
	# A close-range frost nova keeps melee builds honest.
	if dist < 230.0 and slam_cooldown <= 0.0:
		slam_cooldown = 5.4 * GameState.mod("boss_cooldown")
		telegraph_timer = 0.7
		telegraph_pos = global_position
		AudioManager.play("boss_warning", 0.80, -4.0)
	if dist <= radius + Balance.PLAYER_RADIUS + 4.0 and contact_cooldown <= 0.0:
		contact_cooldown = 0.45
		contact_player.emit(contact_damage, player)

func _process_stag(dist: float, dir: Vector2, delta: float) -> void:
	_apply_move(dir * effective_speed() * 0.78, delta)
	lane_cooldown -= delta
	if lane_cooldown <= 0.0 and dist < 1000.0:
		lane_cooldown = float(data.get("lane_cooldown", 6.0)) * GameState.mod("boss_cooldown")
		lane_strike.emit(player.global_position,
			float(data.get("lane_telegraph", 1.1)),
			float(data.get("lane_duration", 2.4)),
			float(data.get("lane_damage", 16.0)) * Balance.damage_scale(wave) * GameState.mod("enemy_damage"),
			float(data.get("lane_width", 100.0)))
		AudioManager.play("boss_warning", 1.05, -8.0)
	summon_cooldown -= delta
	if summon_cooldown <= 0.0 and dist < 1100.0:
		summon_cooldown = float(data.get("summon_cooldown", 9.0)) * GameState.mod("boss_cooldown")
		pack_call.emit(global_position, int(data.get("summon_count", 3)), String(data.get("summon_type", "runner")))
		AudioManager.play("boss_warning", 1.4, -7.0)
	if dist <= radius + Balance.PLAYER_RADIUS + 4.0 and contact_cooldown <= 0.0:
		contact_cooldown = 0.45
		contact_player.emit(contact_damage, player)

func _process_sovereign(dist: float, dir: Vector2, delta: float) -> void:
	phase = 2 if (max_hp > 0.0 and hp <= max_hp * 0.5) else 1
	_apply_move(dir * effective_speed() * (0.55 if phase == 1 else 0.68), delta)
	ring_cooldown -= delta
	if ring_cooldown <= 0.0 and dist < 1000.0:
		var ring_cd := float(data.get("ring_cooldown", 6.0))
		ring_cooldown = (ring_cd if phase == 1 else ring_cd * 0.78) * GameState.mod("boss_cooldown")
		ring_strike.emit(player.global_position,
			float(data.get("ring_inner", 0.0)),
			float(data.get("ring_outer", 230.0)),
			float(data.get("ring_band", 40.0)),
			float(data.get("ring_telegraph", 1.2)),
			float(data.get("ring_expand", 1.1)),
			float(data.get("ring_damage", 20.0)) * Balance.damage_scale(wave) * GameState.mod("enemy_damage"))
	volley_cooldown -= delta
	if volley_cooldown <= 0.0 and dist < 900.0:
		var volley_cd := float(data.get("volley_cooldown", 4.8))
		volley_cooldown = (volley_cd if phase == 1 else volley_cd * 0.8) * GameState.mod("boss_cooldown")
		var count := int(data.get("volley_count", 5)) + (2 if phase == 2 else 0)
		var volley_damage := float(data.get("volley_damage", 12.0)) * Balance.damage_scale(wave) * GameState.mod("enemy_damage")
		for i in count:
			var offset := (float(i) - float(count - 1) * 0.5) * float(data.get("volley_spread", 0.17))
			request_projectile.emit(global_position + dir * radius, dir.rotated(offset),
				volley_damage, float(data.get("volley_speed", 300.0)))
		AudioManager.play("shoot", 0.8, -8.0)
	summon_cooldown -= delta
	if summon_cooldown <= 0.0 and dist < 1100.0:
		summon_cooldown = float(data.get("summon_cooldown", 11.0)) * GameState.mod("boss_cooldown")
		summon_requested.emit(String(data.get("summon_type", "stalker")),
			int(data.get("summon_count", 2)) + (1 if phase == 2 else 0))
		AudioManager.play("boss_warning", 1.35, -10.0)
	if dist <= radius + Balance.PLAYER_RADIUS + 4.0 and contact_cooldown <= 0.0:
		contact_cooldown = 0.5
		contact_player.emit(contact_damage, player)

func _in_draw_range() -> bool:
	if is_boss:
		return true
	if player == null or not is_instance_valid(player):
		return true
	return global_position.distance_squared_to(player.global_position) <= Balance.DRAW_CULL_RANGE * Balance.DRAW_CULL_RANGE

func _redraw_if_due(delta: float) -> void:
	# Sway/health bars do not need 60 fps. Throttle by real time so 2x/3x/5x
	# speed does not multiply the redraw cost. Off-screen zombies draw nothing
	# until they re-enter the camera range. Batched bodies are painted by the
	# game's single batch layer, so they never queue a redraw at all.
	if render_batched:
		return
	redraw_clock += delta / maxf(0.01, Engine.time_scale)
	if redraw_clock < Balance.ZOMBIE_REDRAW_INTERVAL:
		return
	redraw_clock = 0.0
	if _in_draw_range():
		queue_redraw()

func _process_boss(dist: float, dir: Vector2, delta: float) -> void:
	if telegraph_timer > 0.0:
		telegraph_timer -= delta
		if telegraph_timer <= 0.0:
			slam_attack.emit(telegraph_pos, slam_radius, slam_damage * Balance.damage_scale(wave) * GameState.mod("enemy_damage"))
		return
	_apply_move(dir * effective_speed(), delta)
	slam_cooldown -= delta
	if slam_cooldown <= 0.0 and dist < 620.0:
		slam_cooldown = Balance.BOSS_SLAM_COOLDOWN * GameState.mod("boss_cooldown")
		telegraph_timer = slam_telegraph
		telegraph_pos = player.global_position
		AudioManager.play("boss_warning", 1.0)
	# Boss contact is heavier than normal contact.
	if dist <= radius + Balance.PLAYER_RADIUS + 4.0 and contact_cooldown <= 0.0:
		contact_cooldown = 0.4
		contact_player.emit(contact_damage, player)

func _apply_move(move: Vector2, delta: float) -> void:
	global_position += (move + knockback) * delta
	knockback = knockback.move_toward(Vector2.ZERO, 1400.0 * delta)
	_keep_out_of_player()
	var half := Balance.ARENA_SIZE * 0.5 - Vector2(24, 24)
	global_position.x = clampf(global_position.x, -half.x, half.x)
	global_position.y = clampf(global_position.y, -half.y, half.y)

func _keep_out_of_player() -> void:
	# Without this a zombie can walk into the exact player position, where the
	# direction to the player has no length and the aim vector flips every frame.
	if player == null or not is_instance_valid(player):
		return
	var min_dist := radius + Balance.PLAYER_RADIUS
	var offset := global_position - player.global_position
	var dist := offset.length()
	if dist >= min_dist:
		return
	var dir := offset / dist if dist > 0.001 else Vector2.from_angle(wobble_phase)
	global_position = player.global_position + dir * min_dist

func take_damage(amount: float, is_crit: bool, hit_dir: Vector2 = Vector2.ZERO,
		knockback_force: float = 0.0, source: String = "bullet", by_id: int = 0) -> bool:
	if not alive or not targetable:
		return false
	blocked_this_hit = false
	last_hitter = by_id
	_take_damage_internal(amount, is_crit, hit_dir, knockback_force, false, source)
	return not alive

func _take_damage_internal(amount: float, is_crit: bool, hit_dir: Vector2,
		knockback_force: float, quiet: bool, source: String = "bullet") -> void:
	if not alive or not targetable:
		return
	if source == "bullet" and shield_arc > 0.0 and shield_break_timer <= 0.0 and hit_dir.length_squared() > 0.001:
		var head_on := hit_dir.normalized().dot(facing) <= -cos(shield_arc * 0.5)
		if head_on:
			var sunder := float(GameState.stats.get("sunder", 0.0))
			if sunder <= 0.0:
				blocked_this_hit = true
				if not quiet:
					blocked.emit(self, hit_dir)
					AudioManager.play("shield", randf_range(0.95, 1.1), -8.0)
					hit_flash = 0.08
					if _in_draw_range():
						queue_redraw()
				return
			amount *= 1.0 + sunder * 0.35
	if breach_timer > 0.0:
		amount *= breach_vuln
	if frozen_timer > 0.0 and not is_boss:
		amount *= Balance.ABSOLUTE_ZERO_FROZEN_VULN
	if (elite or is_boss) and GameState.has_keystone("o14"):
		amount *= 1.20
	var dealt := minf(maxf(amount, 0.0), maxf(hp, 0.0))
	if source != "burn":
		last_hit_damage = dealt
		last_hit_was_crit = is_crit
		last_hit_source = source
	if dealt > 0.0:
		GameState.record_damage(source, dealt)
	hp -= maxf(0.01, amount)
	if not quiet:
		hit_flash = 0.15
		if _in_draw_range():
			queue_redraw()
			redraw_clock = 0.0
	if knockback_force > 0.0:
		knockback += hit_dir.normalized() * knockback_force
	if not quiet:
		damaged.emit(self, amount, is_crit)
		# Burn ticks are silent; otherwise every burning zombie would spam the
		# hit sound four times a second.
		AudioManager.play("hit", randf_range(0.9, 1.25), -6.0)
	# Only bosses have a listener, so only they pay for this signal per hit.
	if is_boss:
		health_changed.emit(self)
	if hp <= 0.0:
		_die()

func apply_burn(dps: float, duration: float) -> void:
	# Repeated hits stack the fire up to a cap, so fast weapons actually get
	# value out of burn instead of only refreshing the strongest single hit.
	var ignition := maxf(dps, 0.0)
	if burn_dps <= 0.0:
		burn_dps = ignition
		burn_number_accum = 0.0
		burn_number_timer = Balance.BURN_NUMBER_INTERVAL
		# Lighting a zombie up should land like a hit, not like a promise.
		if ignition > 0.0:
			_take_damage_internal(ignition * Balance.BURN_IGNITE_BURST, false, Vector2.ZERO, 0.0, false, "burn")
			if not alive:
				return
	else:
		var cap := maxf(ignition * Balance.BURN_MAX_STACK_MULT, burn_dps)
		burn_dps = minf(cap, burn_dps + ignition * Balance.BURN_STACK_FRACTION)
		# A weak hit must not keep a roaring fire alive forever, or one lucky
		# crit stack would burn a whole wave to the ground.
		if ignition >= burn_dps * Balance.BURN_REFRESH_RATIO:
			burn_timer = maxf(burn_timer, duration)
	if burn_tick <= 0.0:
		burn_tick = Balance.BURN_TICK_INTERVAL

func _near_player(range_px: float) -> bool:
	if player == null or not is_instance_valid(player):
		return false
	return global_position.distance_squared_to(player.global_position) <= range_px * range_px

func apply_slow(amount: float, duration: float) -> void:
	slow_amount = maxf(slow_amount, amount)
	slow_timer = maxf(slow_timer, duration)

## v2.5 Absolute Zero: every cold hit adds a chill stack. At the threshold a
## normal zombie freezes solid; a boss only takes a short deep chill instead.
func apply_cold(amount: float, duration: float, absolute_zero: bool = false) -> void:
	apply_slow(amount, duration)
	if not absolute_zero:
		return
	if is_boss:
		chill_stacks += 1
		chill_timer = Balance.ABSOLUTE_ZERO_CHILL_WINDOW
		if chill_stacks >= Balance.ABSOLUTE_ZERO_CHILL_STACKS:
			chill_stacks = 0
			apply_slow(Balance.ABSOLUTE_ZERO_BOSS_SLOW, Balance.ABSOLUTE_ZERO_BOSS_SLOW_TIME)
		return
	chill_stacks += 1
	chill_timer = Balance.ABSOLUTE_ZERO_CHILL_WINDOW
	if chill_stacks >= Balance.ABSOLUTE_ZERO_CHILL_STACKS:
		chill_stacks = 0
		frozen_timer = maxf(frozen_timer, Balance.ABSOLUTE_ZERO_FREEZE_TIME)
		if _in_draw_range():
			queue_redraw()

## v2.5 Breach Volley: the target takes bonus damage and its shield arc is
## disabled for a short window.
func apply_breach(vuln: float, vuln_time: float, shield_break_time: float) -> void:
	breach_vuln = maxf(breach_vuln, vuln)
	breach_timer = maxf(breach_timer, vuln_time)
	shield_break_timer = maxf(shield_break_timer, shield_break_time)
	if _in_draw_range():
		queue_redraw()

func _tick_status(delta: float) -> void:
	if chill_timer > 0.0:
		chill_timer = maxf(0.0, chill_timer - delta)
		if chill_timer <= 0.0:
			chill_stacks = 0
	if frozen_timer > 0.0:
		frozen_timer = maxf(0.0, frozen_timer - delta)
	if breach_timer > 0.0:
		breach_timer = maxf(0.0, breach_timer - delta)
		if breach_timer <= 0.0:
			breach_vuln = 1.0
	if shield_break_timer > 0.0:
		shield_break_timer = maxf(0.0, shield_break_timer - delta)

func apply_haste(amount: float, duration: float) -> void:
	haste_amount = maxf(haste_amount, amount)
	haste_timer = maxf(haste_timer, duration)

func _die() -> void:
	if not alive:
		return
	var was_frozen := frozen_timer > 0.0 and not is_boss
	var shatter_pos := global_position
	var shatter_damage := last_hit_damage
	var shatter_by := last_hitter
	# Mark the body dead before the shatter fires: the blast queries the grid
	# and must never hit (or re-kill) the zombie that just shattered.
	alive = false
	targetable = false
	if was_frozen:
		shatter_requested.emit(shatter_pos, shatter_damage, shatter_by)
	if type_key == "censer" and not explosion_done:
		explosion_done = true
		explosion_requested.emit(global_position, float(data.get("explode_radius", 110.0)),
			float(data.get("explode_damage", 20.0)) * Balance.damage_scale(wave) * GameState.mod("enemy_damage"))
	hidden_entity = true
	visible = false
	set_physics_process(false)
	died.emit(self)

func _explode_self() -> void:
	if not alive or explosion_done:
		return
	explosion_done = true
	explosion_requested.emit(global_position, float(data.get("explode_radius", 110.0)),
		float(data.get("explode_damage", 30.0)) * Balance.damage_scale(wave) * GameState.mod("enemy_damage"))
	_die()

func _escape() -> void:
	if not alive:
		return
	alive = false
	targetable = false
	hidden_entity = true
	visible = false
	set_physics_process(false)
	escaped.emit(self)

# ---------------------------------------------------------------------------
# DRAWING
# ---------------------------------------------------------------------------
## v2.5 status visuals: frozen ice shell and the Breach Volley mark.
func _draw_status_fx(wob: Vector2) -> void:
	if frozen_timer > 0.0:
		draw_circle(wob, radius + 2.0, Color(0.55, 0.85, 1.0, 0.26))
		draw_arc(wob, radius + 3.0, 0.0, TAU, 18, Color(0.82, 0.96, 1.0, 0.85), 2.0)
		for i in 6:
			var ang := TAU * float(i) / 6.0 + 0.3
			var p1 := wob + Vector2.from_angle(ang) * (radius * 0.35)
			var p2 := wob + Vector2.from_angle(ang) * (radius + 5.0)
			draw_line(p1, p2, Color(0.86, 0.97, 1.0, 0.7), 1.5)
	if breach_timer > 0.0:
		draw_arc(wob, radius + 6.0, -0.9, 0.9, 8, Color(1.0, 0.62, 0.42, 0.9), 2.0)
		draw_line(wob + Vector2(-radius * 0.5, -radius * 0.5),
			wob + Vector2(radius * 0.5, radius * 0.5), Color(1.0, 0.62, 0.42, 0.55), 1.5)

func _draw() -> void:
	if not alive:
		return
	if render_batched and not is_boss:
		return
	if dash_state == "warn":
		var f := 1.0 - clampf(dash_timer / maxf(0.01, float(data.get("dash_telegraph", 0.55))), 0.0, 1.0)
		draw_line(Vector2.ZERO, dash_dir * 620.0, Color(0.92, 0.35, 0.38, 0.12 + 0.22 * f), 3.0)
		draw_circle(dash_dir * 620.0, 9.0, Color(1.0, 0.45, 0.4, 0.45 + 0.35 * f))
	if type_key == "censer":
		draw_circle(Vector2.ZERO, float(data.get("aura_radius", 190.0)) * 0.5,
			Color(0.45, 0.95, 0.55, 0.035))
	if burrowed:
		# A dust mound tells the player where the eruption will happen.
		draw_circle(Vector2.ZERO, radius * 0.78, Color(0.30, 0.22, 0.15, 0.78))
		draw_arc(Vector2.ZERO, radius + 4.0, 0.0, TAU, 24, Color(0.62, 0.47, 0.32, 0.7), 2.0)
		if burrow_timer <= burrow_warn:
			var frac := clampf(1.0 - burrow_timer / maxf(0.01, burrow_warn), 0.0, 1.0)
			draw_circle(Vector2.ZERO, erupt_radius, Color(1.0, 0.55, 0.2, 0.08 + 0.12 * frac))
			draw_arc(Vector2.ZERO, erupt_radius * (0.4 + 0.6 * frac), 0.0, TAU, 32,
				Color(1.0, 0.7, 0.3, 0.85), 3.0)
		return
	if Art == null or Art.zombie_atlas == null:
		# No baked art (texture baking unavailable): draw the vector shapes.
		EntityArt.zombie_shadow(self, radius)
		EntityArt.zombie_shape(self, shape, radius, color)
		_draw_santa_hat(Vector2.ZERO)
		_draw_status_fx(Vector2.ZERO)
		return
	var region := Art.zombie_region(type_key, elite)
	if region.size.x <= 0.0:
		return
	var wob := Vector2(sin(wobble_phase) * radius * 0.125, 0.0)
	var tint := Color.WHITE
	if hit_flash > 0.0:
		# Bright enough to read as a white flash, dim enough to keep outlines.
		tint = Color(1.62, 1.62, 1.62)
	if frozen_timer > 0.0:
		tint = tint.lerp(Color(0.62, 0.88, 1.0), 0.55)
	# The whole creature (shadow, aura, body) is one baked atlas quad.
	var q := Art.zombie_quad(radius)
	draw_texture_rect_region(Art.zombie_atlas, Rect2(wob - Vector2(q, q) * 0.5, Vector2(q, q)), region, tint)
	_draw_santa_hat(wob)
	_draw_status_fx(wob)
	# Burn flames.
	if burn_timer > 0.0:
		var fh := radius * 1.7
		var fw := fh * (Art.FLAME_TILE.size.x / Art.FLAME_TILE.size.y)
		draw_texture_rect_region(Art.prop_atlas,
			Rect2(wob + Vector2(-fw * 0.5, -radius * 0.85 - fh * 0.5), Vector2(fw, fh)),
			Art.FLAME_TILE, Color.WHITE)
	# Slow ring.
	if slow_timer > 0.0:
		var rs := (radius + 3.0) / 27.0 * 64.0
		draw_texture_rect_region(Art.prop_atlas, Rect2(wob - Vector2(rs, rs) * 0.5, Vector2(rs, rs)),
			Art.RING_TILE, Color.WHITE)
	# Shield plate: the arc follows the part of the body that blocks bullets.
	if shield_arc > 0.0:
		var a0 := facing.angle() - shield_arc * 0.5
		var a1 := facing.angle() + shield_arc * 0.5
		if shield_break_timer > 0.0:
			for i in 3:
				var t0 := a0 + (a1 - a0) * (float(i) * 2.0 + 0.2) / 6.0
				var t1 := a0 + (a1 - a0) * (float(i) * 2.0 + 1.0) / 6.0
				draw_arc(wob, radius + 2.0, t0, t1, 5, Color(0.78, 0.86, 0.95, 0.45), 4.0)
		else:
			draw_arc(wob, radius + 2.0, a0, a1, 20, Color(0.78, 0.86, 0.95, 0.9), 5.0)
			draw_arc(wob, radius + 5.0, a0, a1, 20, Color(1.0, 1.0, 1.0, 0.4), 1.5)
	# Elite modifier marker.
	if modifier != "":
		var mod: Dictionary = Balance.ELITE_MODIFIERS.get(modifier, {})
		var mc := Color(mod.get("color", "#ffcf40"))
		match String(mod.get("ring", "")):
			"spikes":
				for i in 5:
					var ang := -PI * 0.5 + TAU * float(i) / 5.0 + time_alive * 0.6
					var p1 := Vector2.from_angle(ang) * (radius + 3.0)
					var p2 := Vector2.from_angle(ang + 0.20) * (radius + 13.0)
					var p3 := Vector2.from_angle(ang - 0.20) * (radius + 13.0)
					draw_colored_polygon([p1, p2, p3], mc)
			"hex":
				var pts: Array = []
				for i in 6:
					pts.append(Vector2.from_angle(TAU * float(i) / 6.0 + time_alive * 0.5) * (radius + 9.0))
				pts.append(pts[0])
				draw_polyline(pts, Color(mc, 0.8), 2.5)
			"frenzy":
				var hot := hp < max_hp * 0.5
				var pts2: Array = []
				for i in 9:
					var rr := radius + (10.0 if i % 2 == 0 else 5.0)
					pts2.append(Vector2.from_angle(TAU * float(i) / 9.0 + time_alive * (2.2 if hot else 0.7)) * rr)
				pts2.append(pts2[0])
				draw_polyline(pts2, Color(mc, 0.9 if hot else 0.45), 2.0)
	# HP bar.
	if hp < max_hp or elite or is_boss or is_golden:
		var w := maxf(30.0, radius * 2.0)
		var y := -radius - 13.0
		draw_rect(Rect2(wob + Vector2(-w * 0.5, y), Vector2(w, 5)), Color(0, 0, 0, 0.65))
		draw_rect(Rect2(wob + Vector2(-w * 0.5, y), Vector2(w * clampf(hp / max_hp, 0.0, 1.0), 5)),
			Color("#ff5c5c") if not is_golden else Color("#ffd43b"))
	# Golden escape ring.
	if is_golden:
		var total := GameState.golden_escape_seconds(float(data.get("escape_time", 7.0)))
		var frac := clampf(escape_timer / maxf(0.01, total), 0.0, 1.0)
		draw_arc(Vector2.ZERO, radius + 12.0, -PI * 0.5, -PI * 0.5 + TAU * frac, 30, Color(1, 0.85, 0.2, 0.65), 3.0)
		draw_circle(Vector2(0, -radius - 24), 3.0, Color(1, 0.9, 0.4, 0.8))
	# Boss slam telegraph drawn in world space relative to the boss node.
	if is_boss and telegraph_timer > 0.0:
		var local := telegraph_pos - global_position
		var frac := clampf(telegraph_timer / maxf(0.01, slam_telegraph), 0.0, 1.0)
		var tc := Color(0.45, 0.85, 1.0) if type_key == "frost_king" else Color(1.0, 0.2, 0.15)
		draw_circle(local, slam_radius, Color(tc.r, tc.g, tc.b, 0.10 + 0.10 * (1.0 - frac)))
		draw_arc(local, slam_radius, 0, TAU, 40, Color(tc.r, tc.g, tc.b, 0.7), 3.0)
		draw_arc(local, slam_radius * frac, 0, TAU, 40, Color(1.0, 0.8, 0.3, 0.9), 4.0)

func _draw_santa_hat(c: Vector2) -> void:
	if not has_hat:
		return
	var r := radius
	var brim_y := -r * 0.98
	var red := Color("#d90429")
	var trim := Color("#f8f9fa")
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-r * 0.56, brim_y), c + Vector2(-r * 0.10, brim_y - r * 0.68),
		c + Vector2(r * 0.26, brim_y - r * 0.34), c + Vector2(r * 0.56, brim_y),
	]), red)
	draw_line(c + Vector2(-r * 0.60, brim_y), c + Vector2(r * 0.60, brim_y), trim, maxf(2.0, r * 0.15))
	draw_circle(c + Vector2(r * 0.30, brim_y - r * 0.42), maxf(2.0, r * 0.10), trim)
	draw_circle(c + Vector2(-r * 0.10, brim_y - r * 0.68), maxf(1.6, r * 0.075), trim)