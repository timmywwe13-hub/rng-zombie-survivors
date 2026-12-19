extends Control
## LEVEL UP / TREASURE - pauses the run, rolls 3 rarity cards, supports reroll,
## banish, skip (heal or XP), keyboard 1-3/R/B/H/X and auto-pick.

signal finished(result: Dictionary)

const CardScript := preload("res://scripts/ui/upgrade_card.gd")

var game: Node = null
var cards: Array = []
var card_nodes: Array = []
var title_text := "LEVEL UP"
var force_auto := false
var boosted := false
var forced_rarity := -1
var auto_pick := false
var auto_timer := 0.0
var done := false
## v2.2 co-op: the guest drafts from cards the host rolled. Reroll/banish are
## routed to the host as actions; the guest's own run state is read-only here.
var coop_guest := false
var coop_deadline := 0.0
var coop_deadline_total := 20.0
var banish_mode := false
var message := ""
var message_time := 0.0
var last_vp := Vector2.ZERO
var t := 0.0
var _btn_y := 0.0

var reroll_btn: Button
var banish_btn: Button
var heal_btn: Button
var xp_btn: Button

func _ready() -> void:
	UiKit.setup_menu_root(self)
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process_input(true)
	set_process_unhandled_input(true)
	theme = UiKit.get_theme()

func setup(p_cards: Array, p_title: String, game_ref: Node, p_force_auto: bool = false,
		p_boosted: bool = false, p_forced: int = -1, p_coop_guest: bool = false) -> void:
	game = game_ref
	cards = p_cards
	title_text = p_title
	force_auto = p_force_auto
	boosted = p_boosted
	forced_rarity = p_forced
	coop_guest = p_coop_guest
	auto_pick = force_auto or (not coop_guest and GameState.auto_pick_enabled())
	auto_timer = 0.0
	_build_ui()
	_layout()
	_rebuild_cards()

func is_level_up_menu() -> bool:
	return true

func _build_ui() -> void:
	reroll_btn = UiKit.button("Reroll", Vector2(196, 44), UiKit.ACCENT_2)
	reroll_btn.add_theme_font_size_override("font_size", 15)
	reroll_btn.pressed.connect(_on_reroll)
	add_child(reroll_btn)
	banish_btn = UiKit.button("Banish", Vector2(196, 44), UiKit.RED)
	banish_btn.add_theme_font_size_override("font_size", 15)
	banish_btn.pressed.connect(_on_banish)
	add_child(banish_btn)
	heal_btn = UiKit.button("Heal", Vector2(196, 44), UiKit.ACCENT)
	heal_btn.add_theme_font_size_override("font_size", 15)
	heal_btn.pressed.connect(func(): _finish({"type": "skip_heal"}))
	add_child(heal_btn)
	xp_btn = UiKit.button("XP Bonus", Vector2(196, 44), UiKit.ACCENT_2)
	xp_btn.add_theme_font_size_override("font_size", 15)
	xp_btn.pressed.connect(func(): _finish({"type": "skip_xp"}))
	add_child(xp_btn)
	if coop_guest:
		reroll_btn.visible = false
		banish_btn.visible = false
	_update_buttons()

func _update_buttons() -> void:
	var rerolls := int(GameState.run.get("rerolls", 0))
	var banishes := int(GameState.run.get("banishes", 0))
	var touch := Mobile != null and Mobile.touch_ui
	var h_r := "" if touch else "   [R]"
	var h_b := "" if touch else "   [B]"
	var h_h := "" if touch else "   [H]"
	var h_x := "" if touch else "   [X]"
	reroll_btn.text = "Reroll %d%s" % [rerolls, h_r]
	reroll_btn.disabled = rerolls <= 0 or done
	banish_btn.text = (("TAP A CARD" if touch else "CLICK A CARD") if banish_mode else "Banish %d%s" % [banishes, h_b])
	banish_btn.disabled = banishes <= 0 or done
	heal_btn.text = "Heal %d%%%s" % [int(Balance.SKIP_HEAL_FRACTION * 100.0), h_h]
	xp_btn.text = "XP Bonus%s" % h_x
	heal_btn.disabled = done
	xp_btn.disabled = done
	if coop_guest:
		reroll_btn.disabled = true
		banish_btn.disabled = true

func _cards_y() -> float:
	return 134.0 if (Mobile == null or not Mobile.touch_ui) else 78.0

func _layout() -> void:
	UiKit.refresh_menu_root(self)
	var vp := UiKit.design_size()
	last_vp = vp
	var touch := Mobile != null and Mobile.touch_ui
	var gap := 20.0 if not touch else 16.0
	var y := _cards_y()
	var max_w := 286.0 if not touch else 320.0
	var card_w := minf(max_w, (vp.x - 32.0 - gap * 2.0) / 3.0)
	var by := minf(vp.y - 164.0, y + 424.0) if not touch else vp.y - 84.0
	_btn_y = by
	var card_h := clampf(by - y - 20.0, 200.0, 404.0)
	var total := card_w * 3.0 + gap * 2.0
	var start_x := (vp.x - total) * 0.5
	for i in card_nodes.size():
		var c: Control = card_nodes[i]
		c.position = Vector2(start_x + i * (card_w + gap), y)
		c.size = Vector2(card_w, card_h)
	var bgap := 14.0
	var bh := 44.0 if not touch else 48.0
	var bw := minf(196.0, (vp.x - 40.0 - bgap * 3.0) / 4.0)
	var btotal := bw * 4.0 + bgap * 3.0
	var bx := (vp.x - btotal) * 0.5
	for i in [reroll_btn, banish_btn, heal_btn, xp_btn]:
		i.position = Vector2(bx, by)
		i.size = Vector2(bw, bh)
		bx += bw + bgap

