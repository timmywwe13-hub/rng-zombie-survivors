extends Control
## TUTORIAL OVERLAY - a four-page illustrated briefing for first-time players.
## It is opened by the main menu, draws every visual procedurally, and never
## pauses or changes the run. `closed(start_run)` tells the menu what to do next.

signal closed(start_run: bool)

const PAGES := [
	{
		"kicker": "THE BASICS",
		"title": "MOVE. SHOOT. SURVIVE.",
		"body": "You never aim or pull the trigger. Your survivor auto-targets the nearest zombie and fires on their own.",
		"bullets": [
			["WASD / ARROWS", "Move. Gamepad left stick works too."],
			["AUTO-FIRE", "Your weapon handles all of the shooting."],
			["ESC / T", "Pause the run or cycle game speed."],
		],
		"note": "Movement is your only defense - keep circling the horde.",
		"accent": Color("#4ade80"),
		"art_tag": "LIVE ARENA",
	},
	{
		"kicker": "POWER CURVE",
		"title": "COLLECT XP. DRAFT CARDS.",
		"body": "Blue XP gems drop from every kill. Fill the bar to choose one of three upgrade cards. Stack them to break the run.",
		"bullets": [
			["XP GEMS", "Walk over them; magnet upgrades pull them in."],
			["DRAFT", "Click a card or press 1, 2, or 3."],
			["SYNERGIES", "Some upgrades combine into stronger effects."],
		],
		"note": "Rare recipes evolve. Track discoveries in the Build Codex.",
		"accent": Color("#38bdf8"),
		"art_tag": "LEVEL UP",
	},
	{
		"kicker": "META PROGRESSION",
		"title": "BANK SOULS. GET STRONGER.",
		"body": "Gold souls drop from kills, bosses, and golden zombies. They bank when the run ends - death, quit, or restart.",
		"bullets": [
			["SOULS", "Earned in a run. Banked at the end."],
			["SKILL TREE", "Spend souls on permanent ranks."],
			["KEEP IT", "Meta power survives every future run."],
		],
		"note": "If you quit mid-run, end the run to bank your souls.",
		"accent": Color("#fbbf24"),
		"art_tag": "SOUL ECONOMY",
	},
	{
		"kicker": "THE LONG GAME",
		"title": "DIE. REBIRTH. GO AGAIN.",
		"body": "Reach wave 15 to unlock Rebirth. Trade your souls and run power for Rebirth Points and permanent multipliers.",
		"bullets": [
			["REACH WAVE 15", "Unlock Rebirth from the main menu."],
			["CLAIM RP", "Souls and skill ranks reset. RP is permanent."],
			["STACK MULTIPLIERS", "Spend RP on upgrades that never reset."],
		],
		"note": "Rebirth is a fresh climb with stronger foundations.",
		"accent": Color("#fb923c"),
		"art_tag": "THE RUN LOOP",
	},
]

var _active := false
var _start_after := false
var _page := 0

var _reveal := 1.0
var _t := 0.0
var _vp := Vector2.ZERO
var _panel := Rect2()
var _art := Rect2()
var _rx := 0.0
var _rw := 0.0
var _kicker: Label
var _title: Label
var _body: Label
var _note: Label
var _page_label: Label
var _bullet_titles: Array = []
var _bullet_bodies: Array = []
var _back: Button
var _next: Button
var _skip: Button
var _compact_tut := false

func _ready() -> void:
	UiKit.setup_menu_root(self)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = UiKit.get_theme()
	z_index = 80
	set_process_input(true)
	set_process_unhandled_input(true)
	_build()
	_layout()
	hide()

