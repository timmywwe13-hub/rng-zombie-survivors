extends RefCounted
## ENTITY ART - the procedural vector art for every entity, kept in one place.
## This code runs only while the Art autoload bakes the textures at startup
## (see autoload/art_cache.gd), never per frame in gameplay.

const CANON_RADIUS := 32.0


# ---------------------------------------------------------------------------
# ZOMBIES
# ---------------------------------------------------------------------------
static func zombie_shadow(ci: CanvasItem, radius: float) -> void:
	# Drawn as a flattened circle polygon so it never touches the canvas
	# transform (the Art cache relies on its own bake transform).
	var pts := PackedVector2Array()
	var ry := radius * 0.95 * 0.42
	for i in 24:
		var a := TAU * float(i) / 24.0
		pts.append(Vector2(2.0 + cos(a) * radius * 0.95, radius * 0.62 + sin(a) * ry))
	ci.draw_colored_polygon(pts, Color(0, 0, 0, 0.32))


static func zombie_aura(ci: CanvasItem, radius: float) -> void:
	ci.draw_circle(Vector2.ZERO, radius + 10.0, Color(1.0, 0.85, 0.25, 0.07))
	ci.draw_arc(Vector2.ZERO, radius + 8.0, 0, TAU, 28, Color(1.0, 0.85, 0.25, 0.28), 2.0)


## A little cone party hat perched on top of the head: colored cone, darker
## brim band, a lightened stripe across the middle and a pale pom-pom tip.
## Each zombie variant gets its own hat color (see art_cache.HAT_COLORS).
static func zombie_hat(ci: CanvasItem, radius: float, color: Color) -> void:
	var base_y := -radius * 0.72
	var tip := Vector2(0, -radius * 1.42)
	var half := radius * 0.52
	# Cone body.
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(-half, base_y), Vector2(half, base_y), tip,
	]), color)
	# Stripe across the middle of the cone (kept inside the slanted edges).
	ci.draw_rect(Rect2(Vector2(-radius * 0.23, base_y - radius * 0.40),
		Vector2(radius * 0.46, radius * 0.15)), color.lightened(0.45))
	# Brim band wrapping the base.
	ci.draw_rect(Rect2(Vector2(-half * 1.08, base_y - radius * 0.08),
		Vector2(half * 2.16, radius * 0.17)), color.darkened(0.30))
	# Pom-pom.
	ci.draw_circle(tip, radius * 0.15, color.lightened(0.55))


static func zombie_shape(ci: CanvasItem, shape: String, radius: float, base: Color) -> void:
	match shape:
		"walker":
			_draw_walker(ci, radius, base)
		"runner":
			_draw_runner(ci, radius, base)
		"tank":
			_draw_tank(ci, radius, base)
		"bulwark":
			_draw_bulwark(ci, radius, base)
		"burrower":
			_draw_burrower(ci, radius, base)
		"spitter":
			_draw_spitter(ci, radius, base)
		"shrieker":
			_draw_shrieker(ci, radius, base)
		"exploder":
			_draw_exploder(ci, radius, base)
		"boss":
			_draw_boss(ci, radius, base)
		"warden":
			_draw_warden(ci, radius, base)
		"krampus":
			_draw_krampus(ci, radius, base)
		"frost_king":
			_draw_frost_king(ci, radius, base)
		"stag":
			_draw_stag(ci, radius, base)
		"sovereign":
			_draw_sovereign(ci, radius, base)
		"censer":
			_draw_censer(ci, radius, base)
		"stalker":
			_draw_stalker(ci, radius, base)
		"bellkeeper":
			_draw_bellkeeper(ci, radius, base)
		"hollow_sun":
			_draw_hollow_sun(ci, radius, base)
		"golden":
			_draw_golden(ci, radius, base)
		_:
			ci.draw_circle(Vector2.ZERO, radius, base)


static func _draw_walker(ci: CanvasItem, radius: float, base: Color) -> void:
	ci.draw_circle(Vector2(-radius * 0.85, radius * 0.25), radius * 0.28, base.darkened(0.28))
	ci.draw_circle(Vector2(radius * 0.85, radius * 0.25), radius * 0.28, base.darkened(0.28))
	ci.draw_circle(Vector2.ZERO, radius, base.darkened(0.2))
	ci.draw_circle(Vector2.ZERO, radius * 0.82, base)
	ci.draw_circle(Vector2(0, -radius * 0.15), radius * 0.38, base.lightened(0.18))
	ci.draw_circle(Vector2(-radius * 0.2, -radius * 0.22), radius * 0.075, Color("#ff3b30"))
	ci.draw_circle(Vector2(radius * 0.2, -radius * 0.22), radius * 0.075, Color("#ff3b30"))
	ci.draw_arc(Vector2.ZERO, radius, 0, TAU, 24, base.darkened(0.5), radius * 0.047)


