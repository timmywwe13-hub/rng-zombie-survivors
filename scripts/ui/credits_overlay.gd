extends Control
## CREDITS & LINKS - attribution for the game and its bundled soundtrack.
## Add URLs in data/credits.gd; this screen adapts automatically.

signal closed

const PanelMax := Vector2(820, 480)

var _vp := Vector2.ZERO
var _panel := Rect2()
var _close_btn: Button
var _yt_btn: Button
var _mirror_btn: Button
var _reveal := 0.0
var t := 0.0

func _ready() -> void:
	UiKit.setup_menu_root(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 88
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiKit.get_theme()
	set_process_unhandled_input(true)
	_build()
	_layout()

func _build() -> void:
	_close_btn = UiKit.button("Close  [ESC]", Vector2(118, 34), UiKit.MUTED)
	_close_btn.add_theme_font_size_override("font_size", 12)
	_close_btn.pressed.connect(_close)
	add_child(_close_btn)
	_yt_btn = UiKit.button("PLAY ONLINE" if Credits.has_game_link() else "LINK COMING SOON",
		Vector2(160, 38), Color("#ff6b6b"))
	_yt_btn.add_theme_font_size_override("font_size", 11)
	_yt_btn.disabled = not Credits.has_game_link()
	_yt_btn.pressed.connect(func(): Credits.open_url(Credits.game_url()))
	add_child(_yt_btn)
	_mirror_btn = UiKit.button("MIRROR", Vector2(96, 38), UiKit.MUTED)
	_mirror_btn.add_theme_font_size_override("font_size", 10)
	_mirror_btn.visible = not Credits.mirror_url().is_empty()
	_mirror_btn.pressed.connect(func(): Credits.open_url(Credits.mirror_url()))
	add_child(_mirror_btn)

func open() -> void:
	visible = true
	_reveal = 0.0
	_layout()
	if _yt_btn != null and not _yt_btn.disabled:
		_yt_btn.grab_focus()
	elif _close_btn != null:
		_close_btn.grab_focus()
	queue_redraw()

func _layout() -> void:
	UiKit.refresh_menu_root(self)
	_vp = UiKit.design_size()
	var w := minf(PanelMax.x, _vp.x - 44.0)
	var h := minf(PanelMax.y, _vp.y - 44.0)
	_panel = Rect2((_vp.x - w) * 0.5, (_vp.y - h) * 0.5, w, h)
	if _close_btn != null:
		_close_btn.position = Vector2(_panel.end.x - 144.0, _panel.position.y + 22.0)
		_close_btn.size = Vector2(116, 34)
	if _yt_btn != null:
		_yt_btn.position = Vector2(_panel.position.x + 38.0, _panel.position.y + 196.0)
		_yt_btn.size = Vector2(160.0, 38.0)
	if _mirror_btn != null:
		_mirror_btn.position = Vector2(_panel.position.x + 206.0, _panel.position.y + 196.0)
		_mirror_btn.size = Vector2(96.0, 38.0)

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

func _close() -> void:
	AudioManager.play("ui")
	closed.emit()
	queue_free()

func _draw() -> void:
	var vp := UiKit.design_size()
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0.006, 0.010, 0.018, 0.95))
	for i in 22:
		var f := float(i) / 22.0
		draw_rect(Rect2(0, vp.y * f, vp.x, vp.y / 22.0 + 1), Color(0.016 + f * 0.020, 0.028 + f * 0.028, 0.046 + f * 0.038, 0.55))
	UiKit.draw_dot_grid(self, vp, 58.0, Color(0.66, 0.82, 1.0, 0.030))
	var p := _panel
	UiKit.draw_shadow(self, p, 24, 0.60)
	UiKit.draw_panel(self, p, Color("#0a1118"), Color(0.55, 0.82, 1.0, 0.32), 20, 1)
	draw_rect(Rect2(p.position.x + 20, p.position.y, p.size.x - 40, 3), Color(0.55, 0.88, 1.0, 0.85))
	UiKit.draw_text(self, "ATTRIBUTION  /  LINKS", Vector2(p.position.x + 38, p.position.y + 28), 9, Color(0.58, 0.74, 0.86))
	UiKit.draw_text(self, "CREDITS & LINKS", Vector2(p.position.x + 36, p.position.y + 70), 34, Color("#d8f3ff"))
	UiKit.draw_text(self, "The game, the Winterfest score, and the people who made the season possible.",
		Vector2(p.position.x + 38, p.position.y + 94), 10, Color(0.48, 0.62, 0.74))
	draw_line(Vector2(p.position.x + 38, p.position.y + 112), Vector2(p.end.x - 38, p.position.y + 112), Color(1, 1, 1, 0.07), 1.0)
	# Game link block.
	UiKit.draw_text(self, "THE GAME", Vector2(p.position.x + 38, p.position.y + 140), 9, Color(0.72, 0.62, 0.42))
	UiKit.draw_text(self, "RNG ZOMBIE SURVIVORS  -  v%s" % Balance.GAME_VERSION, Vector2(p.position.x + 38, p.position.y + 162), 16, Color("#f1f6fd"))
	UiKit.draw_text(self, "Play the current build online. Both links open in your browser.",
		Vector2(p.position.x + 38, p.position.y + 180), 9, Color(0.52, 0.64, 0.76))
	# Music block.
	draw_line(Vector2(p.position.x + 38, p.position.y + 252), Vector2(p.end.x - 38, p.position.y + 252), Color(1, 1, 1, 0.07), 1.0)
	UiKit.draw_text(self, "MUSIC", Vector2(p.position.x + 38, p.position.y + 280), 9, Color(0.72, 0.62, 0.42))
	UiKit.draw_text(self, Credits.MUSIC_TITLE, Vector2(p.position.x + 38, p.position.y + 304), 15, Color("#ffd8a8"))
	UiKit.draw_text(self, Credits.MUSIC_ARTIST, Vector2(p.position.x + 38, p.position.y + 324), 9, Color(0.56, 0.68, 0.78))
	UiKit.draw_text_right(self, "Ships with the game / loops in every run",
		Vector2(p.end.x - 38, p.position.y + 304), 8, Color(0.42, 0.54, 0.64))
	draw_line(Vector2(p.position.x + 38, p.end.y - 54), Vector2(p.end.x - 38, p.end.y - 54), Color(1, 1, 1, 0.06), 1.0)
	UiKit.draw_text(self, "All music and sound are bundled with the game; nothing streams from a third-party player.",
		Vector2(p.position.x + 38, p.end.y - 28), 8, Color(0.42, 0.52, 0.62))
	UiKit.draw_text_right(self, "THANK YOU FOR PLAYING", Vector2(p.end.x - 38, p.end.y - 28), 8, Color(0.62, 0.54, 0.42))
