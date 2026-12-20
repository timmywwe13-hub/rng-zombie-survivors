extends Control
## LOBBY STYLE LAYER - "Alpine Outpost at Night" redesign (v2.4).
##
## main_menu.gd extends this file and keeps the behave layer (pages, cards,
## live copy, actions, overlays, hotkeys). Everything that makes the lobby
## LOOK like the redesign is here:
##   * card painter: glass / hero / switch / chip variants, medallions,
##     hover glow + lift, hero sheen (paint_card, _paint_glass, _paint_hero,
##     _paint_chip, _paint_hero_fx) and the Button subclasses _MenuCard /
##     _MenuNav (the Box child asks its host to paint the card into itself);
##   * the right dossier (_draw_side_panel + _build_briefing) and the four
##     page bodies (_draw_play_body .. _draw_options_body);
##   * the shell: top bar, rail rows, survivor card, ghost row, page header,
##     footer, page entrance animation;
##   * the root _draw (top bar, header, body, footer) and the dossier child;
##   * the Backdrop child hook (lobby_backdrop.gd).
## All fills and borders go through the contrast-aware UiKit helpers
## (UiKit.draw_grad -> _contrastize), so high contrast thickens and brightens
## every outline, including the painted ones.


## Pages in rail order. Index is the keyboard shortcut (1-4).
const PAGES := ["play", "prep", "records", "options"]
const PAGE_TITLES := ["PLAY", "PREP", "RECORDS", "OPTIONS"]
const PAGE_ICONS := ["play", "shield", "star", "settings"]
## Page accents: spruce, holly, gold, ice.
const PAGE_COLORS := ["#4ee0a2", "#ff7b85", "#ffd479", "#a8c6dc"]
const PAGE_KICKERS := ["SURVIVOR LOBBY", "LOADOUT", "CAREER", "ACCESS & AUDIO"]
const PAGE_BLURBS := [
	"Infinite waves. Random cards. Permanent power.",
	"Pick a path before the horde arrives.",
	"Everything you have survived so far.",
	"Play muted, one-handed, and colourblind-safe.",
]

## Menu-only palette (cards read the same in July and December).
const XMAS_GOLD := Color("#f2c14e")
const XMAS_RED := Color("#e5484d")
const XMAS_GREEN := Color("#3ddc97")
const XMAS_ICE := Color("#cfe9ff")
const XMAS_BORDER := Color(0.28, 0.38, 0.34)
## Family tints for the cards.
const TINT_ICE := Color("#8fd3f4")
const TINT_GOLD := Color("#f2c14e")
const TINT_GREEN := Color("#4ee0a2")
const TINT_RED := Color("#f87171")
const TINT_COOP := Color("#c4b5fd")
const TINT_ONLINE := Color("#4ade80")

## Row heights, in design units, per page (cards fill these rows in order).
const PAGE_ROWS := {
	"play": [124.0, 84.0, 52.0, 78.0],
	"prep": [104.0, 84.0, 84.0],
	"records": [84.0],
	"options": [56.0, 78.0, 78.0, 78.0, 78.0],
}

## Card ids per page, in flow order (layout and first-focus use this).
const CARD_ROWS := {
	"play": [["play"], ["tutorial", "codex"], ["quick_motion", "quick_signal", "quick_text"], ["daily", "online", "coop"]],
	"prep": [["start"], ["threat", "tree", "rebirth"], ["event_card", "tutorial2"]],
	"records": [["profile", "codex2", "living"]],
	"options": [
		["loud", "standard", "quiet"], ["motion", "signal", "contrast"],
		["text", "flourish", "sounds"], ["lowend", "settings"], ["credits", "quit"],
	],
}

## Card painter constants.
const T_STANDARD := 1
const T_SWITCH := 2
const T_CHIP := 3
const T_HERO := 4
const MOTION_TIME := 0.14
const SHEEN_PERIOD := 7.0
const LIFT := 2.0
const CHEVRON_REST := 26.0
const CHEVRON_SLIDE := 12.0

## Shell constants.
const RAIL_ROW_H := 54.0
const RAIL_ROW_GAP := 6.0
const RAIL_TOP := 100.0
const SURVIVOR_H := 96.0
const GHOST_H := 36.0
const TOPBAR_H := 58.0

## Dossier descent route: the wave each Act node lights at.
const ROUTE_WAVES := [10, 20, 30, 40]
const ROUTE_ACTS := ["I", "II", "III", "IV"]

# ---------------------------------------------------------------------------
# STATE (shared with main_menu.gd, which extends this script)
# ---------------------------------------------------------------------------
var page := 0
var t := 0.0
var _vp := Vector2.ZERO
var _compact := false
var _dirty := true
var _rail_x := 22.0
var _rail_w := 172.0
var _content_x := 0.0
var _content_w := 0.0
var _cards_y := 0.0
var _cards_end_y := 0.0
var _side_rect := Rect2()
var _play_rect := Rect2()
var _backdrop: Control = null
var _hi := false
var _briefing: Dictionary = {}
var _side_geom: Dictionary = {}
var _history: Array = []


const BackdropScript := preload("res://scripts/ui/lobby_backdrop.gd")
var event_button: Button = null
var credits_button: Button = null
var awards_button: Button = null

## Forward declaration: the real implementation is in main_menu.gd.
func _set_page(_index: int, _announce: bool = true, _focus: bool = false, _animate: bool = true) -> void:
	pass

var nav_buttons: Array = []
var cards: Dictionary = {}
var sub_labels: Dictionary = {}

# Page entrance animation (0 -> 1 over 140 ms; 1 when static).
var _page_anim := 1.0
var _page_anim_dir := 1.0
var _page_fade_time := -1.0
var _page_prev := 0
var _dossier_node: Control = null
## Canvas the dossier helpers draw into (the Dossier child, or self).
var panel_style: CanvasItem = null
var _in_root_draw := false
## The canvas the dossier is being painted into right now.
var _panel_canvas: CanvasItem = null

# ---------------------------------------------------------------------------
# INNER CLASSES
# ---------------------------------------------------------------------------
## Box child of a _MenuCard Button: paints the card by asking the owning
## lobby (its owner_script) to paint into this CanvasItem.
class _CardFace extends Control:
	var host: Control = null
	var radius := 12

	func _draw() -> void:
		if host != null and host.has_method("_paint_card_into"):
			host.call("_paint_card_into", self, get_parent())


## Transparent focusable Button for rail rows, the Survivor card and the
## ghost MUSIC & CREDITS row. It paints itself when damaged (its host lobby
## supplies _draw_rail_row / _draw_survivor_card / _draw_ghost_row); hover
## eases 0..1 in 140 ms, snaps with reduced motion.
class _MenuNav extends Button:
	var hover := 0.0
	var face_bits := 0
	var last_ms := -1
	var owner_script: Node = null
	var _children_base: Dictionary = {}

	func _init() -> void:
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			add_theme_color_override(c, Color.TRANSPARENT)
		mouse_entered.connect(_face.bind(1, true))
		mouse_exited.connect(_face.bind(1, false))
		focus_entered.connect(_face.bind(2, true))
		focus_exited.connect(_face.bind(2, false))

	func bind(owner_n: Node) -> void:
		owner_script = owner_n

	func add_copy(lbl: Control) -> void:
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(lbl)
		_children_base[lbl.name] = Vector2(lbl.position.x, lbl.position.y)

	func _face(bit: int, on_now: bool) -> void:
		if on_now:
			face_bits |= bit
		else:
			face_bits &= ~bit
		if GameState.reduced_motion() or UiKit.low_fx:
			hover = 1.0 if face_bits != 0 else 0.0
		_touch()

	func _touch() -> void:
		queue_redraw()
		if owner_script != null and owner_script.has_method("_on_nav_hover"):
			owner_script.call("_on_nav_hover", self)

	func get_hover() -> float:
		return hover

	func animating() -> bool:
		if not is_visible_in_tree():
			return false
		var target := 1.0 if face_bits != 0 else 0.0
		return absf(hover - target) > 0.001

	func _process(_delta: float) -> void:
		if not animating():
			last_ms = -1
			return
		var now := Time.get_ticks_msec()
		if last_ms < 0:
			last_ms = now
			return
		var el := clampf(float(now - last_ms) / 1000.0, 0.0, 0.1)
		last_ms = now
		var target := 1.0 if face_bits != 0 else 0.0
		hover = move_toward(hover, target, el / MOTION_TIME)
		_touch()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	func _draw() -> void:
		if owner_script == null:
			return
		if has_meta("nav_role"):
			owner_script.call("_draw_rail_row", self)
		elif has_meta("nav_kind"):
			var kind := String(get_meta("nav_kind"))
			if kind == "survivor":
				owner_script.call("_draw_survivor_card", self)
			else:
				owner_script.call("_draw_ghost_row", self)
		elif has_meta("underlay_role"):
			owner_script.call("_draw_compact_underlay", self)


## Lobby card: a real Button (focus, press, tooltip) with an empty stylebox;
## its _CardBox child paints the glass card (lift/glow allowed outside the
## hit rect). Title / Subtitle / ChipLabel / ChipValue Labels stay children
## (transparent, hidden) as the single source of truth for the copy.
class _MenuCard extends Button:
	var variant := T_STANDARD
	var accent := Color("#3ddc97")
	var icon_name := "star"
	var show_key := true
	var hi := false
	var on := false
	var knob := 0.0
	var chip_value := ""
	var hover := 0.0
	var hover_target := 0.0
	var face_bits := 0
	var reveal_slide := 0.0
	var sheen_t := 1.6
	var last_ms := -1
	var owner_script: Node = null
	var box: _CardFace = null
	var _children_base: Dictionary = {}

	func _init() -> void:
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for st in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			add_theme_color_override(c, Color.TRANSPARENT)
		box = _CardFace.new()
		box.name = "Box"
		box.host = self
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(box)
		mouse_entered.connect(_face.bind(1, true))
		mouse_exited.connect(_face.bind(1, false))
		focus_entered.connect(_face.bind(2, true))
		focus_exited.connect(_face.bind(2, false))

	func setup(owner_n: Node, txt: String, v: int, ac: Color, icon_n: String, key_hint: bool) -> void:
		owner_script = owner_n
		text = txt
		variant = v
		accent = ac
		icon_name = icon_n
		show_key = key_hint
		if box != null:
			box.host = owner_n
		_touch()

	func configure(v: int, ac: Color, icon_n: String, key_hint: bool) -> void:
		variant = v
		accent = ac
		icon_name = icon_n
		show_key = key_hint
		_touch()

	func set_accent(ac: Color) -> void:
		accent = ac
		_touch()

	func set_contrast(hi_now: bool) -> void:
		hi = hi_now
		_touch()

	func set_switch(on_now: bool) -> void:
		if on == on_now:
			return
		on = on_now
		if not motion_on():
			knob = 1.0 if on else 0.0
		_touch()

	func set_chip(on_now: bool, value_text: String) -> void:
		var changed := on != on_now or chip_value != value_text
		on = on_now
		chip_value = value_text
		if not motion_on():
			knob = 1.0 if on else 0.0
		if changed:
			_touch()

	func set_extra(text_now: String) -> void:
		if text_now != "":
			chip_value = text_now
		_touch()

	func reveal(animate: bool) -> void:
		if animate and motion_on():
			reveal_slide = 9.0 * (1.0 if _page_dir() >= 0.0 else -1.0)
		else:
			reveal_slide = 0.0
		_touch()

	func _page_dir() -> float:
		return 1.0 if owner_script != null and bool(owner_script.get("_page_dir_positive")) else -1.0

	## Copy that sits on the card, in painter order: Title, Subtitle,
	## ChipLabel, ChipValue. The Labels are the source of truth.
	func copy_parts() -> Array:
		var out := []
		for n in ["Title", "Subtitle", "ChipLabel", "ChipValue"]:
			var l := get_node_or_null(n)
			if l != null:
				out.append(String((l as Label).text) if l is Label else String(l.get("text")))
		return out

	func add_label(lbl: Control) -> void:
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(lbl)
		_children_base[lbl.name] = Vector2(lbl.position.x, lbl.position.y)

	func motion_on() -> bool:
		return not GameState.reduced_motion() and not UiKit.low_fx

	func _face(bit: int, on_now: bool) -> void:
		if on_now:
			face_bits |= bit
		else:
			face_bits &= ~bit
		hover_target = 1.0 if face_bits != 0 else 0.0
		if not motion_on():
			hover = hover_target
		_touch()

	func _touch() -> void:
		if box != null:
			box.queue_redraw()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED and box != null:
			box.position = Vector2.ZERO
			box.size = size
			for cid in _children_base:
				var c := get_node_or_null(String(cid)) as Label
				if c == null:
					continue
				var base: Vector2 = _children_base[cid]
				c.position = Vector2(minf(base.x, maxf(8.0, size.x - 24.0)), base.y)
				c.size = Vector2(maxf(10.0, size.x - base.x - 12.0), 16.0)

	func get_hover() -> float:
		return hover

	func animating() -> bool:
		if not is_visible_in_tree():
			return false
		if variant == T_HERO and motion_on():
			return true
		return absf(hover - hover_target) > 0.001 or absf(knob - (1.0 if on else 0.0)) > 0.001 \
			or absf(reveal_slide) > 0.001

	func _process(_delta: float) -> void:
		if not animating():
			last_ms = -1
			return
		var now := Time.get_ticks_msec()
		if last_ms < 0:
			last_ms = now
			return
		var dt := clampf(float(now - last_ms) / 1000.0, 0.0, 0.1)
		last_ms = now
		var kt := 1.0 if on else 0.0
		if GameState.reduced_motion() or UiKit.low_fx:
			hover = 1.0 if face_bits != 0 else 0.0
			knob = kt
			reveal_slide = 0.0
			sheen_t = 1.6
		else:
			hover = move_toward(hover, hover_target, dt / MOTION_TIME)
			knob = move_toward(knob, kt, dt / MOTION_TIME)
			reveal_slide = move_toward(reveal_slide, 0.0, dt / MOTION_TIME)
			if variant == T_HERO:
				sheen_t += dt
				if sheen_t >= SHEEN_PERIOD:
					sheen_t -= SHEEN_PERIOD
		_touch()