static func _draw_runner(ci: CanvasItem, radius: float, base: Color) -> void:
	ci.draw_line(Vector2(-radius * 2.2, 0), Vector2(-radius * 1.1, 0), Color(1, 0.5, 0.35, 0.25), 2.0)
	ci.draw_line(Vector2(-radius * 1.8, radius * 0.45), Vector2(-radius * 1.0, radius * 0.45), Color(1, 0.5, 0.35, 0.15), 2.0)
	ci.draw_circle(Vector2(-radius * 0.3, 0), radius * 0.9, base.darkened(0.15))
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(radius * 1.0, 0), Vector2(radius * 0.2, -radius * 0.75),
		Vector2(radius * 0.25, radius * 0.75),
	]), base.lightened(0.1))
	ci.draw_circle(Vector2(radius * 0.3, -radius * 0.15), radius * 0.068, Color("#ffec99"))
	ci.draw_line(Vector2(-radius * 0.6, radius * 0.65), Vector2(-radius * 1.1, radius * 1.0), base.darkened(0.35), 3.0)
	ci.draw_line(Vector2(radius * 0.1, radius * 0.65), Vector2(-radius * 0.2, radius * 1.1), base.darkened(0.35), 3.0)


static func _draw_tank(ci: CanvasItem, radius: float, base: Color) -> void:
	ci.draw_circle(Vector2.ZERO, radius, base.darkened(0.35))
	ci.draw_circle(Vector2.ZERO, radius * 0.9, base.darkened(0.15))
	for i in 6:
		var a := TAU * float(i) / 6.0
		var p := Vector2(cos(a), sin(a)) * radius * 0.65
		ci.draw_circle(p, radius * 0.19, base.darkened(0.45))
	ci.draw_rect(Rect2(Vector2(-radius * 0.45, -radius * 0.75), Vector2(radius * 0.9, radius * 0.35)), base.darkened(0.5))
	ci.draw_circle(Vector2(-radius * 0.28, -radius * 0.28), radius * 0.094, Color("#ff3b30"))
	ci.draw_circle(Vector2(radius * 0.28, -radius * 0.28), radius * 0.094, Color("#ff3b30"))
	ci.draw_arc(Vector2.ZERO, radius, 0, TAU, 28, base.darkened(0.55), radius * 0.062)


static func _draw_bulwark(ci: CanvasItem, radius: float, base: Color) -> void:
	ci.draw_circle(Vector2.ZERO, radius * 1.04, base.darkened(0.42))
	ci.draw_circle(Vector2.ZERO, radius * 0.92, base.darkened(0.2))
	# Layered shoulder plates read as armour even without the live shield arc.
	for i in 3:
		var w := radius * (1.15 - 0.18 * float(i))
		ci.draw_arc(Vector2.ZERO, w, -PI * 0.78, PI * 0.78, 18, base.lightened(0.18), 3.0)
	ci.draw_rect(Rect2(Vector2(-radius * 0.34, -radius * 0.62), Vector2(radius * 0.68, radius * 0.28)), base.darkened(0.5))
	ci.draw_circle(Vector2(-radius * 0.26, -radius * 0.3), radius * 0.08, Color("#ff3b30"))
	ci.draw_circle(Vector2(radius * 0.26, -radius * 0.3), radius * 0.08, Color("#ff3b30"))
	ci.draw_arc(Vector2.ZERO, radius, 0, TAU, 26, base.darkened(0.55), radius * 0.06)


static func _draw_burrower(ci: CanvasItem, radius: float, base: Color) -> void:
	# Low, wide body with digging claws.
	ci.draw_circle(Vector2.ZERO, radius * 0.72, Color(0.25, 0.18, 0.12, 0.35))
	ci.draw_circle(Vector2.ZERO, radius, base.darkened(0.28))
	ci.draw_circle(Vector2.ZERO, radius * 0.82, base)
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(-radius * 0.2, -radius * 0.9), Vector2(0, -radius * 1.18),
		Vector2(radius * 0.2, -radius * 0.9),
	]), base.lightened(0.22))
	for i in 3:
		var x := -radius * 0.62 + radius * 0.62 * float(i)
		ci.draw_line(Vector2(x, radius * 0.62), Vector2(x - radius * 0.22, radius * 1.15), Color("#e9c9a1"), 3.0)
	ci.draw_circle(Vector2(-radius * 0.24, -radius * 0.18), radius * 0.07, Color("#ffd8a8"))
	ci.draw_circle(Vector2(radius * 0.24, -radius * 0.18), radius * 0.07, Color("#ffd8a8"))
	ci.draw_arc(Vector2.ZERO, radius, 0, TAU, 24, base.darkened(0.5), radius * 0.05)


static func _draw_spitter(ci: CanvasItem, radius: float, base: Color) -> void:
	ci.draw_circle(Vector2.ZERO, radius, base.darkened(0.2))
	ci.draw_circle(Vector2.ZERO, radius * 0.78, base)
	for i in 5:
		var a := TAU * float(i) / 5.0 + 0.3
		var p1 := Vector2(cos(a), sin(a)) * radius * 0.75
		var p2 := Vector2(cos(a), sin(a)) * radius * 1.25
		ci.draw_line(p1, p2, base.darkened(0.3), 2.5)
	ci.draw_circle(Vector2(0, radius * 0.25), radius * 0.3, Color("#4c1d95"))
	ci.draw_circle(Vector2(-radius * 0.25, -radius * 0.25), radius * 0.069, Color("#f783ac"))
	ci.draw_circle(Vector2(radius * 0.25, -radius * 0.25), radius * 0.069, Color("#f783ac"))


