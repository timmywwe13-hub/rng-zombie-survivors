extends Node2D
## HAZARD FIELD - biome vents and boss lane attacks. One node draws every
## ground hazard so adding a new one never adds scene nodes or per-frame scans.

signal player_damage(amount: float, hit_positions: Array)
signal spawn_requested(pos: Vector2, type_key: String)

const LANE_TICK := 0.5
const VENT_TICK := 0.5

var player: Node2D = null
var hazards: Array = []
var lanes: Array = []
var rings: Array = []
var biome := ""
## v2.2: guest mode turns the simulation off (the host owns hazards); it still
## draws the biome's vents so the arena looks right.
var sim_enabled := true
## v2.2 host: all upright survivor body positions, set by game.gd each time a
## hazard starts ticking. Empty = solo, test the local player only.
var body_points: Array = []


func setup(p_player: Node2D) -> void:
	player = p_player
	z_index = -1
	set_process(true)


func set_sim_enabled(on: bool) -> void:
	sim_enabled = on


## The survivor bodies inside the test callable's area (at least one when the
## area is empty, so callers can tell "hit" from "miss").
func _hit_bodies(test: Callable) -> Array:
	var out: Array = []
	if body_points.is_empty():
		if bool(test.call(player.global_position)):
			out.append(player.global_position)
		return out
	for bp in body_points:
		if bool(test.call(bp)):
			out.append(bp)
	return out


func start_biome(biome_id: String) -> void:
	biome = biome_id
	hazards.clear()
	lanes.clear()
	rings.clear()
	var data: Dictionary = Balance.BIOMES.get(biome_id, {})
	var hazard_kind := String(data.get("hazard", ""))
	if hazard_kind == "vents" or hazard_kind == "icefall" or hazard_kind == "spore_pod":
		var count := int(data.get("vent_count", 6))
		for i in count:
			var ang := TAU * float(i) / float(maxi(1, count)) + GameState.sim_rng.randf_range(-0.22, 0.22)
			var dist := Balance.ARENA_SIZE * GameState.sim_rng.randf_range(0.09, 0.24)
			hazards.append({
				"kind": "ice" if hazard_kind == "icefall" else ("pod" if hazard_kind == "spore_pod" else "vent"),
				"pos": Vector2.from_angle(ang) * dist,
				"radius": float(data.get("vent_radius", 62.0)),
				"interval": float(data.get("vent_interval", 6.0)) * GameState.mod("hazard_interval"),
				"telegraph": float(data.get("vent_telegraph", 1.0)),
				"active_time": float(data.get("vent_active", 0.6)),
				"damage": float(data.get("vent_damage", 14.0)) * GameState.mod("hazard_damage"),
				"state": "idle",
				"timer": GameState.sim_rng.randf_range(1.5, 5.5),
				"tick": 0.0,
				"spawned": 0,
			})
	elif hazard_kind == "bone_ring":
		var count := int(data.get("totem_count", 3))
		for i in count:
			var a := TAU * float(i) / float(maxi(1, count)) + 0.5
			var d := Balance.ARENA_SIZE * (0.13 + 0.05 * float(i))
			hazards.append({
				"kind": "bone",
				"pos": Vector2.from_angle(a) * d,
				"inner": 44.0,
				"outer": 230.0,
				"band": 34.0,
				"telegraph": 1.25,
				"expand_time": 1.6,
				"damage": float(data.get("ring_damage", 20.0)) * GameState.mod("hazard_damage"),
				"state": "idle",
				"timer": 2.0 + 1.4 * float(i),
				"tick": 0.0,
				"radius": 230.0,
				"active_time": 1.6,
			})
	queue_redraw()


func add_ring_strike(pos: Vector2, inner: float, outer: float, band: float,
		telegraph: float, expand: float, damage: float) -> void:
	if rings.size() >= 6:
		return
	rings.append({
		"pos": pos,
		"inner": maxf(0.0, inner),
		"outer": maxf(inner + 1.0, outer),
		"band": maxf(8.0, band),
		"telegraph": maxf(0.2, telegraph),
		"left": maxf(0.2, telegraph),
		"expand": maxf(0.2, expand),
		"t": 0.0,
		"damage": damage * GameState.mod("hazard_damage"),
		"hit": false,
		"active": false,
	})
	queue_redraw()


