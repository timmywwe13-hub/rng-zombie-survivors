extends Control
## SNOWFALL - a light, screen-space winter overlay for gameplay.
## Purely cosmetic, mouse-transparent, and paused with the rest of the world.

var flakes: Array = []
var t := 0.0
var amount := 0.55

func setup(density: float) -> void:
	amount = clampf(density, 0.0, 1.0)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = -20
	_seed_flakes()
	set_process(true)

func _seed_flakes() -> void:
	flakes.clear()
	var count := int(46.0 + 70.0 * amount)
	for i in count:
		flakes.append({
			"x": randf(), "y": randf(),
			"r": randf_range(0.8, 2.6),
			"speed": randf_range(18.0, 52.0),
			"drift": randf_range(0.2, 0.9),
			"phase": randf() * TAU,
		})

func _process(delta: float) -> void:
	if not Seasonal.is_active():
		hide()
		return
	# Cosmetic only: on the performance tier the snow is the first thing to go.
	# It costs one draw command per flake every frame, which is real money on a
	# weak GPU and buys nothing for survival.
	if int(GameState.render_tier) >= 2 or GameState.is_low_end() or GameState.reduced_motion():
		if visible:
			hide()
		return
	t += delta
	show()
	for f in flakes:
		f["y"] = float(f.y) + float(f.speed) * delta / maxf(1.0, size.y)
		f["x"] = float(f.x) + sin(t * float(f.drift) + float(f.phase)) * delta * 0.006
		if float(f.y) > 1.04:
			f["y"] = -0.04
			f["x"] = randf()
		if float(f.x) > 1.04:
			f["x"] = -0.04
		elif float(f.x) < -0.04:
			f["x"] = 1.04
	queue_redraw()

func _draw() -> void:
	var s := size
	if s.x <= 1.0 or s.y <= 1.0:
		s = get_viewport_rect().size
	for f in flakes:
		var p := Vector2(float(f.x) * s.x, float(f.y) * s.y)
		var a := 0.25 + 0.35 * float(f.r) / 2.6
		draw_circle(p, float(f.r), Color(0.92, 0.97, 1.0, a))
		if float(f.r) > 2.2:
			draw_circle(p, float(f.r) * 2.1, Color(0.80, 0.93, 1.0, 0.05))
