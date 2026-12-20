class_name UiKit
extends RefCounted
## UI KIT BASE - the static helpers of the lobby UI (palette, generated Theme,
## fonts, gradients, keycaps, glass tiles, vector icons, contrast helpers).
## ui_kit.gd extends this file and is the registered `UiKit` class; lobby
## scripts reach the helpers through the inheritance chain.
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

## Optional bundled SIL OFL faces (lobby poster redesign). Loaded lazily; if
## the font files are missing the kit silently falls back to Godot's built-in
## font, so the project still boots from source alone.
const DISPLAY_FONT_PATHS := ["res://assets/fonts/BarlowCondensed-700.ttf"]
const BODY_FONT_PATHS := ["res://assets/fonts/Barlow-400.ttf"]
const MONO_FONT_PATHS := []
static var _font_display: Font = null
static var _font_body: Font = null
static var _font_paths_done := false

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


static func _load_first_font(paths: Array) -> Font:
	for p in paths:
		if ResourceLoader.exists(String(p)):
			var f = load(String(p))
			if f is Font:
				return f
	return null

## Display face for headings, numbers and brand marks. Always non-null.
static func font_display() -> Font:
	if not _font_paths_done:
		_font_paths_done = true
		_font_display = _load_first_font(DISPLAY_FONT_PATHS)
		_font_body = _load_first_font(BODY_FONT_PATHS)
	return _font_display if _font_display != null else ThemeDB.fallback_font

## Clean UI sans for body copy and controls. Always non-null.
static func font_body() -> Font:
	if not _font_paths_done:
		_font_paths_done = true
		_font_display = _load_first_font(DISPLAY_FONT_PATHS)
		_font_body = _load_first_font(BODY_FONT_PATHS)
	return _font_body if _font_body != null else ThemeDB.fallback_font

## True when the bundled faces are available (tests / docs can report it).
static func has_bundled_fonts() -> bool:
	font_body()
	return _font_display != null and _font_body != null

static func _apply_theme(t: Theme) -> void:
	t.default_font_size = 18
	var body := font_body()
	if body != null:
		t.default_font = body
		t.set_font("font", "Label", body)
		t.set_font("font", "Button", body)
		t.set_font("font", "CheckButton", body)
		t.set_font("font", "TooltipLabel", body)
		t.set_font("font", "LineEdit", body)
		t.set_font("font", "OptionButton", body)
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
	l.add_theme_font_override("font", font_body())
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

## Label in the condensed display face (headings, numbers, brand marks).
static func display(text: String, size: int = 24, color: Color = TEXT) -> Label:
	var l := label(text, size, color)
	l.add_theme_font_override("font", font_display())
	return l

# ---------------------------------------------------------------------------
# v2.4 LOBBY POSTER HELPERS - gradients, keycaps and contrast-safe ink.
# Every helper here takes high contrast (UiKit.contrast) into account so the
# lobby's border-thickness checks keep seeing boosted outlines.
# ---------------------------------------------------------------------------
## A fractional alpha helper: `fade(c, 0.5)` = c at half alpha.
static func fade(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, clampf(a, 0.0, 1.0))

## Mix two colours by t with sRGB lerp (cheap, predictable in tests).
static func mix(a: Color, b: Color, t: float) -> Color:
	return a.lerp(b, clampf(t, 0.0, 1.0))

## Vertical gradient through an arbitrary list of (Color, y) stops. Uses a
## single StyleBoxFlat texture-like gradient only when available? No: draws
## `steps` horizontal bands, which is fast on the software renderer and
## gives smooth poster skies at 24-40 bands. Returns nothing.
static func draw_vgrad(ci: CanvasItem, rect: Rect2, top: Color, bottom: Color, steps: int = 18) -> void:
	var n := maxi(2, steps)
	var bh := rect.size.y / float(n)
	for i in n:
		var t := (float(i) + 0.5) / float(n)
		ci.draw_rect(Rect2(rect.position.x, rect.position.y + i * bh, rect.size.x, bh + 1.0), top.lerp(bottom, t))