func add_lane_cross(pos: Vector2, telegraph: float, duration: float,
		damage: float, width: float) -> void:
	if lanes.size() >= 4:
		return
	var w := maxf(40.0, width)
	for axis in ["v", "h"]:
		lanes.append({
			"axis": axis,
			"coord": pos.x if axis == "v" else pos.y,
			"width": w,
			"telegraph": maxf(0.2, telegraph),
			"telegraph_left": maxf(0.2, telegraph),
			"active_left": maxf(0.2, duration),
			"damage": damage * GameState.mod("hazard_damage"),
			"tick": 0.0,
			"active": false,
		})
	AudioManager.play("boss_warning", 0.75, -4.0)
	queue_redraw()


func clear_all() -> void:
	hazards.clear()
	lanes.clear()
	rings.clear()
	queue_redraw()


func _process(delta: float) -> void:
	if not sim_enabled or not GameState.is_run_active():
		return
	if hazards.is_empty() and lanes.is_empty() and rings.is_empty():
		return
	for h in hazards:
		if String(h.get("kind", "vent")) == "bone":
			_tick_bone(h, delta)
		else:
			_tick_vent(h, delta)
	for i in range(lanes.size() - 1, -1, -1):
		if _tick_lane(lanes[i], delta):
			lanes.remove_at(i)
	for i in range(rings.size() - 1, -1, -1):
		if _tick_ring(rings[i], delta):
			rings.remove_at(i)
	queue_redraw()


func _tick_vent(h: Dictionary, delta: float) -> void:
	h["timer"] = float(h.timer) - delta
	match String(h.state):
		"idle":
			if float(h.timer) <= 0.0:
				h["state"] = "warn"
				h["timer"] = float(h.telegraph)
				if _near_player(h.pos, 500.0):
					AudioManager.play("boss_warning", 1.9, -16.0)
		"warn":
			if float(h.timer) <= 0.0:
				h["state"] = "active"
				h["timer"] = float(h.active_time)
				h["tick"] = 0.0
		"active":
			h["tick"] = float(h.tick) - delta
			if float(h.tick) <= 0.0:
				h["tick"] = VENT_TICK
				var hit_v := _hit_bodies(func(p): return _point_in_vent(p, h.pos, float(h.radius)))
				if not hit_v.is_empty():
					player_damage.emit(float(h.damage), hit_v)
				if String(h.get("kind", "")) == "pod" and int(h.get("spawned", 0)) < 2:
					h["spawned"] = int(h.get("spawned", 0)) + 1
					spawn_requested.emit(Vector2(h.pos), "runner")
			if float(h.timer) <= 0.0:
				h["state"] = "idle"
				h["timer"] = float(h.interval) + GameState.sim_rng.randf_range(0.0, 1.5)
				if String(h.get("kind", "")) == "pod":
					h["spawned"] = 0


func _tick_bone(h: Dictionary, delta: float) -> void:
	h["timer"] = float(h.timer) - delta
	match String(h.state):
		"idle":
			if float(h.timer) <= 0.0:
				h["state"] = "warn"
				h["timer"] = float(h.telegraph)
				h["tick"] = 0.0
				if _near_player(h.pos, 600.0):
					AudioManager.play("boss_warning", 1.55, -17.0)
		"warn":
			if float(h.timer) <= 0.0:
				h["state"] = "active"
				h["timer"] = float(h.expand_time)
				h["tick"] = 0.0
		"active":
			var f := 1.0 - clampf(float(h.timer) / maxf(0.01, float(h.expand_time)), 0.0, 1.0)
			var r := float(h.inner) + (float(h.outer) - float(h.inner)) * f
			var band_ok := func(p: Vector2) -> bool:
				var dd := p.distance_to(Vector2(h.pos))
				return dd <= r + Balance.PLAYER_RADIUS and dd >= r - float(h.band)
			if not _hit_bodies(band_ok).is_empty():
				h["tick"] = float(h.tick) - delta
				if float(h.tick) <= 0.0:
					h["tick"] = 0.55
					player_damage.emit(float(h.damage), _hit_bodies(band_ok))
			if float(h.timer) <= 0.0:
				h["state"] = "idle"
				h["timer"] = (5.0 + GameState.sim_rng.randf_range(0.0, 1.5)) * GameState.mod("hazard_interval")


