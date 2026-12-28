extends Node2D
## LOW-END BATCH - one CanvasItem that paints every normal zombie body or every
## bullet in a single _draw() pass. At 200 bodies the per-node CanvasItems were
## the dominant GPU cost on weak devices (600+ draw calls); batching them into
## one item removes that overhead while the simulation is untouched.
##
## Bosses keep their own nodes so their telegraphs and health bars never lose
## priority to the batch layer.

const EntityArt := preload("res://scripts/game/entity_art.gd")

var game: Node = null
var mode := "body"
var _cam_center := Vector2.ZERO
var _cam_half := Vector2(900.0, 600.0)
var _cull := true
## The simulation itself runs at 30 Hz on this tier, so repainting faster than
## that only burns GDScript time in the Compatibility/WebGL renderer (each
## textured rect costs a script call there).
var _redraw_clock := 0.0
const REDRAW_INTERVAL := 1.0 / 30.0

func _ready() -> void:
	visible = false
	set_process(true)

func _process(delta: float) -> void:
	if game == null or not is_instance_valid(game):
		return
	var active := bool(game.batch_render) and game.zombies != null
	if mode == "bullet":
		active = active and game.bullets != null
	if not active:
		if visible:
			visible = false
			queue_redraw()
		return
	var was_visible := visible
	if not visible:
		visible = true
	# The camera tracks the player, so the cull window has to follow it or the
	# batch layer would keep painting the area where the layer first appeared.
	_update_camera()
	_redraw_clock += delta
	if not was_visible or _redraw_clock >= REDRAW_INTERVAL:
		_redraw_clock = 0.0
		queue_redraw()

func _update_camera() -> void:
	_cull = true
	var vp := get_viewport()
	var size := vp.get_visible_rect().size
	var cam := vp.get_camera_2d()
	if cam != null:
		_cam_center = cam.get_screen_center_position()
	else:
		_cam_center = game.player.global_position if game.player != null else Vector2.ZERO
	_cam_half = size * 0.5 + Vector2(150.0, 150.0)

func _draw() -> void:
	if game == null or not is_instance_valid(game) or not bool(game.batch_render):
		return
	if mode == "bullet":
		_draw_bullets()
	else:
		_draw_bodies()

func _draw_bodies() -> void:
	_draw_pickups()
	if Art == null or Art.zombie_atlas == null:
		for z in game.zombies:
			if not _valid_body(z):
				continue
			draw_circle(z.global_position, float(z.radius) * 0.8, z.color)
		return
	for z in game.zombies:
		if not _valid_body(z):
			continue
		var pos: Vector2 = z.global_position
		if _cull and absf(pos.x - _cam_center.x) > _cam_half.x:
			continue
		if _cull and absf(pos.y - _cam_center.y) > _cam_half.y:
			continue
		var rad := float(z.radius)
		var wob := Vector2(sin(float(z.wobble_phase)) * rad * 0.125, 0.0)
		if bool(z.burrowed):
			var warn := float(z.burrow_warn)
			var timer := float(z.burrow_timer)
			draw_circle(pos, rad * 0.78, Color(0.30, 0.22, 0.15, 0.78))
			if timer <= warn:
				var frac := clampf(1.0 - timer / maxf(0.01, warn), 0.0, 1.0)
				draw_circle(pos, float(z.erupt_radius), Color(1.0, 0.55, 0.2, 0.08 + 0.12 * frac))
			continue
		var region := Art.zombie_region(String(z.type_key), bool(z.elite))
		if region.size.x <= 0.0:
			continue
		var tint := Color.WHITE
		if float(z.hit_flash) > 0.0:
			tint = Color(1.62, 1.62, 1.62)
		var frozen := float(z.frozen_timer) > 0.0
		if frozen:
			tint = tint.lerp(Color(0.62, 0.88, 1.0), 0.55)
		var q := Art.zombie_quad(rad)
		draw_texture_rect_region(Art.zombie_atlas, Rect2(pos + wob - Vector2(q, q) * 0.5, Vector2(q, q)), region, tint)
		if frozen:
			draw_circle(pos + wob, rad + 2.0, Color(0.55, 0.85, 1.0, 0.26))
			draw_arc(pos + wob, rad + 3.0, 0.0, TAU, 12, Color(0.82, 0.96, 1.0, 0.85), 2.0)
		if float(z.breach_timer) > 0.0:
			draw_arc(pos + wob, rad + 6.0, -0.9, 0.9, 6, Color(1.0, 0.62, 0.42, 0.9), 2.0)
		# The essentials only: elite marker and shield facing stay readable.
		if bool(z.elite) and String(z.modifier) != "":
			var mod: Dictionary = Balance.ELITE_MODIFIERS.get(String(z.modifier), {})
			var mc := Color(mod.get("color", "#ffcf40"))
			draw_circle(pos + Vector2(0.0, rad + 9.0), 3.5, Color(mc.r, mc.g, mc.b, 0.9))
		if float(z.shield_arc) > 0.0 and float(z.shield_break_timer) <= 0.0:
			var facing: Vector2 = z.facing
			var a0 := facing.angle() - float(z.shield_arc) * 0.5
			var a1 := facing.angle() + float(z.shield_arc) * 0.5
			draw_arc(pos, rad + 2.0, a0, a1, 10, Color(0.78, 0.86, 0.95, 0.9), 4.0)
		if bool(z.is_golden):
			var total := float(z.data.get("escape_time", 7.0))
			var frac := clampf(float(z.escape_timer) / maxf(0.01, total), 0.0, 1.0)
			draw_arc(pos, rad + 12.0, -PI * 0.5, -PI * 0.5 + TAU * frac, 18, Color(1.0, 0.85, 0.2, 0.65), 3.0)
		if bool(z.elite):
			var bw := maxf(30.0, rad * 2.0)
			var by := pos.y - rad - 13.0
			draw_rect(Rect2(Vector2(pos.x - bw * 0.5, by), Vector2(bw, 4.0)), Color(0, 0, 0, 0.65))
			draw_rect(Rect2(Vector2(pos.x - bw * 0.5, by), Vector2(bw * clampf(float(z.hp) / maxf(0.01, float(z.max_hp)), 0.0, 1.0), 4.0)), Color("#ff5c5c"))

