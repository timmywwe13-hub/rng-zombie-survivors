class_name UiKit
extends RefCounted
## Shared code-only UI kit: palette, generated Theme, panels, buttons and simple
## vector icons. No image assets are used anywhere in the project.

const BG := Color("#070a0f")
const PANEL := Color("#0d131c")
const PANEL_2 := Color("#131b26")
const PANEL_3 := Color("#1b2533")
const BORDER := Color("#26303e")
const BORDER_SOFT := Color("#1a2330")
const TEXT := Color("#eaf0f8")
const MUTED := Color("#8b99ad")
const ACCENT := Color("#4ade80")
const ACCENT_2 := Color("#38bdf8")
const GOLD := Color("#fbbf24")
const RED := Color("#f87171")
const ORANGE := Color("#fb923c")
const PURPLE := Color("#c084fc")
const CYAN := Color("#22d3ee")

static var _theme_cache: Theme = null
static var _style_cache: Dictionary = {}

static func get_theme() -> Theme:
	if _theme_cache != null:
		return _theme_cache
	_theme_cache = Theme.new()
	_apply_theme(_theme_cache)
	return _theme_cache


## Rebuild the cached theme in place. Screens hold a reference to this object,
## so mutating it rethemes every open control immediately instead of waiting
## for the next scene to ask for the theme again.
static func refresh_theme() -> void:
	if _theme_cache == null:
		return
	_style_cache.clear()
	_apply_theme(_theme_cache)


static func _apply_theme(t: Theme) -> void:
	t.default_font_size = 18
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.35))
	t.set_constant("shadow_offset_x", "Label", 1)
	t.set_constant("shadow_offset_y", "Label", 1)
	t.set_font_size("font_size", "Label", 18)

	# Buttons
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_focus_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", MUTED.darkened(0.35))
	t.set_font_size("font_size", "Button", 18)
	t.set_constant("outline_size", "Button", 0)
	t.set_constant("h_separation", "Button", 8)
	t.set_stylebox("normal", "Button", box(PANEL_2, BORDER, 12, 1, 18, 10))
	t.set_stylebox("hover", "Button", box(PANEL_3, ACCENT.darkened(0.1), 12, 1, 18, 10))
	t.set_stylebox("pressed", "Button", box(ACCENT.darkened(0.72), ACCENT, 12, 1, 18, 10))
	t.set_stylebox("focus", "Button", box(Color.TRANSPARENT, ACCENT, 12, 1, 16, 8))
	t.set_stylebox("disabled", "Button", box(PANEL, BORDER_SOFT, 12, 1, 18, 10))

	# Panels
	t.set_stylebox("panel", "PanelContainer", box(PANEL, BORDER, 16, 1, 18, 18))
	t.set_stylebox("panel", "Panel", box(PANEL, BORDER, 16, 1, 18, 18))
	t.set_stylebox("panel", "PopupPanel", box(PANEL_2, BORDER, 14, 1, 14, 14))
	t.set_stylebox("panel", "TooltipPanel", box(PANEL_2, BORDER, 10, 1, 10, 8))
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_font_size("font_size", "TooltipLabel", 13)

	# Sliders
	t.set_stylebox("slider", "HSlider", box(PANEL_3, BORDER_SOFT, 6, 1, 0, 5))
	t.set_stylebox("grabber_area", "HSlider", box(ACCENT.darkened(0.3), ACCENT.darkened(0.3), 6, 0, 0, 5))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(ACCENT, ACCENT, 6, 0, 0, 5))
	t.set_icon("grabber", "HSlider", null)
	t.set_color("font_color", "CheckButton", TEXT)
	t.set_color("font_hover_color", "CheckButton", Color.WHITE)
	t.set_font_size("font_size", "CheckButton", 17)

	# Scroll containers
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	t.set_stylebox("scroll", "VScrollBar", box(Color(1, 1, 1, 0.03), Color.TRANSPARENT, 5, 0, 2, 2))
	t.set_stylebox("grabber", "VScrollBar", box(BORDER, Color.TRANSPARENT, 5, 0, 2, 2))
	t.set_stylebox("grabber_highlight", "VScrollBar", box(MUTED.darkened(0.15), Color.TRANSPARENT, 5, 0, 2, 2))
	t.set_stylebox("grabber_pressed", "VScrollBar", box(ACCENT, Color.TRANSPARENT, 5, 0, 2, 2))
	t.set_constant("separation", "VBoxContainer", 10)
	t.set_constant("separation", "HBoxContainer", 10)

## ---------------------------------------------------------------------------
## MOBILE / LAYOUT HELPERS
## ---------------------------------------------------------------------------

## Current layout size in design units: the viewport minus safe-area insets,
## divided by the touch UI scale. Menus position everything in these units.
static func design_size() -> Vector2:
	if Mobile == null:
		return Vector2(1280, 720)
	return Mobile.design_size()