## ---------------------------------------------------------------------------
## SMALL HELPERS
## ---------------------------------------------------------------------------
func _ink_bright(hi: bool) -> Color:
	return Color(1, 1, 1, 1) if hi else Color(0.93, 0.96, 1.0, 1)

func _ink_base(hi: bool) -> Color:
	return Color(1, 1, 1, 1) if hi else Color(0.62, 0.70, 0.78, 1)

func _ink_dim(hi: bool) -> Color:
	return Color(0.86, 0.92, 1, 1) if hi else Color(0.46, 0.55, 0.64, 1)

static func route_lit_count(best_wave: int) -> int:
	var lit := 0
	for w in ROUTE_WAVES:
		if best_wave >= int(w):
			lit += 1
	return lit

static func ease_out(t: float) -> float:
	var x := clampf(t, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

static func _fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + out

static func _fmt_time(secs: float) -> String:
	var n := int(maxf(0.0, secs))
	if n >= 3600:
		return "%d:%02d:%02d" % [n / 3600, (n / 60) % 60, n % 60]
	return "%d:%02d" % [n / 60, n % 60]

static func _biome_label(id: String) -> String:
	if id.is_empty():
		return "—"
	var key := id.to_lower().replace("_", "").replace(" ", "").strip_edges()
	var table := {
		"ashyard": "ASH YARD", "frostfall": "FROSTFALL", "frostline": "FROSTLINE",
		"crypt": "CRYPT", "ember": "EMBER", "marsh": "MARSH", "foundry": "FOUNDRY",
	}
	if table.has(key):
		return String(table[key])
	return id.replace("_", " ").to_upper()

## Threat label (full name, upper case) from the descent database.
func _threat_name(tier: int) -> String:
	if DescentDatabase != null and DescentDatabase.has_method("threat"):
		var d = DescentDatabase.threat(clampi(tier, 0, 10))
		if d is Dictionary:
			return String(d.get("name", "Calm")).to_upper()
	return "CALM"

## Unabbreviated threat name for the dossier pill (falls back to the full
## upper-case name when the database has no short form).
func _threat_full_name(tier: int) -> String:
	if DescentDatabase != null and DescentDatabase.has_method("threat"):
		var d = DescentDatabase.threat(clampi(tier, 0, 10))
		if d is Dictionary:
			var full := String(d.get("full_name", d.get("label", "")))
			if full != "":
				return full.to_upper()
	return _threat_name(tier)

## The dossier pill text, e.g. "T6  ·  EMBER WIND".
func _threat_pill_text(tier: int) -> String:
	return "T%d  ·  %s" % [clampi(tier, 0, 10), _threat_full_name(tier)]

# ---------------------------------------------------------------------------
# CARD PAINTER
# ---------------------------------------------------------------------------
func card_palette(hi: bool) -> Dictionary:
	UiKit.contrast = 2.0 if hi else 1.0
	return {
		"glass_top": Color(0.098, 0.152, 0.142, 0.94) if not hi else Color(0.050, 0.075, 0.115, 0.96),
		"glass_bot": Color(0.050, 0.085, 0.080, 0.95) if not hi else Color(0.025, 0.040, 0.070, 0.97),
		"border": Color(1, 1, 1, 0.12) if not hi else Color(1, 1, 1, 0.42),
	}

## Soft accent halo under a focused / hovered card.
func paint_glow(c: CanvasItem, r: Rect2, ac: Color, radius: int, strength: float) -> void:
	for i in 3:
		var grow := 3.0 + i * 4.0
		var a := clampf(0.085 * strength * (1.0 - float(i) * 0.28), 0.0, 0.4)
		c.draw_style_box(UiKit._sb_fresh(Color(ac.r, ac.g, ac.b, a), Color.TRANSPARENT, radius + int(grow), 0),
			Rect2(r.position - Vector2(grow, grow), r.size + Vector2(grow, grow) * 2.0))

## Round accent medallion with a vector glyph and a thin ring.
func paint_medallion(c: CanvasItem, center: Vector2, radius: float, ac: Color, icon_name: String,
		icon_r: float, glow: float, hi: bool) -> void:
	UiKit.contrast = 2.0 if hi else 1.0
	if glow > 0.01:
		c.draw_circle(center, radius + 5.0, Color(ac.r, ac.g, ac.b, 0.12 * clampf(glow, 0.0, 1.5)))
	c.draw_style_box(UiKit._sb_fresh(Color(ac.r * 0.30 + 0.02, ac.g * 0.30 + 0.03, ac.b * 0.30 + 0.04, 0.96),
		Color(ac.r, ac.g, ac.b, 0.85), int(radius), 1), Rect2(center - Vector2(radius, radius), Vector2(radius, radius) * 2.0))
	if hi:
		c.draw_arc(center, radius, 0.0, TAU, 40, Color(ac.r, ac.g, ac.b, 1.0), 2.0, true)
	c.draw_arc(center, radius - 2.5, 0.0, TAU, 40, Color(ac.r, ac.g, ac.b, 0.30), 1.0, true)
	UiKit.draw_icon(c, center, icon_r, ac.lightened(0.25), icon_name)

## Capsule switch (OPTIONS toggles / chips): track, border, sliding knob.
func paint_switch(c: CanvasItem, track: Rect2, on: bool, ac: Color, hi: bool, knob: float) -> void:
	UiKit.contrast = 2.0 if hi else 1.0
	var rad := int(track.size.y * 0.5)
	var fill := Color(0.10, 0.14, 0.19, 0.95).lerp(Color(ac.r * 0.55, ac.g * 0.55, ac.b * 0.55, 0.96), knob)
	var border := Color(1, 1, 1, 0.16 if not hi else 0.52).lerp(Color(ac.r, ac.g, ac.b, 0.95), knob)
	c.draw_style_box(UiKit._sb_fresh(fill, border, rad, 2 if hi else 1), track)
	var ky := track.position.y + track.size.y * 0.5
	var kx := lerpf(track.position.x + track.size.y * 0.5, track.end.x - track.size.y * 0.5, knob)
	var kp := Vector2(kx, ky)
	c.draw_circle(kp + Vector2(0, 1.5), track.size.y * 0.5 - 5.5, Color(0, 0, 0, 0.30))
	c.draw_circle(kp, track.size.y * 0.5 - 5.0, Color(0.94, 0.97, 1.0, 1.0))
	c.draw_circle(kp, track.size.y * 0.5 - 7.0, Color(ac.r, ac.g, ac.b, 0.25 + 0.6 * knob))

## Main card painter: routes to the variant.
func paint_card(c: CanvasItem, sz: Vector2, variant: int, e: float, on_now: bool, knob: float, hi: bool,
		ac: Color, icon_name: String, show_key: bool, parts: Array) -> void:
	UiKit.contrast = 2.0 if hi else 1.0
	match variant:
		T_HERO:
			_paint_hero(c, sz, e, hi, parts, show_key, ac)
		T_CHIP:
			_paint_chip(c, sz, e, hi, ac, parts)
		_:
			_paint_glass(c, sz, e, hi, ac, icon_name, variant == T_SWITCH, on_now, knob, parts, show_key)

## The Box child of a _MenuCard calls this on its host lobby.
func _paint_card_into(box: Control, card_node: Node) -> void:
	var card = box.get_parent()
	if card == null or card != card_node:
		return
	var sz := box.size
	if sz.x < 4.0 or sz.y < 4.0:
		return
	var e := float(card.get("hover"))
	var on_now := bool(card.get("on"))
	var knob := float(card.get("knob"))
	var hi := bool(card.get("hi"))
	var ac: Color = card.get("accent")
	var variant := int(card.get("variant"))
	var icon_name := String(card.get("icon_name"))
	var show_key := bool(card.get("show_key"))
	var motion := not GameState.reduced_motion() and not UiKit.low_fx
	var reveal_slide := float(card.get("reveal_slide"))
	var lift := LIFT * e
	var r := Rect2(0.0, -lift, sz.x, sz.y)
	if e > 0.01 or hi:
		paint_glow(box, r, ac, 12, (0.85 if hi else 0.55) * (0.35 + 0.65 * e))
	box.draw_set_transform(Vector2(0.0, lift + reveal_slide), 0.0, Vector2.ONE)
	var parts: Array = card.call("copy_parts")
	paint_card(box, sz, variant, e, on_now, knob, hi, ac, icon_name, show_key, parts)
	if variant == T_HERO and motion and absf(reveal_slide) <= 0.01:
		_paint_hero_fx(box, sz, e, float(card.get("sheen_t")))
	box.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## The glass card: accent edge + medallion, display title, subtitle, chevron
## (or the switch on toggle cards).
func _paint_glass(c: CanvasItem, sz: Vector2, e: float, hi: bool, ac: Color, icon_name: String,
		is_switch: bool, on_now: bool, knob: float, parts: Array, show_key: bool) -> void:
	var k := card_palette(hi)
	var r := Rect2(0.0, 0.0, sz.x, sz.y)
	var compact := sz.x < 250.0 or sz.y < 56.0
	var top: Color = (k.glass_top as Color).lerp(Color(ac.r * 0.24 + 0.02, ac.g * 0.24 + 0.03, ac.b * 0.24 + 0.04, (k.glass_top as Color).a), 0.12 + 0.30 * e)
	var bot: Color = (k.glass_bot as Color).lerp(Color(ac.r * 0.08, ac.g * 0.08, ac.b * 0.08, (k.glass_bot as Color).a), 0.12 + 0.25 * e)
	var border: Color = (k.border as Color).lerp(ac, 0.10 + 0.65 * e)
	UiKit.draw_grad(c, r, top, bot, border, 12, (2 if hi else 1) + (1 if e > 0.5 else 0), 0.10 + 0.05 * e)
	# Accent left edge (3 px, 4 px in high contrast).
	var edge_w := 3.0 + (1.0 if hi else 0.0)
	c.draw_style_box(UiKit._sb_fresh(Color(ac.r, ac.g, ac.b, 0.94), Color.TRANSPARENT, int(edge_w), 0),
		Rect2(0.0, 8.0, edge_w, maxf(0.0, sz.y - 16.0)))
	var mrad := 14.0 if compact else 17.0
	var mcx := 24.0 if compact else 34.0
	paint_medallion(c, Vector2(mcx, sz.y * 0.5), mrad, ac, icon_name, 7.0 if compact else 8.0, 0.2 + 0.35 * e, hi)
	var f_disp := UiKit.font_display()
	var f_body := UiKit.font_body()
	var txt_x := (mcx + mrad + 10.0) if compact else 64.0
	var right_reserve := 12.0 + (52.0 if is_switch else (26.0 if (show_key and not compact) else 0.0))
	var avail_w := maxf(20.0, sz.x - txt_x - right_reserve)
	var title_text := ""
	var sub_text := ""
	if parts.size() > 0 and parts[0] is String:
		title_text = String(parts[0])
	if parts.size() > 1 and parts[1] is String:
		sub_text = String(parts[1])
	var tsize := 15 if compact else 17
	var ssize := 10 if compact else 11
	var two_lines := sub_text != "" and sz.y >= 56.0
	var title_y := sz.y * 0.5 - (2.0 if (not two_lines or compact) else 8.0)
	var sub_y := title_y + 18.0
	while tsize > 9 and f_disp.get_string_size(title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, tsize).x > avail_w:
		tsize -= 1
	c.draw_string(f_disp, Vector2(txt_x, title_y), title_text, HORIZONTAL_ALIGNMENT_LEFT, avail_w + 2.0, tsize, _ink_bright(hi))
	if sub_text != "" and two_lines:
		while ssize > 8 and f_body.get_string_size(sub_text, HORIZONTAL_ALIGNMENT_LEFT, -1, ssize).x > avail_w:
			ssize -= 1
		c.draw_string(f_body, Vector2(txt_x, sub_y), sub_text, HORIZONTAL_ALIGNMENT_LEFT, avail_w + 2.0, ssize, _ink_base(hi))
	if show_key and not compact and not is_switch:
		UiKit.draw_keycap(c, Vector2(sz.x - 14.0 - 20.0 + 3.0 * e, sz.y * 0.5 - 10.0), "\u203a", 10, _ink_base(hi), 0.06, 20.0)
	if is_switch:
		var tr := Rect2(sz.x - 12.0 - 44.0, sz.y * 0.5 - 11.0, 44.0, 22.0)
		paint_switch(c, tr, on_now, ac, hi, knob)

## Hero card: deep spruce gradient, gold shine, pulsing play medallion, big
## display title, body subtitle, optional ENTER keycap, gold bottom sheen.
func _paint_hero(c: CanvasItem, sz: Vector2, e: float, hi: bool, parts: Array, show_key: bool, ac: Color) -> void:
	var compact := sz.y < 82.0
	var r := Rect2(0.0, 0.0, sz.x, sz.y)
	var top := Color(ac.r * 0.30 + 0.02, ac.g * 0.30 + 0.02, ac.b * 0.20 + 0.03, 0.97)
	var bot := Color(0.025, 0.050, 0.048, 0.97)
	if hi:
		top = Color(0.03, 0.09, 0.06, 0.985)
		bot = Color(0.015, 0.025, 0.04, 0.985)
	top = top.lerp(Color(ac.r * 0.42, ac.g * 0.40, ac.b * 0.28, 0.98), 0.35 * e)
	var border := Color(ac.r, ac.g, ac.b, 0.55 + 0.35 * e) if not hi else Color(1, 1, 1, 0.62)
	UiKit.draw_grad(c, r, top, bot, border, 14, (2 if hi else 1) + (1 if e > 0.5 else 0), 0.16)
	# Warm accent wash behind the medallion and title: the card's own vertical
	# gradient drawn over the left portion, fading to transparent on the right.
	var wash_w := minf(sz.x * 0.60, 340.0)
	if wash_w > 24.0:
		var wash := UiKit._sb_grad(Color(1, 1, 1, 0.11 + 0.06 * e), Color(1, 1, 1, 0.0), Color.TRANSPARENT, 12, 0)
		wash.draw_center = false
		c.draw_style_box(wash, Rect2(3.0, 3.0, wash_w, sz.y - 6.0))
		var wash2 := UiKit._sb_grad(Color(ac.r, ac.g, ac.b, 0.10 + 0.05 * e), Color(ac.r, ac.g, ac.b, 0.0), Color.TRANSPARENT, 12, 0)
		wash2.draw_center = false
		c.draw_style_box(wash2, Rect2(3.0, sz.y * 0.45, wash_w * 0.70, sz.y * 0.55 - 3.0))
	# Thin top highlight under the border (kept clear of the rounded corners).
	var hi_w := maxf(0.0, sz.x - 36.0)
	if hi_w > 4.0:
		c.draw_rect(Rect2(18.0, 2.0, hi_w, 1.0), Color(1, 1, 1, 0.16 + 0.06 * e))
	var mrad := 20.0 if compact else 26.0
	var mcx := 44.0 if compact else 58.0
	var mcy := sz.y * 0.5
	var pulse := 0.0 if (GameState.reduced_motion() or UiKit.low_fx) else 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.003)
	paint_medallion(c, Vector2(mcx, mcy), mrad, Color(ac.r, ac.g, ac.b, 1).lightened(0.15), "play", mrad * 0.5, 0.35 + 0.25 * pulse, hi)
	var f_disp := UiKit.font_display()
	var f_body := UiKit.font_body()
	var title_text := String(parts[0]) if parts.size() > 0 else ""
	var sub_text := String(parts[1]) if parts.size() > 1 else ""
	var txt_x := mcx + mrad + 18.0
	var avail_w := maxf(40.0, sz.x - txt_x - 18.0)
	var tsize := 42 if not compact else 30
	if sz.y >= 150.0:
		tsize = 50
	var two := sub_text != "" and not compact
	while tsize > 16 and f_disp.get_string_size(title_text, HORIZONTAL_ALIGNMENT_LEFT, -1, tsize).x > avail_w:
		tsize -= 2
	var ty := mcy
	if two:
		ty = mcy - 2.0 if sz.y < 150.0 else mcy + 4.0
	else:
		ty = mcy + tsize * 0.32
	c.draw_string(f_disp, Vector2(txt_x, ty), title_text, HORIZONTAL_ALIGNMENT_LEFT, avail_w + 2.0, tsize, Color(1, 1, 1, 1))
	if two:
		var ssize := 11
		while ssize > 8 and f_body.get_string_size(sub_text, HORIZONTAL_ALIGNMENT_LEFT, -1, ssize).x > avail_w:
			ssize -= 1
		c.draw_string(f_body, Vector2(txt_x + 2.0, ty + tsize * 0.52 + 8.0), sub_text, HORIZONTAL_ALIGNMENT_LEFT, avail_w + 2.0, ssize,
			Color(ac.r, ac.g, ac.b, 0.95))
	if show_key and not compact:
		var kn := "ENTER"
		var ks := 10
		var kwid := f_body.get_string_size(kn, HORIZONTAL_ALIGNMENT_LEFT, -1, ks).x - 4.0
		var cap_w := maxf(float(ks) + 4.0, ceilf(kwid) + 12.0)
		UiKit.draw_keycap(c, Vector2(sz.x - 14.0 - cap_w + 4.0 * e, sz.y - 28.0), kn, ks, _ink_base(hi), 0.08, 20.0)
	c.draw_rect(Rect2(14.0, sz.y - 3.0, sz.x - 28.0, 1.0), Color(ac.r, ac.g, ac.b, 0.45 + 0.25 * e))

