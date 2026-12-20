extends "res://scripts/ui/ui_lobby_next.gd"
## THE SURVIVOR LOBBY (v2.4 "Alpine Outpost at Night") - the main menu as a
## game poster with a control panel on top. A cinematic procedural night
## scene (LobbyBackdrop) sits behind everything; a persistent nav rail swaps
## four panes in place (PLAY, PREP, RECORDS, OPTIONS), a right-hand survivor
## dossier always answers "what does the next run look like", and every card
## is a glass card with depth and motion. No image assets.
##
## Script layout (no logic is hidden here):
##   ui_kit.gd             fonts, gradients, keycaps, icons, contrast helpers
##   lobby_backdrop.gd     procedural night scene (alpine outpost backdrop)
##   ui_lobby_next.gd      style layer, extends Control: layout shell, card
##                         painter (hero / standard / switch / chip), rail,
##                         dossier, descent route, page bodies, footer
##   lobby_nav_underlay.gd compact tab pill underlay (attached per button)
##   main_menu.gd          extends ui_lobby_next.gd: pages, cards, live copy,
##                         actions, overlays, hotkeys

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
## The Threat card is the only way to pick the next run's difficulty. A
## blocked click writes the reason onto the card itself instead of a silent
## notification the lobby never draws.
var settings_overlay: Control = null
var tutorial_overlay: Control = null
var codex_overlay: Control = null
var event_overlay: Control = null
var credits_overlay: Control = null
var profile_overlay: Control = null
var living_overlay: Control = null
var online_overlay: Control = null
var party_overlay: Control = null

## Behave-layer scratch state (focus order, settings snapshot, threat toast).
var buttons: Array = []
var _settings_snapshot := ""
var _threat_msg := ""
var _threat_msg_timer: Timer = null

## v2.4 perf: idle redraws are capped and stop entirely when nothing animates.
const IDLE_FRAME_MIN := 1.0 / 30.0 - 0.001
var _last_frame_ms := -1
var _anim_until_ms := -1
var _next_tick_ms := 0
var redraw_frames := 0
var idle_skips := 0

func _ready() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	UiKit.setup_menu_root(self)
	theme = UiKit.get_theme()
	# The night outpost sits at the very bottom of the stack.
	_mount_backdrop()
	_build()
	_make_dossier_node()
	_layout()
	set_process_unhandled_input(true)
	if AudioManager.has_method("play"):
		_click()
	# Play the classic 120 animation home once (the content animates on top of
	# the new backdrop).
	if GameState.reduced_motion():
		_anim_until_ms = -1

