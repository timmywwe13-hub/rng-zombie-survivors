extends Node2D
## ARENA - the 9200x9200 floor (2x the old 4600 map, made for two survivors; a
## solo run gets the same room). The checker, grid and flecks are baked into one
## seamless 500x500 texture by the Art autoload, so the floor costs a single
## tiled quad per frame instead of ~1400 vector primitives. Decor is drawn in
## world space every frame, so only decor near the viewport is emitted.

var arena_rect: Rect2
var biome := "frostline"
var border_color := Color("#61b8ff")
var accent_color := Color("#89c2ff")
var floor_color := Color("#0d1118")
var decor: Array = []

func _ready() -> void:
	arena_rect = Rect2(-Balance.ARENA_SIZE * 0.5, Balance.ARENA_SIZE)
	z_index = -100
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	Art.baked.connect(_on_art_baked)
	if Art.is_baked:
		queue_redraw()

func apply_biome(id: String) -> void:
	biome = id
	var d: Dictionary = Balance.BIOMES.get(id, {})
	border_color = Color(d.get("border", "#61b8ff"))
	accent_color = Color(d.get("accent", "#89c2ff"))
	floor_color = Color(d.get("floor", "#0d1118"))
	_build_decor()
	queue_redraw()

func _build_decor() -> void:
	decor.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261201
	var half := Balance.ARENA_SIZE * 0.5 - Vector2(120, 120)
	if biome == "bone_orchard":
		rng.seed = 20260913
		for i in 42:
			decor.append({"kind": "tree", "pos": Vector2(rng.randf_range(-half.x, half.x), rng.randf_range(-half.y, half.y)), "r": rng.randf_range(18.0, 42.0)})
		for i in 34:
			decor.append({"kind": "bone", "pos": Vector2(rng.randf_range(-half.x, half.x), rng.randf_range(-half.y, half.y)), "r": rng.randf_range(5.0, 13.0)})
		_sprinkle_broadcast(half)
		return
	if biome == "crimson_mire":
		rng.seed = 20261001
		for i in 42:
			decor.append({"kind": "tree", "pos": Vector2(rng.randf_range(-half.x, half.x), rng.randf_range(-half.y, half.y)), "r": rng.randf_range(18.0, 42.0)})
		for i in 34:
			decor.append({"kind": "bone", "pos": Vector2(rng.randf_range(-half.x, half.x), rng.randf_range(-half.y, half.y)), "r": rng.randf_range(5.0, 13.0)})
		_sprinkle_broadcast(half)
		return
	if biome == "the_hive":
		rng.seed = 20261031
		for i in 38:
			decor.append({"kind": "web", "pos": Vector2(rng.randf_range(-half.x, half.x), rng.randf_range(-half.y, half.y)), "r": rng.randf_range(22.0, 62.0)})
		for i in 26:
			decor.append({"kind": "hive_pod", "pos": Vector2(rng.randf_range(-half.x, half.x), rng.randf_range(-half.y, half.y)), "r": rng.randf_range(10.0, 24.0)})
		_sprinkle_broadcast(half)
		return
	if biome != "frostfall":
		return
	for i in 64:
		decor.append({"kind": "patch", "pos": Vector2(rng.randf_range(-half.x, half.x), rng.randf_range(-half.y, half.y)), "r": rng.randf_range(24.0, 76.0)})
	for i in 30:
		decor.append({"kind": "pine", "pos": Vector2(rng.randf_range(-half.x, half.x), rng.randf_range(-half.y, half.y)), "r": rng.randf_range(16.0, 30.0)})
	for i in 20:
		decor.append({"kind": "cane", "pos": Vector2(rng.randf_range(-half.x, half.x), rng.randf_range(-half.y, half.y)), "r": rng.randf_range(9.0, 14.0)})
	for i in 16:
		decor.append({"kind": "gift", "pos": Vector2(rng.randf_range(-half.x, half.x), rng.randf_range(-half.y, half.y)), "r": rng.randf_range(8.0, 13.0)})
	for i in 18:
		decor.append({"kind": "lantern", "pos": Vector2(rng.randf_range(-half.x, half.x), rng.randf_range(-half.y, half.y)), "r": rng.randf_range(7.0, 10.0)})
	_sprinkle_broadcast(half)