## Chip card: compact switch card (MOTION / SIGNAL / TEXT) with a value on
## the right and a mini sliding switch.
func _paint_chip(c: CanvasItem, sz: Vector2, e: float, hi: bool, ac: Color, parts: Array) -> void:
	var k := card_palette(hi)
	var r := Rect2(0.0, 0.0, sz.x, sz.y)
	var top: Color = (k.glass_top as Color).lerp(Color(ac.r * 0.22 + 0.02, ac.g * 0.22 + 0.03, ac.b * 0.22 + 0.04, (k.glass_top as Color).a), 0.15 + 0.3 * e)
	var border: Color = (k.border as Color).lerp(ac, 0.10 + 0.6 * e)
	UiKit.draw_grad(c, r, top, k.glass_bot, border, 10, 2 if hi else 1, 0.08)
	var f_disp := UiKit.font_display()
	var f_body := UiKit.font_body()
	var label_text := String(parts[0]) if parts.size() > 0 else ""
	var value_text := String(parts[1]) if parts.size() > 1 else ""
	var cy := sz.y * 0.5
	c.draw_circle(Vector2(15.0, cy), 4.5, ac)
	c.draw_arc(Vector2(15.0, cy), 7.5, 0.0, TAU, 20, Color(ac.r, ac.g, ac.b, 0.35 + 0.3 * e), 1.0, true)
	var show_val := value_text != "" and sz.x >= 150.0
	var lw := maxf(24.0, sz.x - 28.0 - (34.0 + 30.0 if show_val else 14.0))
	var lsize := 12
	while lsize > 9 and f_disp.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, lsize).x > lw:
		lsize -= 1
	c.draw_string(f_disp, Vector2(28.0, cy + 4.0), label_text, HORIZONTAL_ALIGNMENT_LEFT, lw + 2.0, lsize, _ink_bright(hi))
	if show_val:
		c.draw_string(f_body, Vector2(sz.x - 12.0 - 34.0, cy + 4.0), value_text, HORIZONTAL_ALIGNMENT_RIGHT, 34.0, 11, _ink_base(hi))
	var tr := Rect2(sz.x - 12.0 - 24.0, cy - 8.0, 24.0, 16.0)
	var chip_on := value_text != "OFF" and value_text != ""
	paint_switch(c, tr, chip_on, ac, hi, 1.0 if chip_on else 0.0)

## Hero sheen: a slow diagonal light band crossing once per SHEEN_PERIOD.
func _paint_hero_fx(c: CanvasItem, sz: Vector2, e: float, sheen_t: float) -> void:
	if sz.y < 60.0:
		return
	var tloc := fposmod(sheen_t, SHEEN_PERIOD)
	var span := 1.1
	if tloc > span:
		return
	var u := tloc / span
	var w := sz.x * 0.30
	var cx := -w + (sz.x + w * 2.0) * u
	var skew := sz.y * 0.55
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(cx, 0.0), Vector2(cx + w, 0.0), Vector2(cx + w - skew, sz.y), Vector2(cx - skew, sz.y),
	]), Color(1, 1, 1, 0.075 + 0.03 * e))
	c.draw_colored_polygon(PackedVector2Array([
		Vector2(cx + w, 0.0), Vector2(cx + w + 14.0, 0.0), Vector2(cx + w + 14.0 - skew, sz.y), Vector2(cx + w - skew, sz.y),
	]), Color(1, 1, 1, 0.030))

## ---------------------------------------------------------------------------
## RAIL ROWS, SURVIVOR CARD, GHOST ROW (painted inside their own _MenuNav)
## ---------------------------------------------------------------------------
func _nav_hover(n: Control) -> float:
	if n != null and n.has_method("get_hover"):
		return float(n.call("get_hover"))
	return 0.0

func _on_nav_hover(_n: Node) -> void:
	if has_method("_wake_anim"):
		call("_wake_anim", 0.25)
	queue_redraw()

