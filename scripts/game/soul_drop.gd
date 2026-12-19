extends Node2D
## SOUL DROP - a small live Soul pickup. Flies to the player inside a generous
## magnet radius and adds to the run's Soul counter when collected.

signal collected(drop)

var game: Node = null
var net_id := 0
var value := 1.0
var active := false
var magnet := false
var speed := 40.0
var bob := 0.0
var life := 0.0
var redraw_clock := 0.0
var tick_phase := 0

func _ready() -> void:
	z_index = 4
	set_physics_process(false)

func setup(p_value: float, game_ref: Node, p_net_id := 0) -> void:
	game = game_ref
	net_id = p_net_id
	value = maxf(0.1, p_value)
	active = true
	magnet = false
	speed = 40.0
	life = 0.0
	bob = randf() * TAU
	redraw_clock = 0.0
	visible = true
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
	bob += delta * 4.0
	if life > 60.0:
		_retire()
		return
	if game == null or not is_instance_valid(game):
		return
	var player: Node2D = game.player
	if game.has_method("nearest_survivor_body"):
		var nb = game.nearest_survivor_body(global_position)
		if nb != null:
			player = nb
	if player == null or not is_instance_valid(player):
		return
	var dist := global_position.distance_to(player.global_position)
	var magnet_radius := float(GameState.stats.get("pickup_radius", 70.0)) * 1.4
	if not magnet and dist <= magnet_radius:
		magnet = true
	if magnet:
		speed = minf(850.0, speed + 1900.0 * delta)
		var chase: Node2D = player
		if game.has_method("nearest_survivor_body"):
			var nb2 = game.nearest_survivor_body(global_position)
			if nb2 != null:
				chase = nb2
		global_position = global_position.move_toward(chase.global_position, speed * delta)
		if dist <= 20.0:
			collected.emit(self)
			_retire()
			return
	redraw_clock += delta / maxf(0.01, Engine.time_scale)
	if redraw_clock >= Balance.PICKUP_REDRAW_INTERVAL:
		redraw_clock = 0.0
		queue_redraw()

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


func _retire() -> void:
	active = false
	visible = false
	set_physics_process(false)
	if game != null and game.has_method("release_soul"):
		game.release_soul(self)

func _draw() -> void:
	if game != null and is_instance_valid(game) and bool(game.batch_render):
		return
	if not magnet and _outside_cull():
		return
	if Art == null or Art.prop_atlas == null:
		draw_circle(Vector2(0, sin(bob) * 3.0), 6.0, Color("#ffd43b"))
		return
	var c := Vector2(0, sin(bob) * 3.0)
	var half := Art.SOUL_TILE.size * 0.5
	draw_texture_rect_region(Art.prop_atlas, Rect2(c - half, Art.SOUL_TILE.size),
		Art.SOUL_TILE, Color.WHITE)
