extends Control
## THE SURVIVOR LOBBY (v1.7) - the main menu rebuilt as a hub rather than a
## poster. A persistent nav rail swaps four panes in place (PLAY, PREP,
## RECORDS, OPTIONS), a right-hand briefing panel always answers "what does the
## next run look like", and every control is reachable from one screen.
## Everything is drawn procedurally; no image assets are used.

const SettingsScene := preload("res://scenes/settings_menu.tscn")
const MenuIconScript := preload("res://scripts/ui/menu_icon.gd")
const TutorialOverlayScript := preload("res://scripts/ui/tutorial_overlay.gd")
const CodexOverlayScript := preload("res://scripts/ui/codex_overlay.gd")
const EventOverlayScript := preload("res://scripts/ui/event_overlay.gd")
const CreditsOverlayScript := preload("res://scripts/ui/credits_overlay.gd")
const ProfileOverlayScript := preload("res://scripts/ui/profile_overlay.gd")
const LivingGameOverlayScript := preload("res://scripts/ui/living_game_overlay.gd")
const OnlineOverlayScript := preload("res://scripts/ui/online_overlay.gd")
const PartyOverlayScript := preload("res://scripts/ui/party_overlay.gd")

## Pages in rail order. Index is the keyboard shortcut (1-4).
const PAGES := ["play", "prep", "records", "options"]
const PAGE_TITLES := ["PLAY", "PREP", "RECORDS", "OPTIONS"]
const PAGE_ICONS := ["play", "shield", "star", "settings"]
## Winterfest page accents: spruce, holly, gold, ice. Kept apart from UiKit's
## survival palette so the lobby can dress for the season without repainting
## the arena, where colour is a gameplay cue.
const PAGE_COLORS := ["#4ee0a2", "#ff7b85", "#ffd479", "#a8c6dc"]
const PAGE_KICKERS := ["SURVIVOR LOBBY", "LOADOUT", "CAREER", "ACCESS & AUDIO"]

## The lobby's Winterfest dressing. Every one of these is a menu-only colour:
## a card must read the same in July as it does in December.
const XMAS_NIGHT := Color("#05130e")
const XMAS_DEEP := Color("#081c14")
const XMAS_PANEL := Color("#0a2118")
const XMAS_PANEL_2 := Color("#112c21")
const XMAS_BORDER := Color("#2b4a3a")
const XMAS_RED := Color("#e5484d")
const XMAS_GREEN := Color("#3ddc97")
const XMAS_GOLD := Color("#f2c14e")
const XMAS_ICE := Color("#cfe9ff")
const XMAS_PINE := Color("#16372a")
const PAGE_BLURBS := [
	"Infinite waves. Random cards. Permanent power.",
	"Pick a path before the horde arrives.",
	"Everything you have survived so far.",
	"Play muted, one-handed, and colourblind-safe.",
]

## Row heights, in design units, per page. Cards fill these rows in order.
const PAGE_ROWS := {
	"play": [92.0, 78.0, 46.0, 62.0],
	"prep": [92.0, 78.0, 78.0],
	"records": [78.0],
	"options": [56.0, 74.0, 74.0, 74.0, 74.0],
}

var page := 0
var t := 0.0
var _vp := Vector2.ZERO
var _compact := false
var _dirty := true

# Chrome geometry, recomputed by _layout().
var _rail_x := 24.0
var _rail_w := 170.0
var _content_x := 0.0
var _content_w := 0.0
var _cards_y := 0.0
var _side_rect := Rect2()
var _play_rect := Rect2()

var buttons: Array = []
var nav_buttons: Array = []
var cards: Dictionary = {}
var sub_labels: Dictionary = {}
var decor: Array = []
var _briefing: Dictionary = {}
var _history: Array = []
var _settings_snapshot := ""
## The Threat card is the only way to pick the next run's difficulty, and for
## most of a save's life there is nothing to pick: T0 is the only unlocked tier
## until an Act IV clear opens T1. A blocked click used to raise a notification
## the lobby never draws, so the card looked broken. These two carry the reason
## onto the card itself instead.
var _threat_msg := ""
var _threat_msg_timer: Timer = null

var settings_overlay: Control = null
var tutorial_overlay: Control = null
var codex_overlay: Control = null
var event_overlay: Control = null
var credits_overlay: Control = null
var profile_overlay: Control = null
var event_button: Button = null
var credits_button: Button = null
var awards_button: Button = null
var living_overlay: Control = null
var online_overlay: Control = null
var party_overlay: Control = null

func _ready() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	UiKit.setup_menu_root(self)
	theme = UiKit.get_theme()
	_build()
	_layout()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77123
	for i in 64:
		decor.append({
			"x": rng.randf(), "y": rng.randf(), "r": rng.randf_range(0.8, 2.8),
			"speed": rng.randf_range(0.006, 0.040), "phase": rng.randf() * TAU,
			# Which Winterfest colour this flake carries: gold, holly or spruce.
			"tint": rng.randi_range(0, 2),
		})
	set_process_unhandled_input(true)
	if AudioManager.has_method("play"):
		_click()

## ---------------------------------------------------------------------------
## BUILD
## ---------------------------------------------------------------------------
func _build() -> void:
	for i in PAGES.size():
		var b := _make_nav_button(i)
		add_child(b)
		nav_buttons.append(b)

	# --- PLAY ---------------------------------------------------------------
	var play := _make_play_card()
	_add_card("play", play, "play", ["play"])
	buttons.append(play)
	cards["tutorial"] = _add_card("tutorial", _make_card("HOW TO PLAY",
		"CONTROLS, SOULS & REBIRTH", "book", XMAS_ICE, _on_tutorial_pressed), "tutorial", ["play"])
	cards["codex"] = _add_card("codex", _make_card("BUILD CODEX",
			"SYNERGIES, PATHS & DISCOVERY", "card", XMAS_GOLD, _open_codex), "codex", ["play"])
	# v1.7 quick access: the three switches a returning player actually flips,
	# one click from the play page instead of three menus deep.
	cards["quick_motion"] = _add_card("quick_motion",
		_make_chip("reduced_motion", "MOTION", XMAS_ICE), "quick_motion", ["play"])
	cards["quick_signal"] = _add_card("quick_signal",
		_make_chip("signal_mode", "SIGNAL", XMAS_GOLD), "quick_signal", ["play"])
	cards["quick_text"] = _add_card("quick_text",
		_make_chip("ui_scale", "TEXT", XMAS_GREEN), "quick_text", ["play"])

	# --- PREP ---------------------------------------------------------------
	var start := _make_start_card()
	_add_card("start", start, "start", ["prep"])
	cards["threat"] = _add_card("threat", _make_card("THREAT",
		"THREAT 0 - CALM", "danger", XMAS_RED, _cycle_threat), "threat", ["prep"])
	cards["threat"].tooltip_text = "Threat ladder: the difficulty of your next run. Clear Act IV at T%d to unlock the next tier." % int(
		SaveManager.data.get("descent", {}).get("threat_unlocked", 0))
	_add_threat_arrows(cards["threat"])
	cards["daily"] = _add_card("daily", _make_card("DAILY DESCENT",
		"ONE FIXED ROUTE - GLOBAL", "star", XMAS_ICE, _start_daily), "daily", ["play"])
	# Online ladder + cloud save (Supabase). Sits on PLAY so it is one click from
	# the lobby; the panel is fully non-blocking when offline.
	cards["online"] = _add_card("online", _make_card("ONLINE LADDER",
		"GLOBAL LADDER & CLOUD SAVE", "star", XMAS_GREEN, _open_online), "online", ["play"])
	# v2.2: two-player online co-op (Supabase Realtime rooms).
	cards["coop"] = _add_card("coop", _make_card("PARTY CO-OP",
		"PLAY WITH A FRIEND - ROOM CODE", "revive", XMAS_ICE, _open_party), "coop", ["play"])
	cards["tree"] = _add_card("tree", _make_card("SKILL TREE",
		"SPEND SOULS TO BEGIN", "star", XMAS_ICE, _open_tree), "tree", ["prep"])
	cards["rebirth"] = _add_card("rebirth", _make_card("REBIRTH & PACTS",
		"RESET FOR PERMANENT POWER", "revive", XMAS_GOLD, _open_rebirth), "rebirth", ["prep"])
	var featured := Seasonal.featured()
	cards["event_card"] = _add_card("event_card", _make_card(String(featured.get("name", "EVENT")).to_upper(),
		"SEASONAL EVENT", String(featured.get("icon", "snow")), XMAS_ICE, _open_event), "event_card", ["prep"])
	cards["tutorial2"] = _add_card("tutorial2", _make_card("HOW TO PLAY",
		"THE 60-SECOND BRIEFING", "book", XMAS_ICE, _on_tutorial_pressed), "tutorial2", ["prep"])

	# --- RECORDS ------------------------------------------------------------
	cards["profile"] = _add_card("profile", _make_card("PROFILE",
		"BADGES, DISCOVERY, TOTALS", "level", XMAS_GOLD, _open_awards), "profile", ["records"])
	cards["codex2"] = _add_card("codex2", _make_card("BUILD CODEX",
		"EVERY CARD YOU HAVE MET", "card", XMAS_GOLD, _open_codex), "codex2", ["records"])
	# v2.0: the offline living-game tools - save backup, challenge codes and the
	# local Daily archive. RECORDS is where records live, so the door is here.
	cards["living"] = _add_card("living", _make_card("LIVING GAME",
		"BACKUP, CODES & DAILY ARCHIVE", "star", XMAS_GOLD, _open_living), "living", ["records"])

	# --- OPTIONS ------------------------------------------------------------
	cards["loud"] = _add_card("loud", _make_card("LOUD", "FULL MIX", "soul", XMAS_GOLD,
		func(): _set_audio("loud")), "loud", ["options"])
	cards["standard"] = _add_card("standard", _make_card("STANDARD", "BALANCED MIX", "level", XMAS_GREEN,
		func(): _set_audio("standard")), "standard", ["options"])
	cards["quiet"] = _add_card("quiet", _make_card("QUIET", "NIGHT MIX", "shield", XMAS_ICE,
		func(): _set_audio("quiet")), "quiet", ["options"])
	cards["motion"] = _add_card("motion", _make_toggle_card("REDUCED MOTION",
		"reduced_motion", "SHAKE, FLASHES & AMBIENCE", "slow", XMAS_ICE), "motion", ["options"])
	cards["signal"] = _add_card("signal", _make_toggle_card("SIGNAL MODE",
		"signal_mode", "LABELS INSTEAD OF COLOUR ONLY", "danger", XMAS_GOLD), "signal", ["options"])
	cards["contrast"] = _add_card("contrast", _make_toggle_card("HIGH CONTRAST",
		"high_contrast", "THICKER, BRIGHTER OUTLINES", "eye", XMAS_ICE), "contrast", ["options"])
	cards["sounds"] = _add_card("sounds", _make_toggle_card("UI SOUNDS",
		"ui_sounds", "CLICKS & PAGE TICKS", "bell", XMAS_GREEN), "sounds", ["options"])
	cards["text"] = _add_card("text", _make_textscale_card(), "text", ["options"])
	cards["flourish"] = _add_card("flourish", _make_toggle_card("FLOURISHES",
		"flourishes", "BOSS & WAVE BANNERS", "bell", XMAS_GOLD), "flourish", ["options"])
	cards["lowend"] = _add_card("lowend", _make_toggle_card("LOW-END MODE",
		"low_end_mode", "FEWER BODIES, SAME WAVES", "speed", XMAS_GREEN), "lowend", ["options"])
	cards["settings"] = _add_card("settings", _make_card("ALL SETTINGS",
		"AUDIO · DISPLAY · CONTROLS", "settings", Color(0.56, 0.68, 0.72), _open_settings), "settings", ["options"])
	cards["credits"] = _add_card("credits", _make_card("MUSIC & CREDITS",
		"TRACK, LINKS, THANKS", "collect", XMAS_ICE, _open_credits), "credits", ["options"])
	cards["quit"] = _add_card("quit", _make_card("QUIT", "RETURN TO DESKTOP", "power", XMAS_RED,
		func(): _click(); get_tree().quit()), "quit", ["options"])

	# Persistent side-panel tile: the seasonal event never hides behind a page.
	event_button = _make_event_button()
	add_child(event_button)
	awards_button = _make_text_link("PROFILE %d/%d" % [GameState.achievements().size(), AchievementDatabase.count()],
		Color(0.72, 0.62, 0.38), _open_awards)
	add_child(awards_button)
	credits_button = _make_text_link("MUSIC & CREDITS", Color(0.42, 0.58, 0.70), _open_credits)
	add_child(credits_button)

	_refresh_all_copy()
	_apply_contrast()
	_settings_snapshot = _settings_fingerprint()
	GameState.settings_changed.connect(_on_settings_changed)
	_set_page(0, false)
	play.grab_focus()
	GameState.selected_threat = clampi(
		int(SaveManager.data.get("descent", {}).get("threat_selected", 0)), 0,
		int(SaveManager.data.get("descent", {}).get("threat_unlocked", 0)))
	_refresh_all_copy()