func _build() -> void:
	_kicker = UiKit.label("", 9, UiKit.ACCENT_2)
	_kicker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_kicker)

	_title = UiKit.label("", 28, Color.WHITE)
	_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	_title.add_theme_constant_override("shadow_offset_x", 1)
	_title.add_theme_constant_override("shadow_offset_y", 2)
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title)

	_body = UiKit.wrapped("", 13, Color(0.68, 0.77, 0.87))
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_body)

	for i in 3:
		var bullet_title := UiKit.label("", 10, Color(0.90, 0.95, 1.0))
		bullet_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bullet_title)
		_bullet_titles.append(bullet_title)
		var bullet_body := UiKit.label("", 9, Color(0.49, 0.59, 0.70))
		bullet_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bullet_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bullet_body)
		_bullet_bodies.append(bullet_body)

	_note = UiKit.label("", 9, Color(0.64, 0.72, 0.80))
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_note)

	_page_label = UiKit.label("", 9, Color(0.46, 0.56, 0.66))
	_page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_page_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_page_label)

	_back = UiKit.button("BACK", Vector2(108, 42), UiKit.MUTED)
	_back.add_theme_font_size_override("font_size", 12)
	_back.pressed.connect(_prev_page)
	add_child(_back)

	_next = UiKit.primary_button("NEXT", UiKit.ACCENT, Vector2(168, 42))
	_next.add_theme_font_size_override("font_size", 13)
	_next.pressed.connect(_next_page)
	add_child(_next)

	_skip = Button.new()
	_skip.text = "SKIP BRIEFING"
	_skip.flat = true
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for style in ["normal", "hover", "pressed", "focus"]:
		_skip.add_theme_stylebox_override(style, StyleBoxEmpty.new())
	_skip.add_theme_font_size_override("font_size", 12 if (Mobile != null and Mobile.touch_ui) else 8)
	if Mobile != null and Mobile.touch_ui:
		# A flat 8px label is not a tap target; give it a visible pill on touch.
		_skip.flat = false
		_skip.add_theme_stylebox_override("normal", UiKit.box(Color(1, 1, 1, 0.045), Color(1, 1, 1, 0.14), 8, 1, 10, 6))
		_skip.add_theme_stylebox_override("hover", UiKit.box(Color(1, 1, 1, 0.09), Color(1, 1, 1, 0.26), 8, 1, 10, 6))
		_skip.add_theme_stylebox_override("pressed", UiKit.box(Color(1, 1, 1, 0.14), Color(1, 1, 1, 0.34), 8, 1, 10, 6))
	_skip.add_theme_color_override("font_color", Color(0.62, 0.72, 0.83) if (Mobile != null and Mobile.touch_ui) else Color(0.48, 0.58, 0.69))
	_skip.add_theme_color_override("font_hover_color", UiKit.ACCENT_2)
	_skip.add_theme_color_override("font_pressed_color", Color.WHITE)
	_skip.pressed.connect(_skip_pressed)
	add_child(_skip)

func open(start_after: bool = false) -> void:
	_start_after = start_after
	_active = true
	_page = 0
	show()
	_layout()
	_set_page(0)
	_next.grab_focus()