static func _draw_shrieker(ci: CanvasItem, radius: float, base: Color) -> void:
	ci.draw_circle(Vector2.ZERO, radius * 1.5, Color(0.72, 0.5, 1.0, 0.10))
	ci.draw_circle(Vector2.ZERO, radius, base.darkened(0.25))
	ci.draw_circle(Vector2.ZERO, radius * 0.72, base)
	# Open mouth / scream cone.
	ci.draw_arc(Vector2(0, radius * 0.18), radius * 0.5, 0.15, PI - 0.15, 20, Color("#f3d9ff"), 3.0)
	ci.draw_circle(Vector2(0, radius * 0.18), radius * 0.27, Color("#2b0a3d"))
	for i in 4:
		var a := -PI * 0.85 + PI * 0.7 * float(i) / 3.0
		ci.draw_line(Vector2.from_angle(a) * radius * 0.9,
			Vector2.from_angle(a) * radius * 1.38, base.lightened(0.35), 2.0)
	ci.draw_circle(Vector2(-radius * 0.26, -radius * 0.3), radius * 0.075, Color("#ffec99"))
	ci.draw_circle(Vector2(radius * 0.26, -radius * 0.3), radius * 0.075, Color("#ffec99"))


static func _draw_exploder(ci: CanvasItem, radius: float, base: Color) -> void:
	ci.draw_circle(Vector2.ZERO, radius * 1.18, Color(1.0, 0.6, 0.1, 0.12))
	ci.draw_circle(Vector2.ZERO, radius, base.darkened(0.15))
	ci.draw_circle(Vector2.ZERO, radius * 0.72, base)
	ci.draw_arc(Vector2.ZERO, radius * 1.06, 0, TAU, 24, Color(1.0, 0.7, 0.2, 0.7), 2.5)
	ci.draw_circle(Vector2(-radius * 0.22, -radius * 0.22), radius * 0.078, Color("#ff3b30"))
	ci.draw_circle(Vector2(radius * 0.22, -radius * 0.22), radius * 0.078, Color("#ff3b30"))
	for i in 3:
		var a := TAU * float(i) / 3.0
		ci.draw_line(Vector2(cos(a), sin(a)) * radius * 0.35,
			Vector2(cos(a), sin(a)) * radius * 0.8, Color(1, 0.9, 0.3, 0.5), 2.0)


static func _draw_censer(ci: CanvasItem, radius: float, base: Color) -> void:
	# A hooded ward-priest with a chain and a guttering green censer.
	ci.draw_circle(Vector2.ZERO, radius * 1.3, Color(0.35, 0.9, 0.45, 0.06))
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(-radius * 0.92, radius * 0.76), Vector2(-radius * 0.54, -radius * 0.7),
		Vector2(0, -radius * 1.1), Vector2(radius * 0.54, -radius * 0.7),
		Vector2(radius * 0.92, radius * 0.76),
	]), base.darkened(0.32))
	ci.draw_circle(Vector2(0, -radius * 0.34), radius * 0.4, Color("#15181b"))
	ci.draw_circle(Vector2(-radius * 0.15, -radius * 0.40), radius * 0.07, Color("#b2f2bb"))
	ci.draw_circle(Vector2(radius * 0.15, -radius * 0.40), radius * 0.07, Color("#b2f2bb"))
	ci.draw_line(Vector2(radius * 0.62, radius * 0.08), Vector2(radius * 1.05, radius * 0.62), Color("#6b7280"), 2.0)
	var censer := Vector2(radius * 1.05, radius * 0.72)
	ci.draw_circle(censer, radius * 0.18, Color("#3f6212"))
	ci.draw_circle(censer, radius * 0.12, Color("#d9f99d"))
	ci.draw_arc(censer, radius * 0.22, 0, TAU, 12, Color(0.7, 1.0, 0.6, 0.6), 1.5)
	for i in 3:
		ci.draw_circle(censer + Vector2(0, -radius * (0.28 + 0.12 * float(i))), radius * (0.08 - 0.015 * float(i)),
			Color(0.62, 0.98, 0.58, 0.40 - 0.08 * float(i)))

static func _draw_stalker(ci: CanvasItem, radius: float, base: Color) -> void:
	# Low, long-limbed hunter: four legs and a spine of bone hooks.
	ci.draw_circle(Vector2(-radius * 0.2, 0), radius * 0.72, base.darkened(0.34))
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(radius * 0.8, 0), Vector2(-radius * 0.2, -radius * 0.65),
		Vector2(-radius * 0.52, 0), Vector2(-radius * 0.2, radius * 0.65),
	]), base)
	for side in [-1.0, 1.0]:
		for k in 2:
			var x := -radius * 0.3 + radius * 0.55 * float(k)
			ci.draw_line(Vector2(x, side * radius * 0.4), Vector2(x - radius * 0.18, side * radius * 1.15),
				base.darkened(0.48), 4.0)
	ci.draw_line(Vector2(-radius * 0.35, -radius * 0.5), Vector2(radius * 0.35, -radius * 0.95),
		Color("#e7d7c1"), 3.0)
	for i in 3:
		var x := -radius * 0.15 + radius * 0.22 * float(i)
		ci.draw_line(Vector2(x, -radius * 0.68), Vector2(x + radius * 0.1, -radius * 1.08), Color("#f1e4d0"), 2.0)
	ci.draw_circle(Vector2(radius * 0.48, -radius * 0.22), radius * 0.10, Color("#ff3b30"))
	ci.draw_circle(Vector2(radius * 0.58, -radius * 0.18), radius * 0.045, Color("#fff5f5"))