func _exit_tree() -> void:
	if GameState.settings_changed.is_connected(_on_settings_changed):
		GameState.settings_changed.disconnect(_on_settings_changed)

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
	var tut_pages: Array = ["play"]
	if _is_new_player() or not _tutorial_seen():
		tut_pages.append("prep")
	cards["tutorial"] = _add_card("tutorial", _make_card("HOW TO PLAY",
		"CONTROLS, SOULS & REBIRTH", "book", TINT_ICE, _on_tutorial_pressed), "tutorial", ["play", "prep"])
	cards["codex"] = _add_card("codex", _make_card("BUILD CODEX",
			"SYNERGIES, PATHS & DISCOVERY", "card", TINT_GOLD, _open_codex), "codex", ["play"])
	# v1.7 quick access: the three switches a returning player actually flips.
	cards["quick_motion"] = _add_card("quick_motion",
		_make_chip("reduced_motion", "MOTION", TINT_ICE), "quick_motion", ["play"])
	cards["quick_signal"] = _add_card("quick_signal",
		_make_chip("signal_mode", "SIGNAL", TINT_GOLD), "quick_signal", ["play"])
	cards["quick_text"] = _add_card("quick_text",
		_make_chip("ui_scale", "TEXT", TINT_GREEN), "quick_text", ["play"])

	# --- PREP ---------------------------------------------------------------
	var start := _make_start_card()
	_add_card("start", start, "start", ["prep"])
	cards["threat"] = _add_card("threat", _make_card("THREAT",
		"THREAT 0 - CALM", "danger", TINT_RED, _cycle_threat), "threat", ["prep"])
	cards["threat"].tooltip_text = "Threat ladder: the difficulty of your next run. Clear Act IV at T%d to unlock the next tier." % int(
		SaveManager.data.get("descent", {}).get("threat_unlocked", 0))
	_add_threat_arrows(cards["threat"])
	cards["daily"] = _add_card("daily", _make_card("DAILY DESCENT",
		"ONE FIXED ROUTE - GLOBAL", "star", TINT_ICE, _start_daily), "daily", ["play"])
	# Online ladder + cloud save (Supabase). Sits on PLAY so it is one click from
	# the lobby; the panel is fully non-blocking when offline.
	cards["online"] = _add_card("online", _make_card("ONLINE LADDER",
		"GLOBAL LADDER & CLOUD SAVE", "star", TINT_ONLINE, _open_online), "online", ["play"])
	# v2.2: two-player online co-op (Supabase Realtime rooms).
	cards["coop"] = _add_card("coop", _make_card("PARTY CO-OP",
		"PLAY WITH A FRIEND - ROOM CODE", "revive", TINT_COOP, _open_party), "coop", ["play"])
	cards["tree"] = _add_card("tree", _make_card("SKILL TREE",
		"SPEND SOULS TO BEGIN", "star", TINT_ICE, _open_tree), "tree", ["prep"])
	cards["rebirth"] = _add_card("rebirth", _make_card("REBIRTH & PACTS",
		"RESET FOR PERMANENT POWER", "revive", TINT_GOLD, _open_rebirth), "rebirth", ["prep"])
	cards["event_card"] = _add_card("event_card", _make_card("WINTERFEST",
		"SEASONAL EVENT", "snow", TINT_ICE, _open_event), "event_card", ["prep"])
	cards["tutorial2"] = _add_card("tutorial2", _make_card("HOW TO PLAY",
		"THE 60-SECOND BRIEFING", "book", TINT_ICE, _on_tutorial_pressed), "tutorial2", ["prep"])

	# --- RECORDS ------------------------------------------------------------
	cards["profile"] = _add_card("profile", _make_card("PROFILE",
		"BADGES, DISCOVERY, TOTALS", "level", TINT_GOLD, _open_awards), "profile", ["records"])
	cards["codex2"] = _add_card("codex2", _make_card("BUILD CODEX",
		"EVERY CARD YOU HAVE MET", "card", TINT_GOLD, _open_codex), "codex2", ["records"])
	# v2.0: the offline living-game tools - save backup, challenge codes and the
	# local Daily archive. RECORDS is where records live, so the door is here.
	cards["living"] = _add_card("living", _make_card("LIVING GAME",
		"BACKUP, CODES & DAILY ARCHIVE", "star", TINT_GOLD, _open_living), "living", ["records"])

	# --- OPTIONS ------------------------------------------------------------
	cards["loud"] = _add_card("loud", _make_card("LOUD", "FULL MIX", "fire", TINT_GOLD,
		func(): _set_audio("loud")), "loud", ["options"])
	cards["standard"] = _add_card("standard", _make_card("STANDARD", "BALANCED MIX", "bell", TINT_GREEN,
		func(): _set_audio("standard")), "standard", ["options"])
	cards["quiet"] = _add_card("quiet", _make_card("QUIET", "NIGHT MIX", "slow", TINT_ICE,
		func(): _set_audio("quiet")), "quiet", ["options"])
	cards["motion"] = _add_card("motion", _make_toggle_card("REDUCED MOTION",
		"reduced_motion", "SHAKE, FLASHES & AMBIENCE", "slow", TINT_ICE), "motion", ["options"])
	cards["signal"] = _add_card("signal", _make_toggle_card("SIGNAL MODE",
		"signal_mode", "LABELS INSTEAD OF COLOUR ONLY", "danger", TINT_GOLD), "signal", ["options"])
	cards["contrast"] = _add_card("contrast", _make_toggle_card("HIGH CONTRAST",
		"high_contrast", "THICKER, BRIGHTER OUTLINES", "eye", TINT_ICE), "contrast", ["options"])
	cards["sounds"] = _add_card("sounds", _make_toggle_card("UI SOUNDS",
		"ui_sounds", "CLICKS & PAGE TICKS", "bell", TINT_GREEN), "sounds", ["options"])
	cards["text"] = _add_card("text", _make_textscale_card(), "text", ["options"])
	cards["flourish"] = _add_card("flourish", _make_toggle_card("FLOURISHES",
		"flourishes", "BOSS & WAVE BANNERS", "bell", TINT_GOLD), "flourish", ["options"])
	cards["lowend"] = _add_card("lowend", _make_toggle_card("LOW-END MODE",
		"low_end_mode", "FEWER BODIES, SAME WAVES", "speed", TINT_GREEN), "lowend", ["options"])
	cards["settings"] = _add_card("settings", _make_card("ALL SETTINGS",
		"AUDIO · DISPLAY · CONTROLS", "settings", Color(0.70, 0.80, 0.86), _open_settings), "settings", ["options"])
	cards["credits"] = _add_card("credits", _make_card("MUSIC & CREDITS",
		"TRACK, LINKS, THANKS", "collect", TINT_ICE, _open_credits), "credits", ["options"])
	cards["quit"] = _add_card("quit", _make_card("QUIT", "RETURN TO DESKTOP", "power", TINT_RED,
		func(): _click(); get_tree().quit()), "quit", ["options"])

	# Persistent side-panel tile (drawn as the dossier's event ribbon).
	event_button = _make_event_button()
	add_child(event_button)
	# Rail: Survivor card (replaces the old fake-selected REBIRTH pill).
	awards_button = _make_survivor_button()
	add_child(awards_button)
	# Rail: consistent ghost row for MUSIC & CREDITS.
	credits_button = _make_ghost_button("MUSIC & CREDITS", _open_credits)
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
	var b = _MenuCard.new()
	b.custom_minimum_size = min_size
	b.clip_contents = true
	b.setup(self, "", T_STANDARD, color, "star", not (Mobile != null and Mobile.touch_ui))
	if callback.is_valid():
		b.pressed.connect(callback)
	b.set_meta("accent", color)
	return b