## Three-stop vertical gradient.
static func draw_vgrad3(ci: CanvasItem, rect: Rect2, top: Color, mid: Color, bottom: Color, steps: int = 24) -> void:
	var n := maxi(3, steps)
	var bh := rect.size.y / float(n)
	for i in n:
		var t := (float(i) + 0.5) / float(n)
		var c := top.lerp(mid, t * 2.0) if t < 0.5 else mid.lerp(bottom, (t - 0.5) * 2.0)
		ci.draw_rect(Rect2(rect.position.x, rect.position.y + i * bh, rect.size.x, bh + 1.0), c)

## Small keyboard keycap ("1", "TAB", "ENTER", "C"). `pos` is the top-left
## corner, `h` the cap height. Returns the cap width for flow layout.
static func draw_keycap(ci: CanvasItem, pos: Vector2, text: String, size: int = 10,
		color: Color = Color(0.86, 0.92, 0.98), alpha: float = 0.10, h: float = 0.0) -> float:
	var font := font_body()
	var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x - 4.0
	var w := maxf(float(size) + 4.0, ceilf(tw) + 12.0)
	var ch := h if h > 0.0 else float(size) + 7.0
	var r := Rect2(pos, Vector2(w, ch))
	ci.draw_style_box(_sb(Color(1, 1, 1, alpha), Color(1, 1, 1, 0.24), 5, 1), r)
	# Lower lip: the classic "key" cue that separates a keycap from a pill.
	ci.draw_rect(Rect2(r.position.x + 2.5, r.end.y - 1.6, w - 5.0, 1.0), Color(0, 0, 0, 0.35))
	var asc := font.get_ascent(size)
	var desc := font.get_descent(size)
	ci.draw_string(font, Vector2(pos.x, pos.y + (ch - (asc + desc)) * 0.5 + asc), text, HORIZONTAL_ALIGNMENT_CENTER, w, size, color)
	return w

## Rounded glass tile: gradient fill (top brighter than bottom), inner top
## highlight, contrast-aware border. Used by cards, tiles and dossier pieces.
static func draw_glass(ci: CanvasItem, rect: Rect2, radius: int = 12, top: Color = Color(0.10, 0.19, 0.16, 0.94),
		bottom: Color = Color(0.04, 0.09, 0.08, 0.95), border: Color = Color(1, 1, 1, 0.10),
		border_width: int = 1, shine: float = 0.10) -> void:
	if rect.size.x <= 1.0 or rect.size.y <= 1.0:
		return
	var sb := StyleBoxFlat.new()
	var tuned := _contrastize(border, border_width)
	border = tuned[0]
	border_width = int(tuned[1])
	sb.bg_color = top
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 5
	sb.anti_aliasing = true
	ci.draw_style_box(sb, rect)
	# Step the fill toward `bottom` in stacked translucent bands. Alpha-only
	# bands keep the border intact and never need a shader.
	if bottom != top and rect.size.y > 10.0:
		var bands := 4
		var inner := Rect2(rect.position.x + border_width + 1.0, rect.position.y + border_width + 1.0,
			maxf(0.0, rect.size.x - (border_width + 1.0) * 2.0), maxf(0.0, rect.size.y - (border_width + 1.0) * 2.0))
		var bh := inner.size.y / float(bands * 2)
		for i in bands * 2:
			var t := float(i) / float(bands * 2)
			var c := top.lerp(bottom, t)
			var band := StyleBoxFlat.new()
			band.bg_color = Color(c.r, c.g, c.b, c.a * 0.24)
			band.border_color = Color.TRANSPARENT
			band.set_border_width_all(0)
			if i == 0:
				band.corner_radius_top_left = maxi(0, radius - border_width)
				band.corner_radius_top_right = maxi(0, radius - border_width)
			if i == bands * 2 - 1:
				band.corner_radius_bottom_left = maxi(0, radius - border_width)
				band.corner_radius_bottom_right = maxi(0, radius - border_width)
			band.anti_aliasing = true
			ci.draw_style_box(band, Rect2(inner.position.x, inner.position.y + i * bh, inner.size.x, bh + 0.5))
	if shine > 0.0 and rect.size.y > 4.0:
		var sw := maxf(0.0, rect.size.x - radius * 2.0 - border_width * 2.0)
		if sw > 4.0:
			ci.draw_rect(Rect2(rect.position.x + radius + border_width, rect.position.y + border_width, sw, 1.0), Color(1, 1, 1, shine))