static func _draw_bellkeeper(ci: CanvasItem, radius: float, base: Color) -> void:
	# A bell hung in a hunched iron frame, tolling a bone ring.
	ci.draw_circle(Vector2.ZERO, radius * 1.24, Color(0.9, 0.7, 0.25, 0.08))
	ci.draw_rect(Rect2(Vector2(-radius * 0.2, -radius * 1.45), Vector2(radius * 0.4, radius * 0.6)), base.darkened(0.55))
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(-radius * 0.86, radius * 0.58), Vector2(-radius * 0.62, -radius * 0.92),
		Vector2(0, -radius * 1.26), Vector2(radius * 0.62, -radius * 0.92),
		Vector2(radius * 0.86, radius * 0.58),
	]), base.darkened(0.26))
	ci.draw_circle(Vector2(0, -radius * 0.46), radius * 0.34, Color("#16130d"))
	ci.draw_circle(Vector2(-radius * 0.14, -radius * 0.50), radius * 0.075, Color("#ffd43b"))
	ci.draw_circle(Vector2(radius * 0.14, -radius * 0.50), radius * 0.075, Color("#ffd43b"))
	ci.draw_circle(Vector2(0, radius * 0.58), radius * 0.16, Color("#e9d8b4"))
	ci.draw_arc(Vector2(0, radius * 0.58), radius * 0.28, 0, TAU, 18, Color(0.95, 0.78, 0.32, 0.75), 2.0)
	for side in [-1.0, 1.0]:
		ci.draw_line(Vector2(side * radius * 0.72, radius * 0.05), Vector2(side * radius * 1.2, radius * 0.5),
			base.darkened(0.5), 8.0)

static func _draw_hollow_sun(ci: CanvasItem, radius: float, base: Color) -> void:
	# An eclipse: black disc, torn corona, a ring of pale fire.
	for i in 14:
		var a := TAU * float(i) / 14.0
		var inner := radius * 1.12
		var outer := radius * (1.38 + 0.14 * float(i % 3))
		ci.draw_line(Vector2.from_angle(a) * inner, Vector2.from_angle(a) * outer,
			Color(1.0, 0.62, 0.22, 0.45), 3.0)
	ci.draw_circle(Vector2.ZERO, radius * 1.18, Color(1.0, 0.55, 0.18, 0.12))
	ci.draw_circle(Vector2.ZERO, radius, Color("#07080b"))
	ci.draw_arc(Vector2.ZERO, radius * 1.02, 0, TAU, 40, Color("#ffd166"), 3.0)
	ci.draw_circle(Vector2(-radius * 0.16, -radius * 0.08), radius * 0.08, Color("#ffec99"))
	ci.draw_circle(Vector2(radius * 0.2, -radius * 0.05), radius * 0.08, Color("#ffec99"))
	ci.draw_arc(Vector2.ZERO, radius * 0.42, PI * 0.15, PI * 0.85, 18, Color("#ff8787"), 2.5)

static func _draw_boss(ci: CanvasItem, radius: float, base: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(-radius * 0.7, -radius * 0.85), Vector2(-radius * 0.45, -radius * 1.45),
		Vector2(-radius * 0.2, -radius * 0.85),
	]), base.darkened(0.35))
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(radius * 0.7, -radius * 0.85), Vector2(radius * 0.45, -radius * 1.45),
		Vector2(radius * 0.2, -radius * 0.85),
	]), base.darkened(0.35))
	ci.draw_circle(Vector2.ZERO, radius, base.darkened(0.4))
	ci.draw_circle(Vector2.ZERO, radius * 0.9, base.darkened(0.2))
	for i in 8:
		var a := TAU * float(i) / 8.0
		ci.draw_circle(Vector2(cos(a), sin(a)) * radius * 0.55, radius * 0.16, base.darkened(0.5))
	ci.draw_circle(Vector2(0, radius * 0.1), radius * 0.35, base.darkened(0.55))
	ci.draw_circle(Vector2(-radius * 0.28, -radius * 0.25), radius * 0.156, Color("#ffcc00"))
	ci.draw_circle(Vector2(radius * 0.28, -radius * 0.25), radius * 0.156, Color("#ffcc00"))
	ci.draw_arc(Vector2.ZERO, radius, 0, TAU, 36, Color(1.0, 0.4, 0.3, 0.6), 3.0)


static func _draw_warden(ci: CanvasItem, radius: float, base: Color) -> void:
	# Siege engine: square furnace body, chimneys, glowing vents.
	ci.draw_rect(Rect2(Vector2(-radius * 1.05, -radius * 0.85), Vector2(radius * 2.1, radius * 1.7)),
		base.darkened(0.48))
	ci.draw_rect(Rect2(Vector2(-radius * 0.9, -radius * 0.7), Vector2(radius * 1.8, radius * 1.4)),
		base.darkened(0.28))
	for side in [-1.0, 1.0]:
		ci.draw_rect(Rect2(Vector2(side * radius * 0.92 - radius * 0.16, -radius * 1.3),
			Vector2(radius * 0.32, radius * 0.55)), base.darkened(0.55))
		ci.draw_circle(Vector2(side * radius * 0.92, -radius * 1.32), radius * 0.1,
			Color(1.0, 0.5, 0.15, 0.7))
	# Furnace mouth.
	ci.draw_rect(Rect2(Vector2(-radius * 0.36, -radius * 0.16), Vector2(radius * 0.72, radius * 0.62)),
		Color("#2a1206"))
	ci.draw_rect(Rect2(Vector2(-radius * 0.28, -radius * 0.06), Vector2(radius * 0.56, radius * 0.42)),
		Color("#ff7b00"))
	ci.draw_circle(Vector2(0, radius * 0.16), radius * 0.12, Color("#ffe066"))
	for i in 5:
		var x := -radius * 0.78 + radius * 0.39 * float(i)
		ci.draw_line(Vector2(x, -radius * 0.92), Vector2(x, -radius * 0.62),
			Color(1.0, 0.55, 0.2, 0.55), 3.0)
	ci.draw_arc(Vector2.ZERO, radius * 1.18, 0, TAU, 32, Color(1.0, 0.45, 0.15, 0.6), 3.0)