func _layout() -> void:
	UiKit.refresh_menu_root(self)
	var vp := UiKit.design_size()
	_vp = vp
	var pw := minf(1060.0, vp.x - 60.0)
	var ph := minf(590.0, vp.y - 50.0)
	_panel = Rect2((vp.x - pw) * 0.5, (vp.y - ph) * 0.5, pw, ph)
	_compact_tut = ph < 540.0
	var px := _panel.position.x
	var py := _panel.position.y
	if _compact_tut:
		_art = Rect2(px + 30.0, py + 70.0, 330.0, _panel.size.y - 158.0)
		_rx = px + 386.0
		_rw = _panel.size.x - 418.0
		_kicker.position = Vector2(_rx, py + 50.0)
		_kicker.size = Vector2(_rw, 18.0)
		_title.position = Vector2(_rx, py + 68.0)
		_title.size = Vector2(_rw, 40.0)
		_body.position = Vector2(_rx, py + 112.0)
		_body.size = Vector2(_rw, 60.0)
		for i in 3:
			var by := py + 182.0 + i * 52.0
			_bullet_titles[i].position = Vector2(_rx + 22.0, by)
			_bullet_titles[i].size = Vector2(_rw - 22.0, 16.0)
			_bullet_bodies[i].position = Vector2(_rx + 22.0, by + 15.0)
			_bullet_bodies[i].size = Vector2(_rw - 22.0, 30.0)
		_note.position = Vector2(_rx + 30.0, minf(py + 350.0, _panel.end.y - 96.0))
		_note.size = Vector2(_rw - 30.0, 20.0)
	else:
		_art = Rect2(px + 34.0, py + 88.0, 392.0, _panel.size.y - 174.0)
		_rx = px + 452.0
		_rw = _panel.size.x - 488.0
		_kicker.position = Vector2(_rx, py + 86.0)
		_kicker.size = Vector2(_rw, 18.0)
		_title.position = Vector2(_rx, py + 105.0)
		_title.size = Vector2(_rw, 44.0)
		_body.position = Vector2(_rx, py + 156.0)
		_body.size = Vector2(_rw, 68.0)
		for i in 3:
			var by := py + 244.0 + i * 58.0
			_bullet_titles[i].position = Vector2(_rx + 26.0, by)
			_bullet_titles[i].size = Vector2(_rw - 26.0, 18.0)
			_bullet_bodies[i].position = Vector2(_rx + 26.0, by + 16.0)
			_bullet_bodies[i].size = Vector2(_rw - 26.0, 32.0)
		_note.position = Vector2(_rx + 40.0, py + 438.0)
		_note.size = Vector2(_rw - 40.0, 20.0)
	var touch := Mobile != null and Mobile.touch_ui
	var bh := 52.0 if touch else 42.0
	var next_w := 184.0 if touch else 168.0
	var back_w := 124.0 if touch else 108.0
	var gap := 14.0 if touch else 8.0
	_page_label.position = Vector2(_panel.position.x + 34.0, _panel.end.y - 40.0)
	_page_label.size = Vector2(200.0, 22.0)
	_skip.position = Vector2(_panel.end.x - (166.0 if touch else 158.0),
		_panel.position.y + (14.0 if touch else 16.0))
	_skip.size = Vector2(150.0 if touch else 122.0, 40.0 if touch else 30.0)
	_next.position = Vector2(_panel.end.x - (26.0 + next_w if touch else 204.0), _panel.end.y - bh - 18.0)
	_next.size = Vector2(next_w, bh)
	_back.position = Vector2(_next.position.x - gap - back_w, _next.position.y)
	_back.size = Vector2(back_w, bh)

func _process(delta: float) -> void:
	_t += delta
	_reveal = minf(1.0, _reveal + delta * 4.0)
	if UiKit.design_size() != _vp:
		_layout()
	queue_redraw()

func _set_page(index: int) -> void:
	_page = clampi(index, 0, PAGES.size() - 1)
	var page: Dictionary = PAGES[_page]
	_kicker.text = String(page.kicker)
	_title.text = String(page.title)
	_body.text = String(page.body)
	for i in 3:
		var bullet: Array = page.bullets[i]
		_bullet_titles[i].text = String(bullet[0])
		_bullet_bodies[i].text = String(bullet[1])
	var touch_copy := {}
	if Mobile != null and Mobile.touch_ui:
		if _page == 0:
			touch_copy = {
				0: ["DRAG ANYWHERE", "A stick appears under your thumb. No aim needed."],
				2: ["TOP-RIGHT TAPS", "Pause the run or change game speed."],
			}
		elif _page == 1:
			touch_copy = {1: ["DRAFT", "Tap a card, or use the reroll and skip buttons."]}
	for key in touch_copy:
		var pair: Array = touch_copy[key]
		_bullet_titles[int(key)].text = String(pair[0])
		_bullet_bodies[int(key)].text = String(pair[1])
	_note.text = String(page.note)
	_page_label.text = "PAGE %d / %d" % [_page + 1, PAGES.size()]
	_back.disabled = _page == 0
	if _page == PAGES.size() - 1:
		_next.text = "START RUN" if _start_after else "CLOSE"
	else:
		_next.text = "NEXT"
	_reveal = 0.0
	queue_redraw()

