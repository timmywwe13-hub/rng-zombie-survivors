extends Node2D
## REMOTE SURVIVOR - the partner's body.
##
## On the HOST this node is simulated: the guest's input packets drive its
## position (host_move), the host's gun logic fires its shots, and zombies,
## blasts and hazards treat it like the local player's body.
##
## On the GUEST it is a render-only mirror: snapshot updates call
## net_set_state()/net_set_vitals() and the node lerps toward the host's
## position and draws the partner's HP, level and downed/out state.

const REMOTE_RADIUS := 18.0

var survivor_id := 2
var display_name := "PARTNER"
var heading := 0.0
var velocity := Vector2.ZERO
var downed := false
var out := false
var hp := 1.0
var max_hp := 1.0
var level := 1
var ping_ms := -1.0
var render_only := false

var _walk_phase := 0.0
var _target_pos := Vector2.ZERO
var _has_target := false
var _revive_ms := 0
var _redraw_clock := 0.0
var _color := Color("#38bdf8")


func setup(p_id: int, p_name: String, p_hp: float, p_max_hp: float, p_level: int, p_render_only: bool) -> void:
	survivor_id = p_id
	display_name = p_name
	hp = p_hp
	max_hp = p_max_hp
	level = p_level
	render_only = p_render_only
	_color = Color("#38bdf8") if (p_id % 2 == 0) else Color("#c084fc")
	z_index = 19
	_target_pos = global_position
	queue_redraw()


func host_set_vitals(p_hp: float, p_max_hp: float, p_level: int, p_downed: bool, p_out: bool) -> void:
	hp = p_hp
	max_hp = maxf(1.0, p_max_hp)
	level = p_level
	downed = p_downed
	out = p_out
	if hp <= 0.0 and not downed and not out:
		hp = 1.0


## Host: move the guest body toward the last input direction. Mirrors the
## local player's acceleration/friction so both survivors feel the same.
func host_move(dir: Vector2, speed: float, delta: float) -> void:
	if downed or out:
		velocity = velocity.move_toward(Vector2.ZERO, 2600.0 * delta)
		return
	if dir.length() > 0.05:
		velocity = velocity.move_toward(dir.normalized() * speed, Balance.PLAYER_ACCELERATION * delta)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, Balance.PLAYER_FRICTION * delta)
	global_position += velocity * delta
	_walk_phase += delta * (2.0 + velocity.length() * 0.055)
	var half := Balance.ARENA_SIZE * 0.5 - Vector2(Balance.ARENA_WALL_MARGIN, Balance.ARENA_WALL_MARGIN)
	global_position.x = clampf(global_position.x, -half.x, half.x)
	global_position.y = clampf(global_position.y, -half.y, half.y)


func set_heading(angle: float) -> void:
	heading = angle


## Same hit-feedback hook the local Player node has, so game.gd can call it
## uniformly on any survivor body.
func add_trauma(_amount: float) -> void:
	pass


## Guest mirror: the host's authoritative state for this body.
func net_set_state(pos: Vector2, p_heading: float, p_hp: float, p_max_hp: float, p_level: int,
		p_downed: bool, p_out: bool, p_revive_ms: int) -> void:
	_target_pos = pos
	if not _has_target:
		_has_target = true
		global_position = pos
	heading = p_heading
	hp = p_hp
	max_hp = maxf(1.0, p_max_hp)
	level = p_level
	downed = p_downed
	out = p_out
	_revive_ms = p_revive_ms


func _process(delta: float) -> void:
	if render_only and _has_target:
		var before := global_position
		var k := clampf(delta * 14.0, 0.0, 1.0)
		global_position = global_position.lerp(_target_pos, k)
		velocity = (global_position - before) / maxf(0.001, delta)
	if not downed and not out:
		if velocity.length() > 8.0:
			_walk_phase += delta * (2.0 + velocity.length() * 0.055)
	elif render_only and _has_target:
		_walk_phase += delta * 2.0
	_redraw_clock += delta
	if _redraw_clock >= 0.05:
		_redraw_clock = 0.0
		queue_redraw()


func _draw() -> void:
	var dead_col := Color(0.42, 0.46, 0.52)
	var body_col := _color if not out else dead_col
	if downed:
		body_col = Color("#fbbf24")
	# Shadow.
	draw_circle(Vector2(0, 12), 15.0, Color(0, 0, 0, 0.28))
	# Body (diamond-ish torso, same silhouette as the local survivor's armour).
	var pts := PackedVector2Array([
		Vector2(0, -19), Vector2(13, -8), Vector2(13, 9), Vector2(0, 19), Vector2(-13, 9), Vector2(-13, -8),
	])
	if downed:
		pts = PackedVector2Array([Vector2(0, -10), Vector2(19, -3), Vector2(19, 6), Vector2(0, 10), Vector2(-19, 6), Vector2(-19, -3)])
	draw_colored_polygon(pts, body_col)
	draw_polyline(PackedVector2Array(pts + PackedVector2Array([pts[0]])), body_col.darkened(0.35), 2.0)
	# Visor/head marker in the heading direction.
	var f := Vector2.from_angle(heading) if not downed else Vector2(0, -1)
	var visor_pos := f * 12.0 + Vector2(0, -6 if not downed else 0)
	draw_circle(visor_pos, 5.0, Color("#e2e8f0") if not downed else Color("#fde68a"))
	# Gun stub.
	if not downed and not out:
		var g0 := f * 15.0
		draw_line(g0, g0 + f * 12.0, Color("#94a3b8"), 4.0)
	# Name plate.
	var font: Font = ThemeDB.fallback_font
	if font != null:
		var name_txt := display_name
		var w := font.get_string_size(name_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string_outline(font, Vector2(-w * 0.5, -46), name_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 4, Color(0, 0, 0, 0.7))
		draw_string(font, Vector2(-w * 0.5, -46), name_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.85, 0.93, 1.0))
		var lvl_txt := "L%d" % level
		var lw := font.get_string_size(lvl_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string_outline(font, Vector2(-lw * 0.5, 40), lvl_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 4, Color(0, 0, 0, 0.7))
		draw_string(font, Vector2(-lw * 0.5, 40), lvl_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.75, 0.82, 0.9))
	# HP bar.
	var bar := Rect2(-22, -36, 44, 5)
	draw_rect(bar.grow(1.0), Color(0, 0, 0, 0.55))
	var frac := 0.0 if (downed or out) else clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), Color("#4ade80") if not downed else Color("#fbbf24"))
	# State tags.
	if out:
		_draw_tag("OUT", Color(0.6, 0.64, 0.7))
	elif downed:
		var rev := float(_revive_ms) / float(GameState.REVIVE_MS)
		if rev > 0.0:
			_draw_tag("REVIVING %d%%" % int(rev * 100.0), Color("#34d399"))
			draw_arc(Vector2.ZERO, 30.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(rev, 0.0, 1.0), 24, Color("#34d399"), 3.0)
		else:
			_draw_tag("DOWNED", Color("#f87171"))


func _draw_tag(text: String, col: Color) -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	draw_string_outline(font, Vector2(-w * 0.5, -56), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 4, Color(0, 0, 0, 0.75))
	draw_string(font, Vector2(-w * 0.5, -56), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col)
