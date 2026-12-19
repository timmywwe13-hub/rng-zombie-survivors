extends Node
## MOBILE - central phone/tablet support: on-screen stick detection, a global UI
## scale for touch screens, and safe-area insets for notches and gesture bars.
## Menus lay themselves out inside "design units" (screen / ui_scale) and this
## node scales their root Control so the whole interface grows on small screens.

signal layout_changed

const DESIGN_HEIGHT := 720.0
const TOUCH_BOOST := 1.30
const MAX_SCALE := 1.55

var has_touchscreen := false
var touch_ui := false
var ui_scale := 1.0
var portrait := false
var _insets := Vector4.ZERO
var _last_vp := Vector2.ZERO

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	has_touchscreen = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	get_tree().root.size_changed.connect(_refresh)
	_refresh()

func _refresh() -> void:
	var vp := get_viewport().get_visible_rect().size
	_last_vp = vp
	touch_ui = touch_enabled()
	var short := minf(vp.x, vp.y)
	if touch_ui:
		ui_scale = clampf(short / DESIGN_HEIGHT * TOUCH_BOOST, 1.15, MAX_SCALE)
	else:
		ui_scale = 1.0
	portrait = vp.y > vp.x * 1.08

	_insets = _compute_insets(vp)
	layout_changed.emit()
	call_deferred("_update_rotate_overlay")

## Re-run detection (settings toggle, window resize, fullscreen change).
func refresh() -> void:
	_refresh()

## True when the on-screen joystick should be available. The touch_controls
## setting overrides auto-detection; --touch / --no-touch override everything.
func touch_enabled() -> bool:
	var args := OS.get_cmdline_user_args()
	if "--touch" in args:
		return true
	if "--no-touch" in args:
		return false
	var saved = SaveManager.setting("touch_controls", null)
	if saved is bool:
		return bool(saved)
	return has_touchscreen

func set_touch_enabled(enabled: bool) -> void:
	SaveManager.set_setting("touch_controls", enabled)
	_refresh()

func safe_insets() -> Vector4:
	return _insets

func safe_origin() -> Vector2:
	return Vector2(_insets.x, _insets.y)

## Playable area inside the safe insets, in design units.
func design_size() -> Vector2:
	var vp := get_viewport().get_visible_rect().size
	return Vector2(maxf(1.0, vp.x - _insets.x - _insets.z), maxf(1.0, vp.y - _insets.y - _insets.w)) / ui_scale

## Set up a top-level menu Control so its children are laid out in design
## units and rendered at the touch UI scale.
func apply_root(c: Control) -> void:
	if ui_scale <= 1.001:
		c.scale = Vector2.ONE
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		return
	c.anchor_left = 0.0
	c.anchor_top = 0.0
	c.anchor_right = 0.0
	c.anchor_bottom = 0.0
	c.position = safe_origin()
	c.size = design_size()
	c.scale = Vector2(ui_scale, ui_scale)

func _compute_insets(vp: Vector2) -> Vector4:
	if not touch_ui:
		# Desktop windows: the OS "safe area" is really the taskbar work area.
		return Vector4.ZERO
	if vp.x <= 0.0 or vp.y <= 0.0:
		return Vector4.ZERO
	if DisplayServer.get_name() == "headless":
		return Vector4.ZERO
	var screen := Vector2(DisplayServer.screen_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	if screen.x < 8.0 or screen.y < 8.0:
		return Vector4.ZERO
	if safe.size.x < 8.0 or safe.size.y < 8.0:
		return Vector4.ZERO
	if safe.size.x >= screen.x - 2.0 and safe.size.y >= screen.y - 2.0:
		return Vector4.ZERO
	var sx := vp.x / screen.x
	var sy := vp.y / screen.y
	var limit_x := vp.x * 0.09
	var limit_y := vp.y * 0.09
	return Vector4(
		clampf(safe.position.x * sx, 0.0, limit_x),
		clampf(safe.position.y * sy, 0.0, limit_y),
		clampf((screen.x - safe.end.x) * sx, 0.0, limit_x),
		clampf((screen.y - safe.end.y) * sy, 0.0, limit_y))

# ---------------------------------------------------------------------------
# PORTRAIT GUARD
# ---------------------------------------------------------------------------
var _rotate_layer: CanvasLayer

## Every screen is authored for landscape. On a portrait phone (web build or a
## tablet split view) cover the playfield with one clear instruction instead of
## squeezing menus past the screen edges.
func _update_rotate_overlay() -> void:
	var want := portrait and touch_ui
	if not want:
		if _rotate_layer != null:
			_rotate_layer.visible = false
		return
	if _rotate_layer == null and not _build_rotate_overlay():
		return
	_rotate_layer.visible = true

func _build_rotate_overlay() -> bool:
	if _rotate_layer != null and is_instance_valid(_rotate_layer):
		return true
	_rotate_layer = CanvasLayer.new()
	_rotate_layer.layer = 256
	add_child(_rotate_layer)
	var bg := ColorRect.new()
	bg.color = Color(0.016, 0.027, 0.039)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	_rotate_layer.add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 16)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rotate_layer.add_child(box)
	var title := Label.new()
	title.text = "ROTATE TO LANDSCAPE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 96)
	title.add_theme_color_override("font_color", Color("#3ee98a"))
	box.add_child(title)
	var hint := Label.new()
	hint.text = "RNG Zombie Survivors plays best in landscape."
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 40)
	hint.add_theme_color_override("font_color", Color(0.68, 0.78, 0.88))
	box.add_child(hint)
	return true