func _next_page() -> void:
	if _page >= PAGES.size() - 1:
		_finish(_start_after)
	else:
		AudioManager.play("ui")
		_set_page(_page + 1)

func _prev_page() -> void:
	if _page <= 0:
		return
	AudioManager.play("ui")
	_set_page(_page - 1)

func _skip_pressed() -> void:
	_finish(false)

func _finish(start_run: bool) -> void:
	if not _active:
		return
	_active = false
	hide()
	closed.emit(start_run)
	queue_free()

func _unhandled_input(event: InputEvent) -> void:
	if not _active or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_finish(false)
		KEY_LEFT:
			get_viewport().set_input_as_handled()
			_prev_page()
		KEY_RIGHT, KEY_ENTER, KEY_SPACE:
			get_viewport().set_input_as_handled()
			_next_page()

func _draw() -> void:
	var vp := UiKit.design_size()
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0.005, 0.008, 0.013, 0.94))
	for i in 16:
		var f := float(i) / 16.0
		draw_rect(Rect2(0, vp.y * f, vp.x, vp.y / 16.0 + 1),
			Color(0.014 + f * 0.012, 0.024 + f * 0.018, 0.038 + f * 0.022, 0.45))
	var p := _panel
	UiKit.draw_shadow(self, p, 22, 0.6)
	UiKit.draw_panel(self, p, Color("#080e14"), Color(0.32, 0.76, 0.58, 0.3), 18, 1)
	var page: Dictionary = PAGES[_page]
	var accent: Color = page.accent
	draw_rect(Rect2(p.position.x + 18, p.position.y, p.size.x - 36, 3), Color(accent.r, accent.g, accent.b, 0.82))
	var a := _reveal
	UiKit.draw_text(self, "SURVIVAL BRIEFING  /  0%d" % (_page + 1), Vector2(p.position.x + 34, p.position.y + (22.0 if _compact_tut else 30.0)), 9, Color(accent.r, accent.g, accent.b, 0.75 * a))
	# Left illustration frame.
	draw_rect(_art, Color(0.025, 0.045, 0.048, 0.9))
	draw_rect(_art, Color(accent.r, accent.g, accent.b, 0.22), false, 1.0)
	for i in 13:
		draw_line(Vector2(_art.position.x, _art.position.y + i * 32), Vector2(_art.end.x, _art.position.y + i * 32), Color(1, 1, 1, 0.018), 1.0)
	for i in 11:
		draw_line(Vector2(_art.position.x + i * 40, _art.position.y), Vector2(_art.position.x + i * 40, _art.end.y), Color(1, 1, 1, 0.018), 1.0)
	_draw_art(_art.get_center(), accent)
	UiKit.draw_text(self, String(page.art_tag), Vector2(_art.position.x + 18, _art.end.y - 18), 8, Color(accent.r, accent.g, accent.b, 0.62))
	# Right rule + page dots.
	var rule1 := p.position.y + (58.0 if _compact_tut else 84.0)
	var rule2 := p.position.y + (332.0 if _compact_tut else 432.0)
	draw_line(Vector2(_rx, rule1), Vector2(p.end.x - 34, rule1), Color(1, 1, 1, 0.08), 1.0)
	draw_line(Vector2(_rx, rule2), Vector2(p.end.x - 34, rule2), Color(1, 1, 1, 0.07), 1.0)
	var dots_x := p.position.x + (260.0 if _compact_tut else 268.0)
	for i in PAGES.size():
		var filled := i == _page
		draw_circle(Vector2(dots_x + i * 18.0, p.end.y - 32.0), 3.2,
			Color(accent.r, accent.g, accent.b, 0.9) if filled else Color(1, 1, 1, 0.14))
	draw_line(Vector2(p.position.x + 34, p.end.y - 62), Vector2(p.end.x - 34, p.end.y - 62), Color(1, 1, 1, 0.06), 1.0)

