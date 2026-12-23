extends Node
## ART CACHE - bakes all procedural vector art into texture atlases once at
## startup. The GL compatibility renderer pays a driver draw call per vector
## primitive, so drawing hundreds of shapes every frame for every zombie tanked
## the frame rate. Entities now draw a single atlas quad instead.
##
## Baking happens in SubViewports that are rendered with 2x supersampling and
## downscaled, which gives the shapes clean antialiased edges.

signal baked

const EntityArt := preload("res://scripts/game/entity_art.gd")

const TILE := 144                       # Zombie tile size in pixels.
const CANON_RADIUS := 32.0              # Radius the zombie tiles are drawn at.
const SS := 2                           # Supersample factor used while baking.

# A distinct little-hat color per zombie variant, in ZOMBIE_VARIANTS order.
const HAT_COLORS := [
	"#e63946", "#2a9d8f", "#f4a261", "#e76f51", "#9d4edd", "#06d6a0", "#ffd166",
	"#ef476f", "#118ab2", "#f78c6b", "#90be6d", "#7209b7", "#4cc9f0", "#ff7b00",
	"#f72585", "#38b000", "#4895ef", "#fee440", "#d90429", "#2ec4b6", "#ff9e00",
	"#3f37c9", "#ff5d8f", "#588157", "#b5179e", "#56cfe1", "#fb8500",
]

const PROP_SIZE := Vector2i(512, 128)
const ARENA_TILE_SIZE := 500

# Zombie variants baked into the atlas, in tile order.
const ZOMBIE_VARIANTS := [
	{"type": "walker", "elite": false},
	{"type": "walker", "elite": true},
	{"type": "runner", "elite": false},
	{"type": "runner", "elite": true},
	{"type": "tank", "elite": false},
	{"type": "tank", "elite": true},
	{"type": "spitter", "elite": false},
	{"type": "spitter", "elite": true},
	{"type": "exploder", "elite": false},
	{"type": "exploder", "elite": true},
	{"type": "boss", "elite": false},
	{"type": "golden", "elite": false},
	{"type": "bulwark", "elite": false},
	{"type": "bulwark", "elite": true},
	{"type": "burrower", "elite": false},
	{"type": "burrower", "elite": true},
	{"type": "shrieker", "elite": false},
	{"type": "shrieker", "elite": true},
	{"type": "warden", "elite": false},
	{"type": "censer", "elite": false},
	{"type": "censer", "elite": true},
	{"type": "stalker", "elite": false},
	{"type": "stalker", "elite": true},
	{"type": "bellkeeper", "elite": false},
	{"type": "hollow_sun", "elite": false},
	{"type": "krampus", "elite": false},
	{"type": "frost_king", "elite": false},
	{"type": "sanguine_stag", "elite": false},
	{"type": "mire_sovereign", "elite": false},
]

# Prop rects inside the prop atlas (positions in final 1x pixels).
const BULLET_NORMAL := Rect2(0, 0, 40, 22)
const BULLET_CRIT := Rect2(40, 0, 40, 22)
const BULLET_HOSTILE := Rect2(80, 0, 40, 22)
const GEM_TILES := [
	Rect2(0, 32, 44, 44),
	Rect2(44, 32, 44, 44),
	Rect2(88, 32, 44, 44),
]
const SOUL_TILE := Rect2(132, 32, 48, 48)
const RING_TILE := Rect2(248, 32, 64, 64)
const FLAME_TILE := Rect2(312, 32, 24, 48)
const DOT_TILE := Rect2(336, 32, 32, 32)

var zombie_atlas: ImageTexture = null
var prop_atlas: ImageTexture = null
var arena_texture: ImageTexture = null
var is_baked := false

var _variant_index := {}


func _ready() -> void:
	for i in ZOMBIE_VARIANTS.size():
		var v: Dictionary = ZOMBIE_VARIANTS[i]
		_variant_index["%s:%s" % [v.type, "1" if v.elite else "0"]] = i
	if DisplayServer.get_name() == "headless":
		# No rendering device: gameplay logic still runs, nothing is drawn.
		return
	call_deferred("_bake_all")


# ---------------------------------------------------------------------------
# PUBLIC LOOKUPS
# ---------------------------------------------------------------------------
func zombie_region(type_key: String, elite: bool) -> Rect2:
	var key := "%s:%s" % [type_key, "1" if elite else "0"]
	var idx: int = _variant_index.get(key, _variant_index.get("%s:0" % type_key, -1))
	if idx < 0:
		return Rect2()
	return Rect2(float(idx * TILE), 0.0, float(TILE), float(TILE))


## Side length of the quad that draws a zombie of the given radius at 1x.
func zombie_quad(radius: float) -> float:
	return radius * float(TILE) / CANON_RADIUS


func bullet_region(hostile: bool, crit: bool) -> Rect2:
	if hostile:
		return BULLET_HOSTILE
	return BULLET_CRIT if crit else BULLET_NORMAL


func gem_region(tier: int) -> Rect2:
	return GEM_TILES[clampi(tier, 0, GEM_TILES.size() - 1)]


