extends Control
## v1.9 THE GATE - a paused, full-screen choice between three routes.
## It owns no run state: game.gd applies the chosen dictionary.

signal route_chosen(index: int)
signal reroll_requested()

var _game: Node = null
var _options: Array = []
var _daily := false
var _auto := false
var _chosen := false
var _margin: MarginContainer = null
var _scroll: ScrollContainer = null
var _grid: GridContainer = null
## v2.5 Endless Cursed Contracts: the opt-in curse offered alongside the routes.
var _cursed_offer: Dictionary = {}
var cursed_accepted := false
var _cursed_panel: PanelContainer = null
var _cursed_toggle: Button = null
var _cursed_name_label: Label = null
var _cursed_rule_label: Label = null
var _cursed_reward_label: Label = null
var _guest_preview := false

func setup(game: Node, options: Array, daily: bool = false, auto: bool = false, cursed_offer: Dictionary = {}) -> void:
	_game = game
	_options = options.duplicate(true)
	_daily = daily
	_auto = auto
	_cursed_offer = cursed_offer.duplicate(true)
	cursed_accepted = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.get_theme()
	_build()
	resized.connect(_layout)
	call_deferred("_layout")
	if _auto:
		call_deferred("_auto_pick")

## v2.5 co-op guest: read-only view of the Cursed Contract the host is deciding.
func setup_guest_preview(game: Node, offer: Dictionary, wave: int) -> void:
	_game = game
	_options = []
	_daily = false
	_auto = false
	_guest_preview = true
	_cursed_offer = offer.duplicate(true)
	_cursed_offer["wave"] = wave
	cursed_accepted = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.get_theme()
	_build_guest_preview()

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.05, 0.92)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 54)
	margin.add_theme_constant_override("margin_right", 54)
	margin.add_theme_constant_override("margin_top", 38)
	margin.add_theme_constant_override("margin_bottom", 38)
	add_child(margin)
	_margin = margin
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)
	var kicker := Label.new()
	kicker.text = "THE DESCENT" if not _daily else "DAILY DESCENT - FIXED ROUTE"
	kicker.add_theme_font_size_override("font_size", 14)
	kicker.add_theme_color_override("font_color", UiKit.GOLD if not _daily else UiKit.CYAN)
	root.add_child(kicker)
	var title := Label.new()
	title.text = "THE GATE" if not _daily else "TODAY'S ROUTE"
	title.add_theme_font_size_override("font_size", 34)
	root.add_child(title)
	var sub := Label.new()
	sub.text = "Choose a road. The safe one always exists." if not _daily else "Fixed route · Threat 2 · first clear banks Souls."
	sub.add_theme_color_override("font_color", UiKit.MUTED)
	root.add_child(sub)
	if not _cursed_offer.is_empty():
		root.add_child(_make_cursed_panel(true))
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 12)
	root.add_child(spacer)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	_scroll = scroll
	var row := GridContainer.new()
	row.columns = 3
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("h_separation", 16)
	row.add_theme_constant_override("v_separation", 12)
	scroll.add_child(row)
	_grid = row
	for i in _options.size():
		row.add_child(_make_card(i, _options[i]))
	# v2.1 Descent branch: a route reroll rebuilds the three offers. Only the
	# run grants it, only a normal Gate shows it, and only while one is left.
	if not _daily and int(GameState.run.get("route_rerolls", 0)) > 0:
		var reroll := Button.new()
		reroll.text = "REROLL ROUTES  ·  %d LEFT  [R]" % int(GameState.run.get("route_rerolls", 0))
		reroll.add_theme_font_size_override("font_size", 14)
		reroll.add_theme_color_override("font_color", UiKit.CYAN)
		reroll.pressed.connect(_reroll)
		root.add_child(reroll)
	var hint := Label.new()
	hint.text = "1 / 2 / 3 to choose. C toggles the curse. Escape does nothing here." if not _daily else "Continue when you are ready."
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", UiKit.MUTED)
	hint.add_theme_font_size_override("font_size", 13)
	root.add_child(hint)
	_layout()

func _build_guest_preview() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.05, 0.92)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 54)
	margin.add_theme_constant_override("margin_right", 54)
	margin.add_theme_constant_override("margin_top", 38)
	margin.add_theme_constant_override("margin_bottom", 38)
	add_child(margin)
	_margin = margin
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)
	var kicker := Label.new()
	kicker.text = "ENDLESS - THE DESCENT CONTINUES"
	kicker.add_theme_font_size_override("font_size", 14)
	kicker.add_theme_color_override("font_color", UiKit.GOLD)
	root.add_child(kicker)
	var title := Label.new()
	title.text = "THE GATE"
	title.add_theme_font_size_override("font_size", 34)
	root.add_child(title)
	var sub := Label.new()
	sub.text = "The host is choosing the road and the curse."
	sub.add_theme_color_override("font_color", UiKit.MUTED)
	root.add_child(sub)
	if not _cursed_offer.is_empty():
		root.add_child(_make_cursed_panel(false))
	var hint := Label.new()
	hint.text = "HOST IS CHOOSING..."
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_color_override("font_color", UiKit.MUTED)
	hint.add_theme_font_size_override("font_size", 13)
	root.add_child(hint)
	_layout()