func _tick_ring(r: Dictionary, delta: float) -> bool:
	if not bool(r.active):
		r["left"] = float(r.left) - delta
		if float(r.left) <= 0.0:
			r.active = true
			r["t"] = 0.0
			AudioManager.play("boss_warning", 0.62, -3.0)
		return false
	r["t"] = float(r.t) + delta
	var f := clampf(float(r.t) / float(r.expand), 0.0, 1.0)
	var radius := float(r.inner) + (float(r.outer) - float(r.inner)) * f
	var ring_ok := func(p: Vector2) -> bool:
		var dd := p.distance_to(Vector2(r.pos))
		return dd <= radius and dd >= radius - float(r.band)
	var hit_r := _hit_bodies(ring_ok)
	if not bool(r.hit) and not hit_r.is_empty():
		r["hit"] = true
		player_damage.emit(float(r.damage), hit_r)
	return float(r.t) >= float(r.expand)


func _tick_lane(l: Dictionary, delta: float) -> bool:
	if not bool(l.active):
		l["telegraph_left"] = float(l.telegraph_left) - delta
		if float(l.telegraph_left) <= 0.0:
			l["active"] = true
		return false
	l["active_left"] = float(l.active_left) - delta
	if float(l.active_left) <= 0.0:
		return true
	l["tick"] = float(l.tick) - delta
	if float(l.tick) <= 0.0:
		l["tick"] = LANE_TICK
		var hit_l := _hit_bodies(func(p): return _point_in_lane(p, l))
		if not hit_l.is_empty():
			player_damage.emit(float(l.damage), hit_l)
	return false


func _point_in_vent(p: Vector2, center: Vector2, radius: float) -> bool:
	return p.distance_to(center) <= radius + Balance.PLAYER_RADIUS


func _point_in_lane(p: Vector2, l: Dictionary) -> bool:
	var half := float(l.width) * 0.5 + Balance.PLAYER_RADIUS * 0.5
	if String(l.axis) == "v":
		return absf(p.x - float(l.coord)) <= half
	return absf(p.y - float(l.coord)) <= half


func _near_player(p: Vector2, radius: float) -> bool:
	if player == null or not is_instance_valid(player):
		return false
	return p.distance_squared_to(player.global_position) <= radius * radius


func _draw_vent_cracks(pos: Vector2, r: float, intensity: float, col: Color) -> void:
	for k in 7:
		var a := TAU * float(k) / 7.0 + 0.31
		var p1 := pos + Vector2.from_angle(a) * r * 0.18
		var p2 := pos + Vector2.from_angle(a + 0.20) * r * 0.48
		var p3 := pos + Vector2.from_angle(a - 0.12) * r * (0.62 + 0.20 * intensity)
		draw_polyline([p1, p2, p3], Color(col.r, col.g, col.b, col.a * intensity), 2.5)
		if k % 2 == 0:
			var b1 := pos + Vector2.from_angle(a + 0.55) * r * 0.34
			var b2 := pos + Vector2.from_angle(a + 0.70) * r * 0.58
			draw_line(b1, b2, Color(col.r, col.g, col.b, col.a * intensity * 0.6), 1.5)