## Contrast-aware accent edge that keeps a 3px highlight in high contrast.
static func accent_edge(ci: CanvasItem, rect: Rect2, color: Color, side: String = "left", width: float = 3.0) -> void:
	var w := width + (1.5 if contrast > 1.0 else 0.0)
	var r := rect
	match side:
		"left": r = Rect2(rect.position.x, rect.position.y + 6.0, w, maxf(0.0, rect.size.y - 12.0))
		"right": r = Rect2(rect.end.x - w, rect.position.y + 6.0, w, maxf(0.0, rect.size.y - 12.0))
		"top": r = Rect2(rect.position.x + 10.0, rect.position.y, maxf(0.0, rect.size.x - 20.0), w)
		_: r = Rect2(rect.position.x + 10.0, rect.end.y - w, maxf(0.0, rect.size.x - 20.0), w)
	ci.draw_style_box(_sb(fade(color, 0.92), Color.TRANSPARENT, int(w), 0), r)

## Readable muted ink. Equivalent to the old 0.44-alpha white over the night
## sky, lifted to ~0.62 alpha so 9-11 px labels stay legible on a Chromebook.
const MUTED_TEXT := Color("#a9bbd0")
const MUTED_TEXT_DIM := Color("#8ea3ba")
static func ink_muted(hi: bool = false) -> Color:
	return Color("#dbe8f5") if hi else Color(0.66, 0.74, 0.82, 1.0)

static func ink_dim(hi: bool = false) -> Color:
	return Color("#c4d3e2") if hi else Color(0.56, 0.64, 0.72, 1.0)

static func ink_bright(hi: bool = false) -> Color:
	return Color("#ffffff") if hi else Color("#f1f6ff")

## Lift a translucent colour's alpha toward the readable floor (0.62) while
## keeping its hue. High contrast pushes it all the way to 1.0.
static func readable(c: Color, hi: bool = false, floor_a: float = 0.62) -> Color:
	if hi:
		return Color(minf(1.0, c.r + 0.18), minf(1.0, c.g + 0.18), minf(1.0, c.b + 0.18), 1.0)
	return Color(c.r, c.g, c.b, maxf(c.a, floor_a))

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