## v2.5: the Cursed Contract card. Interactive on the host's Gate (toggle with
## the button or C); read-only on the co-op guest's preview.
func _make_cursed_panel(interactive: bool) -> Control:
	var offer := _cursed_offer
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel",
		UiKit.box(Color("#1a0d12"), Color("#ff6b6b").darkened(0.25), 14, 2, 14, 10))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	panel.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	box.add_child(head)
	var tag := Label.new()
	tag.text = "CURSED CONTRACT  ·  WAVE %d  ·  DEPTH %d / %d" % [
		int(offer.get("wave", 0)), int(offer.get("depth", 1)), DescentDatabase.CURSED_MAX_DEPTH]
	tag.add_theme_font_size_override("font_size", 12)
	tag.add_theme_color_override("font_color", Color("#ff8787"))
	tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(tag)
	var risk := Label.new()
	risk.text = "RISK %d / 3" % int(offer.get("risk", 2))
	risk.add_theme_font_size_override("font_size", 12)
	risk.add_theme_color_override("font_color", UiKit.ORANGE)
	head.add_child(risk)
	var name_label := Label.new()
	name_label.text = String(offer.get("name", "Cursed Contract")).to_upper()
	name_label.add_theme_font_size_override("font_size", 22)
	name_label.add_theme_color_override("font_color", Color("#ffa8a8"))
	box.add_child(name_label)
	_cursed_name_label = name_label
	var rule := Label.new()
	rule.text = String(offer.get("rule", ""))
	rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rule.add_theme_color_override("font_color", UiKit.TEXT)
	rule.add_theme_font_size_override("font_size", 13)
	box.add_child(rule)
	_cursed_rule_label = rule
	var reward := Label.new()
	var bits: Array = ["+%d%% Cursed Souls" % int(round(float(offer.get("souls", 0.0)) * 100.0))]
	var replaces := String(offer.get("replaces", ""))
	if not replaces.is_empty():
		var old := DescentDatabase.cursed_contract(replaces, 1)
		if not old.is_empty():
			bits.append("Replaces %s" % String(old.get("name", replaces)))
	reward.text = "  ·  ".join(bits)
	reward.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reward.add_theme_color_override("font_color", UiKit.GOLD)
	reward.add_theme_font_size_override("font_size", 12)
	box.add_child(reward)
	_cursed_reward_label = reward
	if interactive:
		var toggle := Button.new()
		toggle.custom_minimum_size = Vector2(0, 40)
		toggle.add_theme_font_size_override("font_size", 14)
		toggle.pressed.connect(_toggle_cursed)
		box.add_child(toggle)
		_cursed_toggle = toggle
		_refresh_cursed_toggle()
	else:
		var wait := Label.new()
		wait.text = "HOST IS CHOOSING THE ROAD..."
		wait.add_theme_font_size_override("font_size", 12)
		wait.add_theme_color_override("font_color", UiKit.MUTED)
		box.add_child(wait)
	_cursed_panel = panel
	return panel

func _refresh_cursed_toggle() -> void:
	if _cursed_toggle == null or not is_instance_valid(_cursed_toggle):
		return
	if cursed_accepted:
		_cursed_toggle.text = "CURSE ACCEPTED  -  CLICK OR [C] TO DECLINE"
		_cursed_toggle.add_theme_color_override("font_color", Color("#ff8787"))
	else:
		_cursed_toggle.text = "ACCEPT CURSE  [C]"
		_cursed_toggle.add_theme_color_override("font_color", UiKit.GOLD)

func _toggle_cursed() -> void:
	if _guest_preview or _chosen or _cursed_offer.is_empty():
		return
	cursed_accepted = not cursed_accepted
	AudioManager.play("ui")
	_refresh_cursed_toggle()

## Three cards side by side on desktop and landscape; one column with vertical
## scroll on a portrait phone. The ScrollContainer is always present, so a
## short landscape window can scroll rather than clip the cards.
func _layout() -> void:
	if _grid == null or _margin == null or _scroll == null:
		return
	var vp := size
	if vp.x <= 1.0 or vp.y <= 1.0:
		vp = get_viewport_rect().size
	var narrow := vp.y > vp.x * 1.08
	if Mobile != null and Mobile.portrait:
		narrow = true
	var tight := vp.y < 560.0
	var edge := 16 if narrow or tight else 54
	var top := 18 if tight else 38
	_margin.add_theme_constant_override("margin_left", edge)
	_margin.add_theme_constant_override("margin_right", edge)
	_margin.add_theme_constant_override("margin_top", top)
	_margin.add_theme_constant_override("margin_bottom", top)
	_grid.columns = 1 if narrow else maxi(1, _options.size())
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO

