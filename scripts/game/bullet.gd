extends Node2D
## BULLET - pooled projectile for both the player and Spitters.
## Friendly bullets use the spatial grid for hit detection and support pierce,
## ricochet, crit, explosive, burn, slow and chain lightning.
## Rendering is one rotated baked quad from the Art cache.

signal expired(bullet)

var game: Node = null
## Stable id for the whole run (v1.8 S3); set by whichever setup_* ran.
var net_id := 0
## The survivor who fired this bullet, so the kill is credited to them.
## 0 means the local player (solo, or the host's own shots).
var owner_id := 0
var hostile := false
var alive := false
var velocity := Vector2.ZERO
var speed := 700.0
var damage := 10.0
var is_crit := false
var pierce_left := 0
var ricochet_left := 0
var explosive := 0.0
var burn_dps := 0.0
var slow_amount := 0.0
var life := 0.0
var range_left := 450.0
var color := Color("#ffd166")
var cryo := 0
var railgun := false
## v2.5 evolutions: Absolute Zero cold, Carpet Bomb blasts, Breach Volley bolts.
var absolute_zero := false
var carpet := false
var breach := false
var render_batched := false

var _hits: Array = []
var _cand: Array = []
## Cached per-shot data: the simulation tick is the hottest loop in the game, so
## grid access, direction and callback flags are resolved once at spawn.
var _dir := Vector2.RIGHT
var _grid = null
var _has_burst := false
var _has_on_hit := false
var _has_chain := false
var _has_cryo := false
var _has_explode := false

func _ready() -> void:
	z_index = 12
	set_physics_process(false)

func setup_friendly(origin: Vector2, dir: Vector2, stats: Dictionary, game_ref: Node, p_net_id := 0, p_owner := 0) -> void:
	game = game_ref
	net_id = p_net_id
	# Which survivor fired this. A bullet is the only thing that knows, at the
	# moment a zombie dies, who earned the kill - so the credit has to ride on
	# the bullet or every kill banks to whoever is simulating.
	owner_id = p_owner
	hostile = false
	alive = true
	_hits = []
	damage = float(stats.get("damage", damage))
	# Critical rolls decide damage, so they come from the run's gameplay stream.
	# A bare randf() here would break same-seed reproducibility.
	is_crit = (GameState.sim_rng.randf() if GameState.sim_rng != null else randf()) < float(stats.crit_chance)
	if is_crit:
		damage *= float(stats.crit_mult)
	speed = float(stats.bullet_speed)
	_dir = dir.normalized()
	velocity = _dir * speed
	pierce_left = int(stats.pierce)
	ricochet_left = int(stats.ricochet)
	explosive = float(stats.explosive)
	burn_dps = float(stats.burn)
	slow_amount = float(stats.slow)
	cryo = int(stats.get("cryo", 0))
	railgun = bool(stats.get("evolve_railgun", false))
	absolute_zero = bool(stats.get("evolve_absolute_zero", false))
	carpet = bool(stats.get("evolve_carpet_bomb", false))
	breach = bool(stats.get("evolve_breach_volley", false))
	if railgun:
		pierce_left = maxi(pierce_left, 8)
		damage *= 1.18
		speed *= 1.18
		range_left = float(stats.get("range", 450.0)) * 1.35 + 80.0
	else:
		range_left = float(stats.get("range", 450.0)) * 1.15 + 40.0
	if breach:
		damage *= Balance.BREACH_DAMAGE_MULT
		pierce_left += Balance.BREACH_PIERCE_BONUS
		speed *= Balance.BREACH_SPEED_MULT
		velocity = _dir * speed
		range_left *= Balance.BREACH_RANGE_MULT
	life = Balance.BULLET_LIFETIME
	color = Color("#ff9f6b") if breach else (Color("#7dd3fc") if railgun else (Color("#ffe066") if is_crit else Color("#fff1a8")))
	_cache_game_calls()
	global_position = origin
	visible = true
	set_physics_process(true)
	queue_redraw()

func setup_hostile(origin: Vector2, dir: Vector2, dmg: float, spd: float, game_ref: Node, p_net_id := 0) -> void:
	net_id = p_net_id
	game = game_ref
	hostile = true
	alive = true
	_hits = []
	damage = dmg
	is_crit = false
	speed = spd
	_dir = dir.normalized()
	velocity = _dir * speed
	pierce_left = 0
	ricochet_left = 0
	explosive = 0.0
	burn_dps = 0.0
	slow_amount = 0.0
	cryo = 0
	railgun = false
	absolute_zero = false
	carpet = false
	breach = false
	range_left = 1200.0
	life = 3.0
	color = Color("#c084fc")
	_cache_game_calls()
	global_position = origin
	visible = true
	set_physics_process(true)
	queue_redraw()

## Resolve every per-shot capability once. has_method() inside the collision
## loop was measurable at 200 zombies x hundreds of bullets per second.
func _cache_game_calls() -> void:
	_grid = null
	_has_burst = false
	_has_on_hit = false
	_has_chain = false
	_has_cryo = false
	_has_explode = false
	if game == null or not is_instance_valid(game):
		return
	if not ("grid" in game):
		return
	_grid = game.grid
	_has_burst = game.has_method("spawn_burst")
	_has_on_hit = game.has_method("on_bullet_hit")
	_has_chain = game.has_method("try_chain")
	_has_cryo = game.has_method("cryo_burst")
	_has_explode = game.has_method("explode_at")