func _process(delta: float) -> void:
	t += delta
	if UiKit.design_size() != last_vp:
		_layout()
	message_time = maxf(0.0, message_time - delta)
	if coop_guest and not done and coop_deadline > 0.0:
		# The host's deadline is authoritative; picking after it is a no-op
		# because the host auto-picks for us. Show the countdown.
		var remain := (coop_deadline - float(Time.get_ticks_msec())) / 1000.0
		coop_deadline_total = maxf(0.01, coop_deadline_total)
		if remain <= 0.0:
			_auto_choose()
	if auto_pick and not done:
		auto_timer += delta
		if auto_timer >= Balance.AUTO_PICK_DELAY:
			_auto_choose()
	queue_redraw()

func _auto_choose() -> void:
	if cards.is_empty():
		_finish({"type": "skip_heal"})
		return
	var priority := GameState.get_auto_priority()
	var best := 0
	var best_score := 99999
	for i in cards.size():
		var card: Dictionary = cards[i]
		var score := 9999
		if bool(card.get("evolution", false)):
			score = -1
		elif not bool(card.get("special", false)):
			var idx := priority.find(String(card.get("id", "")))
			score = idx if idx >= 0 else 900
		if score < best_score:
			best_score = score
			best = i
	_finish({"type": "card", "card": cards[best]})

func _rebuild_cards() -> void:
	for c in card_nodes:
		if is_instance_valid(c):
			c.queue_free()
	card_nodes.clear()
	for i in cards.size():
		var c := CardScript.new()
		add_child(c)
		c.setup(cards[i], i + 1)
		c.pressed.connect(_on_card_pressed)
		card_nodes.append(c)
	_layout()
	_update_buttons()

func _on_card_pressed(card_node: Control) -> void:
	if done:
		return
	var card: Dictionary = card_node.data
	if banish_mode:
		if bool(card.get("special", false)):
			message = "Special cards cannot be banished."
			message_time = 1.6
			return
		if not GameState.use_banish():
			banish_mode = false
			_update_buttons()
			return
		GameState.add_banished(String(card.get("id", "")))
		AudioManager.play("banish")
		banish_mode = false
		message = "Banished: %s" % String(card.get("name", ""))
		message_time = 1.5
		cards = GameState.make_offer(boosted, forced_rarity)
		_rebuild_cards()
		return
	_finish({"type": "card", "card": card})

func _on_reroll() -> void:
	if done:
		return
	if not GameState.use_reroll():
		return
	banish_mode = false
	cards = GameState.make_offer(boosted, forced_rarity)
	_rebuild_cards()
	AudioManager.play("reroll")
	message = "Rerolled!"
	message_time = 1.0

func _on_banish() -> void:
	if done:
		return
	if int(GameState.run.get("banishes", 0)) <= 0:
		return
	banish_mode = not banish_mode
	AudioManager.play("ui")
	_update_buttons()

func _finish(result: Dictionary) -> void:
	if done:
		return
	done = true
	for c in card_nodes:
		if is_instance_valid(c):
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
			c.finished = true
	_update_buttons()
	finished.emit(result)

func _unhandled_input(event: InputEvent) -> void:
	if done or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_1:
			if cards.size() > 0:
				_finish({"type": "card", "card": cards[0]})
		KEY_2:
			if cards.size() > 1:
				_finish({"type": "card", "card": cards[1]})
		KEY_3:
			if cards.size() > 2:
				_finish({"type": "card", "card": cards[2]})
		KEY_R:
			_on_reroll()
		KEY_B:
			_on_banish()
		KEY_H:
			_finish({"type": "skip_heal"})
		KEY_X:
			_finish({"type": "skip_xp"})