## One rail row at its own origin.
func _draw_rail_row(nav: Control) -> void:
	var hi := GameState.high_contrast()
	var f_disp := UiKit.font_display()
	var idx := int(nav.get_meta("index", 0))
	var r := Rect2(Vector2.ZERO, nav.size)
	var ac := Color(PAGE_COLORS[clampi(idx, 0, PAGE_COLORS.size() - 1)])
	var active := idx == page
	var hov := _nav_hover(nav)
	if nav.has_focus():
		hov = maxf(hov, 1.0)
	if active or hov > 0.01:
		paint_glow(nav, r, ac, 12, 0.55 * (1.0 if active else hov))
	var k: Dictionary = card_palette(hi)
	var top := Color(ac.r * 0.26 + 0.03, ac.g * 0.26 + 0.04, ac.b * 0.26 + 0.05, 0.94) if active else Color((k.glass_top as Color).r, (k.glass_top as Color).g, (k.glass_top as Color).b, 0.55).lerp(Color(ac.r * 0.2, ac.g * 0.2, ac.b * 0.2, 0.80), 0.35 * hov)
	var bot := Color(ac.r * 0.10 + 0.02, ac.g * 0.10 + 0.03, ac.b * 0.10 + 0.04, 0.95) if active else Color((k.glass_bot as Color).r, (k.glass_bot as Color).g, (k.glass_bot as Color).b, 0.60).lerp(Color(ac.r * 0.1, ac.g * 0.1, ac.b * 0.1, 0.80), 0.25 * hov)
	var border := Color(ac.r, ac.g, ac.b, 0.92) if active else Color(1, 1, 1, 0.10 + 0.16 * hov)
	if hi:
		border = Color(ac.r, ac.g, ac.b, 1.0) if active else Color(1, 1, 1, 0.40 + 0.25 * hov)
	UiKit.draw_grad(nav, r, top, bot, border, 12, (2 if hi else 1) + (1 if active else 0), 0.10 if active else 0.05 + 0.05 * hov)
	if active:
		nav.draw_style_box(UiKit._sb_fresh(Color(ac.r, ac.g, ac.b, 0.98), Color.TRANSPARENT, 2, 0), Rect2(0.0, 9.0, 3.5 if hi else 3.0, r.size.y - 18.0))
	paint_medallion(nav, Vector2(30.0, r.size.y * 0.5), 14.0, ac.lightened(0.08 if active else 0.0), PAGE_ICONS[clampi(idx, 0, PAGE_ICONS.size() - 1)], 7.0, (0.85 if active else 0.0) + 0.3 * hov, hi)
	nav.draw_string(f_disp, Vector2(54.0, r.size.y * 0.5 + 6.0), PAGE_TITLES[clampi(idx, 0, PAGE_TITLES.size() - 1)], HORIZONTAL_ALIGNMENT_LEFT, 100.0, 18,
		_ink_bright(hi) if active else Color(0.74, 0.83, 0.92, 1).lerp(Color(1, 1, 1, 1), 0.5 * hov))
	UiKit.draw_keycap(nav, Vector2(r.size.x - 14.0 - 22.0, r.size.y * 0.5 - 10.0), str(idx + 1), 10,
		_ink_bright(hi) if active else _ink_base(hi), 0.14 if active else 0.07, 20.0)

## The Survivor card (left rail, under the nav rows) painted at its origin.
func _draw_survivor_card(card: Control) -> void:
	var hi := GameState.high_contrast()
	var f_disp := UiKit.font_display()
	var f_body := UiKit.font_body()
	var rank := int(GameState.rebirth_count())
	var ac := XMAS_GOLD if rank > 0 else XMAS_ICE
	var hov := _nav_hover(card)
	if card.has_focus():
		hov = maxf(hov, 1.0)
	var r := Rect2(Vector2.ZERO, card.size)
	if r.size.x < 20.0 or r.size.y < 20.0:
		return
	if hov > 0.01:
		paint_glow(card, r, ac, 14, 0.65 * hov)
	var k: Dictionary = card_palette(hi)
	var top: Color = (k.glass_top as Color).lerp(Color(ac.r * 0.22 + 0.02, ac.g * 0.22 + 0.03, ac.b * 0.22 + 0.04, (k.glass_top as Color).a), 0.26 + 0.30 * hov)
	var border: Color = (k.border as Color).lerp(ac, 0.30 + 0.55 * hov)
	UiKit.draw_grad(card, r, top, k.glass_bot, border, 14, (2 if hi else 1) + (1 if hov > 0.5 else 0), 0.10 + 0.06 * hov)
	paint_medallion(card, Vector2(28.0, 30.0), 16.0, ac, "revive" if rank > 0 else "shield", 7.5, 0.2 + 0.35 * hov, hi)
	var title := ("REBIRTH x%d" % rank) if rank > 0 else "ROOKIE"
	card.draw_string(f_disp, Vector2(50.0, 28.0), title, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 66.0, 16, _ink_bright(hi))
	card.draw_string(f_body, Vector2(51.0, 42.0), "SURVIVOR  ·  TIER %d" % (rank + 1), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 60.0, 9, _ink_base(hi))
	var earned := GameState.achievements().size()
	var total := maxi(1, AchievementDatabase.count())
	var frac := clampf(float(earned) / float(total), 0.0, 1.0)
	card.draw_string(f_body, Vector2(13.0, r.size.y - 30.0), "PROFILE  %d / %d" % [earned, total], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 30.0, 10, _ink_base(hi))
	UiKit.draw_progress(card, Rect2(13.0, r.size.y - 22.0, r.size.x - 30.0, 6.0), frac, ac, Color(0.05, 0.09, 0.13, 0.95), 3)
	var cx := r.size.x - 16.0 + 4.0 * hov
	var cy := 50.0
	card.draw_colored_polygon(PackedVector2Array([
		Vector2(cx - 3.0, cy - 6.5), Vector2(cx + 3.0, cy), Vector2(cx - 3.0, cy + 6.5),
		Vector2(cx - 5.4, cy + 6.5), Vector2(cx + 0.6, cy), Vector2(cx - 5.4, cy - 6.5),
	]), Color(ac.r, ac.g, ac.b, 0.55 + 0.45 * hov))

## Ghost row "MUSIC & CREDITS" painted at its origin.
func _draw_ghost_row(nav: Control) -> void:
	var hi := GameState.high_contrast()
	var f_disp := UiKit.font_display()
	var gr := Rect2(Vector2.ZERO, nav.size)
	if gr.size.x < 20.0:
		return
	var gh := _nav_hover(nav)
	if nav.has_focus():
		gh = maxf(gh, 1.0)
	var kb: Dictionary = card_palette(hi)
	if gh > 0.01:
		UiKit.draw_grad(nav, gr, Color((kb.glass_top as Color).r, (kb.glass_top as Color).g, (kb.glass_top as Color).b, 0.55 * gh),
			Color((kb.glass_bot as Color).r, (kb.glass_bot as Color).g, (kb.glass_bot as Color).b, 0.60 * gh),
			Color(XMAS_ICE.r, XMAS_ICE.g, XMAS_ICE.b, (0.30 + 0.5 * gh) if hi else 0.45 * gh), 9, 2 if hi else 1, 0.06)
	elif hi:
		nav.draw_style_box(UiKit._sb_fresh(Color.TRANSPARENT, Color(1, 1, 1, 0.34), 9, 1), gr)
	var cap := String(nav.get_meta("caption", "MUSIC & CREDITS"))
	paint_medallion(nav, Vector2(15.0, gr.size.y * 0.5), 10.0, XMAS_ICE, "collect", 5.0, gh * 0.9, hi)
	nav.draw_string(f_disp, Vector2(32.0, gr.size.y * 0.5 + 4.5), cap, HORIZONTAL_ALIGNMENT_LEFT, -1, 13,
		_ink_bright(hi).lerp(Color(XMAS_ICE.r, XMAS_ICE.g, XMAS_ICE.b, 1), gh))
	var cx := gr.size.x - 12.0
	var cy := gr.size.y * 0.5
	nav.draw_colored_polygon(PackedVector2Array([
		Vector2(cx - 3.0, cy - 5.0), Vector2(cx + 2.4, cy), Vector2(cx - 3.0, cy + 5.0),
		Vector2(cx - 5.2, cy + 5.0), Vector2(cx + 0.2, cy), Vector2(cx - 5.2, cy - 5.0),
	]), Color(0.85, 0.92, 0.98, 0.45 + 0.5 * gh))

## Compact mode: one full-width underlay Control paints the four tab pills
## (the tab Buttons sit transparent on top with their Title labels).
func _draw_compact_underlay(under: Control) -> void:
	var hi := GameState.high_contrast()
	var f_disp := UiKit.font_display()
	var vp := _vp if _vp != Vector2.ZERO else UiKit.design_size()
	under.draw_rect(Rect2(under.position.x, 56.0, vp.x - under.position.x * 2.0, 1.0), Color(XMAS_GOLD.r, XMAS_GOLD.g, XMAS_GOLD.b, 0.20))
	var origin := under.position
	for i in nav_buttons.size():
		var b: Button = nav_buttons[i]
		var ac := Color(PAGE_COLORS[i])
		var active := i == page
		var r := Rect2(b.position - origin, b.size)
		var hov := _nav_hover(b)
		var top := Color(ac.r * 0.28 + 0.03, ac.g * 0.28 + 0.04, ac.b * 0.28 + 0.05, 0.92) if active else Color(0.07, 0.11, 0.14, 0.88).lerp(Color(ac.r * 0.2, ac.g * 0.2, ac.b * 0.2, 0.9), 0.3 * hov)
		var bot := Color(ac.r * 0.12 + 0.02, ac.g * 0.12 + 0.03, ac.b * 0.12 + 0.04, 0.94) if active else Color(0.03, 0.05, 0.07, 0.90)
		var border := Color(ac.r, ac.g, ac.b, 0.90) if active else Color(1, 1, 1, 0.16 + 0.2 * hov)
		if hi:
			border = Color(ac.r, ac.g, ac.b, 1.0) if active else Color(1, 1, 1, 0.55)
		UiKit.draw_grad(under, r, top, bot, border, 10, (2 if hi else 1) + (1 if active else 0), 0.08)
		if active:
			under.draw_rect(Rect2(r.position.x + 12.0, r.end.y - 3.0, r.size.x - 24.0, 3.0), Color(ac.r, ac.g, ac.b, 0.95))
		paint_medallion(under, Vector2(r.position.x + 20.0, r.position.y + r.size.y * 0.5), 10.0, ac, PAGE_ICONS[i], 5.0, 0.4 if active else 0.0, hi)
		var label_text: String = PAGE_TITLES[i]
		var lsize := 15
		var lw := r.size.x - 62.0
		while lsize > 9 and f_disp.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, lsize).x > lw:
			lsize -= 1
		under.draw_string(f_disp, Vector2(r.position.x + 36.0, r.position.y + r.size.y * 0.5 + 5.0), label_text, HORIZONTAL_ALIGNMENT_LEFT, lw + 2.0, lsize,
			_ink_bright(hi) if active else Color(0.80, 0.87, 0.94, 1).lerp(Color(1, 1, 1, 1), 0.4 * hov))
		# keep the Title Label hidden: the pill text is painted here
		var lbl := b.get_node_or_null("Title") as Label
		if lbl != null and lbl.visible:
			lbl.visible = false

# ---------------------------------------------------------------------------
# PAGE ENTRANCE ANIMATION + NAV COLORS
# ---------------------------------------------------------------------------
var _page_dir_positive := true

func _page_anim_ease() -> float:
	if _page_fade_time < 0.0:
		return 1.0
	var x := clampf(_page_fade_time / MOTION_TIME, 0.0, 1.0)
	return 1.0 - (1.0 - x) * (1.0 - x) * (1.0 - x)

func _start_page_anim(dir: int) -> void:
	_page_anim_dir = dir
	_page_dir_positive = dir >= 0
	if GameState.reduced_motion() or UiKit.low_fx:
		_page_fade_time = -1.0
		_page_anim = 1.0
		return
	_page_fade_time = 0.0

func _update_nav_colors() -> void:
	for b in nav_buttons:
		if b != null:
			b.queue_redraw()
	if _compact_underlay != null:
		_compact_underlay.queue_redraw()
	if _dossier_node != null:
		_dossier_node.queue_redraw()

var _compact_underlay: Control = null

# ---------------------------------------------------------------------------
# BUILDERS FOR THE SHELL CONTROLS
# ---------------------------------------------------------------------------
func _make_nav_button(index: int) -> Button:
	if _compact_underlay == null:
		_make_compact_underlay()
	var b := _MenuNav.new()
	b.text = ""
	b.bind(self)
	b.set_meta("index", index)
	b.set_meta("nav_role", "row")
	b.set_meta("accent", Color(PAGE_COLORS[index]))
	b.focus_mode = Control.FOCUS_ALL
	var lbl := UiKit.label(PAGE_TITLES[index], 17, Color(0.74, 0.83, 0.92))
	lbl.name = "Title"
	lbl.position = Vector2(54, 15)
	lbl.size = Vector2(96, 24)
	lbl.clip_text = true
	lbl.visible = false
	b.add_copy(lbl)
	b.pressed.connect(func(): _set_page(index, true, false))
	return b