## The old 4600-map prop counts were tuned for 4x the area; a 9200 map has
## 4x the area, so the sparse decor reads as empty off-centre. Scatter an
## additional far-field set across the outer ring (the inner 60% keeps the
## original layout exactly, by rejecting points near the middle) so the big
## map has landmarks everywhere without changing the visible centre.
func _sprinkle_broadcast(half: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260417
	var inner := half * 0.52
	var kinds: Array = []
	for d in decor:
		if not kinds.has(d.kind):
			kinds.append(d.kind)
	if kinds.is_empty():
		return
	for i in 18:
		var kind: String = kinds[i % kinds.size()]
		var base_r := 10.0
		for d in decor:
			if d.kind == kind:
				base_r = float(d.r)
				break
		for attempt in 6:
			var p := Vector2(rng.randf_range(-half.x, half.x), rng.randf_range(-half.y, half.y))
			if absf(p.x) < inner.x or absf(p.y) < inner.y:
				decor.append({"kind": kind, "pos": p, "r": base_r * rng.randf_range(0.8, 1.25)})
				break

func _on_art_baked() -> void:
	queue_redraw()

## True when a world-space circle of radius r around p can touch the view.
func _in_view(p: Vector2, r: float) -> bool:
	var vp := get_viewport()
	if vp == null:
		return true
	var vp_size := vp.get_visible_rect().size
	var c := vp.get_camera_2d()
	var center := c.get_screen_center_position() if c != null else vp_size * 0.5
	var z := c.zoom.x if c != null else 1.0
	var half := vp_size / maxf(0.01, z) * 0.5 + Vector2(r + 40.0, r + 40.0)
	return absf(p.x - center.x) <= half.x and absf(p.y - center.y) <= half.y

func _draw() -> void:
	if Art == null or Art.arena_texture == null:
		draw_rect(arena_rect, floor_color)
		return
	draw_texture_rect(Art.arena_texture, arena_rect, true)
	if biome == "ash_yard":
		# A warm wash turns the cool frost floor into scorched ground.
		draw_rect(arena_rect, Color(0.52, 0.24, 0.05, 0.20))
	elif biome == "frostfall":
		draw_rect(arena_rect, Color(0.30, 0.52, 0.72, 0.16))
		for d in decor:
			_draw_decor(d)
	elif biome == "bone_orchard":
		draw_rect(arena_rect, Color(0.24, 0.25, 0.12, 0.22))
		for d in decor:
			_draw_decor(d)
	elif biome == "crimson_mire":
		draw_rect(arena_rect, Color(0.42, 0.08, 0.10, 0.24))
		for d in decor:
			_draw_decor(d)
	elif biome == "the_hive":
		draw_rect(arena_rect, Color(0.28, 0.10, 0.34, 0.24))
		for d in decor:
			_draw_decor(d)
	# Arena border: a glowing, soft wall.
	var full := arena_rect
	draw_rect(full.grow(-6.0), Color(border_color, 0.055), false, 18.0)
	draw_rect(full.grow(-14.0), Color(border_color, 0.10), false, 6.0)
	draw_rect(full.grow(-20.0), Color(border_color, 0.20), false, 2.0)
	# Corner accents.
	var c := Color(accent_color, 0.25)
	var l := 90.0
	for corner in [full.position, Vector2(full.end.x, full.position.y), full.end, Vector2(full.position.x, full.end.y)]:
		var sx := 1.0 if corner.x < 0 else -1.0
		var sy := 1.0 if corner.y < 0 else -1.0
		draw_line(corner + Vector2(sx * 22, sy * 22), corner + Vector2(sx * (22 + l), sy * 22), c, 3.0)
		draw_line(corner + Vector2(sx * 22, sy * 22), corner + Vector2(sx * 22, sy * (22 + l)), c, 3.0)

func _draw_decor(d: Dictionary) -> void:
	if not _in_view(d.pos, float(d.r) * 3.0):
		return
	var p: Vector2 = d.pos
	var r := float(d.r)
	match String(d.kind):
		"patch":
			draw_circle(p, r, Color(0.82, 0.93, 1.0, 0.055))
			draw_arc(p, r, 0.0, TAU, 20, Color(0.90, 0.97, 1.0, 0.10), 1.5)
		"pine":
			draw_circle(p + Vector2(0, r * 0.70), r * 0.85, Color(0.02, 0.06, 0.10, 0.32))
			draw_rect(Rect2(p + Vector2(-r * 0.12, r * 0.42), Vector2(r * 0.24, r * 0.62)), Color("#3b2a1e"))
			for tier in 3:
				var ty := -r * (0.92 - float(tier) * 0.52)
				var tw := r * (0.78 - float(tier) * 0.13)
				draw_colored_polygon(PackedVector2Array([
					p + Vector2(0, ty - r * 0.56), p + Vector2(tw, ty + r * 0.22),
					p + Vector2(-tw, ty + r * 0.22),
				]), Color("#1f6b4a") if tier < 2 else Color("#2b8a5e"))
				draw_line(p + Vector2(-tw * 0.66, ty + r * 0.05), p + Vector2(tw * 0.66, ty + r * 0.05),
					Color(0.88, 0.97, 1.0, 0.55), 2.0)
			draw_circle(p + Vector2(0, -r * 1.42), 2.2, Color("#ffd166"))
		"cane":
			draw_line(p + Vector2(0, r * 0.8), p + Vector2(0, -r * 0.2), Color("#f8f9fa"), 4.0)
			draw_arc(p + Vector2(r * 0.22, -r * 0.2), r * 0.30, PI, TAU * 0.98, 12, Color("#f8f9fa"), 4.0)
			for k in 3:
				var yy := p.y + r * 0.55 - float(k) * r * 0.34
				draw_line(Vector2(p.x - 2.0, yy), Vector2(p.x + 2.0, yy - 3.0), Color("#e63956"), 4.0)
		"gift":
			draw_rect(Rect2(p + Vector2(-r, -r * 0.7), Vector2(r * 2.0, r * 1.4)), Color("#b02a3c"))
			draw_rect(Rect2(p + Vector2(-r * 0.22, -r * 0.7), Vector2(r * 0.44, r * 1.4)), Color("#37b24d"))
			draw_rect(Rect2(p + Vector2(-r, -r * 0.12), Vector2(r * 2.0, r * 0.3)), Color("#37b24d"))
			draw_circle(p + Vector2(0, -r * 0.78), r * 0.22, Color("#ffd166"))
		"lantern":
			draw_circle(p, r * 2.4, Color(1.0, 0.82, 0.35, 0.05))
			draw_line(p + Vector2(0, -r * 1.4), p + Vector2(0, -r * 0.6), Color("#6b7280"), 2.0)
			draw_rect(Rect2(p + Vector2(-r * 0.55, -r * 0.55), Vector2(r * 1.1, r * 1.2)), Color("#ffd166"))
			draw_rect(Rect2(p + Vector2(-r * 0.36, -r * 0.36), Vector2(r * 0.72, r * 0.82)), Color("#fff3bf"))
		"tree":
			draw_circle(p + Vector2(0, r * 0.7), r * 0.9, Color(0.02, 0.03, 0.02, 0.28))
			draw_line(p, p + Vector2(0, -r * 2.2), Color(0.24, 0.20, 0.14, 0.85), maxf(3.0, r * 0.16))
			for k in 4:
				var a := -1.2 + float(k) * 0.75
				draw_line(p + Vector2(0, -r * (0.9 + 0.22 * k)),
					p + Vector2(cos(a) * r * 0.95, -r * (0.9 + 0.22 * k) + sin(a) * r * 0.55),
					Color(0.30, 0.25, 0.16, 0.75), 2.0)
			draw_circle(p + Vector2(0, -r * 2.2), r * 0.22, Color(0.72, 0.78, 0.45, 0.16))
		"bone":
			draw_line(p + Vector2(-r, 0), p + Vector2(r, 0), Color(0.85, 0.82, 0.68, 0.22), 2.0)
			draw_circle(p + Vector2(-r, 0), 2.0, Color(0.90, 0.87, 0.72, 0.35))
			draw_circle(p + Vector2(r, 0), 2.0, Color(0.90, 0.87, 0.72, 0.35))
		"web":
			for k in 5:
				var a := TAU * float(k) / 5.0
				draw_line(p, p + Vector2.from_angle(a) * r, Color(0.72, 0.55, 0.90, 0.14), 1.2)
			for ring in 3:
				draw_arc(p, r * (0.30 + 0.24 * float(ring)), 0.0, TAU, 18, Color(0.72, 0.55, 0.90, 0.10), 1.0)
		"hive_pod":
			draw_circle(p, r, Color(0.48, 0.20, 0.46, 0.22))
			draw_arc(p, r, 0.0, TAU, 16, Color(0.82, 0.48, 0.72, 0.26), 2.0)
			draw_circle(p + Vector2(0, r * 0.15), r * 0.36, Color(0.90, 0.66, 0.32, 0.18))