func _draw_ice(h: Dictionary, pos: Vector2, r: float) -> void:
	var state := String(h.state)
	var f := 0.0
	if state == "warn":
		f = clampf(1.0 - float(h.timer) / maxf(0.01, float(h.telegraph)), 0.0, 1.0)
	if state == "active":
		var pulse := 0.5 + 0.5 * sin(float(h.timer) * 20.0)
		draw_circle(pos, r * 1.12, Color(0.55, 0.84, 1.0, 0.05 + 0.05 * pulse))
		draw_circle(pos, r, Color(0.66, 0.91, 1.0, 0.11 + 0.07 * pulse))
		draw_arc(pos, r, 0.0, TAU, 36, Color(0.80, 0.96, 1.0, 0.9), 3.0)
		for k in 7:
			var a := TAU * float(k) / 7.0 + float(h.timer) * 0.22
			var tip := pos + Vector2.from_angle(a) * r * (0.55 + 0.40 * absf(sin(float(k) * 1.7 + float(h.timer) * 3.0)))
			draw_line(pos + Vector2.from_angle(a) * r * 0.10, tip, Color(0.86, 0.97, 1.0, 0.75), 3.0)
			draw_circle(tip, 2.2, Color(0.92, 0.99, 1.0, 0.9))
		return
	var base_alpha := 0.16 if state == "idle" else 0.18 + 0.42 * f
	draw_circle(pos, r * (0.26 + 0.66 * f), Color(0.55, 0.84, 1.0, base_alpha * 0.55))
	draw_arc(pos, r * clampf(0.34 + 0.62 * f, 0.0, 1.0), 0.0, TAU, 32,
		Color(0.62, 0.90, 1.0, (0.52 if state == "idle" else 0.30 + 0.55 * f)), 2.5)
	for k in 6:
		var a := TAU * float(k) / 6.0 + 0.4
		var p1 := pos + Vector2.from_angle(a) * r * 0.22
		var p2 := pos + Vector2.from_angle(a + 0.16) * r * (0.52 + 0.30 * f)
		var p3 := pos + Vector2.from_angle(a - 0.14) * r * (0.58 + 0.34 * f)
		draw_polyline([p1, p2, p3], Color(0.76, 0.94, 1.0, (0.38 if state == "idle" else 0.25 + 0.55 * f)), 2.0)
		draw_circle(p2, 1.6, Color(0.93, 1.0, 1.0, 0.55 * (0.4 + f)))
	if state == "idle":
		# A still, readable snowflake core so the vent reads as ice, not a gear.
		for k in 6:
			var a := TAU * float(k) / 6.0
			var tip := pos + Vector2.from_angle(a) * r * 0.20
			draw_line(pos, tip, Color(0.80, 0.96, 1.0, 0.45), 1.5)
			draw_circle(tip, 1.5, Color(0.90, 0.99, 1.0, 0.65))