func _make_survivor_button() -> Button:
	var b := _MenuNav.new()
	b.text = ""
	b.bind(self)
	b.set_meta("nav_kind", "survivor")
	b.pressed.connect(func():
		if has_method("_open_awards"):
			call("_open_awards"))
	b.tooltip_text = "Open your survivor profile"
	return b

func _make_ghost_button(text_now: String, callback: Callable) -> Button:
	var b := _MenuNav.new()
	b.text = ""
	b.bind(self)
	b.set_meta("nav_kind", "ghost")
	b.set_meta("caption", text_now)
	b.pressed.connect(callback)
	return b

## Forward declaration: the real implementation is in main_menu.gd.
## Compact-mode underlay Control that paints the four tab pills behind the
## transparent tab Buttons.
func _make_compact_underlay() -> void:
	_compact_underlay = Control.new()
	_compact_underlay.name = "TabUnderlay"
	_compact_underlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_compact_underlay.set_meta("underlay_role", true)
	_compact_underlay.set_script(load("res://scripts/ui/lobby_nav_underlay.gd"))
	(_compact_underlay.get_script() as GDScript).set("owner_script", self)

class _NavUnderlay extends Control:
	var owner_script: Node = null

	func _draw() -> void:
		if owner_script != null:
			owner_script.call("_draw_compact_underlay", self)

# ---------------------------------------------------------------------------
# PAGE HEADER + FOOTER
# ---------------------------------------------------------------------------
func _draw_page_header(vp: Vector2) -> void:
	var hi := GameState.high_contrast()
	var col := Color(PAGE_COLORS[page])
	var f_disp := UiKit.font_display()
	var f_body := UiKit.font_body()
	var x := _content_x
	var y0 := 70.0 if _compact else 74.0
	if _compact:
		# Touch / small windows: the four tab pills sit at y 62..102, so the
		# compact header starts BELOW them (the cards start at _compact_top()).
		# The pills are painted by the TabUnderlay child behind the tab Buttons;
		# only fall back to painting them here when no underlay exists.
		if _compact_underlay == null and not _tab_underlay_in_draw():
			_draw_compact_tabs()
		y0 = 108.0
		var title: String = String(PAGE_TITLES[page])
		var ty := y0 + 13.0
		draw_string(f_disp, Vector2(x, ty), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, _ink_bright(hi))
		var tw := f_disp.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
		var bx := x + tw + 12.0
		draw_string(f_body, Vector2(bx, ty - 3.0), PAGE_KICKERS[page], HORIZONTAL_ALIGNMENT_LEFT, -1, 9, col.lightened(0.25))
		if vp.x > 640.0:
			draw_string(f_body, Vector2(x, ty + 14.0), PAGE_BLURBS[page], HORIZONTAL_ALIGNMENT_LEFT, vp.x - x * 2.0, 10, _ink_base(hi))
		draw_rect(Rect2(x, y0 + 30.0, _content_w, 1.0), Color(col.r, col.g, col.b, 0.35))
		return
	# Desktop: kicker pill beside a 34 px display title, blurb to the right,
	# then a hairline rule with an accent stub. The pill sits on the title's
	# baseline row so the header fits inside the 56 px band between the top
	# bar and the first card row.
	var kicker: String = PAGE_KICKERS[page]
	var kw := f_body.get_string_size(kicker, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	var ty := y0 + 34.0
	var pill_r := Rect2(x, ty - 15.0, kw + 26.0, 18.0)
	var pt := UiKit._contrastize(Color(col.r, col.g, col.b, 0.5), 1)
	draw_style_box(UiKit._sb_fresh(Color(col.r, col.g, col.b, 0.14), pt[0], 9, 1), pill_r)
	draw_circle(Vector2(x + 10.0, pill_r.position.y + 9.0), 3.0, col)
	draw_string(f_body, Vector2(x + 18.0, pill_r.position.y + 12.5), kicker, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, col.lightened(0.3))
	var title: String = String(PAGE_TITLES[page])
	var tx0 := x + kw + 38.0
	draw_string(f_disp, Vector2(tx0, ty), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, _ink_bright(hi))
	var tw := f_disp.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	var bx := tx0 + tw + 16.0
	draw_string(f_body, Vector2(bx, ty - 4.0), PAGE_BLURBS[page], HORIZONTAL_ALIGNMENT_LEFT, maxf(0.0, x + _content_w - bx), 12, _ink_base(hi))
	var rule_y := y0 + 44.0
	draw_rect(Rect2(x, rule_y, _content_w, 1.0), Color(1, 1, 1, 0.12 if not hi else 0.35))
	draw_rect(Rect2(x, rule_y, minf(_content_w, 64.0), 2.0), Color(col.r, col.g, col.b, 0.90))

func _tab_underlay_in_draw() -> bool:
	return _compact_underlay != null and _compact_underlay.visible

## Compact tabs painted on the lobby root (drawn in the lobby's own canvas).
func _draw_compact_tabs() -> void:
	var hi := GameState.high_contrast()
	var f_disp := UiKit.font_display()
	var vp := _vp if _vp != Vector2.ZERO else UiKit.design_size()
	draw_rect(Rect2(0.0, 56.0, vp.x, 1.0), Color(XMAS_GOLD.r, XMAS_GOLD.g, XMAS_GOLD.b, 0.20))
	for i in nav_buttons.size():
		var b: Button = nav_buttons[i]
		var ac := Color(PAGE_COLORS[i])
		var active := i == page
		var r := Rect2(b.position, b.size)
		var hov := _nav_hover(b)
		var top := Color(ac.r * 0.28 + 0.03, ac.g * 0.28 + 0.04, ac.b * 0.28 + 0.05, 0.92) if active else Color(0.07, 0.11, 0.14, 0.88).lerp(Color(ac.r * 0.2, ac.g * 0.2, ac.b * 0.2, 0.9), 0.3 * hov)
		var bot := Color(ac.r * 0.12 + 0.02, ac.g * 0.12 + 0.03, ac.b * 0.12 + 0.04, 0.94) if active else Color(0.03, 0.05, 0.07, 0.90)
		var border := Color(ac.r, ac.g, ac.b, 0.90) if active else Color(1, 1, 1, 0.16 + 0.2 * hov)
		if hi:
			border = Color(ac.r, ac.g, ac.b, 1.0) if active else Color(1, 1, 1, 0.55)
		UiKit.draw_grad(self, r, top, bot, border, 10, (2 if hi else 1) + (1 if active else 0), 0.08)
		if active:
			draw_rect(Rect2(r.position.x + 12.0, r.end.y - 3.0, r.size.x - 24.0, 3.0), Color(ac.r, ac.g, ac.b, 0.95))
		paint_medallion(self, Vector2(r.position.x + 20.0, r.position.y + r.size.y * 0.5), 10.0, ac, PAGE_ICONS[i], 5.0, 0.4 if active else 0.0, hi)
		var label_text: String = PAGE_TITLES[i]
		var lsize := 15
		var lw := r.size.x - 62.0
		while lsize > 9 and f_disp.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, lsize).x > lw:
			lsize -= 1
		draw_string(f_disp, Vector2(r.position.x + 36.0, r.position.y + r.size.y * 0.5 + 5.0), label_text, HORIZONTAL_ALIGNMENT_LEFT, lw + 2.0, lsize,
			_ink_bright(hi) if active else Color(0.80, 0.87, 0.94, 1).lerp(Color(1, 1, 1, 1), 0.4 * hov))

