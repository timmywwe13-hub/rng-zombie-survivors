extends Control
## SEASONAL EVENT HUB - data-driven from Seasonal.featured(): explains the
## live season (or the next one to open), its map, bosses and cards, and starts
## a guaranteed run in the season's biome. Drawn procedurally like the rest of
## the UI.

signal closed
signal start_event_run

const PanelMax := Vector2(880, 570)

var _vp := Vector2.ZERO
var _panel := Rect2()
var _close_btn: Button
var _play_btn: Button
var _reveal := 0.0
var t := 0.0
var _compact := false
var _season: Dictionary = {}

func _ready() -> void:
	UiKit.setup_menu_root(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 87
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiKit.get_theme()
	set_process_unhandled_input(true)
	_season = Seasonal.featured()
	_build()
	_layout()

func _build() -> void:
	var overlay: Dictionary = _season.get("overlay", {})
	_close_btn = UiKit.button("Close  [ESC]", Vector2(118, 34), UiKit.MUTED)
	_close_btn.add_theme_font_size_override("font_size", 12)
	_close_btn.pressed.connect(_close)
	add_child(_close_btn)
	_play_btn = UiKit.button(String(overlay.get("enter_label", "ENTER EVENT")), Vector2(230, 48), overlay.get("accent", Color("#ff7b54")))
	_play_btn.add_theme_font_size_override("font_size", 14)
	_play_btn.pressed.connect(_start_event)
	add_child(_play_btn)
	if not Seasonal.is_active():
		_play_btn.disabled = true
		_play_btn.text = String(_season.get("short_returns", "OFF SEASON"))

func open() -> void:
	visible = true
	_reveal = 0.0
	_layout()
	if Seasonal.is_active():
		_play_btn.grab_focus()
	elif _close_btn != null:
		_close_btn.grab_focus()
	queue_redraw()

func _layout() -> void:
	UiKit.refresh_menu_root(self)
	_vp = UiKit.design_size()
	var w := minf(PanelMax.x, _vp.x - 44.0)
	var h := minf(PanelMax.y, _vp.y - 44.0)
	_panel = Rect2((_vp.x - w) * 0.5, (_vp.y - h) * 0.5, w, h)
	_compact = h < 500.0
	if _close_btn != null:
		_close_btn.position = Vector2(_panel.end.x - 144.0, _panel.position.y + 22.0)
		_close_btn.size = Vector2(116, 34)
	if _play_btn != null:
		_play_btn.position = Vector2(_panel.position.x + 36.0, _panel.end.y - 82.0)
		_play_btn.size = Vector2(minf(230.0, _panel.size.x * 0.42), 46.0)

func _process(delta: float) -> void:
	t += delta
	_reveal = minf(1.0, _reveal + delta * 4.0)
	if UiKit.design_size() != _vp:
		_layout()
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_close()

func _start_event() -> void:
	if not Seasonal.is_active():
		return
	AudioManager.play("ui")
	start_event_run.emit()

func _close() -> void:
	AudioManager.play("ui")
	closed.emit()
	queue_free()

func _draw() -> void:
	var vp := UiKit.design_size()
	var overlay: Dictionary = _season.get("overlay", {})
	var theme: Dictionary = _season.get("theme", {})
	var ambient: Dictionary = _season.get("ambient", {})
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0.006, 0.010, 0.018, 0.95))
	for i in 24:
		var f := float(i) / 24.0
		draw_rect(Rect2(0, vp.y * f, vp.x, vp.y / 24.0 + 1), Color(0.018 + f * 0.020, 0.028 + f * 0.030, 0.050 + f * 0.040, 0.55))
	UiKit.draw_dot_grid(self, vp, 56.0, Color(0.62, 0.90, 1.0, 0.035))
	# Ambient drift behind the panel: snow falls, embers rise.
	var embers := String(ambient.get("kind", "snow")) == "embers"
	var amb_col: Color = ambient.get("color", Color(0.82, 0.95, 1.0))
	for i in 34:
		var x := fmod(float(i) * 97.0 + t * (9.0 + float(i % 5) * 3.0), vp.x + 30.0) - 15.0
		var y := fmod(float(i) * 53.0 + t * (13.0 + float(i % 7) * 4.0), vp.y + 30.0) - 15.0
		if embers:
			y = vp.y - y
		draw_circle(Vector2(x, y), 1.2 + float(i % 3) * 0.5, Color(amb_col.r, amb_col.g, amb_col.b, 0.22))
	var p := _panel
	UiKit.draw_shadow(self, p, 24, 0.62)
	UiKit.draw_panel(self, p, overlay.get("panel", Color("#0b1219")), overlay.get("border", Color(0.92, 0.46, 0.32, 0.42)), 20, 1)
	draw_rect(Rect2(p.position.x + 20, p.position.y, p.size.x - 40, 4), overlay.get("top", Color(0.95, 0.42, 0.32, 0.95)))
	draw_rect(Rect2(p.position.x + 20, p.position.y + 4, p.size.x * 0.32, 2), overlay.get("top2", Color(0.45, 0.90, 0.62, 0.8)))
	# Header.
	var active := Seasonal.is_active()
	var season_id := String(_season.get("id", ""))
	var accent: Color = theme.get("gold", Color("#ffd166"))
	var ice: Color = theme.get("ice", Color("#9be7ff"))
	UiKit.draw_text(self, String(overlay.get("kicker", "LIMITED EVENT")), Vector2(p.position.x + 36, p.position.y + 27), 9, Color(0.72, 0.82, 0.92))
	UiKit.draw_text(self, Seasonal.event_title(season_id), Vector2(p.position.x + 34, p.position.y + 68), 40 if not _compact else 30, overlay.get("title_color", Color("#ffd8a8")))
	UiKit.draw_pill(self, Rect2(p.position.x + 36, p.position.y + 82, 92, 22), Color("#69db7c") if active else Color("#8d99ae"), 0.12, 7)
	UiKit.draw_text_center(self, "LIVE NOW" if active else "OFF SEASON", Vector2(p.position.x + 82, p.position.y + 97), 8, Color("#69db7c") if active else Color(0.62, 0.68, 0.74))
	UiKit.draw_text_right(self, Seasonal.countdown_text(season_id), Vector2(p.end.x - 164, p.position.y + 60), 11, ice if active else Color(0.48, 0.56, 0.64))
	UiKit.draw_text_right(self, Seasonal.date_range_text(season_id), Vector2(p.end.x - 164, p.position.y + 78), 9, Color(0.50, 0.62, 0.74))
	draw_line(Vector2(p.position.x + 36, p.position.y + 116), Vector2(p.end.x - 36, p.position.y + 116), Color(1, 1, 1, 0.08), 1.0)
	# Three information columns, straight from the season's data pack.
	var body_y := p.position.y + 132.0
	var col_w := (p.size.x - 72.0 - 24.0) / 3.0
	var columns: Array = overlay.get("columns", [])
	for i in mini(3, columns.size()):
		var col: Dictionary = columns[i]
		_draw_column(Rect2(p.position.x + 36 + (col_w + 12.0) * float(i), body_y, col_w, p.size.y - 232.0),
			String(col.get("kicker", "")), String(col.get("title", "")), String(col.get("body", "")),
			col.get("bullets", []), col.get("accent", accent), String(col.get("icon", "star")),
			String(col.get("note", "")))
	# CTA copy and footer.
	var cta_y := p.end.y - 66.0
	UiKit.draw_text(self, String(overlay.get("cta_live", "")) if active else String(overlay.get("cta_off", "")),
		Vector2(p.position.x + 286, cta_y), 9, Color(0.55, 0.66, 0.76))
	UiKit.draw_text_right(self, "Seasonal content is included free in v%s" % Balance.GAME_VERSION,
		Vector2(p.end.x - 36, cta_y), 8, Color(0.42, 0.52, 0.62))
	UiKit.draw_text(self, _record_text(season_id), _record_pos(), 9,
		accent if Seasonal.badge_earned(season_id) else Color(0.62, 0.72, 0.82))
	UiKit.draw_text(self, String(overlay.get("footer", "")),
		Vector2(p.position.x + 36, p.end.y - 12), 8, Color(0.44, 0.55, 0.66))