## Prepare a top-level menu Control: full screen on desktop, scaled design
## space on touch screens. Overlays nested inside an already scaled menu keep
## a plain full-rect layout so they are not scaled twice.
static func setup_menu_root(c: Control) -> void:
	var parent := c.get_parent()
	var nested := parent is Control and (parent as Control).has_meta("ui_scaled")
	if nested or Mobile == null or Mobile.ui_scale <= 1.001:
		c.scale = Vector2.ONE
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		return
	c.set_meta("ui_scaled", true)
	Mobile.apply_root(c)

## Keep a scaled menu root aligned with the viewport while it lays out.
static func refresh_menu_root(c: Control) -> void:
	if not c.has_meta("ui_scaled"):
		return
	var origin := Mobile.safe_origin()
	if c.position != origin:
		c.position = origin
	var ds := Mobile.design_size()
	if c.size != ds:
		c.size = ds
	var s := Vector2(Mobile.ui_scale, Mobile.ui_scale)
	if c.scale != s:
		c.scale = s

## Minimum comfortable touch height for a button in design units.
static func touch_height(base: float) -> float:
	if Mobile != null and Mobile.touch_ui:
		return maxf(base, 52.0)
	return base

## Applies the high-contrast multiplier to a border colour and width. Used by
## both stylebox builders, because the lobby's cards are built with box() while
## the HUD's panels are drawn with _sb(), and they have to agree.
static func _contrastize(border: Color, border_width: int) -> Array:
	if contrast > 1.0:
		border = Color(border.r, border.g, border.b, minf(1.0, border.a * contrast))
		if border_width > 0:
			border_width += 1
	return [border, border_width]

static func box(bg: Color, border: Color, radius: int = 10, border_width: int = 1,
		padding_h: int = 12, padding_v: int = 10) -> StyleBoxFlat:
	var tuned := _contrastize(border, border_width)
	border = tuned[0]
	border_width = int(tuned[1])
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = padding_h
	sb.content_margin_right = padding_h
	sb.content_margin_top = padding_v
	sb.content_margin_bottom = padding_v
	return sb