func _draw_art(c: Vector2, accent: Color) -> void:
	var pulse := 0.75 + sin(_t * 2.2) * 0.08
	draw_circle(c, 128.0, Color(accent.r, accent.g, accent.b, 0.035))
	draw_circle(c, 92.0, Color(accent.r, accent.g, accent.b, 0.045))
	draw_arc(c, 92.0, 0, TAU, 64, Color(accent.r, accent.g, accent.b, 0.28), 1.0, true)
	draw_arc(c, 114.0, -1.0, 2.8, 48, Color(accent.r, accent.g, accent.b, 0.18 * pulse), 2.0, true)
	match _page:
		0:
			draw_circle(c, 24.0, Color(accent.r, accent.g, accent.b, 0.12))
			draw_arc(c, 38.0, 0, TAU, 32, Color(accent.r, accent.g, accent.b, 0.65), 2.0, true)
			draw_line(c + Vector2(-52, 0), c + Vector2(-18, 0), Color(accent.r, accent.g, accent.b, 0.8), 2.0)
			draw_line(c + Vector2(18, 0), c + Vector2(52, 0), Color(accent.r, accent.g, accent.b, 0.8), 2.0)
			draw_line(c + Vector2(0, -52), c + Vector2(0, -18), Color(accent.r, accent.g, accent.b, 0.8), 2.0)
			draw_line(c + Vector2(0, 18), c + Vector2(0, 52), Color(accent.r, accent.g, accent.b, 0.8), 2.0)
			for i in 7:
				var ang := fmod(float(i) * 2.4 + _t * 0.15, TAU)
				var pos := c + Vector2.from_angle(ang) * (150.0 + (i % 3) * 8.0)
				draw_circle(pos, 5.0, Color(0.55, 0.82, 0.62, 0.5))
				draw_circle(pos + Vector2(-2, -2), 1.2, Color(0.9, 0.25, 0.2, 0.8))
		1:
			for i in 3:
				var r := Rect2(c + Vector2(-96 + i * 66, -60 + (i % 2) * 12), Vector2(58, 88))
				draw_rect(r, Color(0.04, 0.075, 0.08, 0.95))
				draw_rect(r, Color(accent.r, accent.g, accent.b, 0.35 if i != 1 else 0.8), false, 1.5)
				draw_circle(r.position + Vector2(r.size.x * 0.5, 30), 14.0, Color(accent.r, accent.g, accent.b, 0.12))
				draw_line(r.position + Vector2(12, 54), r.position + Vector2(r.size.x - 12, 54), Color(1, 1, 1, 0.16), 1.0)
				draw_line(r.position + Vector2(12, 64), r.position + Vector2(r.size.x - 24, 64), Color(1, 1, 1, 0.1), 1.0)
		2:
			draw_circle(c, 34.0, Color(accent.r, accent.g, accent.b, 0.12))
			var pts := PackedVector2Array([c + Vector2(0, -34), c + Vector2(26, 0), c + Vector2(0, 34), c + Vector2(-26, 0)])
			draw_colored_polygon(pts, Color(accent.r, accent.g, accent.b, 0.72))
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(1, 1, 1, 0.5), 1.2)
			for i in 5:
				var ang := TAU * float(i) / 5.0 + _t * 0.12
				draw_circle(c + Vector2.from_angle(ang) * 92.0, 5.0, Color(accent.r, accent.g, accent.b, 0.25))
		3:
			for i in 3:
				var rr := 44.0 + i * 26.0
				draw_arc(c, rr, _t * (0.35 + i * 0.1), _t * (0.35 + i * 0.1) + 4.2, 40,
					Color(accent.r, accent.g, accent.b, 0.55 - i * 0.12), 2.0, true)
			draw_circle(c, 20.0, Color(accent.r, accent.g, accent.b, 0.16))
			draw_circle(c, 7.0, Color(accent.r, accent.g, accent.b, 0.8))