## Uncached rounded box whose border has already gone through _contrastize.
static func _sb_fresh(bg: Color, border: Color, radius: int, border_width: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 5
	sb.anti_aliasing = true
	return sb

## A rounded box with a gradient fill (top -> bottom) and contrast-aware
## border. Godot's native StyleBoxFlat gradient, drawn as ONE draw call per
## card - the cheapest way to get glass depth on the software renderer.
## The gradient runs along the box's own Y axis (skew 0). The rotation is
## passed explicitly as an int so this never depends on a script-level enum.
static func _sb_grad(top: Color, bottom: Color, border: Color, radius: int, border_width: int) -> StyleBoxFlat:
	var tuned := _contrastize(border, border_width)
	var sb := _sb(top, border, radius, border_width)
	sb.border_color = tuned[0]
	sb.set_border_width_all(int(tuned[1]))
	if bottom == top:
		return sb
	# StyleBoxFlat has no gradient fill in this Godot build, so stack a
	# bottom-up fade: the second box is drawn INSIDE the first one's rect,
	# clipped by the rounded corners, and its alpha ramps from 0 to 1 toward
	# the bottom edge. draw_grad paints that as one extra draw call.
	sb.set_meta("grad_bottom", bottom)
	return sb

## Paint a gradient glass box: gradient fill, contrast-aware border, and an
## inner top highlight ("glass edge"). One draw call for the box plus at most
## two hairlines for the shine.
static func draw_grad(ci: CanvasItem, rect: Rect2, top: Color, bottom: Color, border: Color,
		radius: int = 12, border_width: int = 1, shine: float = 0.10) -> void:
	if rect.size.x <= 1.0 or rect.size.y <= 1.0:
		return
	var sb := _sb_grad(top, bottom, border, radius, border_width)
	ci.draw_style_box(sb, rect)
	if bottom != top:
		# Bottom-up fade bands (6 steps) clipped inside the rounded rect.
		var inset := float(maxi(0, radius)) * 0.35 + 1.0
		var inner := Rect2(rect.position + Vector2(inset, inset), rect.size - Vector2(inset, inset) * 2.0)
		if inner.size.x > 2.0 and inner.size.y > 2.0:
			var steps := 6
			for i in steps:
				var u := float(i + 1) / float(steps)
				var y0 := inner.position.y + inner.size.y * (1.0 - u)
				var a := clampf(bottom.a * 0.9 + top.a * (1.0 - 0.9), 0.0, 1.0) * 0.9
				ci.draw_style_box(_sb(Color(bottom.r, bottom.g, bottom.b, a), Color.TRANSPARENT,
					int(maxf(0.0, radius - inset)), 0), Rect2(inner.position.x, y0, inner.size.x, inner.end.y - y0))
	var bw := int(sb.border_width_top)
	if shine > 0.0 and rect.size.y > 8.0 and rect.size.x > (radius + bw) * 2.0 + 6.0:
		var w := rect.size.x - (radius + bw) * 2.0
		var y := rect.position.y + bw + 0.5
		ci.draw_rect(Rect2(rect.position.x + radius + bw, y, w, 1.0), Color(1, 1, 1, shine))
		ci.draw_rect(Rect2(rect.position.x + radius + bw + w * 0.18, y + 1.0, w * 0.64, 1.0), Color(1, 1, 1, shine * 0.45))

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
		align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, width: float = 0.0,
		font: Font = null) -> void:
	if font == null:
		font = font_body()
	var w := width if width > 0.0 else maxf(10.0, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 4.0)
	ci.draw_string(font, pos, text, align, w, size, color)

static func draw_text_center(ci: CanvasItem, text: String, center: Vector2, size: int, color: Color,
		font: Font = null) -> void:
	if font == null:
		font = font_body()
	var w := maxf(80.0, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 8.0)
	ci.draw_string(font, center - Vector2(w * 0.5, -size * 0.36), text,
		HORIZONTAL_ALIGNMENT_CENTER, w, size, color)

static func draw_text_right(ci: CanvasItem, text: String, right_pos: Vector2, size: int, color: Color,
		font: Font = null) -> void:
	if font == null:
		font = font_body()
	var w := maxf(80.0, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 8.0)
	ci.draw_string(font, right_pos - Vector2(w, -size * 0.36), text,
		HORIZONTAL_ALIGNMENT_RIGHT, w, size, color)

## Text width in the body face at `size` (used for pills and layout).
static func text_width(text: String, size: int, font: Font = null) -> float:
	return (font if font != null else font_body()).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

static func display_width(text: String, size: int) -> float:
	return font_display().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

static func draw_wrapped(ci: CanvasItem, text: String, pos: Vector2, width: float, size: int, color: Color,
		font: Font = null) -> void:
	ci.draw_multiline_string(font if font != null else font_body(), pos, text, HORIZONTAL_ALIGNMENT_LEFT,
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
		_:
			ci.draw_circle(center, r * 0.7, color)
			ci.draw_arc(center, r * 0.9, 0, TAU, 24, color, w * 0.6)

static func _closed_outline(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array(pts)
	if not out.is_empty():
		out.append(out[0])
	return out

static func _star(ci: CanvasItem, center: Vector2, r: float, color: Color, points: int) -> void:
	var pts := PackedVector2Array()
	for i in points * 2:
		var ang := -PI * 0.5 + PI * float(i) / float(points)
		var radius := r if i % 2 == 0 else r * 0.45
		pts.append(center + Vector2(cos(ang), sin(ang)) * radius)
	ci.draw_colored_polygon(pts, color)