static func label(text: String, size: int = 18, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

static func muted(text: String, size: int = 15) -> Label:
	return label(text, size, MUTED)

static func wrapped(text: String, size: int = 14, color: Color = TEXT) -> Label:
	var l := label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

static func title(text: String, size: int = 44, color: Color = TEXT) -> Label:
	var l := label(text, size, color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	return l

static func button(text: String, min_size: Vector2 = Vector2(240, 46), color: Color = ACCENT) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", 18)
	b.add_theme_stylebox_override("normal", box(PANEL_2, BORDER, 12, 1, 18, 10))
	b.add_theme_stylebox_override("hover", box(PANEL_3, color, 12, 1, 18, 10))
	b.add_theme_stylebox_override("pressed", box(color.darkened(0.68), color, 12, 2, 18, 10))
	b.add_theme_stylebox_override("focus", box(Color.TRANSPARENT, color, 12, 2, 16, 8))
	b.add_theme_stylebox_override("disabled", box(PANEL, BORDER_SOFT, 12, 1, 18, 10))
	return b

static func primary_button(text: String, color: Color = ACCENT, min_size: Vector2 = Vector2(280, 54)) -> Button:
	var b := button(text, min_size, color)
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_stylebox_override("normal", box(color.darkened(0.62), color, 12, 2, 18, 10))
	b.add_theme_stylebox_override("hover", box(color.darkened(0.42), color.lightened(0.25), 12, 2, 18, 10))
	b.add_theme_stylebox_override("pressed", box(color.darkened(0.74), color, 12, 2, 18, 10))
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	return b

static func panel(bg: Color = PANEL, border: Color = BORDER, radius: int = 14,
		padding_h: int = 16, padding_v: int = 16) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := box(bg, border, radius, 1, padding_h, padding_v)
	sb.corner_detail = 5
	sb.anti_aliasing = true
	p.add_theme_stylebox_override("panel", sb)
	return p

static func check(text: String, pressed: bool) -> CheckButton:
	var c := CheckButton.new()
	c.text = text
	c.button_pressed = pressed
	c.add_theme_font_size_override("font_size", 18)
	c.add_theme_color_override("font_color", TEXT)
	c.focus_mode = Control.FOCUS_ALL
	c.add_theme_stylebox_override("normal", box(Color.TRANSPARENT, Color.TRANSPARENT, 6, 0, 0, 0))
	c.add_theme_stylebox_override("hover", box(Color(1, 1, 1, 0.035), Color.TRANSPARENT, 6, 0, 0, 0))
	c.add_theme_stylebox_override("pressed", box(Color.TRANSPARENT, Color.TRANSPARENT, 6, 0, 0, 0))
	c.add_theme_stylebox_override("hover_pressed", box(Color(1, 1, 1, 0.035), Color.TRANSPARENT, 6, 0, 0, 0))
	c.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return c

static func slider(minimum: float, maximum: float, step: float, value: float) -> HSlider:
	var s := HSlider.new()
	s.min_value = minimum
	s.max_value = maximum
	s.step = step
	s.value = value
	s.custom_minimum_size = Vector2(240, 26)
	s.focus_mode = Control.FOCUS_ALL
	return s

static func spacer(height: int = 10) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, height)
	return c

static func fullscreen_rect(color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

# ---------------------------------------------------------------------------
# PROCEDURAL SURFACES - rounded panels, bars and atmosphere shared by screens.
# ---------------------------------------------------------------------------
## v1.7 high contrast pass. A single multiplier in one place beats forty
## hand-picked colours: every panel, pill, card and progress bar built through
## this helper thickens and brightens together, in the lobby, the HUD and every
## overlay. Set by GameState._sync_contrast().
static var contrast := 1.0

## Timer sweep: any canvas-heavy screen (the 140-node skill tree, the lobby)
## that repaints every frame stalls the whole app on slow GPUs/software
## renderers. When is due, the draw code may drop decorative motion: ambient
## pulses, drifting particles and link sparks. Core state (affordability,
## hover, progress, selection) is always drawn. Updated by `pump_budget()`.
static var low_fx := false
static var _budget_last_ms := 0

## Call once per frame from the main menu and skill tree _process. Measures the
## rolling frame interval without depending on Engine.get_frames_per_second()
## (which lags and is clamped on web).
static func pump_budget() -> void:
	var now := Time.get_ticks_msec()
	if _budget_last_ms > 0:
		var dt := float(now - _budget_last_ms)
		if dt > 28.0:
			low_fx = true
		elif dt < 20.0:
			low_fx = false
	_budget_last_ms = now

static func _sb(bg: Color, border: Color, radius: int, border_width: int) -> StyleBoxFlat:
	var tuned := _contrastize(border, border_width)
	border = tuned[0]
	border_width = int(tuned[1])
	var key := "%s|%s|%d|%d" % [bg.to_html(), border.to_html(), radius, border_width]
	var cached: StyleBoxFlat = _style_cache.get(key)
	if cached != null:
		return cached
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 5
	sb.anti_aliasing = true
	sb.content_margin_left = 0
	sb.content_margin_right = 0
	sb.content_margin_top = 0
	sb.content_margin_bottom = 0
	_style_cache[key] = sb
	return sb

static func draw_panel(ci: CanvasItem, rect: Rect2, bg: Color = PANEL, border: Color = BORDER,
		radius: int = 12, border_width: int = 1) -> void:
	ci.draw_style_box(_sb(bg, border, radius, border_width), rect)

static func draw_shadow(ci: CanvasItem, rect: Rect2, radius: int = 14, alpha: float = 0.35) -> void:
	ci.draw_style_box(_sb(Color(0, 0, 0, alpha), Color.TRANSPARENT, radius, 0),
		Rect2(rect.position + Vector2(0, 5), rect.size))

static func draw_glow(ci: CanvasItem, rect: Rect2, color: Color, radius: int = 14, strength: float = 1.0) -> void:
	for i in 3:
		var grow := 4.0 + i * 5.0
		var a := 0.09 * strength * (1.0 - float(i) * 0.28)
		ci.draw_style_box(_sb(Color(color.r, color.g, color.b, a), Color.TRANSPARENT, radius + int(grow), 0),
			Rect2(rect.position - Vector2(grow, grow), rect.size + Vector2(grow, grow) * 2.0))

static func draw_progress(ci: CanvasItem, rect: Rect2, frac: float, color: Color,
		bg: Color = Color("#0a0f16"), radius: int = 5) -> void:
	ci.draw_style_box(_sb(bg, Color.TRANSPARENT, radius, 0), rect)
	var f := clampf(frac, 0.0, 1.0)
	if f > 0.001:
		var w := maxf(radius * 2.0, rect.size.x * f)
		var fill_rect := Rect2(rect.position, Vector2(w, rect.size.y))
		ci.draw_style_box(_sb(color, Color.TRANSPARENT, radius, 0), fill_rect)
		ci.draw_style_box(_sb(Color(1, 1, 1, 0.16), Color.TRANSPARENT, radius, 0),
			Rect2(rect.position + Vector2(1, 1), Vector2(maxf(0.0, w - 2.0), maxf(2.0, rect.size.y * 0.34))))

static func draw_pill(ci: CanvasItem, rect: Rect2, color: Color, fill_alpha: float = 0.12,
		radius: int = 99) -> void:
	ci.draw_style_box(_sb(Color(color.r, color.g, color.b, fill_alpha), Color(color.r, color.g, color.b, 0.5), radius, 1), rect)

static func draw_vignette(ci: CanvasItem, vp: Vector2, strength: float = 1.0) -> void:
	var band := 3.0
	for i in 26:
		var t := float(i) / 26.0
		var a := strength * 0.032 * pow(1.0 - t, 1.5)
		ci.draw_rect(Rect2(i * band, i * band, vp.x - i * band * 2.0, vp.y - i * band * 2.0),
			Color(0, 0, 0, a), false, band + 1.0)

static func draw_dot_grid(ci: CanvasItem, vp: Vector2, step: float, color: Color) -> void:
	var y := 0.0
	while y < vp.y:
		var x := 0.0
		while x < vp.x:
			ci.draw_circle(Vector2(x, y), 1.0, color)
			x += step
		y += step

static func draw_text(ci: CanvasItem, text: String, pos: Vector2, size: int, color: Color,
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = 0.0) -> void:
	var font := ThemeDB.fallback_font
	var w := width if width > 0.0 else maxf(10.0, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 4.0)
	ci.draw_string(font, pos, text, align, w, size, color)

static func draw_text_center(ci: CanvasItem, text: String, center: Vector2, size: int, color: Color) -> void:
	var w := maxf(80.0, ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 8.0)
	ci.draw_string(ThemeDB.fallback_font, center - Vector2(w * 0.5, -size * 0.36), text,
		HORIZONTAL_ALIGNMENT_CENTER, w, size, color)

static func draw_text_right(ci: CanvasItem, text: String, right_pos: Vector2, size: int, color: Color) -> void:
	var w := maxf(80.0, ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 8.0)
	ci.draw_string(ThemeDB.fallback_font, right_pos - Vector2(w, -size * 0.36), text,
		HORIZONTAL_ALIGNMENT_RIGHT, w, size, color)

static func draw_wrapped(ci: CanvasItem, text: String, pos: Vector2, width: float, size: int, color: Color) -> void:
	ci.draw_multiline_string(ThemeDB.fallback_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT,
		width, size, -1, color)

static func draw_wrapped_center(ci: CanvasItem, text: String, pos: Vector2, width: float, size: int, color: Color) -> void:
	ci.draw_multiline_string(ThemeDB.fallback_font, pos, text, HORIZONTAL_ALIGNMENT_CENTER,
		width, size, -1, color)

# ---------------------------------------------------------------------------
# ICONS - drawn with primitive shapes only.
# ---------------------------------------------------------------------------
static func draw_icon(ci: CanvasItem, center: Vector2, r: float, color: Color, icon: String) -> void:
	var w := maxf(2.0, r * 0.16)
	match icon:
		"damage":
			ci.draw_line(center + Vector2(-r * 0.55, r * 0.5), center + Vector2(r * 0.55, -r * 0.5), color, w * 1.7)
			ci.draw_colored_polygon(PackedVector2Array([
				center + Vector2(r * 0.55, -r * 0.5),
				center + Vector2(r * 0.15, -r * 0.55),
				center + Vector2(r * 0.5, -r * 0.1),
			]), color)
		"fire", "burn":
			var pts := PackedVector2Array([
				center + Vector2(0, -r), center + Vector2(r * 0.55, -r * 0.1),
				center + Vector2(r * 0.3, r * 0.2), center + Vector2(r * 0.42, r * 0.65),
				center + Vector2(0, r), center + Vector2(-r * 0.42, r * 0.65),
				center + Vector2(-r * 0.3, r * 0.15), center + Vector2(-r * 0.55, -r * 0.1),
			])
			ci.draw_colored_polygon(pts, color)
			var inner := PackedVector2Array([
				center + Vector2(0, -r * 0.35), center + Vector2(r * 0.24, r * 0.15),
				center + Vector2(0, r * 0.62), center + Vector2(-r * 0.24, r * 0.15),
			])
			ci.draw_colored_polygon(inner, color.lightened(0.45))
		"projectile":
			ci.draw_circle(center + Vector2(-r * 0.55, r * 0.3), r * 0.26, color)
			ci.draw_circle(center, r * 0.26, color)
			ci.draw_circle(center + Vector2(r * 0.55, -r * 0.35), r * 0.26, color)
			ci.draw_line(center + Vector2(-r * 0.8, r * 0.6), center + Vector2(r * 0.8, -r * 0.65), color, w * 0.5)
		"pierce":
			ci.draw_line(center + Vector2(-r, 0), center + Vector2(r, 0), color, w * 1.5)
			ci.draw_colored_polygon(PackedVector2Array([
				center + Vector2(r, 0), center + Vector2(r * 0.45, -r * 0.45),
				center + Vector2(r * 0.45, r * 0.45),
			]), color)
			ci.draw_arc(center + Vector2(-r * 0.2, 0), r * 0.55, 0, TAU, 22, color.darkened(0.25), w)
		"crit", "star":
			_star(ci, center, r, color, 5 if icon == "crit" else 6)
		"hp":
			ci.draw_circle(center + Vector2(-r * 0.35, -r * 0.2), r * 0.45, color)
			ci.draw_circle(center + Vector2(r * 0.35, -r * 0.2), r * 0.45, color)
			ci.draw_colored_polygon(PackedVector2Array([
				center + Vector2(-r * 0.8, 0), center + Vector2(r * 0.8, 0), center + Vector2(0, r * 0.85),
			]), color)
		"regen":
			ci.draw_rect(Rect2(center - Vector2(r * 0.22, r), Vector2(r * 0.44, r * 2.0)), color)
			ci.draw_rect(Rect2(center - Vector2(r, r * 0.22), Vector2(r * 2.0, r * 0.44)), color)
		"speed":
			for i in 3:
				var x := -r * 0.8 + i * r * 0.55
				ci.draw_colored_polygon(PackedVector2Array([
					center + Vector2(x, -r * 0.6), center + Vector2(x + r * 0.35, 0),
					center + Vector2(x, r * 0.6),
				]), color)
		"range":
			ci.draw_arc(center, r * 0.8, 0, TAU, 28, color, w)
			ci.draw_line(center - Vector2(r * 1.05, 0), center + Vector2(r * 1.05, 0), color, w * 0.7)
			ci.draw_line(center - Vector2(0, r * 1.05), center + Vector2(0, r * 1.05), color, w * 0.7)
			ci.draw_circle(center, r * 0.16, color)
		"magnet":
			ci.draw_arc(center, r * 0.65, PI, TAU, 24, color, w * 1.8)
			ci.draw_line(center + Vector2(-r * 0.65, 0), center + Vector2(-r * 0.65, r * 0.6), color, w * 1.8)
			ci.draw_line(center + Vector2(r * 0.65, 0), center + Vector2(r * 0.65, r * 0.6), color, w * 1.8)
		"xp":
			ci.draw_colored_polygon(PackedVector2Array([
				center + Vector2(0, -r), center + Vector2(r, 0),
				center + Vector2(0, r), center + Vector2(-r, 0),
			]), color)
			ci.draw_circle(center, r * 0.35, color.lightened(0.45))
		"snow":
			for i in 6:
				var a := TAU * float(i) / 6.0
				var dir := Vector2.from_angle(a)
				ci.draw_line(center, center + dir * r, color, w)
				ci.draw_line(center + dir * r * 0.56, center + dir.rotated(0.7) * r * 0.82, color, w * 0.7)
				ci.draw_line(center + dir * r * 0.56, center + dir.rotated(-0.7) * r * 0.82, color, w * 0.7)
			ci.draw_circle(center, r * 0.14, color.lightened(0.4))
		"candy":
			ci.draw_line(center + Vector2(-r * 0.55, r * 0.85), center + Vector2(-r * 0.55, -r * 0.20), Color("#f8f9fa"), w * 2.2)
			ci.draw_arc(center + Vector2(-r * 0.10, -r * 0.20), r * 0.46, PI, TAU * 0.98, 14, Color("#f8f9fa"), w * 2.2)
			for k in 3:
				ci.draw_line(center + Vector2(-r * 0.65, r * 0.46 - float(k) * r * 0.42),
					center + Vector2(-r * 0.45, r * 0.34 - float(k) * r * 0.42), Color("#e63956"), w * 2.2)
			ci.draw_arc(center + Vector2(-r * 0.10, -r * 0.20), r * 0.46, PI, PI + 0.9, 6, Color("#e63956"), w * 2.2)
		"gift":
			ci.draw_rect(Rect2(center + Vector2(-r * 0.72, -r * 0.42), Vector2(r * 1.44, r * 1.20)), color)
			ci.draw_rect(Rect2(center + Vector2(-r * 0.16, -r * 0.42), Vector2(r * 0.32, r * 1.20)), color.lightened(0.5))
			ci.draw_rect(Rect2(center + Vector2(-r * 0.72, -r * 0.08), Vector2(r * 1.44, r * 0.24)), color.lightened(0.5))
			ci.draw_circle(center + Vector2(-r * 0.24, -r * 0.52), r * 0.22, color.lightened(0.3))
			ci.draw_circle(center + Vector2(r * 0.24, -r * 0.52), r * 0.22, color.lightened(0.3))
		"bell":
			ci.draw_colored_polygon(PackedVector2Array([
				center + Vector2(-r * 0.70, r * 0.48), center + Vector2(-r * 0.42, -r * 0.52),
				center + Vector2(0, -r * 0.82), center + Vector2(r * 0.42, -r * 0.52),
				center + Vector2(r * 0.70, r * 0.48),
			]), color)
			ci.draw_rect(Rect2(center + Vector2(-r * 0.78, r * 0.40), Vector2(r * 1.56, r * 0.22)), color.lightened(0.3))
			ci.draw_circle(center + Vector2(0, r * 0.78), r * 0.18, color)
			ci.draw_arc(center + Vector2(0, -r * 0.54), r * 0.20, PI, TAU, 10, color.lightened(0.4), w)
		"luck":
			for a in [0.0, 1.5708, 3.1416, 4.7124]:
				ci.draw_circle(center + Vector2(cos(a), sin(a)) * r * 0.38, r * 0.38, color)
			ci.draw_circle(center, r * 0.24, color.darkened(0.3))
		"armor", "skin":
			ci.draw_colored_polygon(PackedVector2Array([
				center + Vector2(-r * 0.75, -r * 0.7), center + Vector2(0, -r),
				center + Vector2(r * 0.75, -r * 0.7), center + Vector2(r * 0.6, r * 0.25),
				center + Vector2(0, r), center + Vector2(-r * 0.6, r * 0.25),
			]), color)
			ci.draw_line(center + Vector2(0, -r * 0.6), center + Vector2(0, r * 0.45), color.lightened(0.45), w)
		"shield":
			ci.draw_colored_polygon(PackedVector2Array([
				center + Vector2(-r * 0.75, -r * 0.7), center + Vector2(0, -r),
				center + Vector2(r * 0.75, -r * 0.7), center + Vector2(r * 0.6, r * 0.25),
				center + Vector2(0, r), center + Vector2(-r * 0.6, r * 0.25),
			]), color)
		"explosion":
			_star(ci, center, r, color, 8)
			ci.draw_circle(center, r * 0.3, color.lightened(0.5))
		"ricochet":
			ci.draw_polyline(PackedVector2Array([
				center + Vector2(-r, -r * 0.7), center + Vector2(-r * 0.2, 0),
				center + Vector2(-r * 0.45, r * 0.65), center + Vector2(r, r * 0.35),
			]), color, w * 1.5)
		"lifesteal", "blood":
			ci.draw_colored_polygon(PackedVector2Array([
				center + Vector2(0, -r), center + Vector2(r * 0.55, r * 0.15),
				center + Vector2(0, r), center + Vector2(-r * 0.55, r * 0.15),
			]), color)
		"slow":
			for i in 3:
				var a := PI * float(i) / 3.0
				ci.draw_line(center - Vector2(cos(a), sin(a)) * r, center + Vector2(cos(a), sin(a)) * r, color, w)
			ci.draw_circle(center, r * 0.18, color)
		"chain":
			ci.draw_colored_polygon(PackedVector2Array([
				center + Vector2(r * 0.25, -r), center + Vector2(-r * 0.55, r * 0.1),
				center + Vector2(-r * 0.05, r * 0.1), center + Vector2(-r * 0.3, r),
				center + Vector2(r * 0.6, -r * 0.1), center + Vector2(r * 0.1, -r * 0.1),
			]), color)
		"revive":
			ci.draw_arc(center, r * 0.72, 0, TAU, 28, color, w * 1.7)
			ci.draw_line(center - Vector2(0, r * 0.42), center + Vector2(0, r * 0.42), color, w * 1.5)
			ci.draw_line(center - Vector2(r * 0.42, 0), center + Vector2(r * 0.42, 0), color, w * 1.5)
		"orbit":
			ci.draw_arc(center, r * 0.7, 0, TAU, 26, color, w)
			ci.draw_circle(center + Vector2(r * 0.7, 0), r * 0.24, color)
			ci.draw_circle(center, r * 0.2, color.lightened(0.35))
		"shockwave":
			ci.draw_arc(center, r * 0.35, 0, TAU, 24, color, w)
			ci.draw_arc(center, r * 0.7, 0, TAU, 28, color.darkened(0.2), w)
			ci.draw_arc(center, r, 0, TAU, 32, color.darkened(0.4), w)
		"soul":
			var sc := center + Vector2(0, -r * 0.12)
			ci.draw_circle(sc, r * 1.15, Color(color.r, color.g, color.b, 0.14))
			ci.draw_colored_polygon(PackedVector2Array([
				sc + Vector2(-r * 0.52, r * 0.08),
				sc + Vector2(0, r * 1.15),
				sc + Vector2(r * 0.52, r * 0.08),
				sc + Vector2(0, r * 0.32),
			]), color.darkened(0.18))
			ci.draw_circle(sc, r * 0.62, color)
			ci.draw_arc(sc, r * 0.82, 0.0, TAU, 24, Color(color.r, color.g, color.b, 0.45), maxf(1.0, w * 0.65))
			ci.draw_circle(sc + Vector2(0, -r * 0.05), r * 0.33, color.lightened(0.55))
			ci.draw_circle(sc + Vector2(-r * 0.12, -r * 0.15), r * 0.13, Color(1.0, 1.0, 1.0, 0.9))
		"zero":
			for i in 6:
				var a := TAU * float(i) / 6.0
				var dir := Vector2.from_angle(a)
				ci.draw_line(center, center + dir * r, color, w * 1.2)
				ci.draw_line(center + dir * r * 0.55, center + dir.rotated(0.75) * r * 0.85, color, w * 0.8)
				ci.draw_line(center + dir * r * 0.55, center + dir.rotated(-0.75) * r * 0.85, color, w * 0.8)
			ci.draw_circle(center, r * 0.26, color.lightened(0.5))
		"carpet":
			ci.draw_circle(center, r * 0.34, color)
			for i in 4:
				var a := TAU * float(i) / 4.0 + PI * 0.25
				var p := center + Vector2.from_angle(a) * r * 0.72
				ci.draw_line(center, p, Color(color.r, color.g, color.b, 0.55), w * 0.6)
				ci.draw_circle(p, r * 0.24, color.lightened(0.25))
		"breach":
			for i in 3:
				var off := (float(i) - 1.0) * r * 0.42
				ci.draw_line(center + Vector2(-r, off * 0.5), center + Vector2(r * 0.55, off), color, w * 1.1)
				ci.draw_colored_polygon(PackedVector2Array([
					center + Vector2(r * 0.9, off), center + Vector2(r * 0.45, off - r * 0.22),
					center + Vector2(r * 0.45, off + r * 0.22),
				]), color)
			ci.draw_arc(center + Vector2(r * 0.1, 0), r * 0.72, -1.1, 1.1, 12, color.lightened(0.35), w * 1.2)
		"curse":
			ci.draw_circle(center + Vector2(0, -r * 0.12), r * 0.62, color)
			ci.draw_rect(Rect2(center + Vector2(-r * 0.34, r * 0.28), Vector2(r * 0.68, r * 0.5)), color)
			ci.draw_circle(center + Vector2(-r * 0.24, -r * 0.12), r * 0.16, Color(0.05, 0.03, 0.05, 0.9))
			ci.draw_circle(center + Vector2(r * 0.24, -r * 0.12), r * 0.16, Color(0.05, 0.03, 0.05, 0.9))
			ci.draw_line(center + Vector2(-r * 0.16, r * 0.52), center + Vector2(-r * 0.16, r * 0.78), Color(0.05, 0.03, 0.05, 0.9), w * 0.8)
			ci.draw_line(center + Vector2(r * 0.16, r * 0.52), center + Vector2(r * 0.16, r * 0.78), Color(0.05, 0.03, 0.05, 0.9), w * 0.8)
			ci.draw_arc(center + Vector2(0, -r * 0.12), r * 0.95, -2.5, -0.65, 12, Color(color.r, color.g, color.b, 0.6), w * 0.8)
		"play":
			ci.draw_colored_polygon(PackedVector2Array([
				center + Vector2(-r * 0.55, -r * 0.8), center + Vector2(r * 0.85, 0),
				center + Vector2(-r * 0.55, r * 0.8),
			]), color)
		"settings":
			for i in 3:
				var ly := (float(i) - 1.0) * r * 0.62
				ci.draw_line(center + Vector2(-r * 0.9, ly), center + Vector2(r * 0.9, ly), color, w)
				var sx := center.x
				if i == 0: sx -= r * 0.35
				elif i == 1: sx += r * 0.38
				else: sx -= r * 0.05
				ci.draw_circle(Vector2(sx, center.y + ly), w * 1.5, color)
		"power":
			ci.draw_arc(center, r * 0.7, -2.35, 2.35, 22, color, w * 1.5)
			ci.draw_line(center + Vector2(0, -r * 0.45), center + Vector2(0, r * 0.72), color, w * 1.5)
		"sword":
			ci.draw_line(center + Vector2(-r * 0.7, r * 0.75), center + Vector2(r * 0.55, -r * 0.55), color, w * 2.0)
			ci.draw_colored_polygon(PackedVector2Array([
				center + Vector2(r * 0.85, -r * 0.85), center + Vector2(r * 0.2, -r * 0.7),
				center + Vector2(r * 0.7, -r * 0.2),
			]), color)
			ci.draw_line(center + Vector2(-r * 0.85, r * 0.35), center + Vector2(-r * 0.4, r * 0.85), color, w)
		"boots":
			ci.draw_colored_polygon(PackedVector2Array([
				center + Vector2(-r * 0.5, -r), center + Vector2(0.05 * r, -r),
				center + Vector2(0.05 * r, r * 0.3), center + Vector2(r * 0.85, r * 0.6),
				center + Vector2(r * 0.85, r), center + Vector2(-r * 0.5, r),
			]), color)
		"level":
			ci.draw_colored_polygon(PackedVector2Array([
				center + Vector2(0, -r), center + Vector2(r * 0.8, 0), center + Vector2(r * 0.3, 0),
				center + Vector2(r * 0.3, r), center + Vector2(-r * 0.3, r), center + Vector2(-r * 0.3, 0),
				center + Vector2(-r * 0.8, 0),
			]), color)
		"card":
			ci.draw_rect(Rect2(center - Vector2(r * 0.6, r * 0.8), Vector2(r * 1.2, r * 1.6)), color, false, w * 1.2)
			ci.draw_line(center + Vector2(-r * 0.35, -r * 0.3), center + Vector2(r * 0.35, -r * 0.3), color, w)
			ci.draw_line(center + Vector2(-r * 0.35, r * 0.05), center + Vector2(r * 0.35, r * 0.05), color, w)
		"book":
			ci.draw_rect(Rect2(center - Vector2(r * 0.66, r * 0.82), Vector2(r * 1.32, r * 1.64)), color, false, w * 1.15)
			ci.draw_line(center + Vector2(0, -r * 0.82), center + Vector2(0, r * 0.82), color, w)
			ci.draw_line(center + Vector2(-r * 0.4, -r * 0.34), center + Vector2(-r * 0.12, -r * 0.34), color, w * 0.8)
			ci.draw_line(center + Vector2(-r * 0.4, r * 0.02), center + Vector2(-r * 0.12, r * 0.02), color, w * 0.8)
			ci.draw_line(center + Vector2(r * 0.16, -r * 0.34), center + Vector2(r * 0.44, -r * 0.34), color, w * 0.8)
			ci.draw_line(center + Vector2(r * 0.16, r * 0.02), center + Vector2(r * 0.44, r * 0.02), color, w * 0.8)
		"danger":
			ci.draw_colored_polygon(PackedVector2Array([
				center + Vector2(0, -r), center + Vector2(r, r * 0.8), center + Vector2(-r, r * 0.8),
			]), color)
			ci.draw_line(center + Vector2(0, -r * 0.35), center + Vector2(0, r * 0.25), Color(0.05, 0.05, 0.05), w * 1.4)
			ci.draw_circle(center + Vector2(0, r * 0.5), w * 0.9, Color(0.05, 0.05, 0.05))
		"collect":
			ci.draw_arc(center, r * 0.8, -0.4, 4.2, 26, color, w * 1.3)
			ci.draw_arc(center, r * 0.45, 0.4, 5.0, 20, color, w * 1.3)
			ci.draw_circle(center, r * 0.15, color)
		"reroll":
			ci.draw_arc(center, r * 0.7, 0.3, 5.6, 26, color, w * 1.5)
			ci.draw_colored_polygon(PackedVector2Array([
				center + Vector2(r * 0.7, -r * 0.2), center + Vector2(r * 0.2, -r * 0.05),
				center + Vector2(r * 0.65, r * 0.25),
			]), color)
		"banish":
			ci.draw_line(center + Vector2(-r * 0.7, -r * 0.7), center + Vector2(r * 0.7, r * 0.7), color, w * 2.0)
			ci.draw_line(center + Vector2(r * 0.7, -r * 0.7), center + Vector2(-r * 0.7, r * 0.7), color, w * 2.0)
		"dice":
			# v2.1 Chaos branch: a tilted die with five pips.
			var d := r * 1.5
			var corners := PackedVector2Array([
				center + Vector2(-d * 0.5, -d * 0.5), center + Vector2(d * 0.5, -d * 0.5),
				center + Vector2(d * 0.5, d * 0.5), center + Vector2(-d * 0.5, d * 0.5),
			])
			ci.draw_colored_polygon(corners, Color(color.r, color.g, color.b, 0.22))
			ci.draw_polyline(_closed_outline(corners), color, w * 1.2)
			for pip in [Vector2(-0.32, -0.32), Vector2(0.32, -0.32), Vector2(0.0, 0.0), Vector2(-0.32, 0.32), Vector2(0.32, 0.32)]:
				ci.draw_circle(center + Vector2(pip.x, pip.y) * d, r * 0.13, color)
		"gate":
			# v2.1 Descent branch: a stone arch leading down.
			ci.draw_rect(Rect2(center + Vector2(-r * 0.85, -r * 0.55), Vector2(r * 0.34, r * 1.5)), color)
			ci.draw_rect(Rect2(center + Vector2(r * 0.51, -r * 0.55), Vector2(r * 0.34, r * 1.5)), color)
			ci.draw_rect(Rect2(center + Vector2(-r * 1.05, -r * 0.85), Vector2(r * 2.1, r * 0.34)), color.lightened(0.25))
			ci.draw_arc(center + Vector2(0, r * 0.95), r * 0.5, PI, TAU, 14, Color(color.r, color.g, color.b, 0.55), w)
		"moon":
			# v2.4 Blood Moon: a crescent moon with a faint halo.
			ci.draw_circle(center, r * 1.05, Color(color.r, color.g, color.b, 0.12))
			ci.draw_colored_polygon(moon_polygon(center, r), color)
		_:
			ci.draw_circle(center, r * 0.7, color)
			ci.draw_arc(center, r * 0.9, 0, TAU, 24, color, w * 0.6)

static func _closed_outline(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array(pts)
	if not out.is_empty():
		out.append(out[0])
	return out

## v2.4.3: the crescent as one simple polygon. The outer circle (radius r) and
## the inner circle (radius 0.8r, offset 0.45r to the right) meet at two
## points; the outline follows the outer circle's left arc from the bottom
## intersection to the top one, then the inner circle's left arc back. The
## v2.4 version took the right halves of both circles, which crossed at the
## inner circle's rightmost point (x = 1.14r > r), so Godot failed to
## triangulate it and the icon never drew.
static func moon_polygon(center: Vector2, r: float) -> PackedVector2Array:
	var inner_offset := r * 0.45
	var inner_r := r * 0.8
	var ix := (inner_offset * inner_offset + r * r - inner_r * inner_r) / (2.0 * inner_offset)
	var iy := sqrt(maxf(0.0, r * r - ix * ix))
	var a_out_bot := atan2(iy, ix)
	var a_out_top := atan2(-iy, ix)
	var a_in_bot := atan2(iy, ix - inner_offset)
	var a_in_top := atan2(-iy, ix - inner_offset)
	var sweep_out := (a_out_top + TAU) - a_out_bot
	var sweep_in := a_in_top - (a_in_bot - TAU)
	var pts := PackedVector2Array()
	var n := 16
	for i in n + 1:
		var a := a_out_bot + sweep_out * float(i) / float(n)
		pts.append(center + Vector2(cos(a), sin(a)) * r)
	for i in range(1, n):
		var a := a_in_top - sweep_in * float(i) / float(n)
		pts.append(center + Vector2(inner_offset + cos(a) * inner_r, sin(a) * inner_r))
	return pts

static func _star(ci: CanvasItem, center: Vector2, r: float, color: Color, points: int) -> void:
	var pts := PackedVector2Array()
	for i in points * 2:
		var ang := -PI * 0.5 + PI * float(i) / float(points)
		var radius := r if i % 2 == 0 else r * 0.45
		pts.append(center + Vector2(cos(ang), sin(ang)) * radius)
	ci.draw_colored_polygon(pts, color)