func _add_card(id: String, b: Button, _key: String, pages: Array) -> Button:
	add_child(b)
	b.set_meta("pages", pages)
	cards[id] = b
	return b

## ---------------------------------------------------------------------------
## CARD CONSTRUCTION
## ---------------------------------------------------------------------------
func _base_card(min_size: Vector2, color: Color, callback: Callable) -> Button:
	var b := Button.new()
	b.text = ""
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.clip_contents = true
	b.add_theme_stylebox_override("normal", UiKit.box(Color(XMAS_PANEL.r, XMAS_PANEL.g, XMAS_PANEL.b, 0.95), Color(XMAS_BORDER.r, XMAS_BORDER.g, XMAS_BORDER.b, 0.80), 14, 1, 0, 0))
	b.add_theme_stylebox_override("hover", UiKit.box(Color(XMAS_PANEL_2.r, XMAS_PANEL_2.g, XMAS_PANEL_2.b, 0.99), Color(color.r, color.g, color.b, 0.90), 14, 1, 0, 0))
	b.add_theme_stylebox_override("pressed", UiKit.box(Color(color.r * 0.16, color.g * 0.16, color.b * 0.16, 0.99), color, 14, 2, 0, 0))
	b.add_theme_stylebox_override("focus", UiKit.box(Color.TRANSPARENT, Color(color.r, color.g, color.b, 0.95), 14, 2, 0, 0))
	if callback.is_valid():
		b.pressed.connect(callback)
	b.set_meta("accent", color)
	var bar := ColorRect.new()
	bar.color = Color(color.r, color.g, color.b, 0.82)
	bar.anchor_bottom = 1.0
	bar.offset_right = 3.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(bar)
	# A second hairline in gold along the right edge reads as a wrapped present.
	# Anchors are left alone on purpose: a ColorRect child defaults to filling
	# its parent, and stretching anchors make a Button override the child's
	# size after _ready(), so the strip is positioned on resize instead.
	var trim := ColorRect.new()
	trim.name = "Trim"
	trim.color = Color(XMAS_GOLD.r, XMAS_GOLD.g, XMAS_GOLD.b, 0.10)
	trim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(trim)
	b.resized.connect(func():
		var t: ColorRect = b.get_node_or_null("Trim")
		if t != null:
			t.position = Vector2(b.size.x - 1.0, 1.0)
			t.size = Vector2(1.0, maxf(0.0, b.size.y - 2.0)))
	return b

func _make_card(title: String, subtitle: String, icon_name: String, color: Color,
		callback: Callable) -> Button:
	var b := _base_card(Vector2(320, 78), color, callback)
	var ico := MenuIconScript.new()
	ico.icon_name = icon_name
	ico.icon_color = color
	ico.icon_radius = 8.0
	ico.show_disc = true
	ico.position = Vector2(18, 21)
	ico.size = Vector2(24, 24)
	b.add_child(ico)
	var title_label := UiKit.label(title, 12, Color(0.92, 0.96, 1.0))
	title_label.name = "Title"
	title_label.position = Vector2(54, 16)
	title_label.size = Vector2(250, 17)
	title_label.clip_text = true
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(title_label)
	var sub := UiKit.label(subtitle, 8, Color(0.52, 0.62, 0.74))
	sub.name = "Subtitle"
	sub.position = Vector2(54, 38)
	sub.size = Vector2(250, 15)
	sub.clip_text = true
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(sub)
	return b

func _make_toggle_card(title: String, key: String, subtitle: String,
		icon_name: String, color: Color) -> Button:
	var b := _make_card(title, subtitle, icon_name, color, func(): _toggle(key))
	b.set_meta("toggle_key", key)
	var pill := ColorRect.new()
	pill.name = "Pill"
	pill.color = Color(0.35, 0.85, 0.55, 0.9)
	pill.anchor_left = 1.0
	pill.anchor_right = 1.0
	pill.anchor_top = 0.0
	pill.anchor_bottom = 0.0
	pill.offset_left = -46.0
	pill.offset_right = -16.0
	pill.offset_top = 15.0
	pill.offset_bottom = 19.0
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(pill)
	var state := UiKit.label("OFF", 8, Color(0.55, 0.64, 0.75))
	state.name = "State"
	state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	state.anchor_left = 1.0
	state.anchor_right = 1.0
	state.offset_left = -76.0
	state.offset_right = -16.0
	state.offset_top = 24.0
	state.offset_bottom = 38.0
	state.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(state)
	sub_labels[key] = b.get_node("Subtitle")
	return b

func _make_chip(key: String, label: String, color: Color) -> Button:
	var b := _base_card(Vector2(200, 46), color, func(): _toggle_chip(key))
	b.add_theme_stylebox_override("normal", UiKit.box(Color(1, 1, 1, 0.024), Color(1, 1, 1, 0.07), 9, 1, 0, 0))
	b.add_theme_stylebox_override("focus", UiKit.box(Color.TRANSPARENT, Color(color.r, color.g, color.b, 0.85), 9, 2, 0, 0))
	b.set_meta("chip_key", key)
	var dot := ColorRect.new()
	dot.name = "Dot"
	dot.color = Color(color.r, color.g, color.b, 0.85)
	dot.position = Vector2(12, 17)
	dot.size = Vector2(5, 5)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(dot)
	var lbl := UiKit.label(label, 9, Color(0.66, 0.76, 0.88))
	lbl.name = "ChipLabel"
	lbl.position = Vector2(24, 8)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(lbl)
	var value := UiKit.label("", 8, Color(0.52, 0.62, 0.74))
	value.name = "ChipValue"
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.anchor_left = 1.0
	value.anchor_right = 1.0
	value.offset_left = -84.0
	value.offset_right = -12.0
	value.offset_top = 9.0
	value.offset_bottom = 22.0
	value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(value)
	return b

func _make_textscale_card() -> Button:
	var b := _make_card("TEXT SIZE", "", "level", XMAS_GREEN, func(): _cycle_text_scale())
	b.set_meta("textscale", true)
	sub_labels["ui_scale"] = b.get_node("Subtitle")
	return b

func _make_start_card() -> Button:
	var b := _base_card(Vector2(320, 92), XMAS_GREEN, _start_run)
	var ico := MenuIconScript.new()
	ico.icon_name = "play"
	ico.icon_color = XMAS_GREEN
	ico.icon_radius = 11.0
	ico.show_disc = false
	ico.position = Vector2(22, 26)
	ico.size = Vector2(32, 32)
	b.add_child(ico)
	var title := UiKit.label("BEGIN RUN", 22, Color.WHITE)
	title.position = Vector2(70, 20)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(title)
	var sub := UiKit.label("ENTER THE HORDE", 9, Color(0.66, 0.92, 0.74))
	sub.name = "Subtitle"
	sub.position = Vector2(72, 52)
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(sub)
	b.set_meta("hero", true)
	return b

func _make_play_card() -> Button:
	var b := _base_card(Vector2(330, 92), XMAS_GREEN, _on_play_pressed)
	b.add_theme_stylebox_override("normal", UiKit.box(Color("#0d3524"), Color(XMAS_GOLD.r, XMAS_GOLD.g, XMAS_GOLD.b, 0.55), 16, 2, 0, 0))
	b.add_theme_stylebox_override("hover", UiKit.box(Color("#14523a"), XMAS_GOLD, 16, 2, 0, 0))
	b.add_theme_stylebox_override("pressed", UiKit.box(Color("#08251a"), XMAS_GREEN, 16, 2, 0, 0))
	b.add_theme_stylebox_override("focus", UiKit.box(Color.TRANSPARENT, Color(XMAS_ICE.r, XMAS_ICE.g, XMAS_ICE.b, 0.95), 16, 2, 0, 0))
	var shine := ColorRect.new()
	shine.color = Color(XMAS_GOLD.r, XMAS_GOLD.g, XMAS_GOLD.b, 0.35)
	shine.position = Vector2(18, 1)
	shine.size = Vector2(240, 1)
	shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(shine)
	var ico := MenuIconScript.new()
	ico.icon_name = "play"
	ico.icon_color = XMAS_GOLD
	ico.icon_radius = 13.0
	ico.show_disc = false
	ico.position = Vector2(24, 28)
	ico.size = Vector2(36, 36)
	b.add_child(ico)
	var title := UiKit.label("PLAY", 30, Color.WHITE)
	title.position = Vector2(76, 16)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(title)
	var sub := UiKit.label("ENTER THE HORDE", 9, Color(XMAS_GOLD.r, XMAS_GOLD.g, XMAS_GOLD.b, 0.88))
	sub.position = Vector2(78, 56)
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(sub)
	var hint := UiKit.label("ENTER", 8, Color(0.62, 0.78, 0.66))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.anchor_left = 1.0
	hint.anchor_right = 1.0
	hint.offset_left = -90.0
	hint.offset_right = -20.0
	hint.offset_top = 40.0
	hint.offset_bottom = 52.0
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if Mobile != null and Mobile.touch_ui:
		hint.visible = false
	b.add_child(hint)
	b.set_meta("hero", true)
	return b