func _draw() -> void:
	var vp := UiKit.design_size()
	var touch := Mobile != null and Mobile.touch_ui
	# Full, near-opaque dim so the HUD cannot bleed through the draft.
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0.006, 0.01, 0.016, 1.0))
	for i in 18:
		var f := float(i) / 18.0
		draw_rect(Rect2(0, vp.y * f, vp.x, vp.y / 18.0 + 1),
			Color(0.02 + f * 0.02, 0.03 + f * 0.025, 0.045 + f * 0.03, 0.5))
	UiKit.draw_dot_grid(self, vp, 64.0, Color(0.4, 1.0, 0.7, 0.035))
	# Header.
	var title_col := Color("#7ee787")
	if boosted:
		title_col = Color("#fbbf24")
	var top_rarity := 0
	var has_evolution := false
	for c in cards:
		top_rarity = maxi(top_rarity, int(c.get("rarity", 0)))
		has_evolution = has_evolution or bool(c.get("evolution", false))
	if has_evolution:
		title_col = Color("#ffb86b")
	elif top_rarity >= 3:
		title_col = Balance.rarity_color(top_rarity)
	var glow_a := 0.03 + 0.012 * sin(t * 2.0)
	var glow_y := 58.0 if not touch else 40.0
	draw_circle(Vector2(vp.x * 0.5, glow_y), 230.0, Color(title_col.r, title_col.g, title_col.b, glow_a))
	draw_circle(Vector2(vp.x * 0.5, glow_y), 140.0, Color(title_col.r, title_col.g, title_col.b, glow_a * 0.9))
	UiKit.draw_text_center(self, "UPGRADE DRAFT", Vector2(vp.x * 0.5, 16.0 if touch else 25.0), 10, Color(0.55, 0.66, 0.78))
	UiKit.draw_text_center(self, title_text, Vector2(vp.x * 0.5, 46.0 if touch else 64.0), 30 if touch else 42, title_col)
	UiKit.draw_text_center(self, "Choose one upgrade" if touch else "Choose one upgrade     press 1, 2 or 3",
		Vector2(vp.x * 0.5, 66.0 if touch else 94.0), 11 if touch else 13, Color(0.62, 0.7, 0.8))
	if GameState.dynasty_active():
		UiKit.draw_text_center(self, "CHEST ODDS - DYNASTY", Vector2(vp.x * 0.5, 80.0 if touch else 108.0), 9 if touch else 10, Color("#fbbf24"))
	# Header rules.
	var rule_y := 74.0 if touch else 112.0
	draw_line(Vector2(32, rule_y), Vector2(vp.x * 0.5 - 90, rule_y), Color(title_col.r, title_col.g, title_col.b, 0.22), 1.0)
	draw_line(Vector2(vp.x * 0.5 + 90, rule_y), Vector2(vp.x - 32, rule_y), Color(title_col.r, title_col.g, title_col.b, 0.22), 1.0)
	# Auto-pick pill.
	if auto_pick:
		var remain := maxf(0.0, Balance.AUTO_PICK_DELAY - auto_timer)
		var pill := Rect2(vp.x - 214, 20, 190, 40)
		if touch:
			pill = Rect2(vp.x - 168, 8, 156, 30)
		UiKit.draw_panel(self, pill, Color(0.03, 0.05, 0.06, 0.9), Color(0.4, 0.95, 0.7, 0.35), 10, 1)
		UiKit.draw_text(self, "AUTO-PICK %.1fs" % remain, Vector2(pill.position.x + 12, pill.position.y + (14.0 if touch else 17.0)), 9 if touch else 10, Color("#96f2d7"))
		UiKit.draw_progress(self, Rect2(pill.position.x + 12, pill.position.y + (20.0 if touch else 25.0), pill.size.x - 24, 5),
			clampf(auto_timer / maxf(0.01, Balance.AUTO_PICK_DELAY), 0.0, 1.0), Color("#4ade80"), Color("#0a1a12"), 3)
	# Banish banner.
	if banish_mode:
		var ban := Rect2(vp.x * 0.5 - 310, 100, 620, 24) if not touch else Rect2(vp.x * 0.5 - 300, 82, 600, 22)
		ban.size.x = minf(ban.size.x, vp.x - 32.0)
		ban.position.x = vp.x * 0.5 - ban.size.x * 0.5
		UiKit.draw_panel(self, ban, Color(0.16, 0.05, 0.06, 0.92), Color(0.95, 0.35, 0.35, 0.5), 7, 1)
		UiKit.draw_text_center(self, "BANISH MODE - tap a card to remove it from this run",
			Vector2(vp.x * 0.5, ban.get_center().y), 10 if touch else 11, Color("#fecaca"))
	# Footer bars.
	var by := _btn_y
	if touch:
		UiKit.draw_text_center(self, "TAP A CARD TO DRAFT IT",
			Vector2(vp.x * 0.5, vp.y - 14.0), 11, Color(0.6, 0.68, 0.78))
	else:
		UiKit.draw_text_center(self, "Earn +1 reroll at wave 5 and +1 banish at wave 10. Skips heal or grant XP.",
			Vector2(vp.x * 0.5, minf(vp.y - 66.0, by + 92.0)), 11, Color(0.5, 0.58, 0.68))
		draw_line(Vector2(vp.x * 0.5 - 260, vp.y - 42), Vector2(vp.x * 0.5 + 260, vp.y - 42), Color(1, 1, 1, 0.07), 1.0)
		UiKit.draw_text_center(self, "1  2  3  choose        R  reroll        B  banish        H  heal        X  XP",
			Vector2(vp.x * 0.5, vp.y - 18), 11, Color(0.55, 0.63, 0.73))
	if message_time > 0.0:
		var a := clampf(message_time / 0.4, 0.0, 1.0)
		UiKit.draw_text_center(self, message, Vector2(vp.x * 0.5, minf(vp.y - (70.0 if touch else 96.0), by + 64.0)), 14, Color(1, 0.9, 0.7, a))