func _add_copy_label(b: Button, lname: String, text: String, pos: Vector2, size_px: int, color: Color,
		disp: bool = true) -> Label:
	var l := UiKit.display(text, size_px, color) if disp else UiKit.label(text, size_px, color)
	l.name = lname
	l.position = pos
	l.size = Vector2(10, 10)
	l.clip_text = true
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Painted by the card itself; the Label keeps the copy as the single source
	# of truth (tests read it) and becomes the accessible name.
	l.visible = false
	b.add_label(l)
	return l

func _make_card(title: String, subtitle: String, icon_name: String, color: Color,
		callback: Callable) -> Button:
	var b := _base_card(Vector2(320, 80), color, callback)
	b.configure(T_STANDARD, color, icon_name, true)
	_add_copy_label(b, "Title", title, Vector2(72, 14), 17, Color(0.96, 0.98, 1.0))
	var sub := _add_copy_label(b, "Subtitle", subtitle, Vector2(72, 40), 11, Color(0.68, 0.76, 0.85), false)
	sub.size = Vector2(10, 10)
	return b

func _make_toggle_card(title: String, key: String, subtitle: String,
		icon_name: String, color: Color) -> Button:
	var b := _make_card(title, subtitle, icon_name, color, func(): _toggle(key))
	b.set_meta("toggle_key", key)
	b.configure(T_SWITCH, color, icon_name, true)
	sub_labels[key] = b.get_node("Subtitle")
	return b

func _make_chip(key: String, label: String, color: Color) -> Button:
	var b := _make_card(label, "", "slow", color, func(): _toggle_chip(key))
	b.configure(T_CHIP, color, "slow", true)
	b.set_meta("chip_key", key)
	var lbl := b.get_node_or_null("ChipLabel") as Label
	if lbl != null:
		lbl.text = label
	_clear_copy_labels(b)
	_add_copy_label(b, "ChipLabel", label, Vector2(28, 14), 14, Color(0.92, 0.96, 1.0))
	_add_copy_label(b, "ChipValue", "", Vector2(0, 14), 13, Color(0.72, 0.80, 0.88))
	return b

func _clear_copy_labels(b: Button) -> void:
	for id in ["Title", "Subtitle", "ChipLabel", "ChipValue"]:
		var n := b.get_node_or_null(id)
		if n != null:
			n.queue_free()

func _make_textscale_card() -> Button:
	var b := _make_card("TEXT SIZE", "", "level", TINT_GREEN, func(): _cycle_text_scale())
	b.set_meta("textscale", true)
	sub_labels["ui_scale"] = b.get_node("Subtitle")
	return b