func _make_nav_button(index: int) -> Button:
	var color := Color(PAGE_COLORS[index])
	var b := Button.new()
	b.text = ""
	b.custom_minimum_size = Vector2(170, 58)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.clip_contents = true
	b.add_theme_stylebox_override("normal", UiKit.box(Color.TRANSPARENT, Color.TRANSPARENT, 10, 0, 0, 0))
	b.add_theme_stylebox_override("hover", UiKit.box(Color(1, 1, 1, 0.035), Color(1, 1, 1, 0.09), 10, 1, 0, 0))
	b.add_theme_stylebox_override("pressed", UiKit.box(Color(color.r, color.g, color.b, 0.10), color, 10, 1, 0, 0))
	b.add_theme_stylebox_override("focus", UiKit.box(Color.TRANSPARENT, Color(color.r, color.g, color.b, 0.72), 10, 1, 0, 0))
	b.pressed.connect(func(): _set_page(index))
	b.set_meta("accent", color)
	b.set_meta("index", index)
	var marker := ColorRect.new()
	marker.name = "Marker"
	marker.color = color
	marker.anchor_bottom = 1.0
	marker.offset_right = 3.0
	marker.offset_top = 8.0
	marker.offset_bottom = -8.0
	marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marker.modulate.a = 0.0
	b.add_child(marker)
	var ico := MenuIconScript.new()
	ico.icon_name = PAGE_ICONS[index]
	ico.icon_color = color
	ico.icon_radius = 7.0
	ico.show_disc = true
	ico.position = Vector2(16, 18)
	ico.size = Vector2(22, 22)
	b.add_child(ico)
	var lbl := UiKit.label(PAGE_TITLES[index], 12, Color(0.68, 0.77, 0.88))
	lbl.name = "Title"
	lbl.position = Vector2(48, 12)
	lbl.size = Vector2(100, 18)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(lbl)
	var key := UiKit.label(str(index + 1), 8, Color(0.34, 0.42, 0.52))
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	key.anchor_left = 1.0
	key.anchor_right = 1.0
	key.offset_left = -34.0
	key.offset_right = -14.0
	key.offset_top = 13.0
	key.offset_bottom = 25.0
	key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(key)
	return b

func _make_text_link(text: String, color: Color, callback: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 8)
	b.add_theme_color_override("font_color", color)
	b.add_theme_color_override("font_hover_color", color.lightened(0.35))
	b.add_theme_stylebox_override("normal", UiKit.box(Color.TRANSPARENT, Color.TRANSPARENT, 6, 0, 0, 0))
	b.add_theme_stylebox_override("hover", UiKit.box(Color(1, 1, 1, 0.035), Color(1, 1, 1, 0.10), 6, 1, 0, 0))
	b.add_theme_stylebox_override("focus", UiKit.box(Color.TRANSPARENT, Color(color.r, color.g, color.b, 0.60), 6, 1, 0, 0))
	b.pressed.connect(callback)
	return b

func _make_event_button() -> Button:
	var b := Button.new()
	b.text = ""
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var live := Seasonal.is_active()
	var featured := Seasonal.featured()
	var theme: Dictionary = featured.get("theme", {})
	var accent: Color = theme.get("gold", XMAS_GOLD) if live else Color("#7d8f9c")
	var ice: Color = theme.get("ice", XMAS_ICE)
	var red: Color = theme.get("red", XMAS_RED)
	b.add_theme_stylebox_override("normal", UiKit.box(Color(0.10, 0.055, 0.035, 0.94), Color(accent.r, accent.g, accent.b, 0.55), 10, 1, 0, 0))
	b.add_theme_stylebox_override("hover", UiKit.box(Color(0.19, 0.09, 0.045, 0.99), accent, 10, 1, 0, 0))
	b.add_theme_stylebox_override("pressed", UiKit.box(Color(0.07, 0.035, 0.02, 1.0), accent, 10, 2, 0, 0))
	b.add_theme_stylebox_override("focus", UiKit.box(Color.TRANSPARENT, Color(ice.r, ice.g, ice.b, 0.9), 10, 2, 0, 0))
	b.pressed.connect(_open_event)
	var dot := ColorRect.new()
	dot.color = red if live else Color(0.55, 0.62, 0.70, 1.0)
	dot.position = Vector2(12, 13)
	dot.size = Vector2(5, 5)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(dot)
	var title := UiKit.label(Seasonal.event_title(String(featured.get("id", ""))), 10, Color("#ffe0a3")) if live else UiKit.label(String(featured.get("name", "EVENT")).to_upper(), 10, Color(0.72, 0.78, 0.84))
	title.position = Vector2(24, 5)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(title)
	var sub := UiKit.label("LIVE  ·  %s" % Seasonal.countdown_text() if live else String(featured.get("returns", "")), 7, Color(accent.r, accent.g, accent.b, 0.80) if live else Color(0.48, 0.55, 0.62))
	sub.position = Vector2(24, 19)
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(sub)
	return b

## ---------------------------------------------------------------------------
## PAGE SWITCHING
## ---------------------------------------------------------------------------
## Every card's copy is derived from a setting, and settings can change from a
## screen that is not this one (the pause menu, the harness). Watching the
## values instead of the call sites keeps the pane honest without refreshing on
## every volume-slider tick.
const TOGGLE_KEYS := ["reduced_motion", "signal_mode", "flourishes",
	"low_end_mode", "high_contrast", "ui_sounds"]


func _settings_values() -> Dictionary:
	var out := {}
	for key in TOGGLE_KEYS:
		out[key] = bool(GameState.get_setting(key, false))
	out["ui_scale"] = GameState.ui_text_scale()
	out["audio_preset"] = GameState.audio_preset()
	return out


func _settings_fingerprint() -> String:
	return var_to_str(_settings_values())


func _on_settings_changed() -> void:
	var now := _settings_fingerprint()
	if now == _settings_snapshot:
		return
	_settings_snapshot = now
	_apply_contrast()
	_refresh_all_copy()
	_repaint_stale_toggles()


## _refresh_all_copy() rebuilds headlines, chips and stat readouts but not the
## toggle subtitles. A switch flipped outside this screen (the pause menu's
## Comfort & Access page, a query setting, the harness, the next run's fresh
## load) used to leave the card saying "OFF" while the setting was on.
##
## The check reads the subtitle's own first word instead of diffing snapshots
## on purpose: several screens call set_access() for every toggle on every
## refresh, so a snapshot always moves, and the first word is the only evidence
## of what the card currently *says*. Matching "ON" as a substring would also
## be wrong - "LABELS INSTEAD OF COLOUR ONLY" contains one whenever it is off.
func _repaint_stale_toggles() -> void:
	for key in TOGGLE_KEYS:
		var sub: Label = sub_labels.get(key, null)
		if sub == null:
			continue
		var said_on := String(sub.text).strip_edges().split(" ", false)[0] == "ON"
		if said_on != bool(GameState.get_setting(key, false)):
			set_toggle_copy(key)


func _set_page(index: int, announce: bool = true, focus: bool = false) -> void:
	var next := clampi(index, 0, PAGES.size() - 1)
	if announce and next != page:
		_click()
	page = next
	_update_nav_colors()
	_dirty = true
	_layout()
	_update_card_visibility()
	# Keyboard paging must carry focus into the new pane. Without this the
	# focused button is one you just hid, so Enter and the arrows do nothing.
	if focus:
		_focus_first()

func _update_card_visibility() -> void:
	var name_now: String = PAGES[page]
	for id in cards:
		var b: Button = cards[id]
		var pages: Array = b.get_meta("pages", [])
		b.visible = name_now in pages
	if event_button != null:
		event_button.visible = not _compact
	if awards_button != null:
		awards_button.visible = not _compact
	if credits_button != null:
		credits_button.visible = not _compact

func _update_nav_colors() -> void:
	for i in nav_buttons.size():
		var b: Button = nav_buttons[i]
		var marker := b.get_node_or_null("Marker") as ColorRect
		if marker != null:
			marker.modulate.a = 1.0 if i == page else 0.0
		var lbl := b.get_node_or_null("Title") as Label
		if lbl != null:
			lbl.add_theme_color_override("font_color",
				Color(0.95, 0.98, 1.0) if i == page else Color(0.63, 0.73, 0.85))

## ---------------------------------------------------------------------------
## LAYOUT
## ---------------------------------------------------------------------------
const CARD_ROWS := {
	"play": [["play"], ["tutorial", "codex", "daily"], ["quick_motion", "quick_signal", "quick_text"], ["online", "coop"]],
	"prep": [["start"], ["threat", "tree", "rebirth"], ["event_card", "tutorial2"]],
	"records": [["profile", "codex2"]],
	"options": [
		["loud", "standard", "quiet"], ["motion", "signal", "contrast"],
		["text", "flourish", "sounds"], ["lowend", "settings"], ["credits", "quit"],
	],
}

func _layout() -> void:
	UiKit.refresh_menu_root(self)
	var vp := UiKit.design_size()
	if vp == _vp and not _dirty:
		return
	_vp = vp
	_dirty = false
	_compact = Mobile != null and (Mobile.touch_ui or vp.x < 1080.0 or vp.y < 640.0)
	if _compact:
		_layout_compact(vp)
	else:
		_layout_desktop(vp)
	_apply_text_scale()
	_update_card_visibility()

func _layout_desktop(vp: Vector2) -> void:
	_rail_x = 22.0
	_rail_w = 172.0 if vp.x >= 1220.0 else 154.0
	var nav_h := 56.0
	for i in nav_buttons.size():
		var b: Button = nav_buttons[i]
		b.position = Vector2(_rail_x, 100.0 + i * (nav_h + 6.0))
		b.custom_minimum_size = Vector2(_rail_w, nav_h)
		b.size = Vector2(_rail_w, nav_h)
		var lbl := b.get_node_or_null("Title") as Label
		if lbl != null:
			lbl.size = Vector2(_rail_w - 62.0, 18.0)
	var side_w := clampf(vp.x * 0.236, 264.0, 322.0)
	_side_rect = Rect2(vp.x - 22.0 - side_w, 100.0, side_w, vp.y - 100.0 - 54.0)
	_content_x = _rail_x + _rail_w + 22.0
	_content_w = _side_rect.position.x - 26.0 - _content_x
	var y := _place_cards(vp, 158.0)
	var name_now: String = PAGES[page]
	if name_now == "records":
		y = maxf(y, vp.y - 54.0 - 78.0)
		_place_cards(vp, y)
	if event_button != null:
		event_button.position = Vector2(_side_rect.position.x + 12.0, _side_rect.end.y - 76.0)
		event_button.size = Vector2(_side_rect.size.x - 24.0, 56.0)
	var rail_bottom := 100.0 + nav_buttons.size() * 62.0 + 6.0
	if awards_button != null:
		awards_button.position = Vector2(_rail_x, rail_bottom + 86.0)
		awards_button.size = Vector2(_rail_w, 20)
	if credits_button != null:
		credits_button.position = Vector2(_rail_x, rail_bottom + 108.0)
		credits_button.size = Vector2(_rail_w, 20)

func _place_cards(_vp: Vector2, start_y: float) -> float:
	var name_now: String = PAGES[page]
	var rows: Array = CARD_ROWS.get(name_now, [])
	var heights: Array = PAGE_ROWS.get(name_now, [78.0])
	var gap := 12.0
	var y := start_y
	var half := (_content_w - gap) * 0.5
	var third := (_content_w - gap * 2.0) / 3.0
	for r in rows.size():
		var ids: Array = rows[r]
		var row_h: float = heights[r] if r < heights.size() else 78.0
		var span := ids.size()
		var w := _content_w if span <= 1 else (half if span == 2 else third)
		for c in span:
			var card := _card_node(String(ids[c]))
			if card == null:
				continue
			card.position = Vector2(_content_x + c * (w + gap), y)
			# Minimum first: assigning size while the old minimum is still larger
			# silently clamps it, which is how one card kept its 320px build width.
			card.custom_minimum_size = Vector2(w, row_h)
			card.size = Vector2(w, row_h)
			if String(ids[c]) == "play":
				_play_rect = Rect2(card.position, card.size)
		y += row_h + gap
	return y