func _draw_pickups() -> void:
	if Art == null or Art.prop_atlas == null:
		return
	var gem_tex: Texture2D = Art.prop_atlas
	for g in game.gems:
		if g == null or not is_instance_valid(g) or not bool(g.active):
			continue
		var gp: Vector2 = g.global_position
		if _cull and absf(gp.x - _cam_center.x) > _cam_half.x:
			continue
		if _cull and absf(gp.y - _cam_center.y) > _cam_half.y:
			continue
		var half: Vector2 = Art.GEM_TILES[0].size * 0.5
		var gp2 := gp + Vector2(0.0, sin(float(g.bob)) * 2.5)
		var gtint := Color(1.15, 1.15, 1.15) if bool(g.magnet) else Color.WHITE
		draw_texture_rect_region(gem_tex, Rect2(gp2 - half, Art.GEM_TILES[0].size), Art.gem_region(int(g.tier)), gtint)
	for s in game.souls:
		if s == null or not is_instance_valid(s) or not bool(s.active):
			continue
		var sp: Vector2 = s.global_position + Vector2(0.0, sin(float(s.bob)) * 3.0)
		if _cull and absf(sp.x - _cam_center.x) > _cam_half.x:
			continue
		if _cull and absf(sp.y - _cam_center.y) > _cam_half.y:
			continue
		var half2: Vector2 = Art.SOUL_TILE.size * 0.5
		draw_texture_rect_region(gem_tex, Rect2(sp - half2, Art.SOUL_TILE.size), Art.SOUL_TILE, Color.WHITE)


func _valid_body(z) -> bool:
	if z == null or not is_instance_valid(z):
		return false
	if not bool(z.alive) or bool(z.is_boss):
		return false
	return true

func _draw_bullets() -> void:
	var tex: Texture2D = Art.prop_atlas if Art != null else null
	if tex == null:
		for b in game.bullets:
			if not _valid_bullet(b):
				continue
			draw_circle(b.global_position, 4.0 if bool(b.hostile) else 3.0, b.color)
		return
	for b in game.bullets:
		if not _valid_bullet(b):
			continue
		var pos: Vector2 = b.global_position
		if _cull and absf(pos.x - _cam_center.x) > _cam_half.x:
			continue
		if _cull and absf(pos.y - _cam_center.y) > _cam_half.y:
			continue
		draw_set_transform(pos, b.velocity.angle(), Vector2.ONE)
		draw_texture_rect_region(tex, Rect2(-20.0, -11.0, 40.0, 22.0), Art.bullet_region(bool(b.hostile), bool(b.is_crit)), Color.WHITE)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _valid_bullet(b) -> bool:
	if b == null or not is_instance_valid(b):
		return false
	return bool(b.alive)