static func _draw_krampus(ci: CanvasItem, radius: float, base: Color) -> void:
	# A hunched goat-demon with curled horns, chains and a toy sack.
	ci.draw_circle(Vector2.ZERO, radius * 1.28, Color(0.55, 0.08, 0.10, 0.10))
	# Sack behind the body.
	ci.draw_circle(Vector2(-radius * 0.78, radius * 0.38), radius * 0.62, Color("#8f5b2e"))
	ci.draw_arc(Vector2(-radius * 0.78, radius * 0.38), radius * 0.62, 0.2, PI - 0.2, 18, Color("#c99a5b"), 3.0)
	# Shaggy body.
	ci.draw_circle(Vector2.ZERO, radius, base.darkened(0.30))
	ci.draw_circle(Vector2(0, radius * 0.12), radius * 0.82, base)
	for i in 10:
		var a := TAU * float(i) / 10.0
		var p := Vector2(cos(a), sin(a)) * radius * 0.84
		ci.draw_circle(p, radius * 0.14, base.darkened(0.12))
	# Goat horns: thick at the brow, swept out and up to a pale tip.
	for side in [-1.0, 1.0]:
		var pts := PackedVector2Array([
			Vector2(side * radius * 0.40, -radius * 0.72),
			Vector2(side * radius * 0.66, -radius * 1.04),
			Vector2(side * radius * 0.94, -radius * 1.22),
			Vector2(side * radius * 1.06, -radius * 1.04),
		])
		ci.draw_polyline(pts, Color("#6b4a2a"), 8.0)
		ci.draw_polyline(pts, Color("#e9d8b4"), 4.0)
		ci.draw_circle(pts[pts.size() - 1], 3.0, Color("#fff3bf"))
	# Hunched arms with bone claws.
	for side in [-1.0, 1.0]:
		ci.draw_line(Vector2(side * radius * 0.66, radius * 0.02),
			Vector2(side * radius * 1.08, radius * 0.34), base.darkened(0.45), 10.0)
		for k in 3:
			var cy := radius * (0.26 + float(k) * 0.09)
			ci.draw_line(Vector2(side * radius * 1.02, cy),
				Vector2(side * radius * 1.22, cy + radius * 0.10), Color("#e9d8b4"), 2.0)
	# Ears and face.
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(-radius * 0.45, -radius * 0.45), Vector2(-radius * 0.95, -radius * 0.72),
		Vector2(-radius * 0.42, -radius * 0.12),
	]), base.darkened(0.18))
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(radius * 0.45, -radius * 0.45), Vector2(radius * 0.95, -radius * 0.72),
		Vector2(radius * 0.42, -radius * 0.12),
	]), base.darkened(0.18))
	# Heavy brow and muzzle give the red mass a readable goat-demon face.
	ci.draw_circle(Vector2(0, -radius * 0.20), radius * 0.48, Color("#2b1a1a"))
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(-radius * 0.52, -radius * 0.38), Vector2(-radius * 0.10, -radius * 0.26),
		Vector2(-radius * 0.46, -radius * 0.14),
	]), Color("#170d0d"))
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(radius * 0.52, -radius * 0.38), Vector2(radius * 0.10, -radius * 0.26),
		Vector2(radius * 0.46, -radius * 0.14),
	]), Color("#170d0d"))
	ci.draw_circle(Vector2(0, radius * 0.06), radius * 0.30, Color("#4a2727"))
	ci.draw_circle(Vector2(-radius * 0.10, radius * 0.02), radius * 0.045, Color("#160b0b"))
	ci.draw_circle(Vector2(radius * 0.10, radius * 0.02), radius * 0.045, Color("#160b0b"))
	ci.draw_circle(Vector2(-radius * 0.19, -radius * 0.27), radius * 0.088, Color("#ff4d4d"))
	ci.draw_circle(Vector2(radius * 0.19, -radius * 0.27), radius * 0.088, Color("#ff4d4d"))
	ci.draw_circle(Vector2(-radius * 0.19, -radius * 0.27), radius * 0.035, Color("#ffe066"))
	ci.draw_circle(Vector2(radius * 0.19, -radius * 0.27), radius * 0.035, Color("#ffe066"))
	# Jagged grin.
	ci.draw_polyline(PackedVector2Array([
		Vector2(-radius * 0.30, radius * 0.04), Vector2(-radius * 0.14, radius * 0.16),
		Vector2(0, radius * 0.06), Vector2(radius * 0.14, radius * 0.16),
		Vector2(radius * 0.30, radius * 0.04),
	]), Color("#ffd8a8"), 3.0)
	# Chain and little bells.
	ci.draw_arc(Vector2(radius * 0.68, radius * 0.42), radius * 0.28, -PI * 0.2, PI * 1.1, 12, Color("#ced4da"), 3.0)
	ci.draw_circle(Vector2(radius * 0.90, radius * 0.62), radius * 0.10, Color("#ffd166"))
	ci.draw_circle(Vector2(radius * 0.92, radius * 0.72), radius * 0.05, Color("#b08900"))