func _card_node(id: String) -> Button:
	var n = cards.get(id, null)
	if n is Button:
		return n
	return null

func _layout_compact(vp: Vector2) -> void:
	var pad := 14.0
	var nav_w := (vp.x - pad * 2.0) / float(maxi(1, nav_buttons.size()))
	for i in nav_buttons.size():
		var b: Button = nav_buttons[i]
		b.position = Vector2(pad + i * nav_w, 60.0)
		b.custom_minimum_size = Vector2(nav_w - 4.0, 44.0)
		b.size = Vector2(nav_w - 4.0, 44.0)
		var lbl := b.get_node_or_null("Title") as Label
		if lbl != null:
			lbl.position = Vector2(8, 13)
			lbl.size = Vector2(nav_w - 22.0, 18.0)
	_content_x = pad
	_content_w = vp.x - pad * 2.0
	_side_rect = Rect2()
	var rows: Array = CARD_ROWS.get(PAGES[page], [])
	var y := 120.0
	for row in rows:
		for id in row:
			var card := _card_node(String(id))
			if card == null:
				continue
			var h := 76.0 if String(id) in ["play", "start"] else 62.0
			card.position = Vector2(_content_x, y)
			card.custom_minimum_size = Vector2(_content_w, h)
			card.size = Vector2(_content_w, h)
			if String(id) == "play":
				_play_rect = Rect2(card.position, card.size)
			y += h + 8.0
		y += 2.0

func _apply_text_scale() -> void:
	var ts: float = GameState.ui_text_scale()
	for id in cards:
		var b := _card_node(String(id))
		if b == null:
			continue
		var title := b.get_node_or_null("Title") as Label
		if title != null:
			title.add_theme_font_size_override("font_size", int(round(12.0 * ts)))
		var sub := b.get_node_or_null("Subtitle") as Label
		if sub != null:
			sub.add_theme_font_size_override("font_size", int(round(8.0 * ts)))

## ---------------------------------------------------------------------------
## LIVE COPY
## ---------------------------------------------------------------------------
func _refresh_all_copy() -> void:
	_refresh_briefing()
	for key in ["reduced_motion", "signal_mode", "flourishes", "low_end_mode",
			"high_contrast", "ui_sounds"]:
		set_toggle_copy(key)
	var ts: float = GameState.ui_text_scale()
	if sub_labels.has("ui_scale") and sub_labels["ui_scale"] != null:
		sub_labels["ui_scale"].text = "MENU TEXT  ·  %d%%" % int(round(ts * 100.0))
	var preset: String = GameState.audio_preset()
	var mix_names := {"loud": "FULL MIX", "standard": "BALANCED MIX", "quiet": "NIGHT MIX"}
	for id in ["loud", "standard", "quiet"]:
		var b := _card_node(id)
		if b == null:
			continue
		var sub := b.get_node_or_null("Subtitle") as Label
		if sub == null:
			continue
		var base_text: String = mix_names.get(id, "")
		sub.text = ("SELECTED  ·  %s" % base_text) if id == preset else base_text
		var off_mix := Color(0.80, 0.87, 0.94) if GameState.high_contrast() else Color(0.52, 0.62, 0.74)
		sub.add_theme_color_override("font_color", Color(0.45, 0.88, 0.62) if id == preset else off_mix)
	var tree := _card_node("tree")
	if tree != null:
		var tree_sub := tree.get_node_or_null("Subtitle") as Label
		if tree_sub != null:
			var bought := 0
			var total := 0
			for id in SkillTreeDatabase.all_ids():
				total += int(SkillTreeDatabase.NODES[id].max_rank)
				bought += GameState.skill_rank(id)
			tree_sub.text = ("%d / %d RANKS" % [bought, total]) if bought > 0 else "SPEND SOULS TO BEGIN"
	var rebirth := _card_node("rebirth")
	if rebirth != null:
		var r_sub := rebirth.get_node_or_null("Subtitle") as Label
		if r_sub != null:
			if GameState.can_rebirth():
				r_sub.text = "READY  ·  +%d RP" % GameState.rebirth_gain()
			else:
				r_sub.text = "WAVE %d / %d TO UNLOCK" % [GameState.highest_wave(), int(Balance.REBIRTH_MIN_WAVE)]
	var event_card := _card_node("event_card")
	if event_card != null:
		var e_sub := event_card.get_node_or_null("Subtitle") as Label
		if e_sub != null:
			e_sub.text = ("LIVE  ·  %s" % Seasonal.countdown_text()) if Seasonal.is_active() else String(Seasonal.featured().get("returns", ""))
	var tut_card := _card_node("tutorial")
	if tut_card != null:
		var t_sub := tut_card.get_node_or_null("Subtitle") as Label
		if t_sub != null:
			t_sub.text = "START HERE  ·  60-SECOND BRIEFING" if _is_new_player() else "CONTROLS, SOULS & REBIRTH"
	var threat_card := _card_node("threat")
	if threat_card != null:
		var th_sub := threat_card.get_node_or_null("Subtitle") as Label
		if th_sub != null:
			if not _threat_msg.is_empty():
				th_sub.text = _threat_msg
			else:
				var tier := DescentDatabase.threat(int(GameState.selected_threat))
				th_sub.text = "T%d  ·  %s" % [int(GameState.selected_threat), String(tier.get("name", "Calm")).to_upper()]
	var start_card := _card_node("start")
	if start_card != null:
		var start_sub := start_card.get_node_or_null("Subtitle") as Label
		if start_sub != null:
			var tier2 := DescentDatabase.threat(int(GameState.selected_threat))
			var clears := int(SaveManager.data.get("descent", {}).get("clears", 0))
			start_sub.text = "THREAT %d  ·  %s%s" % [int(GameState.selected_threat),
				String(tier2.get("name", "Descent")).to_upper(),
				("  ·  %d CLEAR%s" % [clears, "" if clears == 1 else "S"]) if clears > 0 else ""]
	var daily_card := _card_node("daily")
	if daily_card != null:
		var d_sub := daily_card.get_node_or_null("Subtitle") as Label
		if d_sub != null:
			var daily := GameState.daily_record()
			var today := DailyRun.today()
			if String(daily.get("date", "")) == today:
				d_sub.text = "TODAY  ·  %s" % ("BANKED" if bool(daily.get("banked", false)) else "ATTEMPT %d" % int(daily.get("attempts", 0)))
			else:
				d_sub.text = "FIXED THREAT 2  ·  GLOBAL LADDER"
	_refresh_chips()
	if awards_button != null:
		awards_button.text = "PROFILE %d/%d" % [GameState.achievements().size(), AchievementDatabase.count()]
	_update_nav_colors()
	queue_redraw()

func _refresh_chips() -> void:
	var specs := [
		["quick_motion", bool(GameState.get_setting("reduced_motion", false)),
			"ON" if GameState.reduced_motion() else "OFF"],
		["quick_signal", bool(GameState.get_setting("signal_mode", false)),
			"ON" if GameState.signal_mode() else "OFF"],
		["quick_text", true, "%d%%" % int(round(GameState.ui_text_scale() * 100.0))],
	]
	for spec in specs:
		var b := _card_node(String(spec[0]))
		if b == null:
			continue
		var value := b.get_node_or_null("ChipValue") as Label
		if value == null:
			continue
		var on := bool(spec[1])
		value.text = String(spec[2])
		value.add_theme_color_override("font_color",
			Color(0.55, 0.93, 0.68) if on else Color(0.50, 0.58, 0.68))

func set_toggle_copy(key: String) -> void:
	var on := bool(GameState.get_setting(key, false))
	var base_text := ""
	match key:
		"reduced_motion": base_text = "SHAKE, FLASHES & AMBIENCE"
		"signal_mode": base_text = "LABELS INSTEAD OF COLOUR ONLY"
		"flourishes": base_text = "BOSS & WAVE BANNERS"
		"low_end_mode": base_text = "FEWER BODIES, SAME WAVES"
		"high_contrast": base_text = "THICKER, BRIGHTER OUTLINES"
		"ui_sounds": base_text = "CLICKS & PAGE TICKS"
	var sub: Label = sub_labels.get(key, null)
	if sub != null:
		sub.text = ("ON  ·  %s" % base_text) if on else ("OFF  ·  %s" % base_text)
		var off_col := Color(0.74, 0.80, 0.88) if GameState.high_contrast() else Color(0.46, 0.55, 0.66)
		sub.add_theme_color_override("font_color", Color(0.45, 0.88, 0.62) if on else off_col)
	var id_map := {"reduced_motion": "motion", "signal_mode": "signal",
		"flourishes": "flourish", "low_end_mode": "lowend",
		"high_contrast": "contrast", "ui_sounds": "sounds"}
	var b := _card_node(String(id_map.get(key, "")))
	if b == null:
		return
	var pill := b.get_node_or_null("Pill") as ColorRect
	if pill != null:
		pill.color = Color(0.35, 0.85, 0.55, 0.92) if on else Color(0.24, 0.30, 0.38, 0.9)
	var state := b.get_node_or_null("State") as Label
	if state != null:
		state.text = "ON" if on else "OFF"
		state.add_theme_color_override("font_color", Color(0.55, 0.93, 0.68) if on else Color(0.50, 0.58, 0.68))


## ---------------------------------------------------------------------------
## ACTIONS
## ---------------------------------------------------------------------------
## One gate for every menu blip, so "UI sounds" is a real switch and not a
## suggestion. Gameplay audio never routes through here.
func _click() -> void:
	if GameState.ui_sounds():
		AudioManager.play("ui")


## High contrast is applied by re-authoring the card styleboxes: the shared
## StyleBox cache keys on colour, so asking again after the contrast change
## hands back the boosted variants.
func _apply_contrast() -> void:
	var hi := GameState.high_contrast()
	var bg := Color(0.075, 0.095, 0.122, 0.97) if hi else Color(0.045, 0.060, 0.080, 0.94)
	var edge := 0.085
	for id in cards:
		var b: Button = cards[id]
		var color: Color = b.get_meta("accent", XMAS_GREEN)
		var sub := b.get_node_or_null("Subtitle") as Label
		if sub != null:
			sub.add_theme_color_override("font_color",
				Color(0.80, 0.87, 0.94) if hi else Color(0.52, 0.62, 0.74))
		b.add_theme_stylebox_override("normal",
			UiKit.box(bg, Color(1, 1, 1, edge), 12, 1, 0, 0))
		b.add_theme_stylebox_override("hover",
			UiKit.box(bg.lightened(0.05), Color(color.r, color.g, color.b, 0.85), 12, 1, 0, 0))
		b.add_theme_stylebox_override("pressed",
			UiKit.box(Color(color.r * 0.18, color.g * 0.18, color.b * 0.18, 0.98), color, 12, 2, 0, 0))
		b.add_theme_stylebox_override("focus",
			UiKit.box(Color.TRANSPARENT, Color(color.r, color.g, color.b, 0.92), 12, 2, 0, 0))
	queue_redraw()


