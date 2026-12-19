extends Control
## TOUCH CONTROLS - a floating on-screen movement stick. Touch anywhere in the
## play area: the stick appears under your thumb and drives the survivor.
## Releases, pauses and death always snap the stick back to rest.

const DEAD_ZONE := 0.14
const FADE_SPEED := 9.0

var player: Node = null
var active_index := -1
var origin := Vector2.ZERO
var knob := Vector2.ZERO
var stick_move := Vector2.ZERO
var rest_pos := Vector2.ZERO
var alpha := 0.55
var t := 0.0
var _vp := Vector2.ZERO

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process_unhandled_input(true)
	set_process(true)
	_vp = get_viewport_rect().size
	rest_pos = _rest_point()
	origin = rest_pos
	knob = rest_pos

func setup(player_ref: Node) -> void:
	player = player_ref

func is_dragging() -> bool:
	return active_index >= 0

func _radius() -> float:
	return clampf(minf(_vp.x, _vp.y) * 0.132, 64.0, 122.0)

func _rest_point() -> Vector2:
	var r := _radius()
	var insets := Mobile.safe_insets() if Mobile != null else Vector4.ZERO
	return Vector2(insets.x + r + 26.0, _vp.y - insets.w - r - 34.0)

func _reset() -> void:
	active_index = -1
	stick_move = Vector2.ZERO
	origin = rest_pos
	knob = rest_pos
	if player != null and "touch_move" in player:
		player.touch_move = Vector2.ZERO

func _release() -> void:
	_reset()

func _unhandled_input(event: InputEvent) -> void:
	if player == null:
		return
	if get_tree().paused or not GameState.is_run_active():
		if active_index >= 0:
			_reset()
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			if active_index >= 0:
				return
			active_index = event.index
			origin = event.position
			knob = event.position
			stick_move = Vector2.ZERO
			get_viewport().set_input_as_handled()
		elif event.index == active_index:
			_release()
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		if event.index == active_index:
			_drag_to(event.position)
			get_viewport().set_input_as_handled()

func _drag_to(pos: Vector2) -> void:
	var r := _radius()
	var delta := pos - origin
	var dist := delta.length()
	if dist > r:
		delta = delta.normalized() * r
	knob = origin + delta
	if dist <= r * DEAD_ZONE:
		stick_move = Vector2.ZERO
	else:
		stick_move = delta / r

func _process(delta: float) -> void:
	t += delta
	var vp := get_viewport_rect().size
	if vp != _vp:
		_vp = vp
		rest_pos = _rest_point()
		if active_index < 0:
			origin = rest_pos
			knob = rest_pos
	if player != null:
		var alive := GameState.is_run_active() and not get_tree().paused and not bool(player.dead)
		if not alive:
			_reset()
		elif "touch_move" in player:
			player.touch_move = stick_move if active_index >= 0 else Vector2.ZERO
		if active_index < 0 and not alive:
			stick_move = Vector2.ZERO
	var target_alpha := 1.0 if active_index >= 0 else 0.5
	alpha = move_toward(alpha, target_alpha, delta * FADE_SPEED)
	queue_redraw()

func _draw() -> void:
	var r := _radius()
	var base := origin
	if active_index >= 0:
		base = origin
	else:
		base = rest_pos
	var accent := Color(0.36, 0.92, 0.62, 0.55 * alpha)
	var fill := Color(0.03, 0.06, 0.08, 0.34 * alpha)
	# Base plate.
	draw_circle(base, r, fill)
	draw_arc(base, r, 0.0, TAU, 56, Color(0.36, 0.92, 0.62, 0.34 * alpha), 2.0, true)
	draw_arc(base, r * 0.62, 0.0, TAU, 40, Color(1, 1, 1, 0.07 * alpha), 1.0, true)
	# Direction chevrons.
	for i in 4:
		var ang := TAU * float(i) / 4.0
		var dir := Vector2.from_angle(ang)
		var p := base + dir * (r + 13.0)
		var side := dir.rotated(PI * 0.5) * 6.0
		draw_colored_polygon(PackedVector2Array([
			p + dir * 5.0, p - dir * 3.0 + side, p - dir * 3.0 - side,
		]), Color(0.36, 0.92, 0.62, 0.32 * alpha))
	# Knob.
	var knob_pos := base + stick_move * r
	var glow := 0.18 + stick_move.length() * 0.22
	draw_circle(knob_pos, r * 0.46 + 3.0, Color(0.36, 0.92, 0.62, glow * alpha))
	draw_circle(knob_pos, r * 0.45, Color(0.10, 0.20, 0.16, 0.72 * alpha))
	draw_arc(knob_pos, r * 0.45, 0.0, TAU, 32, accent, 2.0, true)
	if stick_move.length() > 0.05:
		var aim := stick_move.normalized() * r * 0.8
		draw_line(base, base + aim, Color(0.36, 0.92, 0.62, 0.22 * alpha), 3.0)
		# Small stick figure to sell "movement".
		var tip := base + aim
		draw_circle(tip, 4.0, Color(0.75, 1.0, 0.85, 0.5 * alpha))
	if active_index < 0:
		UiKit.draw_text_center(self, "DRAG", base + Vector2(0, r * 0.55), int(r * 0.15), Color(0.55, 0.95, 0.72, 0.30 * alpha))