func _draw_footer(vp: Vector2) -> void:
	var hi := GameState.high_contrast()
	var f_body := UiKit.font_body()
	var y := vp.y - 30.0
	draw_rect(Rect2(0.0, vp.y - 38.0, vp.x, 1.0), Color(1, 1, 1, 0.08 if not hi else 0.3))
	var x := 24.0
	if not _compact:
		var caps := [["1", "4", "SECTIONS"], ["TAB", "", "SWITCH"], ["ENTER", "", "SELECT"], ["C", "", "CODEX"]]
		for cap in caps:
			x += UiKit.draw_keycap(self, Vector2(x, y - 9.0), String(cap[0]), 9, _ink_base(hi), 0.08, 18.0)
			if String(cap[1]) != "":
				draw_string(f_body, Vector2(x + 3.0, y + 3.5), "–", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, _ink_dim(hi))
				x += 9.0
				x += UiKit.draw_keycap(self, Vector2(x, y - 9.0), String(cap[1]), 9, _ink_base(hi), 0.08, 18.0)
			x += 6.0
			draw_string(f_body, Vector2(x, y + 3.5), String(cap[2]), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, _ink_dim(hi))
			x += f_body.get_string_size(String(cap[2]), HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 16.0
	var tail := ""
	if Seasonal.is_active():
		tail = Seasonal.countdown_text()
	else:
		tail = "WINTERFEST  ·  DEC 1"
	draw_string(f_body, Vector2(vp.x - 24.0 - UiKit.text_width(tail, 9, f_body), y + 3.5), tail, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, _ink_dim(hi))

# ---------------------------------------------------------------------------
# ROOT DRAW: top bar, page header/body/footer; dossier is its own child.
# ---------------------------------------------------------------------------
func _draw() -> void:
	var vp := _vp if _vp != Vector2.ZERO else UiKit.design_size()
	_in_root_draw = true
	_draw_topbar(vp)
	if _compact:
		if _dossier_node != null:
			_dossier_node.size = Vector2.ZERO
		_draw_page_header(vp)
		_draw_page_body(vp)
		_draw_footer(vp)
		_in_root_draw = false
		return
	if _dossier_node != null:
		_dossier_node.position = _side_rect.position
		_dossier_node.size = _side_rect.size
	_draw_side_panel(self, vp)
	_draw_page_header(vp)
	_draw_page_body(vp)
	_draw_footer(vp)
	_in_root_draw = false

func _draw_topbar(vp: Vector2) -> void:
	var hi := GameState.high_contrast()
	var f_disp := UiKit.font_display()
	var f_body := UiKit.font_body()
	var seasonal: bool = Seasonal.is_active()
	var bar_top := Color(0.050, 0.095, 0.085, 0.86) if seasonal else Color(0.085, 0.040, 0.035, 0.86)
	var bar_bot := Color(0.016, 0.040, 0.035, 0.94) if seasonal else Color(0.030, 0.014, 0.012, 0.94)
	if hi:
		bar_top = Color(0.03, 0.04, 0.06, 0.99)
		bar_bot = Color(0.02, 0.025, 0.04, 0.99)
	UiKit.draw_grad(self, Rect2(0, 0, vp.x, TOPBAR_H), bar_top, bar_bot, Color.TRANSPARENT, 0, 0, 0.0)
	var rule_col := XMAS_GOLD if seasonal else XMAS_RED.lerp(XMAS_GOLD, 0.5)
	draw_rect(Rect2(0, TOPBAR_H - 1.0, vp.x, 1.0), Color(rule_col.r, rule_col.g, rule_col.b, 0.30))
	paint_medallion(self, Vector2(32, 29), 17.0, XMAS_GOLD, "star", 8.5, 0.2, hi)
	draw_string(f_disp, Vector2(58, 27), "RNG ZOMBIE SURVIVORS", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, _ink_bright(hi))
	var kicker := "SURVIVAL ROGUELITE  ·  WINTERFEST EDITION" if seasonal else "SURVIVAL ROGUELITE  ·  EMBER NIGHT OUTPOST"
	draw_string(f_body, Vector2(59, 43), kicker, HORIZONTAL_ALIGNMENT_LEFT, -1, 10,
		Color(XMAS_GOLD.r, XMAS_GOLD.g, XMAS_GOLD.b, 0.92) if seasonal else _ink_base(hi))
	var saved := ""
	if not SaveManager.last_load_error.is_empty():
		saved = "  ·  RECOVERED"
	var pill_text := (Seasonal.event_title().to_upper() if Seasonal.is_active() else "WINTERFEST  ·  DEC 1")
	var pill_col := XMAS_GOLD if seasonal else Color("#8fa3b5")
	var pill_w := f_disp.get_string_size(pill_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 32.0
	var pr := Rect2(vp.x - 22.0 - pill_w, 15.0, pill_w, 24.0)
	var ptie := UiKit._contrastize(Color(pill_col.r, pill_col.g, pill_col.b, 0.62), 1)
	draw_style_box(UiKit._sb_fresh(Color(pill_col.r, pill_col.g, pill_col.b, 0.16), ptie[0], 12, int(ptie[1])), pr)
	paint_medallion(self, Vector2(pr.position.x + 13.0, pr.position.y + 12.0), 7.0, pill_col, "snow" if seasonal else "fire", 3.6, 0.0, hi)
	draw_string(f_disp, Vector2(pr.position.x + 24.0, pr.position.y + 16.0), pill_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, pill_col.lightened(0.30))
	var ver_text := "v%s  ·  LOCAL SAVE%s" % [Balance.GAME_VERSION, saved]
	var ver_w := UiKit.text_width(ver_text, 11, f_body)
	var vx := pr.position.x - 18.0 - ver_w
	draw_circle(Vector2(vx - 10.0, 27.0), 4.0, Color(0.42, 0.90, 0.62) if saved.is_empty() else XMAS_RED)
	draw_circle(Vector2(vx - 10.0, 27.0), 2.0, Color(1, 1, 1, 0.75))
	draw_string(f_body, Vector2(vx, 31.0), ver_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, _ink_base(hi))

# ---------------------------------------------------------------------------
# BACKDROP HOOK
# ---------------------------------------------------------------------------
func _mount_backdrop() -> void:
	_backdrop = BackdropScript.new()
	_backdrop.name = "Backdrop"
	add_child(_backdrop)
	move_child(_backdrop, 0)
	# A Control's own _draw runs beneath its children, so the backdrop sits one
	# z-level lower (z_as_relative = false) to stay behind the poster.
	_backdrop.z_as_relative = false
	_backdrop.z_index = -1
	if _backdrop.has_method("refresh"):
		_backdrop.call("refresh")

func _sync_backdrop(vp: Vector2, compact_now: bool) -> void:
	if _backdrop == null:
		return
	if _backdrop is Control:
		# The backdrop sizes itself to the viewport (_sync_size in
		# lobby_backdrop.gd); it only needs to stay anchored at the origin.
		var bd := _backdrop as Control
		bd.position = Vector2.ZERO
	if _backdrop.has_method("set_viewport_size"):
		_backdrop.call("set_viewport_size", vp)
	if _backdrop.has_method("set_compact"):
		_backdrop.call("set_compact", compact_now)
	if _backdrop.has_method("refresh"):
		_backdrop.call("refresh")
	_backdrop.queue_redraw()

# ---------------------------------------------------------------------------
# DOSSIER CHILD + PAGE BODY DISPATCH
# ---------------------------------------------------------------------------
func _make_dossier_node() -> void:
	var d := _DossierFace.new()
	d.name = "Dossier"
	d.mouse_filter = Control.MOUSE_FILTER_IGNORE
	d.clip_contents = false
	d.owner_script = self
	d.canvas = d
	_dossier_node = d
	panel_style = d
	add_child(_dossier_node)
	if event_button != null:
		move_child(event_button, get_child_count() - 1)
	if awards_button != null:
		move_child(awards_button, get_child_count() - 1)
	if credits_button != null:
		move_child(credits_button, get_child_count() - 1)

class _DossierFace extends Control:
	var owner_script: Node = null
	var canvas: Control = null

	func _request_panel() -> void:
		# Nothing to do: the lobby paints the dossier into this node from its
		# own _draw (so the panel always lands on a valid canvas).
		pass

func _draw_page_body(vp: Vector2) -> void:
	match PAGES[page]:
		"play":
			_draw_play_body(vp)
		"prep":
			_draw_prep_body(vp)
		"records":
			_draw_records_body(vp)
		_:
			_draw_options_body(vp)

# ===========================================================================
# DOSSIER - five zones from the top: header (NEXT RUN, threat pill, rule),
# vitals (three stat tiles), loadout rows, descent route (Act I-IV), goal
# block + event ribbon.
# ===========================================================================
func _build_briefing() -> void:
	var descent: Dictionary = SaveManager.data.get("descent", {}) if SaveManager.data is Dictionary else {}
	var tier := clampi(int(GameState.selected_threat), 0, 10)
	var threat_name := _threat_name(tier)
	var best_wave := int(GameState.highest_wave())
	var lit := route_lit_count(best_wave)
	var next_act := lit
	var next_wave := int(ROUTE_WAVES[next_act]) if next_act < ROUTE_WAVES.size() else best_wave
	var pact_name := "NONE"
	if GameState.has_method("selected_pact"):
		pact_name = String(GameState.selected_pact()).to_upper()
	elif GameState.get("selected_pact") != null:
		pact_name = String(GameState.get("selected_pact")).to_upper()
	_briefing = {
		"tier": tier,
		"threat": threat_name,
		"lit": lit,
		"next_wave": next_wave,
		"goal_done": lit >= ROUTE_WAVES.size(),
		"souls": int(GameState.souls()),
		"rp": int(GameState.rebirth_points()),
		"best_wave": best_wave,
		"clears": int(descent.get("clears", 0)),
		"pact": pact_name,
		"boss": "FROST WARDEN" if Seasonal.is_active() else "CRIMSON BOSS",
		"rerolls": 1,
	}

func _refresh_briefing() -> void:
	_build_briefing()

func _section(canvas: Control, text_now: String, pos: Vector2, ac: Color, hi: bool = false, width: float = -1.0) -> void:
	var f_body := UiKit.font_body()
	var ci: CanvasItem = canvas if canvas != null else self
	var w := UiKit.text_width(text_now, 10, f_body)
	var ax := pos.x - 12.0
	if width >= 0.0:
		ax = pos.x + width
	_draw_tick_on(ci, Vector2(ax, pos.y - 3.5), Color(ac.r, ac.g, ac.b, 0.92))
	ci.draw_string(f_body, Vector2(pos.x, pos.y), text_now, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, _ink_base(hi))
	if width >= 0.0 and ax > pos.x + w + 14.0:
		var rx := pos.x + w + 8.0
		ci.draw_rect(Rect2(rx, pos.y - 3.5, ax - rx - 8.0, 1.0), Color(1, 1, 1, 0.12))

func _draw_tick(at: Vector2, c: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(0, -3.0), at + Vector2(3.0, 0), at + Vector2(0, 3.0), at + Vector2(-3.0, 0),
	]), c)

func _draw_tick_on(ci: CanvasItem, at: Vector2, c: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array([
		at + Vector2(0, -3.0), at + Vector2(3.0, 0), at + Vector2(0, 3.0), at + Vector2(-3.0, 0),
	]), c)

## Glass tile: gradient fill, contrast border, optional accent top edge.
func _tile(r: Rect2, ac: Color = Color(1, 1, 1), lit: float = 0.0, radius: int = 10,
		top_edge: bool = true, hi: bool = false) -> void:
	if r.size.x < 2.0 or r.size.y < 2.0:
		return
	var k := card_palette(hi)
	var top: Color = (k.glass_top as Color).lerp(Color(ac.r * 0.22 + 0.02, ac.g * 0.22 + 0.03, ac.b * 0.22 + 0.04, (k.glass_top as Color).a), 0.20 + 0.25 * lit)
	var border: Color = (k.border as Color).lerp(Color(ac.r, ac.g, ac.b, 0.55 + 0.30 * lit), 0.25 + 0.55 * lit)
	UiKit.draw_grad(self, r, top, k.glass_bot, border, radius, 2 if hi else 1, 0.07 + 0.04 * lit)
	if top_edge:
		var w := maxf(0.0, r.size.x - 20.0)
		draw_style_box(UiKit._sb_fresh(Color(ac.r, ac.g, ac.b, 0.90), Color.TRANSPARENT, 2, 0),
			Rect2(r.position.x + 10.0, r.position.y + 0.5, w, 2.0))
		draw_rect(Rect2(r.position.x + 14.0, r.position.y + 3.0, w * 0.40, 1.0), Color(ac.r, ac.g, ac.b, 0.28))

## Small stat tile: label (9) + value (18 display) + sub (8).
func _stat_tile(r: Rect2, label_text: String, value: String, sub: String, color: Color, icon_name: String = "", value_size: int = 17) -> void:
	var hi := GameState.high_contrast()
	_tile(r, color, 0.25, 10, true, hi)
	var f_body := UiKit.font_body()
	var f_disp := UiKit.font_display()
	var x := r.position.x + 11.0
	var y := r.position.y
	draw_string(f_body, Vector2(x, y + 17.0), label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, _ink_dim(hi))
	if icon_name != "":
		paint_medallion(self, Vector2(r.end.x - 15.0, y + r.size.y - 16.0), 8.0, color, icon_name, 4.0, 0.0, hi)
	var vs := value_size
	var vw := r.size.x - 22.0 - (22.0 if icon_name != "" else 0.0)
	while vs > 11 and f_disp.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, vs).x > vw:
		vs -= 1
	draw_string(f_disp, Vector2(x, y + r.size.y - (13.0 if sub != "" else 6.0)), value, HORIZONTAL_ALIGNMENT_LEFT, vw + 2.0, vs, _ink_bright(hi))
	if sub != "":
		draw_string(f_body, Vector2(x, y + r.size.y - 5.0), sub, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 22.0, 8, _ink_base(hi))