static func _draw_frost_king(ci: CanvasItem, radius: float, base: Color) -> void:
	# A tall crystalline monarch in a snow-crusted cloak.
	ci.draw_circle(Vector2.ZERO, radius * 1.30, Color(0.45, 0.80, 1.0, 0.10))
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(-radius * 0.86, radius * 0.95), Vector2(-radius * 0.58, -radius * 0.42),
		Vector2(0, -radius * 0.72), Vector2(radius * 0.58, -radius * 0.42),
		Vector2(radius * 0.86, radius * 0.95),
	]), base.darkened(0.42))
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(-radius * 0.58, radius * 0.82), Vector2(-radius * 0.34, -radius * 0.22),
		Vector2(0, -radius * 0.52), Vector2(radius * 0.34, -radius * 0.22),
		Vector2(radius * 0.58, radius * 0.82),
	]), base.darkened(0.18))
	# Shoulder ice spikes.
	for side in [-1.0, 1.0]:
		for k in 3:
			var x: float = side * radius * (0.58 + float(k) * 0.10)
			var y := -radius * (0.28 - float(k) * 0.10)
			ci.draw_colored_polygon(PackedVector2Array([
				Vector2(x, y + radius * 0.20), Vector2(x + side * radius * 0.12, y - radius * 0.28),
				Vector2(x + side * radius * 0.22, y + radius * 0.18),
			]), Color("#d0f0ff"))
	# Pale face.
	ci.draw_circle(Vector2(0, -radius * 0.34), radius * 0.42, Color("#d8f3ff"))
	ci.draw_circle(Vector2(-radius * 0.16, -radius * 0.38), radius * 0.072, Color("#0b4f6c"))
	ci.draw_circle(Vector2(radius * 0.16, -radius * 0.38), radius * 0.072, Color("#0b4f6c"))
	ci.draw_circle(Vector2(-radius * 0.16, -radius * 0.38), radius * 0.026, Color("#9be7ff"))
	ci.draw_circle(Vector2(radius * 0.16, -radius * 0.38), radius * 0.026, Color("#9be7ff"))
	ci.draw_line(Vector2(-radius * 0.14, -radius * 0.14), Vector2(radius * 0.14, -radius * 0.14), Color("#4d7c8a"), 2.0)
	# Jagged crown.
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(-radius * 0.46, -radius * 0.68), Vector2(-radius * 0.54, -radius * 1.18),
		Vector2(-radius * 0.24, -radius * 0.86), Vector2(0, -radius * 1.30),
		Vector2(radius * 0.24, -radius * 0.86), Vector2(radius * 0.54, -radius * 1.18),
		Vector2(radius * 0.46, -radius * 0.68),
	]), Color("#e7fbff"))
	ci.draw_circle(Vector2(0, -radius * 0.92), radius * 0.09, Color("#7be3ff"))
	# Staff with a floating crystal.
	var sx := radius * 0.96
	ci.draw_line(Vector2(sx, radius * 0.88), Vector2(sx, -radius * 0.66), Color("#a5d8ff"), 4.0)
	ci.draw_circle(Vector2(sx, -radius * 0.86), radius * 0.18, Color(0.55, 0.91, 1.0, 0.22))
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(sx, -radius * 1.12), Vector2(sx + radius * 0.16, -radius * 0.86),
		Vector2(sx, -radius * 0.60), Vector2(sx - radius * 0.16, -radius * 0.86),
	]), Color("#b8f2ff"))
	ci.draw_arc(Vector2.ZERO, radius * 1.06, 0.0, TAU, 32, Color(0.55, 0.90, 1.0, 0.55), 2.5)

static func _draw_stag(ci: CanvasItem, radius: float, base: Color) -> void:
	# A blood-soaked stag: dark hide, pale ribcage, branching bone antlers.
	ci.draw_circle(Vector2.ZERO, radius * 1.26, Color(0.75, 0.10, 0.12, 0.10))
	ci.draw_circle(Vector2(-radius * 0.62, radius * 0.30), radius * 0.52, base.darkened(0.42))
	ci.draw_circle(Vector2(radius * 0.62, radius * 0.30), radius * 0.52, base.darkened(0.42))
	ci.draw_circle(Vector2.ZERO, radius, base.darkened(0.30))
	ci.draw_circle(Vector2(0, radius * 0.10), radius * 0.80, base)
	for k in 3:
		var ry := radius * (0.02 + float(k) * 0.20)
		ci.draw_arc(Vector2(0, ry), radius * 0.46, 0.25, PI - 0.25, 12, Color(0.95, 0.86, 0.72, 0.55), 2.5)
	ci.draw_circle(Vector2(0, -radius * 0.52), radius * 0.44, base.darkened(0.18))
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(-radius * 0.22, -radius * 0.62), Vector2(0, -radius * 0.98),
		Vector2(radius * 0.22, -radius * 0.62),
	]), base.darkened(0.34))
	for side in [-1.0, 1.0]:
		var root := Vector2(side * radius * 0.24, -radius * 0.86)
		var tip := Vector2(side * radius * 0.92, -radius * 1.62)
		ci.draw_line(root, tip, Color("#e9d8b4"), 6.0)
		ci.draw_line(root.lerp(tip, 0.35), root.lerp(tip, 0.35) + Vector2(side * radius * 0.42, -radius * 0.10), Color("#e9d8b4"), 4.0)
		ci.draw_line(root.lerp(tip, 0.62), root.lerp(tip, 0.62) + Vector2(side * radius * 0.34, radius * 0.14), Color("#e9d8b4"), 4.0)
		ci.draw_line(root.lerp(tip, 0.82), root.lerp(tip, 0.82) + Vector2(side * radius * 0.30, -radius * 0.16), Color("#fff3bf"), 3.0)
		ci.draw_circle(tip, 3.0, Color("#ff8787"))
	ci.draw_circle(Vector2(-radius * 0.16, -radius * 0.56), radius * 0.09, Color("#ff4d4d"))
	ci.draw_circle(Vector2(radius * 0.16, -radius * 0.56), radius * 0.09, Color("#ff4d4d"))
	ci.draw_circle(Vector2(-radius * 0.16, -radius * 0.56), radius * 0.035, Color("#ffe066"))
	ci.draw_circle(Vector2(radius * 0.16, -radius * 0.56), radius * 0.035, Color("#ffe066"))
	ci.draw_arc(Vector2.ZERO, radius * 1.04, 0.0, TAU, 32, Color(0.90, 0.22, 0.22, 0.55), 2.5)