func _physics_process(delta: float) -> void:
	if not alive:
		return
	if not GameState.is_run_active():
		_retire()
		return
	life -= delta
	global_position += velocity * delta
	range_left -= speed * delta
	if life <= 0.0 or range_left <= 0.0:
		_retire()
		return
	if hostile:
		_check_player_hit()
	else:
		_check_zombie_hits()

func _check_player_hit() -> void:
	if game == null or not is_instance_valid(game):
		_retire()
		return
	var player: Node2D = game.player
	if player == null or not is_instance_valid(player):
		return
	var hit_radius := Balance.PLAYER_RADIUS + 6.0
	if global_position.distance_squared_to(player.global_position) <= hit_radius * hit_radius:
		if player.has_method("try_take_damage"):
			player.try_take_damage(damage)
		if _has_burst:
			game.spawn_burst(global_position, color, 4, 90.0)
		_retire()

func _check_zombie_hits() -> void:
	if game == null or not is_instance_valid(game):
		_retire()
		return
	# Each bullet owns its candidate buffer: an explosion fired from inside this
	# loop re-enters the grid, so a shared array would be clobbered mid-iteration.
	var reach := Balance.BULLET_HIT_RADIUS + 22.0
	if _grid != null:
		_grid.query_circle_into(global_position, reach, _cand)
	else:
		_cand = game.query_zombies(global_position, reach)
	if _cand.is_empty():
		return
	for z in _cand:
		if z == null or not is_instance_valid(z) or not z.alive:
			continue
		if not bool(z.targetable):
			continue
		if z in _hits:
			continue
		var hit_r: float = z.radius + Balance.BULLET_HIT_RADIUS
		if global_position.distance_squared_to(z.global_position) > hit_r * hit_r:
			continue
		_hits.append(z)
		var hit_dir := _dir
		if breach:
			z.apply_breach(Balance.BREACH_VULN, Balance.BREACH_VULN_TIME, Balance.BREACH_SHIELD_BREAK_TIME)
		z.take_damage(damage, is_crit, hit_dir, 150.0 if not z.is_boss else 18.0, "bullet", owner_id)
		if bool(z.blocked_this_hit):
			if _has_burst:
				game.spawn_burst(global_position, Color("#dbeafe"), 3, 120.0)
			_retire()
			return
		if cryo > 0 and _has_cryo:
			game.cryo_burst(global_position, cryo)
		if _has_on_hit:
			game.on_bullet_hit(z, damage, is_crit, global_position)
		if burn_dps > 0.0:
			var burn := burn_dps + damage * Balance.BURN_HIT_DAMAGE_FRACTION
			z.apply_burn(burn, Balance.BURN_DURATION)
		if slow_amount > 0.0:
			z.apply_cold(slow_amount, Balance.SLOW_DURATION, absolute_zero)
		if explosive > 0.0:
			var radius := Balance.EXPLOSION_BASE_RADIUS + Balance.EXPLOSION_RADIUS_PER_POWER * explosive
			var blast := damage * Balance.EXPLOSION_DAMAGE_FRACTION * (1.0 + explosive * 0.35)
			if _has_explode:
				game.explode_at(global_position, radius, blast, z, 0, carpet)
		if _has_chain:
			game.try_chain(z, damage * Balance.CHAIN_DAMAGE_FRACTION, _hits)
		if pierce_left > 0:
			pierce_left -= 1
			color = color.lightened(0.1)
			queue_redraw()
			continue
		if ricochet_left > 0:
			var next: Node2D = game.get_nearest_zombie_excluding(global_position, Balance.RICOCHET_RANGE, _hits)
			if next != null:
				ricochet_left -= 1
				_dir = (next.global_position - global_position).normalized()
				velocity = _dir * speed
				range_left = maxf(range_left, Balance.RICOCHET_RANGE * 0.75)
				color = color.lerp(Color("#96f2d7"), 0.35)
				queue_redraw()
				return
		_retire()
		return

func _retire() -> void:
	if not alive:
		return
	alive = false
	visible = false
	set_physics_process(false)
	expired.emit(self)

func _draw() -> void:
	if game != null and is_instance_valid(game) and bool(game.batch_render):
		return
	if not alive:
		return
	if Art == null or Art.prop_atlas == null:
		draw_circle(Vector2.ZERO, 4.0 if hostile else 3.0, color)
		return
	# One baked quad, rotated to match the travel direction.
	var ang := velocity.angle()
	draw_set_transform(Vector2.ZERO, ang, Vector2.ONE)
	draw_texture_rect_region(Art.prop_atlas, Rect2(-20.0, -11.0, 40.0, 22.0),
		Art.bullet_region(hostile, is_crit), Color.WHITE)
	if railgun:
		draw_line(Vector2(-24, 0), Vector2(24, 0), Color(0.55, 0.85, 1.0, 0.75), 1.6)
		draw_circle(Vector2.ZERO, 2.4, Color(0.85, 0.96, 1.0, 0.95))
	if breach:
		draw_line(Vector2(-18, 0), Vector2(18, 0), Color(1.0, 0.62, 0.42, 0.8), 1.6)
		draw_circle(Vector2.ZERO, 2.2, Color(1.0, 0.85, 0.7, 0.95))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)