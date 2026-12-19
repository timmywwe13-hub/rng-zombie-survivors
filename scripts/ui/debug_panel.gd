extends Control
## HIDDEN DEBUG PANEL - F1 toggles. F3 toggles the live counters.
## Buttons are wired to GameState / Game debug helpers for fast balance tests.

var game: Node = null
var panel: PanelContainer
var stats_label: Label
var visible_once := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiKit.get_theme()
	set_process_input(true)
	visible = false
	_build()

func setup(game_ref: Node) -> void:
	game = game_ref
	visible = false

func _build() -> void:
	panel = UiKit.panel(UiKit.PANEL, Color(1.0, 0.45, 0.25), 10, 12, 10)
	panel.position = Vector2(20, 100)
	panel.custom_minimum_size = Vector2(278, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)
	vb.add_child(UiKit.label("DEBUG PANEL  [F1]", 16, Color("#ff922b")))
	stats_label = UiKit.label("", 12, UiKit.MUTED)
	vb.add_child(stats_label)
	vb.add_child(UiKit.spacer(4))
	_add_button(vb, "+1000 Souls", func(): GameState.debug_add_souls(1000.0))
	_add_button(vb, "+10 Levels", func(): GameState.debug_grant_levels(10))
	_add_button(vb, "Skip Wave", func(): if game != null: game.debug_skip_wave())
	_add_button(vb, "Spawn Boss", func(): if game != null: game.debug_spawn_boss())
	_add_button(vb, "Give Legendary Card", func(): if game != null: game.debug_give_legendary())
	_add_button(vb, "Unlock Rebirth", func(): GameState.debug_unlock_rebirth())
	_add_button(vb, "Toggle Counters [F3]", func(): if game != null: game.debug_toggle_counters())
	_add_button(vb, "Reset Save", _reset_save)
	vb.add_child(UiKit.muted("Debug changes save immediately where relevant.", 10))

func _add_button(parent: Node, text: String, cb: Callable) -> void:
	var b := UiKit.button(text, Vector2(0, 32), Color("#ff922b"))
	b.add_theme_font_size_override("font_size", 14)
	b.pressed.connect(func(): AudioManager.play("ui"); cb.call())
	parent.add_child(b)

func _reset_save() -> void:
	SaveManager.reset_progress()
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.keycode == KEY_F1:
		visible = not visible
		if visible:
			AudioManager.play("ui")
		accept_event()
	elif event.keycode == KEY_F3:
		GameState.set_setting("show_counters", not bool(GameState.get_setting("show_counters", false)))
		AudioManager.play("ui")
		accept_event()

func _process(_delta: float) -> void:
	if not visible:
		return
	visible_once = true
	var fps := Engine.get_frames_per_second()
	stats_label.text = "FPS %d\nZombies %d   Bullets %d\nWave %d   Level %d\nSouls %s   RP %d" % [
		fps,
		game.get_zombie_count() if game != null else 0,
		game.get_bullet_count() if game != null else 0,
		int(GameState.run.get("wave", 1)),
		int(GameState.run.get("level", 1)),
		_str(GameState.souls()),
		GameState.rebirth_points(),
	]

func _str(v: float) -> String:
	return str(int(round(v)))
