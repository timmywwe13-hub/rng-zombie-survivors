extends Node2D
## XP GEM - pooled pickup. Sits on the floor until the player's pickup radius
## reaches it, then accelerates inward.

signal collected(gem)

var game: Node = null
var net_id := 0
var value := 1
var tier := 0
var active := false
var magnet := false
var speed := 60.0
var bob := 0.0
var life := 0.0
var color := Color("#5ac8fa")
var radius := 6.0
var redraw_clock := 0.0
var tick_phase := 0

func _ready() -> void:
	z_index = 4
	set_physics_process(false)

func setup(p_value: int, p_tier: int, game_ref: Node, p_net_id := 0) -> void:
	game = game_ref
	net_id = p_net_id
	value = maxi(1, p_value)
	tier = clampi(p_tier, 0, Balance.XP_GEM_TIERS.size() - 1)
	var t: Dictionary = Balance.XP_GEM_TIERS[tier]
	color = Color(t.color)
	radius = float(t.radius)
	active = true
	magnet = false
	speed = 60.0
	life = 0.0
	bob = randf() * TAU
	redraw_clock = 0.0
	visible = true
	scale = Vector2.ONE
	set_physics_process(true)
	queue_redraw()

func _physics_process(delta: float) -> void:
	if not active or not GameState.is_run_active():
		return
	var stride := 1
	if game != null and is_instance_valid(game):
		stride = maxi(1, int(game.pickup_stride))
	if stride > 1:
		tick_phase = (tick_phase + 1) % stride
		if tick_phase != 0:
			return
		delta *= float(stride)
	life += delta
	bob += delta * 3.0
	if life > Balance.GEM_LIFETIME:
		_retire(true)
		return
	if game == null or not is_instance_valid(game):
		return
	# v2.2 co-op: a gem is pulled by whichever survivor's pickup radius reaches
	# it first (solo: just the local player, unchanged).
	var target: Node2D = null
	var target_dist := INF
	if game.has_method("nearest_survivor_body"):
		target = game.nearest_survivor_body(global_position)
		if target != null:
			target_dist = global_position.distance_to(target.global_position)
	var player: Node2D = target if target != null else game.player
	if player == null or not is_instance_valid(player):
		return
	var dist := global_position.distance_to(player.global_position)
	if not magnet and dist <= float(GameState.stats.get("pickup_radius", 70.0)):
		magnet = true
		queue_redraw()
	if magnet:
		speed = minf(Balance.GEM_MAGNET_SPEED, speed + 2400.0 * delta)
		var chase: Node2D = player
		if game.has_method("nearest_survivor_body"):
			var nb = game.nearest_survivor_body(global_position)
			if nb != null:
				chase = nb
		global_position = global_position.move_toward(chase.global_position, speed * delta)
		if dist <= Balance.GEM_COLLECT_RADIUS:
			collected.emit(self)
			_retire(false)
			return
	redraw_clock += delta / maxf(0.01, Engine.time_scale)
	if redraw_clock >= Balance.PICKUP_REDRAW_INTERVAL:
		redraw_clock = 0.0
		queue_redraw()

## Gems scattered across a 4600 px arena are mostly off-screen. Skipping their
## draw keeps a late-wave floor littered with XP from costing draw calls.
func _outside_cull() -> bool:
	if game == null or not is_instance_valid(game):
		return false
	var p: Node2D = game.player
	if game.has_method("nearest_survivor_body"):
		var nb = game.nearest_survivor_body(global_position)
		if nb != null:
			p = nb
	if p == null or not is_instance_valid(p):
		return false
	var low := bool(game.batch_render)
	var range := Balance.GEM_CULL_RANGE_LOW_END if (low or GameState.is_low_end()) else Balance.GEM_CULL_RANGE
	return global_position.distance_squared_to(p.global_position) > range * range


func _retire(expired: bool) -> void:
	active = false
	visible = false
	set_physics_process(false)
	if game != null and game.has_method("release_gem"):
		game.release_gem(self)

func _draw() -> void:
	if game != null and is_instance_valid(game) and bool(game.batch_render):
		return
	if not magnet and _outside_cull():
		return
	if Art == null or Art.prop_atlas == null:
		draw_circle(Vector2(0, sin(bob) * 2.5), radius, color)
		return
	var bob_y := sin(bob) * 2.5
	var tint := Color(1.15, 1.15, 1.15) if magnet else Color.WHITE
	draw_texture_rect_region(Art.prop_atlas,
		Rect2(-Art.GEM_TILES[0].size * 0.5 + Vector2(0, bob_y), Art.GEM_TILES[0].size),
		Art.gem_region(tier), tint)