static func _draw_sovereign(ci: CanvasItem, radius: float, base: Color) -> void:
	# A crowned mire lord: tattered cloak, bone crown, a blood orb in each hand.
	ci.draw_circle(Vector2.ZERO, radius * 1.30, Color(0.62, 0.08, 0.20, 0.10))
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(-radius * 0.92, radius * 0.98), Vector2(-radius * 0.62, -radius * 0.34),
		Vector2(0, -radius * 0.66), Vector2(radius * 0.62, -radius * 0.34),
		Vector2(radius * 0.92, radius * 0.98),
	]), base.darkened(0.48))
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(-radius * 0.60, radius * 0.86), Vector2(-radius * 0.36, -radius * 0.18),
		Vector2(0, -radius * 0.48), Vector2(radius * 0.36, -radius * 0.18),
		Vector2(radius * 0.60, radius * 0.86),
	]), base.darkened(0.20))
	ci.draw_circle(Vector2(0, -radius * 0.30), radius * 0.40, Color("#1a0a10"))
	ci.draw_circle(Vector2(-radius * 0.15, -radius * 0.36), radius * 0.075, Color("#ff6b6b"))
	ci.draw_circle(Vector2(radius * 0.15, -radius * 0.36), radius * 0.075, Color("#ff6b6b"))
	ci.draw_arc(Vector2(0, -radius * 0.12), radius * 0.16, 0.15, PI - 0.15, 10, Color("#ffd8a8"), 2.5)
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(-radius * 0.44, -radius * 0.64), Vector2(-radius * 0.52, -radius * 1.16),
		Vector2(-radius * 0.22, -radius * 0.84), Vector2(0, -radius * 1.28),
		Vector2(radius * 0.22, -radius * 0.84), Vector2(radius * 0.52, -radius * 1.16),
		Vector2(radius * 0.44, -radius * 0.64),
	]), Color("#e9d8b4"))
	ci.draw_circle(Vector2(0, -radius * 0.90), radius * 0.085, Color("#e03131"))
	for side in [-1.0, 1.0]:
		var orb := Vector2(side * radius * 0.98, radius * 0.10)
		ci.draw_circle(orb, radius * 0.30, Color(0.88, 0.18, 0.24, 0.18))
		ci.draw_circle(orb, radius * 0.20, Color("#c92a2a"))
		ci.draw_circle(orb + Vector2(-radius * 0.06, -radius * 0.06), radius * 0.07, Color("#ff8787"))
		ci.draw_line(Vector2(side * radius * 0.60, radius * 0.06), orb, base.darkened(0.40), 8.0)
	ci.draw_arc(Vector2.ZERO, radius * 1.06, 0.0, TAU, 32, Color(0.88, 0.20, 0.28, 0.55), 2.5)

static func _draw_golden(ci: CanvasItem, radius: float, base: Color) -> void:
	ci.draw_circle(Vector2.ZERO, radius * 1.4, Color(1, 0.82, 0.2, 0.10))
	ci.draw_circle(Vector2.ZERO, radius, base.darkened(0.25))
	ci.draw_circle(Vector2.ZERO, radius * 0.8, base)
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(-radius * 0.65, -radius * 0.75), Vector2(-radius * 0.45, -radius * 1.2),
		Vector2(-radius * 0.15, -radius * 0.8), Vector2(0, -radius * 1.3),
		Vector2(radius * 0.15, -radius * 0.8), Vector2(radius * 0.45, -radius * 1.2),
		Vector2(radius * 0.65, -radius * 0.75),
	]), Color("#fff3bf"))
	for i in 4:
		var a := TAU * float(i) / 4.0
		ci.draw_circle(Vector2(cos(a), sin(a)) * radius * 1.25, radius * 0.078, Color(1, 1, 0.8, 0.8))
	ci.draw_circle(Vector2(-radius * 0.22, -radius * 0.1), radius * 0.072, Color("#8a5a00"))
	ci.draw_circle(Vector2(radius * 0.22, -radius * 0.1), radius * 0.072, Color("#8a5a00"))


