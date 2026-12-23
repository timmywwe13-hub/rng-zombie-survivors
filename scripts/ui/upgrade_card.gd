extends Control
## One draft card. Procedural frame, icon medallion, effect chip and rarity trim.

signal pressed(card_node: Control)

var data: Dictionary = {}
var index := 1
var finished := false
var hovered := false
var t := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_ALL
	set_process(true)
	mouse_entered.connect(func(): hovered = true; queue_redraw())
	mouse_exited.connect(func(): hovered = false; queue_redraw())

func setup(card: Dictionary, card_index: int) -> void:
	data = card
	index = card_index
	queue_redraw()

func _process(delta: float) -> void:
	t += delta
	if hovered:
		queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if finished:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		AudioManager.play("ui")
		pressed.emit(self)

func _draw() -> void:
	var w := size.x
	var h := size.y
	if data.is_empty() or w <= 2.0 or h <= 2.0:
		return
	# Proportional metrics: the card is designed at 286x404, and every element
	# scales with its actual size so the draft fits phones and desktops alike.
	var s := minf(w / 286.0, h / 404.0)
	var sx := w / 286.0
	var sy := h / 404.0
	var m := 18.0 * sx
	var rarity := int(data.get("rarity", 0))
	var is_evolution := bool(data.get("evolution", false))
	var rc: Color = data.get("rarity_color", UiKit.TEXT)
	if is_evolution:
		rc = Color("#ffb86b")
	var icon_col := Color(String(data.get("color", "#ffffff")))
	var dim := 0.45 if finished else 1.0
	var tap_word := "TAP" if (Mobile != null and Mobile.touch_ui) else "CLICK"
	if hovered and not finished:
		UiKit.draw_glow(self, Rect2(4, 4, w - 8, h - 8), rc, 14, 0.55)
	UiKit.draw_shadow(self, Rect2(4, 6, w - 8, h - 6), 18, 0.55)
	UiKit.draw_panel(self, Rect2(2, 2, w - 4, h - 4), Color(0.035, 0.052, 0.072, 0.98), Color(rc.r, rc.g, rc.b, 0.5), 14, 2)
	draw_rect(Rect2(16 * sx, 2, w - 32 * sx, 3), Color(rc.r, rc.g, rc.b, 0.9 * dim))
	# Header rail.
	var rail_y := h * 0.0842
	draw_line(Vector2(m, rail_y), Vector2(w - m, rail_y), Color(1, 1, 1, 0.07), 1.0)
	UiKit.draw_text(self, "CARD %02d" % index, Vector2(m, h * 0.0619), _fs(9, s), Color(0.44, 0.52, 0.62, dim))
	UiKit.draw_text_right(self, "EVOLUTION" if is_evolution else String(data.get("rarity_name", "COMMON")).to_upper(),
		Vector2(w - m, h * 0.0619), _fs(9, s), rc.lightened(0.15))
	var pips := 5
	var pip_x := w - m
	var pip_y := h * 0.0891
	for i in pips:
		var filled := i < rarity + 1
		draw_circle(Vector2(pip_x, pip_y), maxf(1.2, 2.2 * s), Color(rc.r, rc.g, rc.b, (0.9 if filled else 0.12) * dim))
		pip_x -= 8.0 * sx
	# v1.7 signal mode: tier is also spelled out, so the pips are decoration
	# rather than the only thing carrying the information.
	if GameState.signal_mode():
		UiKit.draw_text_right(self, "TIER %d/%d" % [rarity + 1, pips], Vector2(w - m, h * 0.1139 - 2.0),
			_fs(7, s), Color(rc.r, rc.g, rc.b, 0.85 * dim))
	# Key badge.
	var key_rect := Rect2(16 * sx, h * 0.1139, 28.0 * s, 24.0 * s)
	UiKit.draw_panel(self, key_rect, Color(0.07, 0.09, 0.12, 0.95), Color(1, 1, 1, 0.12), 6, 1)
	UiKit.draw_text_center(self, str(index), key_rect.get_center() + Vector2(0, 1), _fs(12, s), Color(0.86, 0.9, 0.96, dim))
	# Limited-time seasonal ribbon (the card's own season names it).
	var event_id := String(data.get("event", ""))
	if not event_id.is_empty():
		var season := Seasonal.season(event_id)
		var ribbon := String(season.get("name", event_id)).to_upper()
		var ev_rect := Rect2(w - m - 84.0 * sx, h * 0.1139, 84.0 * sx, 19.0 * s)
		UiKit.draw_panel(self, ev_rect, Color(0.34, 0.07, 0.09, 0.92), Color(1.0, 0.72, 0.32, 0.55), 5, 1)
		UiKit.draw_text_center(self, ribbon, ev_rect.get_center() + Vector2(0, 1), _fs(7, s), Color(1.0, 0.86, 0.60))
		var dot_col: Color = season.get("theme", {}).get("snow", Color(0.72, 0.94, 1.0))
		for k in 3:
			draw_circle(Vector2(ev_rect.position.x - 7.0 * sx - float(k) * 4.0 * sx, ev_rect.position.y + 9.0 * s),
				maxf(1.0, 1.2 * s), Color(dot_col.r, dot_col.g, dot_col.b, 0.65))
	# Icon medallion.
	var ic := Vector2(w * 0.5, h * 0.2376)
	draw_circle(ic, 38.0 * s, Color(icon_col.r, icon_col.g, icon_col.b, 0.08 * dim))
	draw_arc(ic, 31.0 * s, 0, TAU, 36, Color(rc.r, rc.g, rc.b, 0.42 * dim), 1.4, true)
	UiKit.draw_icon(self, ic, 19.0 * s, Color(icon_col.r, icon_col.g, icon_col.b, dim), String(data.get("icon", "damage")))
	# Name.
	var name_text := String(data.get("name", "UPGRADE")).to_upper()
	draw_multiline_string(ThemeDB.fallback_font, Vector2(m, h * 0.3911), name_text,
		HORIZONTAL_ALIGNMENT_CENTER, w - m * 2.0, _fs(20, s), 2,
		Color(1.0 if not is_evolution else 0.96, 0.93 if is_evolution else 1.0, 0.82 if is_evolution else 1.0, dim))
	# Effect chip.
	var value_rect := Rect2(m, h * 0.4901, w - m * 2.0, h * 0.1485)
	UiKit.draw_panel(self, value_rect, Color(rc.r * 0.15, rc.g * 0.15, rc.b * 0.15, 0.58), Color(rc.r, rc.g, rc.b, 0.26), 8, 1)
	var value_text := String(data.get("value_text", ""))
	var value_lines := maxi(1, value_text.count("\n") + 1)
	var line_h := 14.0 * s
	var value_y := value_rect.position.y + (value_rect.size.y - float(value_lines) * line_h) * 0.5 + line_h * 0.72
	draw_multiline_string(ThemeDB.fallback_font, Vector2(value_rect.position.x + 8.0 * s, value_y), value_text,
		HORIZONTAL_ALIGNMENT_CENTER, value_rect.size.x - 16.0 * s, _fs(12, s), 3, Color(0.9, 0.95, 1.0, dim))
	# Flavor + evolution path (dropped only when the card is too short).
	var footer_top := h - 96.0 * sy
	var flavor_y := h * 0.6782
	if is_evolution:
		var path_text := "PATH: %s" % String(data.get("requires_text", ""))
		draw_multiline_string(ThemeDB.fallback_font, Vector2(m + 2.0, flavor_y), path_text,
			HORIZONTAL_ALIGNMENT_CENTER, w - (m + 2.0) * 2.0, _fs(8, s), 2, Color(0.86, 0.68, 0.38, dim))
		flavor_y += 22.0 * sy
	if flavor_y < footer_top - 12.0 * sy:
		draw_multiline_string(ThemeDB.fallback_font, Vector2(m + 2.0, flavor_y), String(data.get("flavor", "")),
			HORIZONTAL_ALIGNMENT_CENTER, w - (m + 2.0) * 2.0, _fs(10, s), 2, Color(0.5, 0.58, 0.68, dim))
	# Stack progress / evolution line.
	var stacks := int(data.get("stacks", 0))
	var max_stacks := int(data.get("max_stacks", 1))
	if max_stacks > 1:
		UiKit.draw_text(self, "STACKS  %d / %d" % [mini(stacks, max_stacks), max_stacks], Vector2(m, h - 84.0 * sy), _fs(8, s), Color(0.46, 0.56, 0.66, dim))
		UiKit.draw_progress(self, Rect2(m, h - 74.0 * sy, w - m * 2.0, maxf(3.0, 4.0 * sy)),
			clampf(float(stacks) / float(max_stacks), 0.0, 1.0), Color(rc.r, rc.g, rc.b, 0.8 * dim), Color(1, 1, 1, 0.06), 2)
	elif not is_evolution:
		UiKit.draw_text(self, "ONE-OF-A-KIND", Vector2(m, h - 84.0 * sy), _fs(8, s), Color(rc.r, rc.g, rc.b, 0.7 * dim))
	draw_line(Vector2(m, h - 62.0 * sy), Vector2(w - m, h - 62.0 * sy), Color(1, 1, 1, 0.07), 1.0)
	var footer := "NEW UPGRADE"
	if is_evolution:
		footer = "EVOLUTION PATH READY"
	elif stacks > 0:
		footer = "LEVEL %d  >  %d" % [stacks, stacks + 1]
	UiKit.draw_text(self, footer, Vector2(m, h - 42.0 * sy), _fs(9, s), Color(rc.r, rc.g, rc.b, 0.9 * dim))
	var maxed := stacks + 1 >= int(data.get("max_stacks", 1))
	UiKit.draw_text_right(self, "MAX" if maxed else "TAKE", Vector2(w - m, h - 42.0 * sy), _fs(8, s), Color(0.48, 0.58, 0.68, dim))
	UiKit.draw_text_center(self, "%s TO %s" % [tap_word, "EVOLVE" if is_evolution else "CHOOSE"],
		Vector2(w * 0.5, h - 18.0 * sy), _fs(9, s), Color(rc.r, rc.g, rc.b, 0.8 * dim))
	if finished:
		draw_rect(Rect2(2, 2, w - 4, h - 4), Color(0.01, 0.01, 0.02, 0.42))

func _fs(base: float, s: float) -> int:
	return maxi(6, int(round(base * s)))