func _is_new_player() -> bool:
	return int(SaveManager.data.get("total_runs", 0)) == 0

func _tutorial_seen() -> bool:
	return bool(SaveManager.data.get("tutorial_seen", false))

func _on_play_pressed() -> void:
	if _is_new_player() and not _tutorial_seen():
		_click()
		_open_tutorial(true)
	else:
		_start_run()

func _start_run(keep_forced_biome: bool = false) -> void:
	_click()
	# Leaving a co-op room means a solo run: drop the partner link cleanly.
	if Net.active:
		Net.leave()
	GameState.coop_start = {}
	if not keep_forced_biome:
		GameState.forced_biome = ""
	GameState.forced_daily_date = ""
	get_tree().change_scene_to_file("res://scenes/game.tscn")

func _start_daily() -> void:
	_click()
	GameState.forced_biome = ""
	GameState.forced_daily_date = DailyRun.today()
	get_tree().change_scene_to_file("res://scenes/game.tscn")

func _add_threat_arrows(card: Button) -> void:
	if card == null:
		return
	for spec in [[-1, "<", -70.0], [1, ">", -38.0]]:
		var b := UiKit.button(String(spec[1]), Vector2(28, 28), XMAS_RED)
		b.custom_minimum_size = Vector2(28, 28)
		b.add_theme_font_size_override("font_size", 13)
		b.focus_mode = Control.FOCUS_NONE
		b.anchor_left = 1.0
		b.anchor_right = 1.0
		b.anchor_top = 0.5
		b.anchor_bottom = 0.5
		b.offset_left = float(spec[2])
		b.offset_right = float(spec[2]) + 28.0
		b.offset_top = -14.0
		b.offset_bottom = 14.0
		b.tooltip_text = "Previous Threat" if int(spec[0]) < 0 else "Next Threat"
		b.pressed.connect(_cycle_threat.bind(int(spec[0])))
		card.add_child(b)
	var sub := card.get_node_or_null("Subtitle") as Label
	if sub != null:
		sub.size = Vector2(148, 15)

func _cycle_threat(delta: int = 1) -> void:
	_click()
	var descent: Dictionary = SaveManager.data.get("descent", {})
	var unlocked := clampi(int(descent.get("threat_unlocked", 0)), 0, 10)
	var next := int(GameState.selected_threat) + delta
	if next > unlocked:
		# The old code raised GameState.notification here, which only the in-run
		# HUD draws. In the lobby it went nowhere, so a click on a locked Threat
		# card looked like a dead button. Say it on the card instead.
		if unlocked < 10:
			_show_threat_msg("CLEAR ACT IV AT T%d TO UNLOCK T%d" % [unlocked, unlocked + 1])
		else:
			_show_threat_msg("T%d IS THE HIGHEST THREAT" % unlocked)
		return
	if next < 0:
		next = unlocked
	GameState.selected_threat = clampi(next, 0, unlocked)
	descent["threat_selected"] = int(GameState.selected_threat)
	SaveManager.data["descent"] = descent
	SaveManager.save_game()
	_clear_threat_msg()
	_refresh_all_copy()


## Writes `msg` onto the Threat card's own subtitle and restores the normal
## tier text when the timer expires or a real change lands.
func _show_threat_msg(msg: String) -> void:
	_threat_msg = msg
	if _threat_msg_timer == null:
		_threat_msg_timer = Timer.new()
		_threat_msg_timer.one_shot = true
		_threat_msg_timer.timeout.connect(_clear_threat_msg)
		add_child(_threat_msg_timer)
	_threat_msg_timer.start(2.4)
	_refresh_all_copy()


func _clear_threat_msg() -> void:
	if _threat_msg.is_empty():
		return
	_threat_msg = ""
	_refresh_all_copy()

func _on_tutorial_pressed() -> void:
	_click()
	_open_tutorial(false)

func _open_tree() -> void:
	_click()
	get_tree().change_scene_to_file("res://scenes/skill_tree.tscn")

func _open_rebirth() -> void:
	_click()
	get_tree().change_scene_to_file("res://scenes/rebirth_menu.tscn")

func _toggle(key: String) -> void:
	if key == "low_end_mode":
		GameState.set_low_end_mode(not bool(GameState.get_setting("low_end_mode", false)))
	else:
		GameState.set_access(key, not bool(GameState.get_setting(key, false)))
	if key == "high_contrast":
		_apply_contrast()
	_refresh_all_copy()
	_click()

func _cycle_text_scale() -> void:
	_click()
	var now: float = GameState.ui_text_scale()
	var next := 1.0
	if now < 1.10:
		next = 1.15
	elif now < 1.22:
		next = 1.3
	GameState.set_access("ui_scale", next)
	_refresh_all_copy()
	_dirty = true
	_layout()

func _toggle_chip(key: String) -> void:
	if key == "ui_scale":
		_cycle_text_scale()
	else:
		_toggle(key)

func _set_audio(preset: String) -> void:
	_click()
	GameState.apply_audio_preset(preset)
	_refresh_all_copy()

## ---------------------------------------------------------------------------
## OVERLAYS
## ---------------------------------------------------------------------------
func _any_overlay_open() -> bool:
	return codex_overlay != null or tutorial_overlay != null or event_overlay != null \
		or credits_overlay != null or profile_overlay != null or settings_overlay != null \
		or living_overlay != null or online_overlay != null or party_overlay != null

func _open_tutorial(start_after: bool) -> void:
	if tutorial_overlay != null:
		return
	var overlay = TutorialOverlayScript.new()
	add_child(overlay)
	overlay.closed.connect(_on_tutorial_closed)
	tutorial_overlay = overlay
	overlay.open(start_after)

func _on_tutorial_closed(start_run: bool) -> void:
	tutorial_overlay = null
	if not _tutorial_seen():
		SaveManager.data["tutorial_seen"] = true
		SaveManager.save_game()
	_refresh_all_copy()
	if start_run:
		_start_run()
	else:
		_focus_first()

func _open_codex() -> void:
	if codex_overlay != null or _any_overlay_open():
		return
	_click()
	var overlay = CodexOverlayScript.new()
	add_child(overlay)
	overlay.closed.connect(_on_codex_closed)
	codex_overlay = overlay
	overlay.open()

## v2.0: the offline living-game overlay. It is modal over the lobby, so it
## follows the same one-overlay-at-a-time rule as the codex and profile.
func _open_living() -> void:
	if living_overlay != null or _any_overlay_open():
		return
	_click()
	var overlay := LivingGameOverlayScript.new()
	add_child(overlay)
	overlay.closed.connect(func():
		living_overlay = null
		overlay.queue_free())
	living_overlay = overlay

func _on_codex_closed() -> void:
	codex_overlay = null
	_refresh_all_copy()
	_focus_first()

## Online ladder + cloud save overlay. One overlay at a time, like the others.
func _open_online() -> void:
	if online_overlay != null or _any_overlay_open():
		return
	_click()
	var overlay := OnlineOverlayScript.new()
	add_child(overlay)
	overlay.closed.connect(func():
		online_overlay = null
		_refresh_all_copy()
		_focus_first())
	online_overlay = overlay

## v2.2: two-player co-op room overlay.
func _open_party() -> void:
	if party_overlay != null or _any_overlay_open():
		return
	_click()
	var overlay := PartyOverlayScript.new()
	add_child(overlay)
	overlay.closed.connect(func():
		party_overlay = null
		_refresh_all_copy()
		_focus_first())
	party_overlay = overlay

func _open_event() -> void:
	if event_overlay != null or _any_overlay_open():
		return
	_click()
	var overlay = EventOverlayScript.new()
	add_child(overlay)
	overlay.closed.connect(_on_event_closed)
	overlay.start_event_run.connect(_on_event_start)
	event_overlay = overlay
	overlay.open()

func _on_event_closed() -> void:
	event_overlay = null
	_focus_first()

func _on_event_start() -> void:
	# The hub's ENTER button guarantees the season's biome; _start_run() clears
	# forced_biome for normal runs, so keep it here.
	GameState.forced_biome = Seasonal.event_biome_id()
	_start_run(true)

func _open_credits() -> void:
	if credits_overlay != null or _any_overlay_open():
		return
	_click()
	var overlay = CreditsOverlayScript.new()
	add_child(overlay)
	overlay.closed.connect(_on_credits_closed)
	credits_overlay = overlay
	overlay.open()

func _on_credits_closed() -> void:
	credits_overlay = null
	_focus_first()

func _open_awards() -> void:
	if profile_overlay != null or _any_overlay_open():
		return
	_click()
	var overlay = ProfileOverlayScript.new()
	overlay.closed.connect(_on_profile_closed)
	profile_overlay = overlay
	add_child(overlay)

func _on_profile_closed() -> void:
	profile_overlay = null
	_refresh_all_copy()
	_focus_first()

func _open_settings() -> void:
	if settings_overlay != null:
		return
	_click()
	var menu := SettingsScene.instantiate()
	add_child(menu)
	menu.setup(false)
	menu.close_requested.connect(_on_settings_closed.bind(menu))
	settings_overlay = menu

func _on_settings_closed(menu: Node) -> void:
	if menu != null and is_instance_valid(menu):
		menu.queue_free()
	settings_overlay = null
	_apply_contrast()
	_refresh_all_copy()
	_focus_first()

func _focus_first() -> void:
	var b := _card_node(String(CARD_ROWS.get(PAGES[page], [[]])[0][0]))
	if b != null and b.visible:
		b.grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if _any_overlay_open():
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key := (event as InputEventKey).keycode
	var handled := true
	match key:
		KEY_1, KEY_KP_1: _set_page(0, true, true)
		KEY_2, KEY_KP_2: _set_page(1, true, true)
		KEY_3, KEY_KP_3: _set_page(2, true, true)
		KEY_4, KEY_KP_4: _set_page(3, true, true)
		KEY_C: _open_codex()
		KEY_TAB: _cycle_page(1)
		_: handled = false
	if handled:
		get_viewport().set_input_as_handled()

func _cycle_page(step: int) -> void:
	_set_page(posmod(page + step, PAGES.size()), true, true)

## ---------------------------------------------------------------------------
## PROCESS / DRAW
## ---------------------------------------------------------------------------
func _process(delta: float) -> void:
	UiKit.pump_budget()
	t += delta
	_layout()
	queue_redraw()

func _draw() -> void:
	var vp := _vp if _vp != Vector2.ZERO else UiKit.design_size()
	_draw_background(vp)
	_draw_topbar(vp)
	if _compact:
		_draw_page_header(vp)
		_draw_page_body(vp)
		_draw_footer(vp)
		return
	_draw_rail_chrome(vp)
	_draw_side_panel(vp)
	_draw_page_header(vp)
	_draw_page_body(vp)
	_draw_footer(vp)