## THE DOSSIER: painted on the Dossier child (its own origin = _side_rect).
func _draw_side_panel(canvas: Variant, vp: Variant = null) -> void:
	var ci: CanvasItem = (canvas as CanvasItem) if canvas is CanvasItem else self
	var r := Rect2(Vector2.ZERO, _side_rect.size)
	if r.size.y < 120.0 or r.size.x < 100.0:
		return
	var local := ci != self
	_panel_canvas = ci
	if local:
		ci.draw_set_transform_matrix(Transform2D(0.0, Vector2.ONE, 0.0, _side_rect.position))
	else:
		ci.draw_set_transform_matrix(Transform2D(0.0, Vector2.ONE, 0.0, _side_rect.position))
	if _briefing.is_empty():
		_build_briefing()
	var hi := GameState.high_contrast()
	var b: Dictionary = _briefing
	var gold := XMAS_GOLD
	var red := XMAS_RED
	var ice := XMAS_ICE
	var green := XMAS_GREEN
	var f_body := UiKit.font_body()
	var f_disp := UiKit.font_display()
	paint_glow(ci, Rect2(Vector2.ZERO, r.size), Color(0.75, 0.52, 0.16), 18, 0.20)
	var ptop := Color(0.050, 0.095, 0.085, 0.94) if not hi else Color(0.055, 0.070, 0.090, 0.985)
	var pbot := Color(0.020, 0.040, 0.038, 0.96) if not hi else Color(0.030, 0.040, 0.055, 0.985)
	var pborder := Color(XMAS_BORDER.r, XMAS_BORDER.g, XMAS_BORDER.b, 0.85) if not hi else Color(1, 1, 1, 0.45)
	UiKit.draw_grad(ci, Rect2(Vector2.ZERO, r.size), ptop, pbot, pborder, 16, 2 if hi else 1, 0.08)
	var minx := 16.0
	var inw := r.size.x - 32.0
	# 1. Header: NEXT RUN, threat pill, red -> gold rule.
	_section(ci, "NEXT RUN", Vector2(minx, 26.0), gold, hi, inw)
	ci.draw_string(f_disp, Vector2(minx, 60.0), "DESCENT", HORIZONTAL_ALIGNMENT_LEFT, inw, 24, _ink_bright(hi))
	# Threat pill on its own row so the full name never truncates.
	var pill_t := _threat_pill_text(int(b.tier))
	var pill_w := minf(inw, f_body.get_string_size(pill_t, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 26.0)
	var pill_r := Rect2(minx, 68.0, pill_w, 20.0)
	var pt := UiKit._contrastize(Color(red.r, red.g, red.b, 0.6), 1)
	ci.draw_style_box(UiKit._sb_fresh(Color(red.r, red.g, red.b, 0.16), pt[0], 10, 1), pill_r)
	ci.draw_circle(Vector2(pill_r.position.x + 10.0, pill_r.position.y + 10.0), 3.0, red)
	ci.draw_string(f_body, Vector2(pill_r.position.x + 17.0, pill_r.position.y + 13.5), pill_t, HORIZONTAL_ALIGNMENT_LEFT, pill_w - 22.0, 10, Color(1, 0.84, 0.84, 1) if not hi else Color(1, 1, 1, 1))
	var rule_y := 96.0
	UiKit.draw_grad(ci, Rect2(minx, rule_y, inw, 2.0), red, gold, Color.TRANSPARENT, 1, 0, 0.0)
	var y := rule_y + 13.0
	ci.draw_string(f_body, Vector2(minx, y + 8.0), "CLEAR ACT IV TO UNLOCK THE NEXT THREAT.", HORIZONTAL_ALIGNMENT_LEFT, inw, 9, _ink_dim(hi))
	y += 18.0
	# 2. Vitals: three mini tiles.
	_section(ci, "VITALS", Vector2(minx, y + 8.0), ice, hi, inw)
	y += 14.0
	var tile_h := 66.0 if r.size.y >= 580.0 else (58.0 if r.size.y >= 520.0 else 50.0)
	var tw := (inw - 12.0) / 3.0
	_stat_tile(Rect2(minx, y, tw, tile_h), "SOULS", _fmt(int(b.souls)), "tree", gold, "soul", 17)
	_stat_tile(Rect2(minx + tw + 6.0, y, tw, tile_h), "REBIRTH", _fmt(int(b.rp)), "perm", ice, "revive", 17)
	_stat_tile(Rect2(minx + (tw + 6.0) * 2.0, y, tw, tile_h), "BEST WAVE", str(int(b.best_wave)), "%d clears" % int(b.clears), green, "star", 17)
	y += tile_h + 14.0
	# 3. Loadout rows with alternating fills.
	_section(ci, "LOADOUT", Vector2(minx, y + 8.0), gold, hi, inw)
	y += 14.0
	var rows := [
		["PACT", String(b.pact), gold, "gate"],
		["BOSS", String(b.boss) if int(b.best_wave) > 0 else "AWAITING ACT IV", red, "danger"],
		["START", "WAVE 1  ·  THREAT T%d" % int(b.tier), ice, "play"],
		["REROLLS", "%d READY" % int(b.rerolls), green, "reroll"],
	]
	var row_h := 26.0
	for i in rows.size():
		var row: Array = rows[i]
		var rr := Rect2(minx, y, inw, row_h)
		if i % 2 == 0:
			ci.draw_style_box(UiKit._sb_fresh(Color(1, 1, 1, 0.05 if not hi else 0.12), Color.TRANSPARENT, 7, 0), rr)
		else:
			ci.draw_style_box(UiKit._sb_fresh(Color(0.0, 0.0, 0.0, 0.16), Color(1, 1, 1, 0.07 if not hi else 0.30), 7, 2 if hi else 1), rr)
		paint_medallion(ci, Vector2(rr.position.x + 15.0, rr.position.y + row_h * 0.5), 8.0, row[2] as Color, String(row[3]), 4.5, 0.0, hi)
		ci.draw_string(f_body, Vector2(rr.position.x + 30.0, rr.position.y + row_h * 0.5 + 3.5), String(row[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, _ink_dim(hi))
		ci.draw_string(f_body, Vector2(rr.position.x + 70.0, rr.position.y + row_h * 0.5 + 3.5), String(row[1]), HORIZONTAL_ALIGNMENT_LEFT, inw - 78.0, 10, _ink_bright(hi))
		y += row_h + 3.0
	y += 8.0
	# 4. Descent route: Act I-IV nodes, lit from best_wave (10/20/30/40).
	_section(ci, "DESCENT ROUTE", Vector2(minx, y + 8.0), red, hi, inw)
	y += 14.0
	var node_y := y + 38.0
	var span := inw - 48.0
	var lit := int(b.lit)
	ci.draw_rect(Rect2(minx + 24.0, node_y - 1.0, span, 2.0), Color(1, 1, 1, 0.10))
	if lit > 1:
		var lit_w := span * (float(lit - 1) / 3.0)
		UiKit.draw_grad(ci, Rect2(minx + 24.0, node_y - 1.5, lit_w, 3.0), XMAS_RED, gold, Color.TRANSPARENT, 2, 0, 0.0)
	for i in 4:
		var nx := minx + 24.0 + span * (float(i) / 3.0)
		var done := i < lit
		var active := i == lit
		var col := (gold if done else (red if active else Color(0.45, 0.5, 0.56)))
		if active:
			var pulse := 0.0 if (GameState.reduced_motion() or UiKit.low_fx) else 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.004)
			ci.draw_circle(Vector2(nx, node_y), 15.0 + 3.0 * pulse, Color(col.r, col.g, col.b, 0.10 + 0.08 * pulse))
		ci.draw_circle(Vector2(nx, node_y), 11.0, Color(0.04, 0.06, 0.08, 0.98))
		ci.draw_arc(Vector2(nx, node_y), 11.0, 0.0, TAU, 28, Color(col.r, col.g, col.b, 0.95 if (done or active) else 0.45), 3.0 if hi else 2.0, true)
		if done:
			ci.draw_circle(Vector2(nx, node_y), 7.0, col)
			ci.draw_polyline(PackedVector2Array([Vector2(nx - 3.5, node_y), Vector2(nx - 0.8, node_y + 3.0), Vector2(nx + 4.0, node_y - 3.2)]), Color(0.05, 0.08, 0.06), 1.8, true)
		elif active:
			ci.draw_circle(Vector2(nx, node_y), 5.0, col)
		else:
			ci.draw_rect(Rect2(nx - 4.5, node_y - 3.5, 9.0, 7.0), Color(col.r, col.g, col.b, 0.35))
		if i == 3:
			# Boss horned tag above the Act IV node.
			ci.draw_colored_polygon(PackedVector2Array([
				Vector2(nx - 6.0, node_y - 20.0), Vector2(nx - 1.2, node_y - 14.6), Vector2(nx + 1.2, node_y - 14.6),
				Vector2(nx + 6.0, node_y - 20.0), Vector2(nx + 3.4, node_y - 12.4), Vector2(nx - 3.4, node_y - 12.4),
			]), Color(col.r, col.g, col.b, 0.9))
		ci.draw_string(f_disp, Vector2(nx - 12.0, node_y + 26.0), ROUTE_ACTS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1, 1, 1, 1) if (done or active) else _ink_dim(hi))
		ci.draw_string(f_body, Vector2(nx - 14.0, node_y + 37.0), "W%d" % int(ROUTE_WAVES[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, _ink_base(hi))
	y = node_y + 46.0
	# footer note + progress bar to next Act
	var next_w := int(b.next_wave)
	var prog := ""
	if bool(b.goal_done):
		prog = "ALL ACTS CLEARED  ·  DESCENT MASTERED"
	else:
		prog = ("ACT %d IN PROGRESS  ·  %d / %d" % [lit, int(b.best_wave), next_w]) if lit > 0 else ("NEXT: ACT I AT WAVE %d" % next_w)
	var prog_frac := 1.0 if bool(b.goal_done) else clampf(float(int(b.best_wave)) / float(maxi(1, next_w)) if lit > 0 else 0.0, 0.0, 1.0)
	ci.draw_string(f_body, Vector2(minx, y + 6.0), prog, HORIZONTAL_ALIGNMENT_LEFT, inw, 9, _ink_base(hi))
	UiKit.draw_progress(ci, Rect2(minx, y + 11.0, inw, 5.0), prog_frac, gold, Color(0.05, 0.08, 0.10, 0.95), 3)
	y += 24.0
	# 5. Goal block + event ribbon pinned to the bottom.
	var ribbon_h := 58.0
	var ribbon_r := Rect2(minx, r.size.y - 12.0 - ribbon_h, inw, ribbon_h)
	var goal_h := ribbon_r.position.y - 10.0 - y
	if goal_h >= 44.0:
		_section(ci, "NEXT GOAL", Vector2(minx, y + 8.0), green, hi, inw)
		var goal_text := ""
		var sub_goal := ""
		if bool(b.goal_done):
			goal_text = "Descend again at a higher Threat"
			sub_goal = "Every clear unlocks the next tier"
		else:
			goal_text = "Reach Wave %d (Act %s)" % [next_w, ROUTE_ACTS[clampi(lit, 0, 3)]]
			sub_goal = "%d waves to go" % maxi(0, next_w - int(b.best_wave))
		ci.draw_string(f_body, Vector2(minx, y + 28.0), goal_text, HORIZONTAL_ALIGNMENT_LEFT, inw, 12, _ink_bright(hi))
		ci.draw_string(f_body, Vector2(minx, y + 42.0), sub_goal, HORIZONTAL_ALIGNMENT_LEFT, inw, 9, _ink_base(hi))
	_section(ci, "EVENT", Vector2(minx, ribbon_r.position.y - 8.0), gold, hi, inw)
	_draw_event_ribbon(ribbon_r, hi)
	_side_geom = {"rect": r, "ribbon": ribbon_r, "nodes_y": node_y, "inw": inw}
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)

func _draw_event_ribbon(r: Rect2, hi: bool) -> void:
	var ci: CanvasItem = _panel_canvas if _panel_canvas != null else self
	var active: bool = Seasonal.is_active()
	var ac := XMAS_ICE if active else XMAS_GOLD
	var top := Color(ac.r * 0.24 + 0.02, ac.g * 0.24 + 0.03, ac.b * 0.24 + 0.04, 0.96) if not hi else Color(0.06, 0.08, 0.11, 0.98)
	var bot := Color(0.03, 0.06, 0.07, 0.96) if not hi else Color(0.03, 0.04, 0.06, 0.98)
	UiKit.draw_grad(ci, r, top, bot, Color(ac.r, ac.g, ac.b, 0.55 if not hi else 0.9), 12, 2 if hi else 1, 0.09)
	ci.draw_style_box(UiKit._sb_fresh(Color(ac.r, ac.g, ac.b, 0.92), Color.TRANSPARENT, 3, 0), Rect2(r.position.x, r.position.y + 8.0, 3.0 + (1.0 if hi else 0.0), r.size.y - 16.0))
	paint_medallion(ci, Vector2(r.position.x + 30.0, r.position.y + r.size.y * 0.5), 15.0, ac, "snow" if active else "fire", 7.5, 0.3, hi)
	var f_disp := UiKit.font_display()
	var f_body := UiKit.font_body()
	var title := Seasonal.event_title().to_upper() if active else "WINTERFEST"
	ci.draw_string(f_disp, Vector2(r.position.x + 54.0, r.position.y + 26.0), title, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 80.0, 17, _ink_bright(hi))
	var sub := ("EVENT LIVE  ·  " + Seasonal.countdown_text()) if active else "WINTERFEST  ·  DEC 1"
	ci.draw_string(f_body, Vector2(r.position.x + 54.0, r.position.y + 42.0), sub, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 80.0, 9, _ink_base(hi))
	var cx := r.end.x - 18.0
	var cy := r.position.y + r.size.y * 0.5
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(cx - 3.0, cy - 6.0), Vector2(cx + 3.2, cy), Vector2(cx - 3.0, cy + 6.0),
		Vector2(cx - 5.4, cy + 6.0), Vector2(cx + 0.8, cy), Vector2(cx - 5.4, cy - 6.0),
	]), Color(ac.r, ac.g, ac.b, 0.80))