func _make_start_card() -> Button:
	var b := _base_card(Vector2(320, 104), XMAS_GREEN, _start_run)
	b.configure(T_HERO, XMAS_GREEN, "play", true)
	b.set_meta("hero", true)
	_add_copy_label(b, "Title", "BEGIN RUN", Vector2(94, 10), 42, Color.WHITE)
	var sub := _add_copy_label(b, "Subtitle", "ENTER THE HORDE", Vector2(96, 66), 11, Color(XMAS_GOLD.r, XMAS_GOLD.g, XMAS_GOLD.b, 0.92), false)
	sub.size = Vector2(10, 10)
	return b

func _make_play_card() -> Button:
	var b := _base_card(Vector2(330, 124), TINT_GOLD, _on_play_pressed)
	b.configure(T_HERO, TINT_GOLD, "play", not (Mobile != null and Mobile.touch_ui))
	b.set_meta("hero", true)
	_add_copy_label(b, "Title", "PLAY", Vector2(94, 12), 48, Color.WHITE)
	_add_copy_label(b, "Subtitle", "ENTER THE HORDE", Vector2(96, 80), 11, Color(XMAS_GOLD.r, XMAS_GOLD.g, XMAS_GOLD.b, 0.92), false)
	return b

func _make_text_link(text: String, color: Color, callback: Callable) -> Button:
	var b := _make_ghost_button(text, callback)
	b.add_theme_font_size_override("font_size", 11)
	b.add_theme_color_override("font_color", color)
	return b

func _make_event_button() -> Button:
	var b := Button.new()
	b.text = ""
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	b.pressed.connect(_open_event)
	b.tooltip_text = "Winterfest event hub"
	b.z_index = 1
	return b

## ---------------------------------------------------------------------------
## PAGE SWITCHING
## ---------------------------------------------------------------------------
## Every card's copy is derived from a setting. Watching the values instead
## of the call sites keeps the pane honest without refreshing on every
## volume-slider tick.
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
## toggle subtitles. A switch flipped outside this screen used to leave the
## card saying "OFF" while the setting was on. The check reads the subtitle's
## own first word instead of diffing snapshots, because several screens call
## set_access() for every toggle on every refresh.
func _repaint_stale_toggles() -> void:
	for key in TOGGLE_KEYS:
		var sub: Label = sub_labels.get(key, null)
		if sub == null:
			continue
		var said_on := String(sub.text).strip_edges().split(" ", false)[0] == "ON"
		if said_on != bool(GameState.get_setting(key, false)):
			set_toggle_copy(key)

func _set_page(index: int, announce: bool = true, focus: bool = false, animate: bool = true) -> void:
	var next := clampi(index, 0, PAGES.size() - 1)
	var changed := next != page
	if announce and changed:
		_click()
	page = next
	_update_nav_colors()
	_sync_history()
	_build_briefing()
	_repaint_panel()
	_dirty = true
	_layout()
	_update_card_visibility()
	# Keyboard paging must carry focus into the new pane.
	if focus:
		_focus_first()
	# 140 ms fade + 8 px slide on a real page switch (off for reduced motion,
	# and for the programmatic page changes captures and the gate make).
	if changed and announce and animate:
		_start_page_anim(1 if next > _page_prev else -1)
		for id in cards:
			var b = cards[id]
			if b.visible and b.has_method("reveal"):
				b.reveal(true)
		_wake_anim(0.16)
	elif not changed and not announce:
		for id in cards:
			var b2 = cards[id]
			if b2.has_method("reveal"):
				b2.reveal(false)
	_page_prev = next
	queue_redraw()

func _update_card_visibility() -> void:
	var name_now: String = PAGES[page]
	for id in cards:
		var b: Button = cards[id]
		var pages: Array = b.get_meta("pages", [])
		b.visible = name_now in pages
		if b.visible and b.has_method("set_contrast"):
			b.set_contrast(_hi)
	if event_button != null:
		event_button.visible = not _compact
	if awards_button != null:
		awards_button.visible = not _compact
	if credits_button != null:
		credits_button.visible = not _compact

## ---------------------------------------------------------------------------
## LAYOUT
## ---------------------------------------------------------------------------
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
	_update_card_visibility()
	_sync_backdrop(vp, _compact)
	if _dossier_node != null:
		_dossier_node.queue_redraw()