func _draw_background(vp: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, vp), XMAS_NIGHT)
	# Icy dawn at the top, hearth light at the bottom: the shot reads as a cold
	# night outside a warm room, which is the whole Winterfest mood.
	for i in 10:
		var k := float(i) / 10.0
		draw_rect(Rect2(0, k * vp.y * 0.30, vp.x, vp.y * 0.031),
			Color(0.36, 0.62, 0.78, 0.020 * (1.0 - k)))
	draw_rect(Rect2(0, vp.y * 0.62, vp.x, vp.y * 0.38), Color(0.10, 0.05, 0.02, 0.16))
	for i in 9:
		var k := float(i) / 9.0
		draw_rect(Rect2(0, vp.y - vp.y * 0.34 + k * 26.0, vp.x, 26.0),
			Color(0.95, 0.62, 0.24, 0.030 * (1.0 - k)))
	UiKit.draw_dot_grid(self, vp, 44.0, Color(0.72, 0.88, 0.80, 0.014))
	# Drifting flakes; a still frame when reduced motion is on.
	var motion: bool = not GameState.reduced_motion()
	var tints := [XMAS_GOLD, XMAS_RED, XMAS_GREEN]
	for d in decor:
		var y: float = fmod(float(d.y) + (t * float(d.speed) if motion else 0.0), 1.0)
		var x: float = float(d.x) * vp.x + sin(float(d.phase) + (t * 0.25 if motion else 0.0)) * 9.0
		var tint: Color = tints[int(d.tint) % tints.size()]
		# Flakes get brighter as they fall toward the hearth.
		var a := 0.06 + 0.10 * y
		draw_circle(Vector2(x, y * vp.y), float(d.r), Color(tint.r, tint.g, tint.b, a))
	UiKit.draw_vignette(self, vp, 1.18)

func _draw_topbar(vp: Vector2) -> void:
	draw_rect(Rect2(0, 0, vp.x, 62), Color(XMAS_DEEP.r, XMAS_DEEP.g, XMAS_DEEP.b, 0.97))
	# Evergreen wash so the bar reads as foliage rather than a flat panel.
	for i in 6:
		var k := float(i) / 6.0
		draw_rect(Rect2(0, k * 62.0, vp.x, 10.5), Color(0.09, 0.34, 0.22, 0.16 * (1.0 - k)))
	draw_line(Vector2(0, 61), Vector2(vp.x, 61), Color(XMAS_GOLD.r, XMAS_GOLD.g, XMAS_GOLD.b, 0.22), 1.0)
	# Garland along the bar's lower edge: garland lights, not decoration that
	# can be mistaken for a UI state.
	var lights := [XMAS_RED, XMAS_GOLD, XMAS_GREEN, XMAS_ICE]
	var step := 26.0
	var n := int(vp.x / step)
	for i in n:
		var gx := 13.0 + float(i) * step
		var sway := sin(float(i) * 0.9 + t * 0.8) * 2.0
		var c: Color = lights[i % lights.size()]
		var pulse := 0.45 + 0.35 * sin(t * 1.6 + float(i))
		draw_circle(Vector2(gx, 52.0 + sway), 2.2, Color(c.r, c.g, c.b, 0.30 + 0.35 * pulse))
	# Brand mark: a gold ornament rather than the old green tile.
	draw_circle(Vector2(32, 31), 18.0, Color(XMAS_GOLD.r, XMAS_GOLD.g, XMAS_GOLD.b, 0.09))
	UiKit.draw_panel(self, Rect2(16, 16, 32, 30), Color(0.09, 0.05, 0.03, 0.96),
		Color(XMAS_GOLD.r, XMAS_GOLD.g, XMAS_GOLD.b, 0.62), 9, 1)
	UiKit.draw_icon(self, Vector2(32, 31), 8.0, XMAS_GOLD, "star")
	UiKit.draw_text(self, "RNG ZOMBIE SURVIVORS", Vector2(60, 29), 12, Color(0.94, 0.97, 1.0))
	var season_theme: Dictionary = Seasonal.theme()
	var season_gold: Color = season_theme.get("gold", XMAS_GOLD)
	var kicker := "SURVIVAL ROGUELITE  ·  %s EDITION" % String(Seasonal.active().get("name", "")).to_upper() if Seasonal.is_active() else "SURVIVAL ROGUELITE  ·  THE LOBBY"
	UiKit.draw_text(self, kicker, Vector2(60, 45), 7,
		Color(season_gold.r, season_gold.g, season_gold.b, 0.72) if Seasonal.is_active() else Color(0.44, 0.56, 0.62))
	var saved := ""
	if not SaveManager.last_load_error.is_empty():
		saved = "  ·  RECOVERED"
	UiKit.draw_text_right(self, "v%s   ·   LOCAL SAVE%s" % [Balance.GAME_VERSION, saved],
		Vector2(vp.x - 22, 31), 8, Color(0.48, 0.60, 0.62))
	if Seasonal.is_active():
		var badge := Seasonal.event_title()
		var bw := ThemeDB.fallback_font.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 20.0
		UiKit.draw_pill(self, Rect2(vp.x - 22.0 - bw, 40.0, bw, 15.0), season_gold, 0.14, 6)
		UiKit.draw_text_right(self, badge, Vector2(vp.x - 32, 51), 8,
			Color(season_gold.r, season_gold.g, season_gold.b, 0.95))
	else:
		var next_season := Seasonal.featured()
		UiKit.draw_text_right(self, "%s %s" % [String(next_season.get("name", "")).to_upper(), String(next_season.get("short_returns", ""))], Vector2(vp.x - 22, 47), 7,
			Color(0.52, 0.60, 0.64))

func _draw_rail_chrome(vp: Vector2) -> void:
	var bottom := 100.0 + nav_buttons.size() * 62.0 + 6.0
	UiKit.draw_panel(self, Rect2(_rail_x - 10.0, 92.0, _rail_w + 20.0, bottom - 84.0),
		Color(XMAS_PANEL.r, XMAS_PANEL.g, XMAS_PANEL.b, 0.90),
		Color(XMAS_BORDER.r, XMAS_BORDER.g, XMAS_BORDER.b, 0.75), 16, 1)
	UiKit.draw_text(self, "SECTIONS", Vector2(_rail_x, 88), 7,
		Color(XMAS_GOLD.r, XMAS_GOLD.g, XMAS_GOLD.b, 0.70))
	dash_line(Vector2(_rail_x, bottom + 10.0), _rail_w, Color(XMAS_GOLD.r, XMAS_GOLD.g, XMAS_GOLD.b, 0.14))
	dash_line(Vector2(_rail_x, bottom + 74.0), _rail_w, Color(1, 1, 1, 0.06))
	# Lobby identity block under the rail.
	var by := bottom + 26.0
	var name := "ROOKIE" if GameState.rebirth_count() == 0 else "REBIRTH x%d" % GameState.rebirth_count()
	var identity := XMAS_GOLD if GameState.rebirth_count() > 0 else XMAS_ICE
	UiKit.draw_text(self, "SURVIVOR", Vector2(_rail_x, by), 7, Color(0.42, 0.54, 0.56))
	UiKit.draw_pill(self, Rect2(_rail_x, by + 6.0, _rail_w, 26), identity, 0.10, 8)
	draw_rect(Rect2(_rail_x + 1, by + 8, 2, 22), Color(identity.r, identity.g, identity.b, 0.55))
	UiKit.draw_text(self, name, Vector2(_rail_x + 13.0, by + 24.0), 10,
		Color(identity.r, identity.g, identity.b, 0.95))

func _draw_side_panel(vp: Vector2) -> void:
	var r := _side_rect
	if r.size.y < 120.0:
		return
	UiKit.draw_glow(self, r, Color(0.75, 0.52, 0.16), 18, 0.24)
	UiKit.draw_panel(self, r, Color(XMAS_PANEL.r, XMAS_PANEL.g, XMAS_PANEL.b, 0.96),
		Color(XMAS_BORDER.r, XMAS_BORDER.g, XMAS_BORDER.b, 0.85), 16, 1)
	# Holly-to-gold rule across the panel's top edge.
	var rule_w := 46.0
	draw_rect(Rect2(r.position.x + 16, r.position.y, rule_w, 2), Color(XMAS_RED.r, XMAS_RED.g, XMAS_RED.b, 0.95))
	draw_rect(Rect2(r.position.x + 16 + rule_w, r.position.y, 18, 2), Color(XMAS_GOLD.r, XMAS_GOLD.g, XMAS_GOLD.b, 0.75))
	UiKit.draw_text(self, "NEXT RUN", Vector2(r.position.x + 16, r.position.y + 28), 11, Color(0.80, 0.90, 0.88))
	var b: Dictionary = _briefing
	var px := r.position.x + 16.0
	var pw := r.size.x - 32.0
	var y := r.position.y + 54.0
	_side_row("SOULS", _fmt(int(round(float(b.get("souls", 0.0))))), px, pw, y, XMAS_GOLD)
	y += 22.0
	_side_row("REBIRTH PTS", _fmt(int(b.get("rebirth_points", 0))), px, pw, y, XMAS_RED)
	y += 22.0
	_side_row("BEST WAVE", str(int(b.get("best_wave", 1))), px, pw, y, XMAS_ICE)
	y += 24.0
	draw_line(Vector2(px, y), Vector2(px + pw, y), Color(1, 1, 1, 0.07), 1.0)
	y += 22.0
	_side_row("PACT", String(b.get("pact_name", "NONE")) if not String(b.get("pact", "")).is_empty() else "NONE", px, pw, y, XMAS_ICE)
	y += 22.0
	if not String(b.get("pact", "")).is_empty():
		# v2.5: the briefing spells out what the selected pact gives and costs.
		var pact_col := Color(String(b.get("pact_color", "#ffffff")))
		UiKit.draw_text(self, String(b.get("pact_bonus", "")), Vector2(px, y), 8, pact_col.lightened(0.25),
			HORIZONTAL_ALIGNMENT_LEFT, pw)
		y += 12.0
		UiKit.draw_text(self, String(b.get("pact_cost", "")), Vector2(px, y), 8, Color(0.86, 0.56, 0.56),
			HORIZONTAL_ALIGNMENT_LEFT, pw)
		y += 14.0
	_side_row("FIRST BOSS", String(b.get("first_boss", "ALPHA BRUTE")), px, pw, y, XMAS_RED)
	y += 22.0
	_side_row("START", "LV %d  ·  WAVE %d" % [int(b.get("start_level", 1)), int(b.get("start_wave", 1))], px, pw, y,
		XMAS_GREEN)
	y += 22.0
	_side_row("REROLLS", "%d RR  ·  %d BAN" % [int(b.get("rerolls", 0)), int(b.get("banishes", 0))], px, pw, y,
		Color(0.62, 0.72, 0.84))
	# The goal block anchors to the bottom of the panel, above the event tile,
	# so the readout above it never has to stretch down to meet it.
	var gy := r.end.y - 170.0
	draw_line(Vector2(px, gy), Vector2(px + pw, gy), Color(1, 1, 1, 0.07), 1.0)
	UiKit.draw_text(self, "NEXT GOAL", Vector2(px, gy + 20.0), 8, Color(0.44, 0.56, 0.69))
	gy += 38.0
	var goal: Dictionary = b.get("goal", {})
	if goal.is_empty():
		UiKit.draw_text(self, "Every badge earned.", Vector2(px, gy), 9, Color(0.45, 0.88, 0.62))
	else:
		UiKit.draw_text(self, String(goal.get("name", "")), Vector2(px, gy), 10, Color(0.88, 0.93, 1.0),
			HORIZONTAL_ALIGNMENT_LEFT, pw - 58.0)
		UiKit.draw_text_right(self, "%d/%d" % [int(goal.get("value", 0)), int(goal.get("target", 1))],
			Vector2(px + pw, gy), 9, Color(0.54, 0.66, 0.78))
		var frac: float = clampf(float(goal.get("value", 0)) / maxf(1.0, float(goal.get("target", 1))), 0.0, 1.0)
		UiKit.draw_progress(self, Rect2(px, gy + 10.0, pw, 5), frac, XMAS_GOLD, XMAS_PINE, 3)
	# Event tile sits at the bottom of the panel, drawn under the button.
	if event_button != null:
		UiKit.draw_text(self, "EVENT", Vector2(px, r.end.y - 86.0), 7, Color(0.42, 0.51, 0.62))