## The record line sits to the right of the ENTER button, under the CTA copy.
func _record_pos() -> Vector2:
	return Vector2(_panel.position.x + 286.0, _panel.end.y - 48.0)

## v2.4 season records: the player's local history for this season, shown on
## the hub so the badge, track, best run and Codex completion are visible
## before entering a run.
func _record_text(season_id: String) -> String:
	var prog := Seasonal.track_progress(season_id)
	var codex := Seasonal.codex_progress(season_id)
	var best := Seasonal.best_run(season_id)
	var parts: Array = []
	if Seasonal.badge_earned(season_id):
		parts.append("BADGE + TITLE EARNED")
	elif int(prog.get("total", 0)) > 0:
		parts.append("TRACK %d/%d" % [int(prog.get("done", 0)), int(prog.get("total", 0))])
	else:
		parts.append("COLLECTION CLAIMED" if Seasonal.collection_claimed(season_id) else "COLLECTION NOT YET")
	if int(best.get("wave", 0)) > 0:
		parts.append("BEST WAVE %d" % int(best.get("wave", 0)))
	parts.append("%d/%d CARDS" % [int(codex.get("found", 0)), int(codex.get("total", 0))])
	return "YOUR RECORD  /  " + "  ·  ".join(parts)

func _draw_column(r: Rect2, kicker: String, title: String, body: String, bullets: Array, accent: Color,
		icon: String, note: String) -> void:
	UiKit.draw_panel(self, r, Color(0.030, 0.040, 0.052, 0.72), Color(accent.r, accent.g, accent.b, 0.18), 12, 1)
	draw_rect(Rect2(r.position.x + 1, r.position.y + 1, r.size.x - 2, 2), Color(accent.r, accent.g, accent.b, 0.60))
	UiKit.draw_text(self, kicker, Vector2(r.position.x + 14, r.position.y + 24), 8, Color(accent.r, accent.g, accent.b, 0.9))
	UiKit.draw_wrapped(self, title, Vector2(r.position.x + 14, r.position.y + 46), r.size.x - 28, 13, Color("#f1f6fd"))
	UiKit.draw_wrapped(self, body, Vector2(r.position.x + 14, r.position.y + 88), r.size.x - 28, 9, Color(0.58, 0.68, 0.78))
	# Watermark + a field note keep the tall columns from reading as empty, but the
	# short landscape layout has no spare vertical room for them.
	if r.size.y >= 270.0:
		var art := Vector2(r.position.x + r.size.x * 0.5, r.position.y + 172.0)
		UiKit.draw_icon(self, art, 34.0, Color(accent.r, accent.g, accent.b, 0.09), icon)
		for i in 9:
			var sx := r.position.x + 18.0 + fmod(float(i) * 47.0 + t * 4.0, r.size.x - 36.0)
			var sy := r.position.y + 152.0 + fmod(float(i) * 29.0, 72.0)
			draw_circle(Vector2(sx, sy), 1.0 + float(i % 3) * 0.4, Color(0.82, 0.95, 1.0, 0.12))
		var note_y := r.end.y - 118.0
		draw_line(Vector2(r.position.x + 16, note_y), Vector2(r.position.x + 16, note_y + 34.0), Color(accent.r, accent.g, accent.b, 0.30), 2.0)
		UiKit.draw_wrapped(self, note, Vector2(r.position.x + 26, note_y + 2.0), r.size.x - 42, 9, Color(0.46, 0.57, 0.67))
	for i in bullets.size():
		var y := r.end.y - 66.0 + float(i) * 18.0
		draw_circle(Vector2(r.position.x + 18, y - 3), 2.0, Color(accent.r, accent.g, accent.b, 0.8))
		UiKit.draw_text(self, String(bullets[i]), Vector2(r.position.x + 27, y), 8, Color(0.66, 0.76, 0.86))