# ---------------------------------------------------------------------------
# PROJECTILES / PICKUPS
# ---------------------------------------------------------------------------
## Bullet, centred on the origin and pointing along +X. The baked tile is
## 40x22, so the streak and core stay inside the tile.
static func bullet(ci: CanvasItem, hostile: bool, crit: bool) -> void:
	if hostile:
		ci.draw_circle(Vector2.ZERO, 7.0, Color(0.75, 0.5, 1.0, 0.18))
		ci.draw_circle(Vector2.ZERO, 4.5, Color("#c084fc"))
		ci.draw_circle(Vector2.ZERO, 2.0, Color(1, 1, 1, 0.9))
		return
	var c := Color("#ffe066") if crit else Color("#fff1a8")
	ci.draw_line(Vector2(-11.0, 0), Vector2(4.0, 0), Color(c.r, c.g, c.b, 0.18), 9.0 if crit else 7.0)
	ci.draw_line(Vector2(-9.0, 0), Vector2(4.0, 0), Color(c.r, c.g, c.b, 0.45), 5.0 if crit else 4.0)
	ci.draw_circle(Vector2.ZERO, 3.2 if crit else 2.6, c)
	ci.draw_circle(Vector2.ZERO, 1.4, Color.WHITE)


## XP gem for one balance tier, drawn at its natural radius.
static func gem(ci: CanvasItem, color: Color, radius: float) -> void:
	var c := Vector2.ZERO
	ci.draw_circle(c, radius * 2.1, Color(color.r, color.g, color.b, 0.08))
	ci.draw_colored_polygon(PackedVector2Array([
		c + Vector2(0, -radius), c + Vector2(radius * 0.78, 0),
		c + Vector2(0, radius), c + Vector2(-radius * 0.78, 0),
	]), color)
	ci.draw_colored_polygon(PackedVector2Array([
		c + Vector2(0, -radius * 0.55), c + Vector2(radius * 0.4, 0),
		c + Vector2(0, radius * 0.55), c + Vector2(-radius * 0.4, 0),
	]), color.lightened(0.45))
	ci.draw_arc(c, radius * 1.5, 0, TAU, 16, Color(color.r, color.g, color.b, 0.35), 1.5)


static func soul(ci: CanvasItem) -> void:
	var c := Vector2(0, -1.5)
	# Outer ethereal aura.
	ci.draw_circle(c, 16.0, Color(1.0, 0.82, 0.25, 0.10))
	ci.draw_circle(c, 10.5, Color(1.0, 0.84, 0.30, 0.20))
	# Wisp tail.
	ci.draw_colored_polygon(PackedVector2Array([
		c + Vector2(-5.5, 1.0),
		c + Vector2(0.0, 12.5),
		c + Vector2(5.5, 1.0),
		c + Vector2(0.0, 3.5),
	]), Color("#f59f00"))
	# Main soul body + bright core.
	ci.draw_circle(c, 6.8, Color("#ffd43b"))
	ci.draw_arc(c, 8.8, 0.0, TAU, 24, Color(1.0, 0.90, 0.50, 0.45), 1.2)
	ci.draw_circle(c + Vector2(0, -0.5), 3.6, Color("#fff3bf"))
	ci.draw_circle(c + Vector2(-1.2, -1.6), 1.4, Color(1.0, 1.0, 1.0, 0.9))


## Soft round particle used by the FX layer.
static func dot(ci: CanvasItem, radius: float) -> void:
	ci.draw_circle(Vector2.ZERO, radius, Color.WHITE)


## Soft ring, used for slowed zombies.
static func soft_ring(ci: CanvasItem, radius: float, color: Color, width: float) -> void:
	ci.draw_arc(Vector2.ZERO, radius, 0, TAU, 24, color, width)


## Small flame used for burning zombies.
static func flame(ci: CanvasItem, height: float) -> void:
	var h := height * 0.5
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(-h * 0.42, h), Vector2(0, -h), Vector2(h * 0.42, h),
	]), Color(1.0, 0.45, 0.1, 0.8))
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(-h * 0.2, h), Vector2(0, -h * 0.62), Vector2(h * 0.2, h),
	]), Color(1.0, 0.85, 0.35, 0.9))


# ---------------------------------------------------------------------------
# ARENA
# ---------------------------------------------------------------------------
const ARENA_TILE := 500.0
const CHECKER := 250.0
const GRID_STEP := 100.0

## One seamless 500x500 floor tile: checker patches, grid lines and flecks.
static func arena_tile(ci: CanvasItem, tile: float, flecks: Array) -> void:
	ci.draw_rect(Rect2(0, 0, tile, tile), Color("#0d1118"))
	var cells := int(round(tile / CHECKER))
	for cx in cells:
		for cy in cells:
			if (cx + cy) % 2 == 0:
				ci.draw_rect(Rect2(cx * CHECKER, cy * CHECKER, CHECKER, CHECKER), Color(1, 1, 1, 0.012))
	var steps := int(round(tile / GRID_STEP))
	for i in steps + 1:
		var p := float(i) * GRID_STEP
		var major := int(round(p / GRID_STEP)) % 5 == 0
		var col := Color(0.32, 0.42, 0.52, 0.10 if major else 0.045)
		ci.draw_line(Vector2(p, 0), Vector2(p, tile), col, 1.5 if major else 1.0)
		ci.draw_line(Vector2(0, p), Vector2(tile, p), col, 1.5 if major else 1.0)
	for f in flecks:
		ci.draw_circle(f.p, f.r, Color(0.7, 0.8, 0.9, f.a))