func _side_row(label: String, value: String, x: float, w: float, y: float, color: Color) -> void:
	UiKit.draw_text(self, label, Vector2(x, y), 8, Color(0.44, 0.55, 0.67))
	UiKit.draw_text_right(self, value, Vector2(x + w, y), 10, color)

func _draw_page_header(vp: Vector2) -> void:
	var x := _content_x
	var kicker: String = PAGE_KICKERS[page]
	var col := Color(PAGE_COLORS[page])
	var kw := ThemeDB.fallback_font.get_string_size(kicker, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x + 18.0
	UiKit.draw_pill(self, Rect2(x, 92, kw, 18), col, 0.12, 7)
	draw_rect(Rect2(x + 1, 94, 2, 14), Color(col.r, col.g, col.b, 0.75))
	UiKit.draw_text_center(self, kicker, Vector2(x + kw * 0.5 + 1.0, 105), 8, col)
	UiKit.draw_text(self, PAGE_TITLES[page], Vector2(x + kw + 12.0, 106), 11, Color(0.86, 0.94, 0.93))
	if not _compact:
		UiKit.draw_text_right(self, PAGE_BLURBS[page], Vector2(x + _content_w, 106), 8,
			Color(0.46, 0.60, 0.60))

func _draw_footer(vp: Vector2) -> void:
	draw_line(Vector2(0, vp.y - 30), Vector2(vp.x, vp.y - 30), Color(XMAS_GOLD.r, XMAS_GOLD.g, XMAS_GOLD.b, 0.12), 1.0)
	var hint := "1-4  SECTIONS    ·    TAB  NEXT PAGE    ·    ENTER  SELECT    ·    C  CODEX"
	if _compact:
		hint = "TAP A SECTION TO SWITCH"
	UiKit.draw_text(self, hint, Vector2(_content_x if not _compact else 14.0, vp.y - 12), 7,
		Color(0.46, 0.58, 0.60))
	if not _compact and Mobile != null and Mobile.touch_ui:
		return
	if not _compact:
		var tail := String(Seasonal.active().get("footer", "AUTO-FIRE  ·  DRAG TO MOVE")) if Seasonal.is_active() else "AUTO-FIRE  ·  DRAG TO MOVE"
		var tail_col: Color = Seasonal.theme().get("gold", XMAS_GOLD) if Seasonal.is_active() else Color(0.34, 0.42, 0.52)
		UiKit.draw_text_right(self, tail, Vector2(vp.x - 22, vp.y - 12), 7,
			Color(tail_col.r, tail_col.g, tail_col.b, 0.55) if Seasonal.is_active() else tail_col)


## ---------------------------------------------------------------------------
## PAGE BODIES
## ---------------------------------------------------------------------------
func _refresh_briefing() -> void:
	_briefing = GameState.next_run_briefing()
	_history = GameState.run_history()

func _draw_page_body(vp: Vector2) -> void:
	# The history changes the moment a run ends, which is exactly when no page is
	# being switched. Re-reading it here (one dictionary lookup) is cheaper and
	# far more reliable than trying to find every place that should push it.
	_history = GameState.run_history()
	match PAGES[page]:
		"play": _draw_play_body(vp)
		"prep": _draw_prep_body(vp)
		"records": _draw_records_body(vp)
		"options": _draw_options_body(vp)

func _stat_tile(r: Rect2, label: String, value: String, sub: String, color: Color) -> void:
	UiKit.draw_panel(self, r, Color(1, 1, 1, 0.022), Color(1, 1, 1, 0.06), 9, 1)
	draw_rect(Rect2(r.position.x + 11, r.position.y + 10, 3, 12), Color(color.r, color.g, color.b, 0.85))
	UiKit.draw_text(self, label, Vector2(r.position.x + 20, r.position.y + 21), 7, Color(0.44, 0.55, 0.67))
	UiKit.draw_text(self, value, Vector2(r.position.x + 11, r.position.y + 44), 15, color)
	if not sub.is_empty():
		UiKit.draw_text(self, sub, Vector2(r.position.x + 11, r.position.y + 58), 7, Color(0.38, 0.47, 0.58))

func _section_label(text: String, x: float, y: float, color: Color) -> void:
	draw_circle(Vector2(x + 2, y - 3), 2.0, Color(color.r, color.g, color.b, 0.6))
	UiKit.draw_text(self, text, Vector2(x + 10, y), 8, color)

func _draw_play_body(vp: Vector2) -> void:
	var x := _content_x
	var y := 448.0 if not _compact else 360.0
	if _compact:
		y = 120.0 + 5 * 72.0 + 12.0
	if y > vp.y - 90.0:
		return
	_section_label("THE RUN LOOP", x, y, Color(0.52, 0.63, 0.75))
	var steps := [
		["01", "SURVIVE", "Dodge the horde. The gun fires itself."],
		["02", "LEVEL UP", "Pick one of three random cards."],
		["03", "SPEND SOULS", "Permanent power for the next run."],
	]
	var avail := _content_w if not _compact else vp.x - 28.0
	var tw := (avail - 16.0) / 3.0
	for i in steps.size():
		var tr := Rect2(x + i * (tw + 8.0), y + 10.0, tw, 62.0)
		UiKit.draw_panel(self, tr, Color(1, 1, 1, 0.020), Color(1, 1, 1, 0.055), 9, 1)
		UiKit.draw_text(self, String(steps[i][0]), Vector2(tr.position.x + 10, tr.position.y + 20), 8,
			Color(0.34, 0.88, 0.56, 0.85))
		UiKit.draw_text(self, String(steps[i][1]), Vector2(tr.position.x + 30, tr.position.y + 21), 9,
			Color(0.88, 0.93, 1.0), HORIZONTAL_ALIGNMENT_LEFT, tw - 38.0)
		UiKit.draw_wrapped(self, String(steps[i][2]), Vector2(tr.position.x + 10, tr.position.y + 40),
			tw - 20.0, 7, Color(0.46, 0.56, 0.68))
	# Most recent run, so the lobby always has a story on it.
	var ly := y + 84.0
	if _history.is_empty():
		UiKit.draw_text(self, "No runs recorded yet. The first wave is waiting.",
			Vector2(x, ly + 12.0), 8, Color(0.40, 0.49, 0.60))
		return
	var last: Dictionary = _history[0]
	_section_label("LAST RUN", x, ly, Color(0.52, 0.63, 0.75))
	var row := Rect2(x, ly + 8.0, avail, 40.0)
	UiKit.draw_panel(self, row, Color(1, 1, 1, 0.024), Color(1, 1, 1, 0.06), 9, 1)
	UiKit.draw_text(self, "WAVE %d" % int(last.get("wave", 1)), Vector2(row.position.x + 12, row.position.y + 25),
		12, Color(0.88, 0.93, 1.0))
	UiKit.draw_text(self, "%s  ·  %s  ·  LV %d" % [
		_fmt(int(last.get("souls", 0))) + " SOULS", _fmt_time(int(last.get("time", 0))),
		int(last.get("level", 1))],
		Vector2(row.position.x + 100, row.position.y + 25), 8, Color(0.52, 0.63, 0.75))
	UiKit.draw_text_right(self, _biome_label(String(last.get("biome", ""))),
		Vector2(row.end.x - 12.0, row.position.y + 25), 8, Color(0.44, 0.70, 0.58))

func _draw_prep_body(vp: Vector2) -> void:
	var x := _content_x
	var y := 452.0
	if _compact:
		y = 120.0 + 5 * 72.0 + 16.0
	if y > vp.y - 90.0:
		return
	_section_label("RUN FORECAST", x, y, Color(0.52, 0.63, 0.75))
	var avail := _content_w if not _compact else vp.x - 28.0
	var gap := 8.0
	var tw := (avail - gap * 2.0) / 3.0
	var ty := y + 10.0
	var seasonal: bool = Seasonal.is_active()
	var biome := Seasonal.biome_short() if seasonal else "FROSTLINE"
	var biome_sub := "EVENT LOCKED" if seasonal else "RANDOM BIOME"
	_stat_tile(Rect2(x, ty, tw, 66.0), "BIOME", biome, biome_sub, XMAS_GREEN)
	_stat_tile(Rect2(x + tw + gap, ty, tw, 66.0), "FIRST BOSS",
		String(_briefing.get("first_boss", "ALPHA BRUTE")), "WAVE 10", XMAS_RED)
	_stat_tile(Rect2(x + tw * 2.0 + gap * 2.0, ty, tw, 66.0), "STARTING",
		"LV %d" % int(_briefing.get("start_level", 1)),
		"%d RR · %d BAN" % [int(_briefing.get("rerolls", 0)), int(_briefing.get("banishes", 0))],
		XMAS_GREEN)
	var ny := ty + 76.0
	var goal: Dictionary = _briefing.get("goal", {})
	if goal.is_empty():
		UiKit.draw_text(self, "All %d badges earned. Nothing left but the horde." % AchievementDatabase.count(),
			Vector2(x, ny + 10.0), 8, Color(0.45, 0.88, 0.62))
		return
	UiKit.draw_text(self, "NEXT UNLOCK", Vector2(x, ny + 8.0), 7, Color(0.44, 0.55, 0.67))
	UiKit.draw_text(self, String(goal.get("name", "")), Vector2(x, ny + 24.0), 10, Color(0.88, 0.93, 1.0))
	UiKit.draw_text_right(self, "%d / %d" % [int(goal.get("value", 0)), int(goal.get("target", 1))],
		Vector2(x + avail - 92.0, ny + 24.0), 9, Color(0.54, 0.66, 0.78))
	var frac: float = clampf(float(goal.get("value", 0)) / maxf(1.0, float(goal.get("target", 1))), 0.0, 1.0)
	UiKit.draw_progress(self, Rect2(x + avail - 86.0, ny + 18.0, 86.0, 5), frac, XMAS_GOLD, XMAS_PINE, 3)

## v2.4.4: the Descent band cards share one row. The draw loop used to
## advance y inside the loop, so each card stepped down and right into a
## diagonal staircase and pushed RECENT RUNS and BIOME BESTS off the pane.
## v2.5: six cards (CURSED DEPTH joins the band).
func _records_band_rects(x: float, avail: float, y: float) -> Array:
	var band_gap := 8.0
	var band_w := (avail - band_gap * 5.0) / 6.0
	var out: Array = []
	for i in 6:
		out.append(Rect2(x + i * (band_w + band_gap), y, band_w, 48.0))
	return out

func _draw_records_body(vp: Vector2) -> void:
	var x := _content_x
	var avail := _content_w if not _compact else vp.x - 28.0
	var gap := 8.0
	var cw := (avail - gap * 4.0) / 5.0
	var cells := [
		["BEST WAVE", str(GameState.highest_wave()), XMAS_GREEN],
		["TIME PLAYED", GameState.playtime_string(), XMAS_ICE],
		["DAY STREAK", "%d DAY%s" % [GameState.day_streak(), "" if GameState.day_streak() == 1 else "S"],
			XMAS_GOLD],
		["TOTAL KILLS", _fmt(GameState.total_kills()), XMAS_ICE],
		["GLOBAL MULT", "x%.2f" % GameState.global_multiplier(), XMAS_RED],
	]
	for i in cells.size():
		var r := Rect2(x + i * (cw + gap), 158.0, cw, 54.0)
		UiKit.draw_panel(self, r, Color(1, 1, 1, 0.022), Color(1, 1, 1, 0.06), 9, 1)
		UiKit.draw_text(self, String(cells[i][0]), Vector2(r.position.x + 10, r.position.y + 18), 7,
			Color(0.44, 0.55, 0.67))
		UiKit.draw_text(self, String(cells[i][1]), Vector2(r.position.x + 10, r.position.y + 40), 15,
			cells[i][2])
	var y := 224.0
	# v1.9 Descent band: the run ladder, not the endless career. Kept above the
	# history so the newest run is read together with the route that produced it.
	var descent: Dictionary = SaveManager.data.get("descent", {})
	var daily: Dictionary = descent.get("daily", {})
	var band_rects: Array = _records_band_rects(x, avail, y)
	var daily_text := "-"
	if String(daily.get("date", "")) == DailyRun.today() and int(daily.get("attempts", 0)) > 0:
		daily_text = "CLEAR" if bool(daily.get("best_cleared", false)) else "WAVE %d" % int(daily.get("best_wave", 0))
	var cursed_depth := int(SaveManager.data.get("cursed_depth", 0))
	var band := [
		["DEEPEST ACT", ("ACT %d" % int(descent.get("deepest_act", 0))) if int(descent.get("deepest_act", 0)) > 0 else "-", XMAS_GREEN],
		["DESCENT CLEARS", str(int(descent.get("clears", 0))), XMAS_GOLD],
		["TOP THREAT", ("T%d" % int(descent.get("threat_cleared", -1))) if int(descent.get("threat_cleared", -1)) >= 0 else "-", XMAS_RED],
		["CURSED DEPTH", ("WAVE %d" % cursed_depth) if cursed_depth > 0 else "-", Color("#ff8787")],
		["DAILY BEST", daily_text, XMAS_ICE],
		["CONTRACTS", "%d / %d" % [(descent.get("contracts_seen", []) as Array).size(), DescentDatabase.CONTRACTS.size()], XMAS_RED],
	]
	for i in band.size():
		var br: Rect2 = band_rects[i]
		UiKit.draw_panel(self, br, Color(0.04, 0.07, 0.09, 0.92), Color(0.50, 0.36, 0.70, 0.20), 8, 1)
		UiKit.draw_text(self, String(band[i][0]), Vector2(br.position.x + 8, br.position.y + 15), 7, Color(0.52, 0.46, 0.72))
		UiKit.draw_text(self, String(band[i][1]), Vector2(br.position.x + 8, br.position.y + 35), 11, band[i][2])
	y += 58.0
	_section_label("RECENT RUNS", x, y, Color(0.52, 0.63, 0.75))
	UiKit.draw_text_right(self, "NEWEST FIRST  ·  LAST FIVE", Vector2(x + avail, y), 7, Color(0.34, 0.43, 0.54))
	var ry := y + 10.0
	if _history.is_empty():
		UiKit.draw_panel(self, Rect2(x, ry, avail, 54.0), Color(1, 1, 1, 0.016), Color(1, 1, 1, 0.05), 9, 1)
		UiKit.draw_text(self, "Finish a run and it lands here.", Vector2(x + 12, ry + 32.0), 9,
			Color(0.42, 0.51, 0.62))
		_draw_biome_bests(x, avail, ry + 54.0 + 18.0)
		return
	var row_h := 26.0
	var limit := mini(_history.size(), int(maxf(1.0, (556.0 - ry) / row_h)))
	for i in limit:
		if typeof(_history[i]) != TYPE_DICTIONARY:
			continue
		var entry: Dictionary = _history[i]
		var rr := Rect2(x, ry + i * row_h, avail, row_h - 2.0)
		if i % 2 == 0:
			UiKit.draw_panel(self, rr, Color(1, 1, 1, 0.014), Color.TRANSPARENT, 6, 0)
		var wave := int(entry.get("wave", 1))
		var col := Color(0.86, 0.91, 0.97)
		if wave >= 30:
			col = XMAS_GOLD
		elif wave >= 20:
			col = XMAS_GREEN
		UiKit.draw_text(self, "%d" % (i + 1), Vector2(rr.position.x + 8, rr.position.y + 17), 7,
			Color(0.34, 0.43, 0.54))
		UiKit.draw_text(self, "WAVE %d" % wave, Vector2(rr.position.x + 24, rr.position.y + 17), 9, col)
		UiKit.draw_text(self, "%s SOULS" % _fmt(int(entry.get("souls", 0))),
			Vector2(rr.position.x + 96, rr.position.y + 17), 8, XMAS_GOLD)
		UiKit.draw_text(self, "LV %d" % int(entry.get("level", 1)),
			Vector2(rr.position.x + 196, rr.position.y + 17), 8, Color(0.62, 0.72, 0.84))
		UiKit.draw_text(self, _fmt_time(int(entry.get("time", 0))),
			Vector2(rr.position.x + 244, rr.position.y + 17), 8, Color(0.52, 0.63, 0.75))
		UiKit.draw_text(self, "%d BOSS" % int(entry.get("bosses", 0)),
			Vector2(rr.position.x + 304, rr.position.y + 17), 8, XMAS_RED)
		UiKit.draw_text(self, "A%d  T%d" % [int(entry.get("act", 1)), int(entry.get("threat", 0))],
			Vector2(rr.position.x + 356, rr.position.y + 17), 8, Color(0.70, 0.56, 0.92))
		var daily_mark := bool(entry.get("daily", false))
		var cursed_wave := int(entry.get("cursed_depth", 0))
		if avail >= 560.0:
			if daily_mark:
				UiKit.draw_text(self, "D", Vector2(rr.position.x + 414, rr.position.y + 17), 8, XMAS_ICE)
			if cursed_wave > 0:
				UiKit.draw_text(self, "C%d" % cursed_wave, Vector2(rr.position.x + 440, rr.position.y + 17), 8, Color("#ff8787"))
		elif daily_mark or cursed_wave > 0:
			var mark := "D" if daily_mark else ""
			if cursed_wave > 0:
				mark += "C%d" % cursed_wave
			UiKit.draw_text(self, mark, Vector2(rr.position.x + 414, rr.position.y + 17), 8,
				XMAS_ICE if daily_mark else Color("#ff8787"))
		UiKit.draw_text_right(self, _biome_label(String(entry.get("biome", ""))),
			Vector2(rr.end.x - 10.0, rr.position.y + 17), 8, Color(0.44, 0.70, 0.58))
	_draw_biome_bests(x, avail, ry + limit * row_h + 18.0)


## Per-biome bests, two columns, only for the biomes that exist in Balance so the
## order never depends on dictionary iteration.
func _draw_biome_bests(x: float, avail: float, y: float) -> void:
	if y > 600.0:
		return
	_section_label("BIOME BESTS", x, y, Color(0.52, 0.63, 0.75))
	UiKit.draw_text_right(self, "HIGHEST WAVE REACHED", Vector2(x + avail, y), 7, Color(0.34, 0.43, 0.54))
	var keys: Array = ["frostline", "frostfall"]
	for k in Balance.BIOMES:
		if not (k in keys):
			keys.append(String(k))
	var col_w := (avail - 18.0) * 0.5
	for i in keys.size():
		var kid := String(keys[i])
		var col := i % 2
		var row := i / 2
		var bx := x + col * (col_w + 18.0)
		var by := y + 10.0 + row * 30.0
		if by > 640.0:
			break
		var best := GameState.biome_best(kid)
		var tint := Color(0.44, 0.70, 0.58) if best > 0 else Color(0.28, 0.36, 0.46)
		UiKit.draw_text(self, _biome_label(kid), Vector2(bx, by + 12.0), 8,
			Color(0.76, 0.85, 0.94) if best > 0 else Color(0.42, 0.50, 0.60))
		UiKit.draw_text_right(self, ("WAVE %d" % best) if best > 0 else "NOT YET",
			Vector2(bx + col_w, by + 12.0), 8, tint)
		UiKit.draw_progress(self, Rect2(bx, by + 17.0, col_w, 4),
			clampf(float(best) / 40.0, 0.0, 1.0), tint, XMAS_PINE, 2)

## One sentence that matches the switches, in all four combinations. The old
## version defaulted to the reduced-motion sentence, so a player with everything
## off was told motion was reduced.
func _options_note(reduced: bool, signal_on: bool) -> String:
	if reduced and signal_on:
		return "Reduced motion and signal mode are both on. Nothing relies on colour alone."
	if reduced:
		return "Motion is reduced: shake and ambience are off. Gameplay is unchanged."
	if signal_on:
		return "Signal mode: rarity and state are always spelled out in words and shapes."
	return "Standard presentation: full motion, full colour, no worded labels."


func _draw_options_body(vp: Vector2) -> void:
	var x := _content_x
	var avail := _content_w if not _compact else vp.x - 28.0
	var y := 582.0 if not _compact else 120.0 + 11 * 70.0
	if y > vp.y - 44.0:
		return
	var reduced: bool = GameState.reduced_motion()
	var signal_on: bool = GameState.signal_mode()
	var note := _options_note(reduced, signal_on)
	UiKit.draw_panel(self, Rect2(x, y, avail, 34.0), Color(0.06, 0.09, 0.12, 0.9), Color(1, 1, 1, 0.06), 9, 1)
	draw_circle(Vector2(x + 14, y + 17), 3.0, Color(0.42, 0.88, 0.58) if (reduced or signal_on) else Color(0.36, 0.45, 0.56))
	UiKit.draw_text(self, note, Vector2(x + 26, y + 21), 8, Color(0.56, 0.68, 0.80))

## ---------------------------------------------------------------------------
## SMALL HELPERS
## ---------------------------------------------------------------------------
func dash_line(from: Vector2, width: float, color: Color) -> void:
	var x := 0.0
	while x < width:
		draw_rect(Rect2(from.x + x, from.y, 3.0, 1.0), color)
		x += 7.0

func _biome_label(id: String) -> String:
	if id.is_empty():
		return "UNKNOWN"
	return String(Balance.BIOMES.get(id, {}).get("name", id)).to_upper()

func _fmt(value: int) -> String:
	var neg := value < 0
	var s := str(absi(value))
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return ("-" + out) if neg else out

func _fmt_time(seconds: int) -> String:
	var m := maxi(0, seconds) / 60
	var s := maxi(0, seconds) % 60
	return "%d:%02d" % [m, s]

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		return