func _layout_desktop(vp: Vector2) -> void:
	if _compact_underlay != null:
		_compact_underlay.size = Vector2.ZERO
		_compact_underlay.position = Vector2.ZERO
	# Fit the rail + content + dossier into the height the page actually has
	# (top bar 58, header ~58, footer 34) so 1280x720, 1700x984 and 1920x1080
	# all balance instead of clipping the bottom row.
	var header_h := 56.0
	var row_h: Array = []
	for h in PAGE_ROWS[PAGES[page]]:
		row_h.append(float(h))
	var rows: Array = CARD_ROWS[PAGES[page]]
	var gap := 12.0
	var avail_h: float = vp.y - TOPBAR_H - header_h - 34.0 - 14.0 - gap * (rows.size() - 1)
	var sum_h := 0.0
	for h in row_h:
		sum_h += float(h)
	var shrink := 1.0
	if sum_h > avail_h:
		shrink = clampf(avail_h / sum_h, 0.72, 1.0)
		for i in row_h.size():
			row_h[i] = float(row_h[i]) * shrink
	_rail_x = 22.0
	_rail_w = 176.0 if vp.x >= 1180.0 else 156.0
	var gap_row := RAIL_ROW_GAP * shrink
	var row_h_rail := RAIL_ROW_H * lerpf(0.84, 1.0, shrink)
	for i in nav_buttons.size():
		var b: Button = nav_buttons[i]
		b.position = Vector2(_rail_x, RAIL_TOP + i * (row_h_rail + gap_row))
		b.custom_minimum_size = Vector2(_rail_w, row_h_rail)
		b.size = Vector2(_rail_w, row_h_rail)
		var lbl := b.get_node_or_null("Title") as Label
		if lbl != null:
			lbl.position.y = row_h_rail * 0.5 - 12.0
			lbl.size = Vector2(_rail_w - 70.0, 24.0)
	var side_w := clampf(vp.x * 0.218, 252.0, 292.0)
	if vp.y >= 900.0:
		side_w = clampf(side_w * 1.06, 252.0, 310.0)
	_side_rect = Rect2(vp.x - 22.0 - side_w, TOPBAR_H + 44.0, side_w, vp.y - TOPBAR_H - 44.0 - 46.0)
	_content_x = _rail_x + _rail_w + 24.0
	_content_w = _side_rect.position.x - 26.0 - _content_x
	var start_y := TOPBAR_H + header_h + 4.0
	_cards_y = start_y
	_cards_end_y = _place_cards(vp, start_y, row_h, gap, shrink)
	# The dossier's event ribbon fills the bottom slot; the Button sits on it.
	if event_button != null:
		event_button.position = Vector2(_side_rect.position.x + 17.0, _side_rect.end.y - 12.0 - 58.0)
		event_button.size = Vector2(_side_rect.size.x - 34.0, 58.0)
	# Survivor card under the rail; ghost row at the bottom of the rail column.
	var rail_bottom := RAIL_TOP + nav_buttons.size() * (row_h_rail + gap_row) + 10.0
	if awards_button != null:
		awards_button.position = Vector2(_rail_x - 4.0, rail_bottom)
		awards_button.custom_minimum_size = Vector2(_rail_w + 8.0, SURVIVOR_H)
		awards_button.size = Vector2(_rail_w + 8.0, SURVIVOR_H)
	if credits_button != null:
		var credit_y := awards_button.position.y + SURVIVOR_H + 16.0 if awards_button != null else rail_bottom + 10.0
		credit_y = minf(credit_y, vp.y - 34.0 - GHOST_H - 8.0)
		credits_button.position = Vector2(_rail_x - 4.0, credit_y)
		credits_button.custom_minimum_size = Vector2(_rail_w + 8.0, GHOST_H)
		credits_button.size = Vector2(_rail_w + 8.0, GHOST_H)

func _place_cards(_vp: Vector2, start_y: float, row_h: Array, gap: float, shrink: float = 1.0) -> float:
	var name_now: String = PAGES[page]
	if name_now == "play":
		return _place_play(start_y, gap, shrink)
	var rows: Array = CARD_ROWS.get(name_now, [])
	var y := start_y
	var half := (_content_w - gap) * 0.5
	var third := (_content_w - gap * 2.0) / 3.0
	for r in rows.size():
		var ids: Array = rows[r]
		var h: float = float(row_h[r]) if r < row_h.size() else 78.0
		var span := ids.size()
		var w := _content_w if span <= 1 else (half if span == 2 else third)
		for c in span:
			_place_one(String(ids[c]), Vector2(_content_x + c * (w + gap), y), Vector2(w, h))
		y += h + gap
	return y - gap

