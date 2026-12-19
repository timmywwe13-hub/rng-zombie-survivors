extends Node2D
## FX LAYER - one node draws every short-lived particle, ring and lightning
## effect. This avoids spawning hundreds of particle nodes during big fights.

var particles: Array = []
var rings: Array = []
var bolts: Array = []

func _ready() -> void:
	z_index = 30
	set_process(true)

func burst(pos: Vector2, color: Color, count: int = 10, speed: float = 160.0) -> void:
	# A late wave asks for hundreds of bursts per second; when the pool is
	# nearly full the extra ones are invisible anyway.
	var cap := _particle_cap()
	if particles.size() >= cap - 8:
		return
	for i in count:
		if particles.size() >= cap:
			break
		var a := randf() * TAU
		var s := randf_range(speed * 0.3, speed)
		var life := randf_range(0.22, 0.55)
		particles.append({
			"p": pos, "v": Vector2.from_angle(a) * s,
			"life": life, "max": life, "color": color,
			"r": randf_range(1.5, 4.0),
		})

func _particle_cap() -> int:
	return maxi(24, int(float(Balance.FX_PARTICLE_CAP) * GameState.fx_scale))

func _ring_cap() -> int:
	return maxi(6, int(float(Balance.FX_RING_CAP) * GameState.fx_scale))

func ring(pos: Vector2, color: Color, radius: float, duration: float = 0.35, width: float = 3.0) -> void:
	if rings.size() >= _ring_cap():
		return
	if duration > 0.0 and rings.size() > 12 and randf() < 0.5:
		# Above a dozen orbiting rings the extra ones read as haze, not as
		# information; dropping half of them keeps the shape without the cost.
		return
	rings.append({
		"p": pos, "r": 6.0, "target": radius,
		"life": duration, "max": duration, "color": color, "w": width,
	})

func lightning(a: Vector2, b: Vector2, color: Color) -> void:
	if bolts.size() >= Balance.FX_BOLT_CAP:
		return
	var pts: Array = [a]
	var segments := 5
	for i in range(1, segments):
		var t := float(i) / float(segments)
		var p := a.lerp(b, t)
		p += (b - a).normalized().orthogonal() * randf_range(-10.0, 10.0)
		pts.append(p)
	pts.append(b)
	bolts.append({"pts": pts, "life": 0.18, "max": 0.18, "color": color})

func _process(delta: float) -> void:
	if particles.is_empty() and rings.is_empty() and bolts.is_empty():
		return
	for i in range(particles.size() - 1, -1, -1):
		var p: Dictionary = particles[i]
		p["life"] = float(p.life) - delta
		p["p"] = p.p + p.v * delta
		p["v"] = p.v * 0.90
		if float(p.life) <= 0.0:
			particles.remove_at(i)
	for i in range(rings.size() - 1, -1, -1):
		var r: Dictionary = rings[i]
		r["life"] = float(r.life) - delta
		r["r"] = move_toward(float(r.r), float(r.target), float(r.target) / maxf(0.05, float(r.max)) * delta)
		if float(r.life) <= 0.0:
			rings.remove_at(i)
	for i in range(bolts.size() - 1, -1, -1):
		var b: Dictionary = bolts[i]
		b["life"] = float(b.life) - delta
		if float(b.life) <= 0.0:
			bolts.remove_at(i)
	queue_redraw()

func _draw() -> void:
	if Art != null and Art.prop_atlas != null:
		var half := Art.DOT_TILE.size * 0.5
		for p in particles:
			var a := clampf(float(p.life) / float(p.max), 0.0, 1.0)
			var c: Color = p.color
			var s := float(p.r) * (0.4 + a * 0.6) / 14.0
			draw_texture_rect_region(Art.prop_atlas,
				Rect2(p.p - half * s, Art.DOT_TILE.size * s),
				Art.DOT_TILE, Color(c.r, c.g, c.b, a * 0.95))
	for r in rings:
		var f := clampf(float(r.life) / float(r.max), 0.0, 1.0)
		var c: Color = r.color
		draw_arc(r.p, float(r.r), 0, TAU, 48, Color(c.r, c.g, c.b, f * 0.8), float(r.w))
	for b in bolts:
		var f := clampf(float(b.life) / float(b.max), 0.0, 1.0)
		var c: Color = b.color
		var pts := PackedVector2Array(b.pts)
		draw_polyline(pts, Color(c.r, c.g, c.b, f * 0.35), 8.0)
		draw_polyline(pts, Color(c.r, c.g, c.b, f), 2.5)