# ===========================================================================
# PAGE BODIES (below the cards, drawn by the lobby root)
# ===========================================================================
func _draw_play_body(vp: Vector2) -> void:
	var hi := GameState.high_contrast()
	var f_disp := UiKit.font_display()
	var f_body := UiKit.font_body()
	if _compact:
		var y := _cards_end_y + 14.0
		if y + 60.0 > vp.y - 40.0:
			return
		_draw_last_run_strip(Rect2(_content_x, y, _content_w, 54.0), hi, f_disp, f_body)
		return
	var top := _cards_end_y + 14.0
	var bottom := vp.y - 46.0
	if bottom - top < 40.0:
		return
	_draw_last_run_strip(Rect2(_content_x, top, _content_w, minf(60.0, bottom - top)), hi, f_disp, f_body)

func _draw_last_run_strip(r: Rect2, hi: bool, f_disp: Font, f_body: Font) -> void:
	_tile(r, TINT_GOLD, 0.15, 12, true, hi)
	var best := int(GameState.highest_wave())
	var runs := int(SaveManager.data.get("total_runs", 0)) if SaveManager.data is Dictionary else 0
	var kills := int(SaveManager.data.get("total_kills", 0)) if SaveManager.data is Dictionary else 0
	var souls_total := int(SaveManager.data.get("total_souls", 0)) if SaveManager.data is Dictionary else 0
	var cols := [
		["LAST RUN", ("WAVE %d" % best) if runs > 0 else "NO RUNS YET"],
		["RUNS", _fmt(runs)],
		["KILLS", _fmt(kills)],
		["SOULS EARNED", _fmt(souls_total)],
	]
	var cw := (r.size.x - 28.0) / float(cols.size())
	for i in cols.size():
		var cx := r.position.x + 16.0 + i * cw
		draw_string(f_body, Vector2(cx, r.position.y + 20.0), String(cols[i][0]), HORIZONTAL_ALIGNMENT_LEFT, cw - 8.0, 9, _ink_dim(hi))
		draw_string(f_disp, Vector2(cx, r.position.y + r.size.y - 12.0), String(cols[i][1]), HORIZONTAL_ALIGNMENT_LEFT, cw - 8.0, 20 if r.size.y >= 56.0 else 16, _ink_bright(hi))
		if i > 0:
			draw_rect(Rect2(cx - 10.0, r.position.y + 12.0, 1.0, r.size.y - 24.0), Color(1, 1, 1, 0.10))

func _draw_prep_body(vp: Vector2) -> void:
	var hi := GameState.high_contrast()
	var f_disp := UiKit.font_display()
	var f_body := UiKit.font_body()
	if _compact:
		return
	var top := _cards_end_y + 14.0
	var bottom := vp.y - 46.0
	if bottom - top < 66.0:
		return
	var h := minf(76.0, bottom - top)
	_tile(Rect2(_content_x, top, _content_w, h), TINT_RED, 0.12, 12, true, hi)
	var tier := int(GameState.selected_threat)
	var dname := _threat_name(tier)
	_section(self, "TONIGHT'S FORECAST", Vector2(_content_x + 16.0, top + 20.0), TINT_RED, hi)
	var cols := [
		["THREAT", "T%d  ·  %s" % [tier, dname], XMAS_RED],
		["BIOME", "RANDOM ROUTE", TINT_ICE],
		["BOSS", "ACT IV WARDEN", XMAS_GOLD],
		["DAILY", ("TODAY " + DailyRun.today().right(2)) if DailyRun.today() != "" else "OFFLINE", TINT_GREEN],
	]
	var cw := (_content_w - 32.0) / float(cols.size())
	for i in cols.size():
		var cx := _content_x + 16.0 + i * cw
		var col: Color = cols[i][2]
		draw_circle(Vector2(cx + 4.0, top + 34.0), 3.0, col)
		draw_string(f_body, Vector2(cx + 13.0, top + 37.5), String(cols[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, _ink_dim(hi))
		draw_string(f_disp, Vector2(cx, top + 58.0), String(cols[i][1]), HORIZONTAL_ALIGNMENT_LEFT, cw - 10.0, 15, _ink_bright(hi))
		if i > 0:
			draw_rect(Rect2(cx - 10.0, top + 20.0, 1.0, h - 30.0), Color(1, 1, 1, 0.08))

func _draw_records_body(vp: Vector2) -> void:
	var hi := GameState.high_contrast()
	var f_disp := UiKit.font_display()
	var f_body := UiKit.font_body()
	if _compact:
		return
	var top := _cards_end_y + 12.0
	var bottom := vp.y - 46.0
	if bottom - top < 100.0:
		return
	var inw := _content_w
	var x0 := _content_x
	_section(self, "CAREER TOTALS", Vector2(x0, top + 12.0), XMAS_GOLD, hi, inw)
	var tw := (inw - 12.0 * 4.0) / 5.0
	var ty := top + 20.0
	var th := 50.0
	var totals := [
		["RUNS", _fmt(int(SaveManager.data.get("total_runs", 0)) if SaveManager.data is Dictionary else 0)],
		["KILLS", _fmt(int(SaveManager.data.get("total_kills", 0)) if SaveManager.data is Dictionary else 0)],
		["BEST WAVE", str(int(GameState.highest_wave()))],
		["SOULS", _fmt(int(GameState.souls()))],
		["REBIRTHS", str(int(GameState.rebirth_count()))],
	]
	for i in totals.size():
		var tr := Rect2(x0 + i * (tw + 12.0), ty, tw, th)
		_tile(tr, XMAS_GOLD, 0.2, 10, true, hi)
		draw_string(f_body, Vector2(tr.position.x + 11.0, tr.position.y + 17.0), String(totals[i][0]), HORIZONTAL_ALIGNMENT_LEFT, tw - 20.0, 9, _ink_dim(hi))
		draw_string(f_disp, Vector2(tr.position.x + 11.0, tr.position.y + 40.0), String(totals[i][1]), HORIZONTAL_ALIGNMENT_LEFT, tw - 16.0, 19, _ink_bright(hi))
	ty += th + 12.0
	_section(self, "DESCENT", Vector2(x0, ty + 12.0), TINT_RED, hi, inw)
	ty += 18.0
	var descent_data: Dictionary = SaveManager.data.get("descent", {}) if SaveManager.data is Dictionary else {}
	var dvals := [
		["CLEARS", str(int(descent_data.get("clears", 0)))],
		["THREAT", "T%d" % int(GameState.selected_threat)],
		["UNLOCKED", "T%d" % int(descent_data.get("threat_unlocked", 0))],
		["ACT", "%d / 4" % route_lit_count(int(GameState.highest_wave()))],
		["BEST DESCENT", str(int(descent_data.get("best_wave", 0)))],
	]
	for i in dvals.size():
		var tr := Rect2(x0 + i * (tw + 12.0), ty, tw, th)
		_tile(tr, TINT_RED, 0.2, 10, true, hi)
		draw_string(f_body, Vector2(tr.position.x + 11.0, tr.position.y + 17.0), String(dvals[i][0]), HORIZONTAL_ALIGNMENT_LEFT, tw - 20.0, 9, _ink_dim(hi))
		draw_string(f_disp, Vector2(tr.position.x + 11.0, tr.position.y + 40.0), String(dvals[i][1]), HORIZONTAL_ALIGNMENT_LEFT, tw - 16.0, 19, _ink_bright(hi))
	ty += th + 14.0
	var hist: Array = _history if _history is Array else []
	_section(self, "RECENT RUNS", Vector2(x0, ty + 10.0), XMAS_ICE, hi, inw)
	ty += 16.0
	var rows := mini(3, hist.size())
	if rows == 0:
		draw_string(f_body, Vector2(x0, ty + 16.0), "NO RUNS RECORDED YET  ·  START YOUR FIRST DESCENT", HORIZONTAL_ALIGNMENT_LEFT, inw, 10, _ink_dim(hi))
		ty += 26.0
	else:
		for i in rows:
			var e = hist[hist.size() - 1 - i]
			var rr := Rect2(x0, ty + i * 22.0, inw, 20.0)
			draw_style_box(UiKit._sb_fresh(Color(1, 1, 1, 0.05 if not hi else 0.10), Color.TRANSPARENT, 6, 0), rr)
			var wave := int(e.get("wave", 0)) if e is Dictionary else 0
			var biome_id := String(e.get("biome", "")) if e is Dictionary else ""
			var killed := bool(e.get("victory", false)) if e is Dictionary else false
			draw_circle(Vector2(rr.position.x + 12.0, rr.position.y + 10.0), 3.0, XMAS_GOLD if killed else XMAS_RED)
			draw_string(f_body, Vector2(rr.position.x + 22.0, rr.position.y + 13.5), "WAVE %d  ·  %s" % [wave, _biome_label(biome_id)], HORIZONTAL_ALIGNMENT_LEFT, inw - 160.0, 10, _ink_bright(hi))
			draw_string(f_body, Vector2(rr.end.x - 96.0, rr.position.y + 13.5), "WIN" if killed else "FELL", HORIZONTAL_ALIGNMENT_RIGHT, 86.0, 9, XMAS_GOLD if killed else _ink_base(hi))
		ty += rows * 22.0 + 4.0
	var space := bottom - ty - 12.0
	if space > 26.0:
		_section(self, "BIOME BESTS", Vector2(x0, ty + 12.0), XMAS_GREEN, hi, inw)
		var bests: Dictionary = {}
		if SaveManager.data is Dictionary:
			var src = SaveManager.data.get("biome_best", {})
			if src is Dictionary:
				bests = src
		var bx := x0
		var by := ty + 22.0
		var shown := 0
		for k in bests:
			if shown >= 8:
				break
			var bw := minf(150.0, (inw - 16.0) / 2.0)
			if bx + bw > x0 + inw:
				bx = x0
				by += 24.0
			if by + 20.0 > bottom:
				break
			draw_string(f_body, Vector2(bx, by + 12.0), _biome_label(String(k)), HORIZONTAL_ALIGNMENT_LEFT, bw - 40.0, 10, _ink_base(hi))
			draw_string(f_disp, Vector2(bx + bw - 34.0, by + 13.0), str(int(bests[k])), HORIZONTAL_ALIGNMENT_RIGHT, 34.0, 13, _ink_bright(hi))
			bx += bw + 16.0
			shown += 1
		if shown == 0:
			draw_string(f_body, Vector2(x0, by + 12.0), "YOUR BEST WAVE PER BIOME APPEARS HERE", HORIZONTAL_ALIGNMENT_LEFT, inw, 10, _ink_dim(hi))

func _options_note(reduced: bool, signal_on: bool) -> String:
	if reduced and signal_on:
		return "REDUCED MOTION + SIGNAL MODE: STATIC BACKDROP, LABELLED TOGGLES"
	if reduced:
		return "REDUCED MOTION: BACKDROP PAINTED ONCE, NO FLASHES OR SWAY"
	if signal_on:
		return "SIGNAL MODE: EVERY STATE CARRIES A WORD, NOT ONLY A COLOUR"
	return "ALL SETTINGS APPLY IMMEDIATELY AND SAVE TO YOUR LOCAL FILE"

func _draw_options_body(vp: Vector2) -> void:
	var hi := GameState.high_contrast()
	var f_body := UiKit.font_body()
	var reduced := GameState.reduced_motion()
	var sig := GameState.signal_mode()
	var note := _options_note(reduced, sig)
	if _compact:
		var y := _cards_end_y + 10.0
		if y + 26.0 > vp.y - 40.0:
			return
		draw_string(f_body, Vector2(_content_x, y + 12.0), note, HORIZONTAL_ALIGNMENT_LEFT, _content_w, 9, _ink_dim(hi))
		return
	var top := _cards_end_y + 10.0
	if top + 30.0 > vp.y - 42.0:
		return
	var r := Rect2(_content_x, top, _content_w, 28.0)
	draw_style_box(UiKit._sb_fresh(Color(1, 1, 1, 0.04 if not hi else 0.10), Color(1, 1, 1, 0.08 if not hi else 0.3), 8, 2 if hi else 1), r)
	paint_medallion(self, Vector2(r.position.x + 16.0, r.position.y + 14.0), 7.0, XMAS_ICE, "settings", 4.0, 0.0, hi)
	draw_string(f_body, Vector2(r.position.x + 30.0, r.position.y + 17.5), note, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 40.0, 10, _ink_base(hi))