## PLAY: the hero banner + short cards share one hero column, the two tall
## "social" cards (DAILY DESCENT, ONLINE LADDER) stack beside it, and PARTY
## CO-OP spans the bottom of the 2 x 2 block (with the DATE / LIVE chips).
##   [  how to play  | build codex ]   [ daily descent ]
##   [  quick motion | quick signal]   [ online ladder ]
##   [              PLAY             ]
##   [                   party co-op                  ]
func _place_play(start_y: float, gap: float, shrink: float) -> float:
	var col_a := _content_w * 0.545
	var col_b := _content_w - col_a - gap
	var r1: float = 84.0 * shrink
	var r2: float = 52.0 * shrink
	var r3: float = 60.0 * shrink
	var half_a := (col_a - gap) * 0.5
	var third_a := (col_a - gap * 2.0) / 3.0
	var y_bottom: float = 0.0
	# Column A: how-to + codex, quick toggles, big hero.
	_place_one("tutorial", Vector2(_content_x, start_y), Vector2(half_a, r1))
	_place_one("codex", Vector2(_content_x + half_a + gap, start_y), Vector2(half_a, r1))
	var y2 := start_y + r1 + gap
	_place_one("quick_motion", Vector2(_content_x, y2), Vector2(third_a, r2))
	_place_one("quick_signal", Vector2(_content_x + third_a + gap, y2), Vector2(third_a, r2))
	_place_one("quick_text", Vector2(_content_x + (third_a + gap) * 2.0, y2), Vector2(third_a, r2))
	var y3 := y2 + r2 + gap
	var hero_h := maxf(r1 * 1.95, r3 * 1.5)
	_place_one("play", Vector2(_content_x, y3), Vector2(col_a, hero_h))
	y_bottom = y3 + hero_h
	# Column B: daily + online stacked, then party co-op under them.
	var bx := _content_x + col_a + gap
	var tall: float = maxf(r1 * 1.35, 112.0 * shrink)
	_place_one("daily", Vector2(bx, start_y), Vector2(col_b, tall))
	_place_one("online", Vector2(bx, start_y + tall + gap), Vector2(col_b, tall))
	var coop_y := start_y + tall * 2.0 + gap * 2.0
	_place_one("coop", Vector2(bx, coop_y), Vector2(col_b, r3))
	y_bottom = maxf(y_bottom, coop_y + r3)
	return y_bottom

func _place_one(id: String, pos: Vector2, sz: Vector2) -> void:
	var card := _card_node(id)
	if card == null:
		return
	card.position = pos
	card.custom_minimum_size = Vector2.ZERO
	card.size = sz
	if id == "play":
		_play_rect = Rect2(pos, sz)

func _card_node(id: String) -> Button:
	var n = cards.get(id, null)
	if n is Button:
		return n
	return null

func _compact_rh(id: String) -> float:
	return 82.0 if id in ["play", "start"] else 58.0