func _draw() -> void:
	var half: float = Balance.ARENA_SIZE.x * 0.5
	for h in hazards:
		var pos: Vector2 = h.pos
		var r := float(h.radius)
		if String(h.get("kind", "vent")) == "ice":
			_draw_ice(h, pos, r)
			continue
		if String(h.get("kind", "vent")) == "bone":
			var state := String(h.state)
			var f := 0.0
			if state == "warn":
				f = clampf(1.0 - float(h.timer) / maxf(0.01, float(h.telegraph)), 0.0, 1.0)
			elif state == "active":
				f = 1.0 - clampf(float(h.timer) / maxf(0.01, float(h.expand_time)), 0.0, 1.0)
			var ring_r := float(h.inner) + (float(h.outer) - float(h.inner)) * f
			draw_circle(pos, 13.0, Color(0.80, 0.77, 0.62, 0.55))
			for k in 5:
				var a := TAU * float(k) / 5.0
				draw_line(pos, pos + Vector2.from_angle(a) * 18.0, Color(0.86, 0.82, 0.66, 0.65), 3.0)
			draw_arc(pos, float(h.outer), 0.0, TAU, 48, Color(0.75, 0.70, 0.54, 0.16), 1.5)
			if state != "idle":
				draw_arc(pos, ring_r, 0.0, TAU, 60, Color(1.0, 0.86, 0.52, 0.85), 5.0)
				draw_arc(pos, ring_r - float(h.band), 0.0, TAU, 60, Color(1.0, 0.70, 0.36, 0.5), 2.0)
			continue
		if String(h.get("kind", "vent")) == "pod":
			var pc := Color(0.60, 0.92, 0.42, 0.22)
			if String(h.state) == "active":
				pc.a = 0.55
			elif String(h.state) == "warn":
				pc.a = 0.38
			draw_circle(pos, r, pc)
			draw_arc(pos, r, 0.0, TAU, 24, Color(0.72, 1.0, 0.52, 0.75), 2.0)
			draw_circle(pos, r * 0.35, Color(0.80, 1.0, 0.60, 0.45))
			continue
		match String(h.state):
			"idle":
				_draw_vent_cracks(pos, r, 0.14, Color(0.9, 0.4, 0.1, 0.16))
				draw_arc(pos, r * 0.56, 0.0, TAU, 22, Color(0.95, 0.45, 0.15, 0.18), 1.5)
			"warn":
				var f := clampf(1.0 - float(h.timer) / maxf(0.01, float(h.telegraph)), 0.0, 1.0)
				draw_circle(pos, r, Color(1.0, 0.35, 0.08, 0.04 + 0.10 * f))
				_draw_vent_cracks(pos, r, 0.30 + 0.45 * f, Color(1.0, 0.45, 0.12, 0.45 + 0.4 * f))
				draw_arc(pos, r * (0.30 + 0.70 * f), 0.0, TAU, 32, Color(1.0, 0.62, 0.24, 0.85), 3.0)
				draw_circle(pos, r * 0.10, Color(1.0, 0.76, 0.35, 0.45 + 0.45 * f))
			"active":
				var pulse := 0.5 + 0.5 * sin(float(h.timer) * 24.0)
				draw_circle(pos, r * 1.10, Color(1.0, 0.30, 0.05, 0.05 + 0.05 * pulse))
				draw_circle(pos, r * 0.44, Color(1.0, 0.45, 0.10, 0.12 + 0.08 * pulse))
				_draw_vent_cracks(pos, r, 0.95, Color(1.0, 0.64, 0.26, 0.85))
				draw_arc(pos, r, 0.0, TAU, 32, Color(1.0, 0.78, 0.38, 0.95), 3.0)
				for k in 4:
					var ea := TAU * float(k) / 4.0 + float(h.timer) * 0.7
					var er := r * (0.24 + 0.10 * sin(float(h.timer) * 3.0 + float(k)))
					draw_circle(pos + Vector2.from_angle(ea) * er, 2.5, Color(1.0, 0.86, 0.52, 0.75))
	for l in lanes:
		var active := bool(l.active)
		var w := float(l.width)
		var alpha := 0.0
		var edge := Color(1.0, 0.5, 0.18, 0.85)
		if active:
			alpha = 0.10 + 0.06 * (0.5 + 0.5 * sin(float(l.active_left) * 18.0))
			edge = Color(1.0, 0.8, 0.4, 0.95)
		else:
			var f := clampf(1.0 - float(l.telegraph_left) / maxf(0.01, float(l.telegraph)), 0.0, 1.0)
			alpha = 0.03 + 0.08 * f
		var rect: Rect2
		if String(l.axis) == "v":
			rect = Rect2(float(l.coord) - w * 0.5, -half, w, half * 2.0)
		else:
			rect = Rect2(-half, float(l.coord) - w * 0.5, half * 2.0, w)
		draw_rect(rect, Color(1.0, 0.38, 0.10, alpha))
		if String(l.axis) == "v":
			draw_line(Vector2(float(l.coord), -half), Vector2(float(l.coord), half), edge, 3.0)
		else:
			draw_line(Vector2(-half, float(l.coord)), Vector2(half, float(l.coord)), edge, 3.0)
	for r in rings:
		var center := Vector2(r.pos)
		var f := 0.0
		var active := bool(r.active)
		if active:
			f = clampf(float(r.t) / float(r.expand), 0.0, 1.0)
		var radius := float(r.inner) + (float(r.outer) - float(r.inner)) * f
		draw_circle(center, float(r.outer), Color(1.0, 0.66, 0.27, 0.035))
		draw_arc(center, radius, 0.0, TAU, 64,
			Color(1.0, 0.84, 0.48, 0.95 if active else 0.35), 6.0 if active else 2.0)
		draw_arc(center, maxf(1.0, radius - float(r.band)), 0.0, TAU, 64,
			Color(0.95, 0.45, 0.22, 0.55 if active else 0.18), 2.0)