# ---------------------------------------------------------------------------
# BAKING
# ---------------------------------------------------------------------------
func _bake_all() -> void:
	var t0 := Time.get_ticks_msec()
	var zombie_img := await _render(Vector2i(TILE * ZOMBIE_VARIANTS.size(), TILE), _paint_zombies, SS)
	if zombie_img != null:
		zombie_atlas = ImageTexture.create_from_image(zombie_img)
	var t1 := Time.get_ticks_msec()
	var prop_img := await _render(PROP_SIZE, _paint_props, SS)
	if prop_img != null:
		prop_atlas = ImageTexture.create_from_image(prop_img)
	var t2 := Time.get_ticks_msec()
	var arena_img := await _render(Vector2i(ARENA_TILE_SIZE, ARENA_TILE_SIZE), _paint_arena, SS)
	if arena_img != null:
		arena_texture = ImageTexture.create_from_image(arena_img)
	var t3 := Time.get_ticks_msec()
	is_baked = true
	baked.emit()
	if OS.is_debug_build():
		print("ART_BAKE zombie=%dms prop=%dms arena=%dms total=%dms" % [t1 - t0, t2 - t1, t3 - t2, t3 - t0])


## Renders one canvas of `size` (in final pixels) at `ss` times the resolution,
## then downscales the result so the baked art is antialiased.
func _render(size: Vector2i, painter: Callable, ss: int) -> Image:
	var vp := SubViewport.new()
	vp.size = size * ss
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var canvas := BakeCanvas.new()
	canvas.painter = painter
	canvas.ss = ss
	vp.add_child(canvas)
	add_child(vp)
	var img: Image = null
	for attempt in 4:
		await RenderingServer.frame_post_draw
		await get_tree().process_frame
		var tex := vp.get_texture()
		if tex == null:
			print("ART bake: viewport texture null, size=", vp.size)
			continue
		img = tex.get_image()
		if img != null and not img.is_empty():
			break
		print("ART bake: empty image on attempt ", attempt, " size=", vp.size)
	remove_child(vp)
	vp.queue_free()
	if img == null:
		return null
	if ss > 1:
		img.resize(size.x, size.y, Image.INTERPOLATE_LANCZOS)
	return img


func _paint_zombies(ci: CanvasItem, ss: int) -> void:
	for i in ZOMBIE_VARIANTS.size():
		var v: Dictionary = ZOMBIE_VARIANTS[i]
		var type_key := String(v.type)
		var elite := bool(v.elite)
		var data: Dictionary = Balance.ZOMBIE_TYPES.get(type_key, {})
		var color := Balance.type_color(type_key)
		if elite:
			color = color.lerp(Color("#ffcf40"), 0.45)
		var origin := Vector2(float(i * TILE) + float(TILE) * 0.5, float(TILE) * 0.5)
		ci.draw_set_transform(origin * float(ss), 0.0, Vector2(float(ss), float(ss)))
		EntityArt.zombie_shadow(ci, CANON_RADIUS)
		if elite:
			EntityArt.zombie_aura(ci, CANON_RADIUS)
		EntityArt.zombie_shape(ci, String(data.get("shape", type_key)), CANON_RADIUS, color)
		EntityArt.zombie_hat(ci, CANON_RADIUS, Color(HAT_COLORS[i % HAT_COLORS.size()]))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _paint_props(ci: CanvasItem, ss: int) -> void:
	# Bullets.
	_place(ci, BULLET_NORMAL, ss)
	EntityArt.bullet(ci, false, false)
	_place(ci, BULLET_CRIT, ss)
	EntityArt.bullet(ci, false, true)
	_place(ci, BULLET_HOSTILE, ss)
	EntityArt.bullet(ci, true, false)
	# Gems.
	for tier in GEM_TILES.size():
		var t: Dictionary = Balance.XP_GEM_TIERS[tier]
		_place(ci, GEM_TILES[tier], ss)
		EntityArt.gem(ci, Color(t.color), float(t.radius))
	# Soul.
	_place(ci, SOUL_TILE, ss)
	EntityArt.soul(ci)
	# Slow ring.
	_place(ci, RING_TILE, ss)
	EntityArt.soft_ring(ci, 27.0, Color(0.4, 0.85, 0.95, 0.45), 2.0)
	# Flame.
	_place(ci, FLAME_TILE, ss)
	EntityArt.flame(ci, 46.0)
	# Particle dot.
	_place(ci, DOT_TILE, ss)
	EntityArt.dot(ci, 14.0)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Positions the painter at the centre of `rect` (final pixels) scaled by `ss`.
func _place(ci: CanvasItem, rect: Rect2, ss: int) -> void:
	ci.draw_set_transform(rect.get_center() * float(ss), 0.0, Vector2(float(ss), float(ss)))


func _paint_arena(ci: CanvasItem, ss: int) -> void:
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(float(ss), float(ss)))
	var flecks: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 20241117
	# 22 flecks per 500x500 tile matches the original 1400 flecks across the arena.
	for i in 22:
		flecks.append({
			"p": Vector2(rng.randf_range(0.0, float(ARENA_TILE_SIZE)),
				rng.randf_range(0.0, float(ARENA_TILE_SIZE))),
			"r": rng.randf_range(1.0, 4.0),
			"a": rng.randf_range(0.02, 0.07),
		})
	EntityArt.arena_tile(ci, float(ARENA_TILE_SIZE), flecks)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


class BakeCanvas extends Node2D:
	var painter: Callable
	var ss := 1

	func _draw() -> void:
		if painter.is_valid():
			painter.call(self, ss)