func _layout_compact(vp: Vector2) -> void:
	# Touch / small windows. When every row fits, the rows are laid out as
	# wide list cards with the page body under them. When they do not (a short
	# 1280x720 viewport with the long OPTIONS page), the cards switch to a 3-up
	# grid sized from the measured space below the page body so everything
	# stays visible without scrolling.
	var pad := 14.0
	var nav_w := (vp.x - pad * 2.0) / float(maxi(1, nav_buttons.size()))
	var tab_h := 40.0
	for i in nav_buttons.size():
		var b: Button = nav_buttons[i]
		b.position = Vector2(pad + i * nav_w, 62.0)
		b.custom_minimum_size = Vector2(nav_w - 4.0, tab_h)
		b.size = Vector2(nav_w - 4.0, tab_h)
		var lbl := b.get_node_or_null("Title") as Label
		if lbl != null:
			lbl.position = Vector2(0, 7)
			lbl.size = Vector2(nav_w - 4.0, 24)
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_content_x = pad
	_content_w = vp.x - pad * 2.0
	_side_rect = Rect2()
	if _compact_underlay != null:
		_compact_underlay.position = Vector2(0.0, 56.0)
		_compact_underlay.size = Vector2(vp.x, 62.0)
		_compact_underlay.show()
		_compact_underlay.queue_redraw()
	var rows: Array = CARD_ROWS.get(PAGES[page], [])
	var gap := 8.0
	var y0 := _compact_top()
	var row_hs: Array = []
	var total := 0.0
	for row in rows:
		var rh := 0.0
		for id in row:
			rh = maxf(rh, _compact_rh(String(id)))
		row_hs.append(rh)
		total += rh + gap
	total -= gap
	var body_top := y0 + total + 10.0
	var body_h := _compact_body_height(PAGES[page])
	# Landscape touch screens (Chromebook / phone) have plenty of width, so
	# the 3-up grid always fits better than a tall single-column list; the
	# list stays for narrow portrait windows.
	var grid := body_top + body_h > vp.y - 36.0 or vp.x >= vp.y * 1.15
	var y := y0
	if grid:
		# Group every card of the page into grid rows of up to three. A hero
		# card (PLAY / BEGIN RUN) takes a row of its own; the rest flow three
		# per row in order, so no row is ever left with one or two cards.
		var flat: Array = []
		for row in rows:
			for id in row:
				flat.append(String(id))
		var groups: Array = []
		var cur: Array = []
		for id in flat:
			var is_hero: bool = id == "play" or id == "start"
			if cur.size() >= 3 or (is_hero and not cur.is_empty()) or (is_hero and cur.is_empty() and not groups.is_empty() and false):
				groups.append(cur)
				cur = []
			cur.append(id)
			if is_hero:
				groups.append(cur)
				cur = []
		if not cur.is_empty():
			groups.append(cur)
		var grid_rows := groups.size()
		var hero_rows := 0
		for gr in groups:
			if (gr as Array).size() == 1:
				hero_rows += 1
		var avail := vp.y - 36.0 - 10.0 - body_h - y0 - gap * float(maxi(0, grid_rows - 1))
		var rh_grid := clampf(avail / (float(maxi(1, grid_rows)) + 0.35 * float(hero_rows)), 44.0, 62.0)
		# Short pages leave spare height: spread the rows so the grid fills
		# the column instead of hugging the top.
		var used := rh_grid * float(grid_rows) + gap * float(maxi(0, grid_rows - 1))
		var free_h := maxf(0.0, avail - used)
		if free_h > 0.0 and grid_rows > 0:
			var extra_gap := minf(12.0, free_h / float(grid_rows + 1))
			y0 += extra_gap
			gap += extra_gap
			y = y0
		for gr in groups:
			var n: int = (gr as Array).size()
			var x := _content_x
			var ww := _content_w if n == 3 else (_content_w - gap * float(n - 1)) / float(n)
			if n == 1:
				ww = _content_w
			elif n == 2:
				ww = (_content_w - gap) * 0.5
			else:
				ww = (_content_w - gap * 2.0) / 3.0
			var row_h := rh_grid * (1.35 if n == 1 else 1.0)
			for id in gr:
				_place_one(String(id), Vector2(x, y), Vector2(ww, row_h))
				x += ww + gap
			y += row_h + gap
		_cards_end_y = y - gap
		_cards_y = y - gap
	else:
		for r in rows.size():
			var row: Array = rows[r]
			var rh: float = row_hs[r]
			for id in row:
				_place_one(String(id), Vector2(_content_x, y), Vector2(_content_w, rh))
				y += rh + gap
		_cards_y = y - gap
		_cards_end_y = y - gap

func _compact_top() -> float:
	# Below the tab row (62..102) and the compact page header (108..138).
	return 148.0

## Estimated height of the page body drawn below the compact cards.
func _compact_body_height(page_name: String) -> float:
	match page_name:
		"play": return 168.0
		"prep": return 100.0
		"options": return 46.0
	return 0.0

func _apply_text_scale() -> void:
	# Copy is painted by the cards themselves at fixed, readable sizes; the
	# setting still cycles and the cards' labels carry the live text.
	pass

## ---------------------------------------------------------------------------
## LIVE COPY
## ---------------------------------------------------------------------------
func _refresh_all_copy() -> void:
	_sync_history()
	_refresh_briefing()
	_repaint_panel()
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
		var mix_card = b
		if mix_card.has_method("set_extra"):
			mix_card.set_extra("ON" if id == preset else "")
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
			e_sub.text = ("LIVE  ·  %s" % Seasonal.countdown_text()) if Seasonal.is_active() else "RETURNS DECEMBER 1"
		if event_card.has_method("set_chip"):
			event_card.set_chip(false, "")
		if event_card.has_method("set_extra"):
			event_card.set_extra("LIVE" if Seasonal.is_active() else "")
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
		if daily_card.has_method("set_extra"):
			var dd := str(int(DailyRun.today().right(2)))
			daily_card.set_extra("TODAY " + dd if dd != "" else "")
	var online_card := _card_node("online")
	if online_card != null and online_card.has_method("set_extra"):
		online_card.set_extra("LIVE")
	_refresh_chips()
	if awards_button != null:
		awards_button.tooltip_text = "PROFILE %d/%d" % [GameState.achievements().size(), AchievementDatabase.count()]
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
		if b.has_method("set_chip"):
			b.set_chip(on, String(spec[2]))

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
	if b.has_method("set_switch"):
		b.set_switch(on)
	queue_redraw()