func _make_card(index: int, option: Dictionary) -> Control:
	var biome_id := String(option.get("biome", "frostline"))
	var biome: Dictionary = Balance.BIOMES.get(biome_id, {})
	var contract := DescentDatabase.contract(String(option.get("contract", "")))
	var risk := int(option.get("risk", 0))
	var accent := Color(String(biome.get("accent", "#89c2ff")))
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", UiKit.box(Color("#0c121a"), accent.darkened(0.35), 16, 2, 16, 16))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 9)
	panel.add_child(box)
	var tag := Label.new()
	tag.text = "SAFE ROUTE" if risk == 0 else "RISK %d / 3" % risk
	tag.add_theme_font_size_override("font_size", 12)
	tag.add_theme_color_override("font_color", UiKit.ACCENT if risk == 0 else UiKit.ORANGE)
	box.add_child(tag)
	var name := Label.new()
	name.text = String(biome.get("name", biome_id))
	name.add_theme_font_size_override("font_size", 25)
	name.add_theme_color_override("font_color", accent)
	box.add_child(name)
	var hazard := Label.new()
	hazard.text = _hazard_line(biome)
	hazard.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hazard.add_theme_color_override("font_color", UiKit.MUTED)
	hazard.add_theme_font_size_override("font_size", 13)
	box.add_child(hazard)
	var line := ColorRect.new()
	line.color = Color(accent, 0.25)
	line.custom_minimum_size = Vector2(0, 1)
	box.add_child(line)
	var cname := Label.new()
	cname.text = "NO CONTRACT" if risk == 0 else String(contract.get("name", "Contract")).to_upper()
	cname.add_theme_font_size_override("font_size", 15)
	cname.add_theme_color_override("font_color", UiKit.TEXT if risk == 0 else UiKit.ORANGE)
	box.add_child(cname)
	var rule := Label.new()
	rule.text = "A clean road. A modest reward." if risk == 0 else String(contract.get("rule", ""))
	rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rule.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rule.add_theme_color_override("font_color", UiKit.MUTED)
	rule.add_theme_font_size_override("font_size", 13)
	box.add_child(rule)
	if risk > 0:
		var reward_bits: Array = ["+%d%% Contract Souls" % int(round(float(contract.get("souls", 0.0)) * 100.0))]
		if int(contract.get("gate_rerolls", 0)) > 0:
			reward_bits.append("+%d Reroll" % int(contract.gate_rerolls))
		if int(contract.get("gate_revives", 0)) > 0:
			reward_bits.append("+%d Second Wind" % int(contract.gate_revives))
		var reward := Label.new()
		reward.text = "  ·  ".join(reward_bits)
		reward.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		reward.add_theme_color_override("font_color", UiKit.ACCENT_2)
		reward.add_theme_font_size_override("font_size", 12)
		box.add_child(reward)
	var boon := option.get("boon", {})
	var boon_label := Label.new()
	boon_label.text = "BOON: %s" % String(boon.get("name", "Minor boon"))
	boon_label.add_theme_color_override("font_color", UiKit.GOLD)
	boon_label.add_theme_font_size_override("font_size", 13)
	box.add_child(boon_label)
	var button := Button.new()
	button.text = "CONTINUE" if _daily else "TAKE THIS ROAD  [%d]" % (index + 1)
	button.custom_minimum_size = Vector2(0, 48)
	button.pressed.connect(_choose.bind(index))
	box.add_child(button)
	return panel

func _hazard_line(biome: Dictionary) -> String:
	match String(biome.get("hazard", "")):
		"bone_ring": return "Bone totems pulse expanding rings. Stand inside or beyond the band."
		"spore_pod": return "Spore pods burst and call runners. Keep moving."
		"icefall": return "Ice falls in lanes. Watch the floor."
		"vents": return "Ember vents telegraph, then burn."
		_: return "No ambient hazard. The horde is enough."

func _auto_pick() -> void:
	await get_tree().process_frame
	if is_inside_tree() and not _chosen:
		_choose(0)

func _unhandled_input(event: InputEvent) -> void:
	if _guest_preview or _daily or _auto:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: _choose(0)
			KEY_2: _choose(1)
			KEY_3: _choose(2)
			KEY_R: _reroll()
			KEY_C: _toggle_cursed()

func _reroll() -> void:
	if _chosen or _daily or _auto:
		return
	if int(GameState.run.get("route_rerolls", 0)) <= 0:
		return
	AudioManager.play("ui")
	reroll_requested.emit()

func _choose(index: int) -> void:
	if _chosen or index < 0 or index >= _options.size():
		return
	_chosen = true
	AudioManager.play("ui")
	route_chosen.emit(index)