## ---------------------------------------------------------------------------
## ACTIONS
## ---------------------------------------------------------------------------
## One gate for every menu blip, so "UI sounds" is a real switch and not a
## suggestion. Gameplay audio never routes through here.
func _click() -> void:
	if GameState.ui_sounds():
		AudioManager.play("ui")

## High contrast: every card, tile and dossier border goes through the
## contrast-aware helpers (UiKit._contrastize) and is re-authored here.
func _apply_contrast() -> void:
	_hi = GameState.high_contrast()
	for id in cards:
		var b = cards[id]
		if b.has_method("set_contrast"):
			b.set_contrast(_hi)
	queue_redraw()
	if _backdrop != null:
		_backdrop.queue_redraw()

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

func _start_run() -> void:
	_click()
	# Leaving a co-op room means a solo run: drop the partner link cleanly.
	if Net.active:
		Net.leave()
	GameState.coop_start = {}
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
	for spec in [[-1, "<", -74.0], [1, ">", -42.0]]:
		var b := UiKit.button(String(spec[1]), Vector2(28, 28), XMAS_RED)
		b.custom_minimum_size = Vector2(28, 28)
		b.add_theme_font_size_override("font_size", 14)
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
		# Say it on the card instead of a notification the lobby never draws.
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
	_wake_anim(0.25)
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
	GameState.forced_biome = "frostfall"
	_start_run()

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

## Keep the Records pane's copy of the run history in sync with the save
## (newest first, as GameState stores it).
func _sync_history() -> void:
	if GameState.has_method("run_history"):
		_history = GameState.run_history()
	else:
		_history = SaveManager.data.get("run_history", []) if SaveManager.data is Dictionary else []

## Repaint the dossier child after any state that feeds its copy changes.
func _repaint_panel() -> void:
	queue_redraw()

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
## PROCESS / DRAW - throttled. 30 fps idle cap, no redraws when nothing moves.
## ---------------------------------------------------------------------------
## Tell the lobby something is animating for the next `secs` seconds so the
## throttled loop keeps ticking at ~30 fps until it settles.
func _wake_anim(secs: float) -> void:
	_anim_until_ms = maxi(_anim_until_ms, Time.get_ticks_msec() + int(secs * 1000.0))


func _anything_animating() -> bool:
	if _any_overlay_open():
		return false
	if _page_fade_time >= 0.0 and _page_anim_ease() < 0.999:
		return true
	for id in cards:
		var b = cards[id]
		if b.visible and b.has_method("animating") and b.animating():
			return true
	for nb in nav_buttons:
		if nb.visible and nb.has_method("animating") and nb.animating():
			return true
	if awards_button != null and awards_button.has_method("animating") and awards_button.animating():
		return true
	if credits_button != null and credits_button.has_method("animating") and credits_button.animating():
		return true
	return false

func _process(_delta: float) -> void:
	UiKit.pump_budget()
	_layout()
	var now := Time.get_ticks_msec()
	var dt := 0.0
	if _last_frame_ms >= 0:
		dt = clampf(float(now - _last_frame_ms) / 1000.0, 0.0, 0.1)
	_last_frame_ms = now
	t += dt
	# Advance the 140 ms page entrance (fade + 8 px slide of the page copy).
	if _page_fade_time >= 0.0:
		_page_fade_time += dt
		if _page_fade_time >= MOTION_TIME:
			_page_fade_time = -1.0
	var animating := _anything_animating()
	var hold := now < _anim_until_ms
	var page_anim := _page_fade_time >= 0.0 and _page_anim_ease() < 0.999
	if not animating and not hold and not page_anim:
		# Nothing is moving: stop repainting entirely.
		idle_skips += 1
		return
	if now < _next_tick_ms:
		return
	_next_tick_ms = now + int(IDLE_FRAME_MIN * 1000.0)
	redraw_frames += 1
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		return
	if what == NOTIFICATION_RESIZED and is_inside_tree():
		_dirty = true
