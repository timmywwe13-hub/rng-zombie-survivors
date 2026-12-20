extends Control
## SKILL TREE - a pannable permanent-progression constellation. Nodes stay hidden
## until every parent has at least one rank, so each purchase opens the next
## stretch of the branch. Click a node to buy; Tab/Enter and 1-5 also work.
## v2.1: five branches, a 1x/5x/MAX bulk-buy selector (B cycles it, the
## segments are clickable) and N jumps to the next affordable node.
##
## Perf pass: the whole screen is redrawn every frame (pan/zoom easing, pulses,
## particles), so _draw() must not allocate per-node geometry or re-measure text
## it already knows. Hex bodies, their outlines and every text width are built
## once and reused; nodes and links outside the canvas are skipped entirely.

const NODE_RADIUS := 26.0
const KEYSTONE_RADIUS := 34.0
const TOP_H := 88.0
const TABS_Y := 98.0
const TAB_H := 60.0
const CANVAS_TOP := 174.0
const BOTTOM_H := 48.0

const BULK_LABELS := ["1x", "5x", "MAX"]
const SHORT_NAMES := {"offense": "OFFENSE", "defense": "DEFENSE", "utility": "UTILITY", "chaos": "CHAOS", "descent": "DESCENT"}
const BRANCH_ICONS := {"offense": "sword", "defense": "shield", "utility": "soul", "chaos": "dice", "descent": "gate"}

var branch := "offense"
## v2.1 bulk buy: 0 = 1x, 1 = 5x, 2 = Max. Loaded from settings, remembered.
var bulk_mode := 0
var _bulk_rects: Array = []
var zoom := 1.0
var pan := Vector2.ZERO
var target_zoom := 1.0
var target_pan := Vector2.ZERO
var hovered_id := ""
var keyboard_id := ""
var keyboard_active := false
var dragging := false
var drag_start := Vector2.ZERO
var pan_start := Vector2.ZERO
var drag_distance := 0.0
var message := ""
var message_time := 0.0
var message_color := UiKit.TEXT
var t := 0.0

# Touch state for pinch and tap-to-buy.
var _fingers: Dictionary = {}
var _pinch_dist := 0.0
var _pinch_mid := Vector2.ZERO
var _tap_pos := Vector2.ZERO
var _tap_moved := false

# id -> seconds remaining on the "newly revealed" treatment.
var reveal_times: Dictionary = {}

var back_btn: Button
var souls_label: Label
var branch_ids: Dictionary = {}
var _vp := Vector2.ZERO

# --- perf caches -----------------------------------------------------------
## branch -> Array of {"id", "pos", "r", "keystone", "branch", "parents",
## "body", "body_inner", "body_outline", "shadow", "icon"} (hex outlines are
## scaled copies of the unit unit-hex, rebuilt lazily when zoom changes).
var _geom_cache: Dictionary = {}
var _node_geom: Dictionary = {}
var _hex_unit: PackedVector2Array = PackedVector2Array()
## "text|size" -> pixel width of that string in the fallback font.
var _text_w: Dictionary = {}
## multiline measurement cache for the details popup: key -> height.
var _ml_h: Dictionary = {}
## per-frame derived state (recomputed on change, not per node per frame).
var _souls_now := 0.0
var _branch_vis: Array = []
var _branch_vis_set: Dictionary = {}
var _vis_dirty := true
var _affordable: Dictionary = {}
var _branch_ranks_cache: Dictionary = {}
var _branch_totals: Dictionary = {}

func _ready() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	UiKit.setup_menu_root(self)
	theme = UiKit.get_theme()
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process_unhandled_input(true)
	bulk_mode = clampi(int(SaveManager.data.get("settings", {}).get("bulk_buy_mode", 0)), 0, 2)
	for b in SkillTreeDatabase.BRANCH_ORDER:
		branch_ids[b] = []
	for id in SkillTreeDatabase.all_ids():
		var def: Dictionary = SkillTreeDatabase.NODES[id]
		var br := String(def.get("branch", "offense"))
		if branch_ids.has(br):
			branch_ids[br].append(id)
	for b in SkillTreeDatabase.BRANCH_ORDER:
		branch_ids[b].sort_custom(func(a, c):
			var pa: Vector2 = SkillTreeDatabase.NODES[a].pos
			var pc: Vector2 = SkillTreeDatabase.NODES[c].pos
			if not is_equal_approx(pa.y, pc.y):
				return pa.y < pc.y
			return pa.x < pc.x
		)
	_build_geometry()
	_build_ui()
	_fit_view(true)
	_refresh_caches()
	GameState.meta_changed.connect(_on_meta_changed)
	GameState.souls_changed.connect(func(_a, _b): _on_meta_changed())
	grab_focus()

var _preset_label: Label
var _preset_save_buttons: Array[Button] = []
var _preset_load_buttons: Array[Button] = []
var _preset_armed := -1

func _add_preset_controls() -> void:
	_preset_label = UiKit.label("BUILD PRESETS", 9, Color(0.58, 0.48, 0.78))
	_preset_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_preset_label)
	for i in 3:
		var save_btn := UiKit.button("SAVE %d" % (i + 1), Vector2(74, 26), Color("#a78bfa"))
		save_btn.add_theme_font_size_override("font_size", 9)
		save_btn.pressed.connect(func(): _preset_action(i, true))
		add_child(save_btn)
		_preset_save_buttons.append(save_btn)
		var load_btn := UiKit.button("LOAD %d" % (i + 1), Vector2(74, 26), UiKit.MUTED)
		load_btn.tooltip_text = "Load slot %d. Press twice to clear an empty-plan slot." % (i + 1)
		load_btn.add_theme_font_size_override("font_size", 9)
		load_btn.pressed.connect(func(): _preset_action(i, false))
		add_child(load_btn)
		_preset_load_buttons.append(load_btn)

func _preset_action(slot: int, saving: bool) -> void:
	if saving:
		var slot_data: Dictionary = GameState.presets()[slot]
		if not slot_data.is_empty() and _preset_armed != slot:
			_preset_armed = slot
			_flash("Slot %d is occupied. Press SAVE again to overwrite, or CLEAR to wipe it." % (slot + 1), UiKit.GOLD)
			_layout_presets()
			queue_redraw()
			return
		var order: Array = SkillTreeDatabase.build_order()
		var picks: Array = SaveManager.data.get("settings", {}).get("auto_pick_priority", []).duplicate()
		var res := GameState.save_preset(slot, order, picks, GameState.selected_pact())
		_preset_armed = -1
		if bool(res.get("ok", false)):
			_flash("Preset %d saved. Load it any time - it never spends Souls." % (slot + 1), Color("#c4b5fd"))
		else:
			_flash(String(res.get("reason", "Could not save preset.")), UiKit.RED)
	else:
		if _preset_armed == slot:
			var clear_res := GameState.clear_preset(slot)
			_preset_armed = -1
			_flash("Slot %d cleared." % (slot + 1) if bool(clear_res.get("ok", false)) else String(clear_res.get("reason", "Could not clear preset.")), Color("#c4b5fd") if bool(clear_res.get("ok", false)) else UiKit.RED)
			_layout_presets()
			queue_redraw()
			return
		var res := GameState.load_preset(slot)
		_preset_armed = -1
		if bool(res.get("ok", false)):
			_flash("Preset %d loaded as a plan. Nothing was bought." % (slot + 1), Color("#c4b5fd"))
		else:
			_flash(String(res.get("reason", "That preset slot is empty.")), UiKit.RED)
	_layout_presets()
	queue_redraw()

func _layout_presets() -> void:
	var vp := UiKit.design_size()
	var touch := Mobile != null and Mobile.touch_ui
	var y := 62.0
	var x := 18.0
	if touch or vp.x < 900.0:
		y = 68.0
		_preset_label.visible = false
		for i in 3:
			var bw := minf(92.0, (vp.x - 36.0 - 12.0) / 3.0)
			_preset_save_buttons[i].position = Vector2(x + i * (bw + 4.0), y)
			_preset_save_buttons[i].size = Vector2(bw * 0.48, 24)
			_preset_load_buttons[i].position = Vector2(x + i * (bw + 4.0) + bw * 0.5, y)
			_preset_load_buttons[i].size = Vector2(bw * 0.48, 24)
	else:
		_preset_label.visible = true
		_preset_label.position = Vector2(vp.x - 464.0, 66.0)
		_preset_label.size = Vector2(88, 18)
		for i in 3:
			var bx := vp.x - 372.0 + float(i) * 120.0
			_preset_save_buttons[i].position = Vector2(bx, 64.0)
			_preset_save_buttons[i].size = Vector2(56, 22)
			_preset_load_buttons[i].position = Vector2(bx + 58.0, 64.0)
			_preset_load_buttons[i].size = Vector2(56, 22)
	var active := GameState.active_preset()
	for i in 3:
		var has_slot: bool = not GameState.presets()[i].is_empty()
		_preset_load_buttons[i].disabled = not has_slot
		_preset_load_buttons[i].text = "CLEAR %d" % (i + 1) if _preset_armed == i else ("LOAD %d" % (i + 1))
		_preset_save_buttons[i].text = "SURE %d" % (i + 1) if _preset_armed == i else ("SAVE %d" % (i + 1))
		var col := Color("#c4b5fd") if i == active else (UiKit.MUTED if has_slot else Color(0.32, 0.36, 0.42))
		_preset_load_buttons[i].add_theme_color_override("font_color", col)
		_preset_save_buttons[i].add_theme_color_override("font_color", Color("#a78bfa") if i == active else Color(0.6, 0.62, 0.72))

func _build_ui() -> void:
	back_btn = UiKit.button("< Back", Vector2(124, 40))
	back_btn.focus_mode = Control.FOCUS_NONE
	back_btn.pressed.connect(_go_back)
	add_child(back_btn)
	souls_label = UiKit.label("", 21, UiKit.GOLD)
	souls_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(souls_label)
	_add_preset_controls()
	_refresh_labels()

func _on_meta_changed() -> void:
	_refresh_caches()
	_refresh_labels()
	_layout_presets()
	queue_redraw()

func _refresh_labels() -> void:
	if souls_label != null:
		souls_label.text = "%s SOULS" % _fmt(int(round(GameState.souls())))
	if _preset_label != null:
		var active := GameState.active_preset()
		_preset_label.text = "BUILD PRESETS" if active < 0 else "BUILD PRESETS / SLOT %d" % (active + 1)
		_layout_presets()

func _branch_total(b: String) -> int:
	if _branch_totals.has(b):
		return int(_branch_totals[b])
	var total := 0
	for id in branch_ids.get(b, []):
		total += int(SkillTreeDatabase.NODES[id].max_rank)
	_branch_totals[b] = total
	return total

func _branch_ranks(b: String) -> int:
	if _branch_ranks_cache.has(b):
		return int(_branch_ranks_cache[b])
	var total := 0
	for id in branch_ids.get(b, []):
		total += GameState.skill_rank(id)
	_branch_ranks_cache[b] = total
	return total

## Recompute everything that depends on ranks / Souls once per change instead
## of once per node per frame.
func _refresh_caches() -> void:
	_souls_now = GameState.souls()
	_branch_ranks_cache.clear()
	_branch_totals.clear()
	var ranks: Dictionary = SaveManager.data.get("skill_ranks", {})
	_affordable.clear()
	for b in SkillTreeDatabase.BRANCH_ORDER:
		for id in branch_ids.get(b, []):
			var def: Dictionary = SkillTreeDatabase.NODES[id]
			var rank := int(ranks.get(id, 0))
			var cost := SkillTreeDatabase.rank_cost(id, rank, GameState.skill_cost_multiplier())
			_affordable[id] = _souls_now >= float(cost)
	_vis_dirty = true

func _select_branch(b: String) -> void:
	if b == branch:
		return
	branch = b
	# Visibility is cached per branch: force a rebuild or the new tab filters
	# its nodes against the previous branch's visible ids (blank board).
	_vis_dirty = true
	keyboard_id = ""
	keyboard_active = false
	hovered_id = ""
	AudioManager.play("ui")
	_fit_view(false)
	queue_redraw()

func _layout_ui() -> void:
	UiKit.refresh_menu_root(self)
	var vp := UiKit.design_size()
	if vp == _vp:
		return
	_vp = vp
	var touch := Mobile != null and Mobile.touch_ui
	back_btn.position = Vector2(18, 18 if not touch else 18)
	back_btn.size = Vector2(148, 48) if touch else Vector2(124, 40)
	souls_label.position = Vector2(vp.x - 324, 26)
	souls_label.size = Vector2(300, 32)
	_layout_presets()
	_fit_view(true)

func _canvas_rect() -> Rect2:
	var vp := UiKit.design_size()
	return Rect2(18, CANVAS_TOP, vp.x - 36, vp.y - CANVAS_TOP - BOTTOM_H - 10)

func _tab_rects() -> Array:
	var vp := UiKit.design_size()
	var n := SkillTreeDatabase.BRANCH_ORDER.size()
	var gap := 8.0
	var w := (vp.x - 36.0 - gap * float(n - 1)) / float(n)
	var out: Array = []
	for i in n:
		out.append(Rect2(18.0 + float(i) * (w + gap), TABS_Y, w, TAB_H))
	return out

func _tab_at(pos: Vector2) -> String:
	var rects := _tab_rects()
	for i in rects.size():
		if (rects[i] as Rect2).has_point(pos):
			return String(SkillTreeDatabase.BRANCH_ORDER[i])
	return ""

# A node is visible when it is bought, has no parents, or every parent has a
# rank. This is what makes the board grow outward after each purchase.
func _is_revealed(id: String) -> bool:
	if GameState.skill_rank(id) > 0:
		return true
	var def: Dictionary = SkillTreeDatabase.get_node_data(id)
	if def.is_empty():
		return false
	var parents: Array = def.get("parents", [])
	if parents.is_empty():
		return true
	for p in parents:
		if GameState.skill_rank(String(p)) <= 0:
			return false
	return true

func _visible_ids() -> Array:
	if _vis_dirty:
		_vis_dirty = false
		var out: Array = []
		for g in _geom_cache.get(branch, []):
			if _is_revealed(String(g.id)):
				out.append(g.id)
		_branch_vis = out
		_branch_vis_set = {}
		for id in out:
			_branch_vis_set[id] = true
	return _branch_vis

func _visible_set() -> Dictionary:
	_visible_ids()
	return _branch_vis_set

func _fit_view(instant: bool) -> void:
	var ids := _visible_ids()
	if ids.is_empty():
		return
	var mn := Vector2(INF, INF)
	var mx := Vector2(-INF, -INF)
	for id in ids:
		var p: Vector2 = SkillTreeDatabase.NODES[id].pos
		mn = Vector2(minf(mn.x, p.x), minf(mn.y, p.y))
		mx = Vector2(maxf(mx.x, p.x), maxf(mx.y, p.y))
	var area := _canvas_rect()
	var world := mx - mn + Vector2(300, 260)
	var z := minf(area.size.x / maxf(1.0, world.x), area.size.y / maxf(1.0, world.y))
	var min_z := 0.56 if (Mobile != null and Mobile.touch_ui) else 0.48
	z = clampf(z, min_z, 1.18)
	var center := (mn + mx) * 0.5
	target_zoom = z
	target_pan = area.position + area.size * 0.5 - center * z
	if instant:
		zoom = target_zoom
		pan = target_pan

func _process(delta: float) -> void:
	UiKit.pump_budget()
	var animating_ui := message_time > 0.0 or not reveal_times.is_empty() or dragging or keyboard_active
	if not UiKit.low_fx or animating_ui:
		t += delta
	else:
		# Slow frame budget: freeze decorative motion so a repaint (hover/pan)
		# costs half as much on integrated and software-rendered GPUs.
		pass
	message_time = maxf(0.0, message_time - delta)
	if not reveal_times.is_empty():
		for id in reveal_times.keys():
			var left := float(reveal_times[id]) - delta
			if left <= 0.0:
				reveal_times.erase(id)
			else:
				reveal_times[id] = left
	_layout_ui()
	var moved := false
	if not dragging:
		var k := 1.0 - exp(-delta * 10.0)
		var nz := lerpf(zoom, target_zoom, k)
		var np := pan.lerp(target_pan, k)
		if absf(nz - zoom) > 0.0002 or np.distance_squared_to(pan) > 0.01:
			zoom = nz
			pan = np
			moved = true
		else:
			zoom = target_zoom
			pan = target_pan
	var mouse := get_local_mouse_position()
	var tab := _tab_at(mouse)
	var new_hover := ""
	var cursor := Input.CURSOR_ARROW
	if not tab.is_empty():
		cursor = Input.CURSOR_POINTING_HAND
	elif not dragging and _canvas_rect().has_point(mouse):
		new_hover = _node_at(mouse)
		cursor = Input.CURSOR_POINTING_HAND if new_hover != "" else Input.CURSOR_ARROW
	if (mouse != _last_mouse) or (new_hover != hovered_id) or moved:
		_last_mouse = mouse
		if tab.is_empty() and not dragging and new_hover != hovered_id:
			keyboard_active = false
		hovered_id = new_hover
		Input.set_default_cursor_shape(cursor)
		queue_redraw()
	# Once the intro pan has settled and the pointer is still, the screen is
	# static: stop redrawing entirely instead of burning a full repaint per
	# frame. The pulse/particle clock keeps advancing so animation resumes
	# seamlessly on the next interaction.
	elif message_time > 0.0 or not reveal_times.is_empty() or dragging:
		queue_redraw()

func _finger_points() -> Array:
	var pts: Array = []
	for k in _fingers:
		pts.append(_fingers[k])
	return pts

func _world_to_screen(p: Vector2) -> Vector2:
	return p * zoom + pan

func _screen_to_world(p: Vector2) -> Vector2:
	return (p - pan) / zoom

func _node_at(screen_pos: Vector2) -> String:
	if not _canvas_rect().has_point(screen_pos):
		return ""
	var world := _screen_to_world(screen_pos)
	var best := ""
	var best_d := INF
	for g in _visible_geom():
		var r := float(g.r)
		var d: float = world.distance_squared_to(g.pos)
		var lim := (r + 6.0) * (r + 6.0)
		if d <= lim and d < best_d:
			best_d = d
			best = String(g.id)
	return best

func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if _fingers.is_empty():
				_tap_pos = event.position
				_tap_moved = false
			_fingers[event.index] = event.position
			if _fingers.size() == 2:
				dragging = false
				_tap_moved = true
				var pts := _finger_points()
				_pinch_dist = pts[0].distance_to(pts[1])
				_pinch_mid = (pts[0] + pts[1]) * 0.5
		else:
			var was_single := _fingers.size() == 1
			_fingers.erase(event.index)
			if _fingers.size() < 2:
				_pinch_dist = 0.0
			if was_single and not _tap_moved:
				var bulk_hit := -1
				for i in _bulk_rects.size():
					if (_bulk_rects[i] as Rect2).has_point(event.position):
						bulk_hit = i
				if bulk_hit >= 0:
					_set_bulk_mode(bulk_hit)
				else:
					var tap_id := _node_at(event.position)
					if not tap_id.is_empty():
						# Touch has no hover, so the first tap identifies a node and the
						# second one buys it. This prevents blind spending when names are
						# hidden at overview zoom.
						if keyboard_id != tap_id or not keyboard_active:
							keyboard_id = tap_id
							keyboard_active = true
							AudioManager.play("ui", 1.0, -10.0)
						else:
							_buy(tap_id)
		accept_event()
	elif event is InputEventScreenDrag:
		if _fingers.has(event.index):
			_fingers[event.index] = event.position
			if event.position.distance_to(_tap_pos) > 12.0:
				_tap_moved = true
			if _fingers.size() >= 2 and _pinch_dist > 4.0:
				var pts := _finger_points()
				var d: float = pts[0].distance_to(pts[1])
				var mid: Vector2 = (pts[0] + pts[1]) * 0.5
				pan += mid - _pinch_mid
				target_pan = pan
				_zoom_at(mid, d / _pinch_dist)
				_pinch_dist = d
				_pinch_mid = mid
			accept_event()
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			_zoom_at(event.position, 1.12)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			_zoom_at(event.position, 0.89)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				for i in _bulk_rects.size():
					if (_bulk_rects[i] as Rect2).has_point(event.position):
						_set_bulk_mode(i)
						accept_event()
						return
				var tab := _tab_at(event.position)
				if not tab.is_empty():
					_select_branch(tab)
					accept_event()
					return
				if _canvas_rect().has_point(event.position):
					dragging = true
					drag_start = event.position
					pan_start = pan
					drag_distance = 0.0
			elif dragging:
				if drag_distance < 6.0:
					var id := _node_at(event.position)
					if not id.is_empty():
						keyboard_id = id
						_buy(id)
				dragging = false
				target_pan = pan
				target_zoom = zoom
				accept_event()
	elif event is InputEventMouseMotion:
		if dragging:
			var delta: Vector2 = event.position - drag_start
			drag_distance = maxf(drag_distance, delta.length())
			pan = pan_start + delta
			target_pan = pan
			accept_event()
	elif event is InputEventKey and event.pressed and not event.echo:
		var handled := true
		match event.keycode:
			KEY_TAB:
				_cycle_node(-1 if event.shift_pressed else 1)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				var id := keyboard_id
				if id.is_empty():
					id = hovered_id
				if not id.is_empty():
					_buy(id)
			KEY_LEFT:
				pan.x += 46.0
				target_pan = pan
			KEY_RIGHT:
				pan.x -= 46.0
				target_pan = pan
			KEY_UP:
				pan.y += 46.0
				target_pan = pan
			KEY_DOWN:
				pan.y -= 46.0
				target_pan = pan
			KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
				_zoom_at(_canvas_rect().get_center(), 1.12)
			KEY_MINUS, KEY_KP_SUBTRACT:
				_zoom_at(_canvas_rect().get_center(), 0.89)
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
				var idx := int(event.keycode) - int(KEY_1)
				if idx < SkillTreeDatabase.BRANCH_ORDER.size():
					_select_branch(String(SkillTreeDatabase.BRANCH_ORDER[idx]))
			KEY_B:
				_set_bulk_mode((bulk_mode + 1) % 3)
			KEY_N:
				_focus_next_affordable()
			KEY_ESCAPE:
				_go_back()
			_:
				handled = false
		if handled:
			accept_event()

func _cycle_node(dir: int) -> void:
	var ids := _visible_ids()
	if ids.is_empty():
		return
	var idx := ids.find(keyboard_id)
	idx = (idx + dir + ids.size()) % ids.size()
	keyboard_id = ids[idx]
	keyboard_active = true
	hovered_id = keyboard_id
	AudioManager.play("ui", 1.0, -10.0)
	var sp := _world_to_screen(SkillTreeDatabase.NODES[keyboard_id].pos)
	var area := _canvas_rect()
	if not area.grow(-90.0).has_point(sp):
		target_pan += area.get_center() - sp
		pan = target_pan

func _zoom_at(screen_pos: Vector2, factor: float) -> void:
	var before := _screen_to_world(screen_pos)
	zoom = clampf(zoom * factor, 0.45, 1.8)
	pan = screen_pos - before * zoom
	target_zoom = zoom
	target_pan = pan

## v2.1 bulk buy: the amount actually asked for, per selector mode.
func _bulk_amount() -> int:
	return 1 if bulk_mode == 0 else (5 if bulk_mode == 1 else -1)

## What the current mode would really spend: the sum of the next ranks up to
## the node's max. Pure preview - buy_skill_nodes() is the only writer.
func _bulk_cost(id: String) -> Dictionary:
	var def := SkillTreeDatabase.get_node_data(id)
	var rank := GameState.skill_rank(id)
	var max_rank := int(def.get("max_rank", 0))
	var want := maxi(0, mini(_bulk_amount() if _bulk_amount() > 0 else max_rank - rank, max_rank - rank))
	var cost := 0
	for i in range(want):
		cost += SkillTreeDatabase.rank_cost(id, rank + i, GameState.skill_cost_multiplier())
	# Preview the honest number: if the purse cannot cover the stack, the buy
	# will trim it from the top, so show what fits too.
	var fits := want
	var fits_cost := cost
	while fits > 0 and float(fits_cost) > GameState.souls():
		fits -= 1
		fits_cost -= SkillTreeDatabase.rank_cost(id, rank + fits, GameState.skill_cost_multiplier())
	return {"ranks": want, "cost": cost, "fits": maxi(0, fits), "fits_cost": maxi(0, fits_cost)}

func _set_bulk_mode(mode: int) -> void:
	if mode == bulk_mode:
		return
	bulk_mode = clampi(mode, 0, 2)
	var settings: Dictionary = SaveManager.data.get("settings", {})
	settings["bulk_buy_mode"] = bulk_mode
	SaveManager.data["settings"] = settings
	SaveManager.save_game()
	_flash("BUY MODE: %s" % BULK_LABELS[bulk_mode], Color(SkillTreeDatabase.BRANCH_COLORS[branch]))
	AudioManager.play("ui")
	queue_redraw()

## v2.1 navigation: focus (and pan to) the cheapest revealed, unmaxed,
## affordable node in this branch. Pressing N again cycles to the next one.
func _focus_next_affordable() -> void:
	var cands: Array = []
	for id in _visible_ids():
		var def: Dictionary = SkillTreeDatabase.NODES[id]
		var rank := GameState.skill_rank(id)
		if rank >= int(def.max_rank):
			continue
		if not SkillTreeDatabase.is_available(id, SaveManager.data.skill_ranks):
			continue
		var cost := SkillTreeDatabase.rank_cost(id, rank, GameState.skill_cost_multiplier())
		if _souls_now >= float(cost):
			cands.append({"cost": cost, "id": id})
	if cands.is_empty():
		_flash("No affordable node here - finish a run to earn more Souls.", UiKit.RED)
		AudioManager.play("ui", 0.8, -4.0)
		return
	cands.sort_custom(func(a, c):
		if int(a.cost) != int(c.cost):
			return int(a.cost) < int(c.cost)
		return String(a.id) < String(c.id)
	)
	var start := 0
	if keyboard_active and not keyboard_id.is_empty():
		for i in cands.size():
			if String(cands[i].id) == keyboard_id:
				start = (i + 1) % cands.size()
				break
	keyboard_id = String(cands[start].id)
	keyboard_active = true
	hovered_id = keyboard_id
	AudioManager.play("ui", 1.0, -10.0)
	var sp := _world_to_screen(SkillTreeDatabase.NODES[keyboard_id].pos)
	var area := _canvas_rect()
	if not area.grow(-90.0).has_point(sp):
		target_pan += area.get_center() - sp
		pan = target_pan
	_flash("NEXT AFFORDABLE: %s  ·  %d Souls" % [String(SkillTreeDatabase.get_node_data(keyboard_id).get("name", keyboard_id)), int(cands[start].cost)], Color(SkillTreeDatabase.BRANCH_COLORS[branch]))
	queue_redraw()

func _buy(id: String) -> void:
	var def := SkillTreeDatabase.get_node_data(id)
	if def.is_empty():
		return
	var rank := GameState.skill_rank(id)
	var max_rank := int(def.max_rank)
	if rank >= max_rank:
		_flash("Already maxed.", UiKit.MUTED)
		return
	if not SkillTreeDatabase.is_available(id, SaveManager.data.skill_ranks):
		_flash("Buy every connected parent first.", UiKit.RED)
		AudioManager.play("ui", 0.8, -4.0)
		return
	var single := SkillTreeDatabase.rank_cost(id, rank, GameState.skill_cost_multiplier())
	if _souls_now < float(single):
		_flash("Need %d Souls - finish a run to earn more (you have %d)." % [single, int(_souls_now)], UiKit.RED)
		AudioManager.play("ui", 0.8, -4.0)
		return
	var amount := _bulk_amount()
	var before := _visible_set().duplicate()
	var res := GameState.buy_skill_nodes(id, amount)
	if bool(res.get("ok", false)):
		_vis_dirty = true
		var after := _visible_set()
		var fresh: Array = []
		for new_id in after:
			if not before.has(new_id):
				fresh.append(new_id)
				reveal_times[new_id] = 3.2
		var bought := int(res.get("bought", 1))
		var cost := int(res.get("cost", 0))
		var new_rank := int(res.get("rank", rank + 1))
		var node_name := String(def.get("name", id))
		if not fresh.is_empty():
			var first_name := String(SkillTreeDatabase.get_node_data(String(fresh[0])).get("name", fresh[0]))
			_flash("NEW PATH UNLOCKED: %s  (+%d node%s)" % [first_name, fresh.size(), "" if fresh.size() == 1 else "s"], Color(SkillTreeDatabase.BRANCH_COLORS[branch]))
			_ensure_visible(fresh)
		elif new_rank >= max_rank:
			_flash("%s maxed at rank %d - %d Souls." % [node_name, new_rank, cost], Color("#fbbf24"))
		elif amount > 0 and bought < amount:
			_flash("Souls ran short - bought %d of %d ranks for %d Souls." % [bought, amount, cost], UiKit.RED)
		elif bought > 1:
			_flash("%s +%d ranks (now %d/%d) for %d Souls." % [node_name, bought, new_rank, max_rank, cost], UiKit.ACCENT)
		else:
			_flash("%s rank %d bought for %d Souls." % [node_name, new_rank, cost], UiKit.ACCENT)
		AudioManager.play("buy")
	else:
		_flash(String(res.get("reason", "Cannot buy.")), UiKit.RED)
	_refresh_caches()
	_refresh_labels()
	queue_redraw()

func _ensure_visible(ids: Array) -> void:
	var area := _canvas_rect().grow(-92.0)
	var avg := Vector2.ZERO
	var count := 0
	for id in ids:
		var sp := _world_to_screen(SkillTreeDatabase.NODES[id].pos)
		if not area.has_point(sp):
			avg += sp
			count += 1
	if count > 0:
		avg /= float(count)
		target_pan += area.get_center() - avg

func _flash(text: String, color: Color) -> void:
	message = text
	message_color = color
	message_time = 3.0

func _go_back() -> void:
	AudioManager.play("ui")
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_go_back()

# ---------------------------------------------------------------------------
# GEOMETRY CACHE
# ---------------------------------------------------------------------------
func _build_geometry() -> void:
	if not _hex_unit.is_empty():
		return
	# Unit hexagons: flat-top, circumradius 1, centred on the origin. Every node
	# scales copies of these for its body, inner face and outline.
	for i in 6:
		var a := PI / 6.0 + TAU * float(i) / 6.0
		_hex_unit.append(Vector2(cos(a), sin(a)))
	for b in SkillTreeDatabase.BRANCH_ORDER:
		var arr: Array = []
		for id in branch_ids.get(b, []):
			var def: Dictionary = SkillTreeDatabase.NODES[id]
			var g := {
				"id": id,
				"pos": def.pos,
				"r": KEYSTONE_RADIUS if bool(def.get("keystone", false)) else NODE_RADIUS,
				"keystone": bool(def.get("keystone", false)),
				"branch": String(def.get("branch", b)),
				"parents": def.get("parents", []),
				"name": String(def.get("name", id)),
				"icon": String(def.get("icon", "damage")),
			}
			arr.append(g)
			_node_geom[id] = g
		_geom_cache[b] = arr

func _visible_geom() -> Array:
	_visible_ids()
	var out: Array = []
	for g in _geom_cache.get(branch, []):
		if _branch_vis_set.has(g.id):
			out.append(g)
	return out

func _hex_points(center: Vector2, r: float, rot: float = 0.0) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 6:
		var a := rot + TAU * float(i) / 6.0
		pts.append(center + Vector2(cos(a), sin(a)) * r)
	return pts

func _outline(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array(pts)
	if not out.is_empty():
		out.append(out[0])
	return out

## Scaled + translated copy of the unit hex. `rot` only ever takes two values in
## _draw_node (PI/6 for regular nodes, t*0.08 for keystones), so the regular
## case uses a cached rotated unit ring.
func _hex_scaled(center: Vector2, r: float, rot: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.resize(6)
	for i in 6:
		var a := rot + TAU * float(i) / 6.0
		pts[i] = center + Vector2(cos(a), sin(a)) * r
	return pts

func _outline_scaled(center: Vector2, r: float, rot: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.resize(7)
	for i in 6:
		var a := rot + TAU * float(i) / 6.0
		pts[i] = center + Vector2(cos(a), sin(a)) * r
	pts[6] = pts[0]
	return pts

# ---------------------------------------------------------------------------
# TEXT MEASUREMENT CACHE
# ---------------------------------------------------------------------------
## Width of `text` at `size` in the fallback font, measured once. `pad` is the
## extra padding the draw helper adds around the string.
func _text_width(text: String, size: int, pad: float = 4.0) -> float:
	var key := "%s|%d" % [text, size]
	var w = _text_w.get(key, -1.0)
	if w < 0.0:
		w = maxf(10.0, ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + pad)
		_text_w[key] = w
	return w

func _text_height(text: String, width: float, size: int, pad: float = 4.0) -> float:
	var key := "%s|%d|%d" % [text, int(width), size]
	var h = _ml_h.get(key, -1.0)
	if h < 0.0:
		h = ThemeDB.fallback_font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, size).y + pad
		_ml_h[key] = h
	return h

func _dtext(text: String, pos: Vector2, size: int, color: Color) -> void:
	draw_string(ThemeDB.fallback_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _dtext_center(text: String, center: Vector2, size: int, color: Color) -> void:
	var w := _text_width(text, size, 8.0)
	draw_string(ThemeDB.fallback_font, center - Vector2(w * 0.5, -size * 0.36), text,
		HORIZONTAL_ALIGNMENT_CENTER, w, size, color)

func _dtext_right(text: String, right_pos: Vector2, size: int, color: Color) -> void:
	var w := _text_width(text, size, 8.0)
	draw_string(ThemeDB.fallback_font, right_pos - Vector2(w, -size * 0.36), text,
		HORIZONTAL_ALIGNMENT_RIGHT, w, size, color)

# ---------------------------------------------------------------------------
# DRAW
# ---------------------------------------------------------------------------
var _draw_us := 0
var _last_mouse := Vector2(-9999, -9999)

## Run the skill tree frame-time probe in isolation (`--treeperf --test-save`).
func _run_test() -> void:
	Capture._treeperf()

func _draw() -> void:
	var _d0 := Time.get_ticks_usec()
	_draw_impl()
	_draw_us += Time.get_ticks_usec() - _d0

var _prof_us := {}
var _prof_on := false

func _ptime(key: String, t0: int) -> void:
	if _prof_on:
		_prof_us[key] = int(_prof_us.get(key, 0)) + (Time.get_ticks_usec() - t0)

func _draw_impl() -> void:
	var vp := UiKit.design_size()
	var col := Color(SkillTreeDatabase.BRANCH_COLORS[branch])
	var t0 := Time.get_ticks_usec()
	draw_rect(Rect2(Vector2.ZERO, vp), Color("#05070c"))
	for i in 18:
		var f := float(i) / 18.0
		draw_rect(Rect2(0, vp.y * f, vp.x, vp.y / 18.0 + 1),
			Color(0.02 + f * 0.016, 0.03 + f * 0.018, 0.05 + f * 0.026, 0.65))
	draw_circle(Vector2(vp.x * 0.5, CANVAS_TOP + 80.0), 500.0, Color(col.r, col.g, col.b, 0.018))
	_ptime("bg", t0)
	t0 = Time.get_ticks_usec()
	_draw_canvas(col)
	_ptime("canvas", t0)
	t0 = Time.get_ticks_usec()
	_draw_header(vp, col)
	_draw_tabs(vp, col)
	_draw_footer(vp, col)
	_ptime("chrome", t0)
	t0 = Time.get_ticks_usec()
	if message_time > 0.0:
		var a := clampf(message_time / 0.3, 0.0, 1.0)
		var w := minf(820.0, vp.x - 60.0)
		var box := Rect2(vp.x * 0.5 - w * 0.5, vp.y - BOTTOM_H - 96, w, 38)
		UiKit.draw_panel(self, box, Color(0.03, 0.04, 0.055, 0.97 * a), Color(message_color.r, message_color.g, message_color.b, 0.65 * a), 10, 1)
		draw_rect(Rect2(box.position.x, box.position.y + 9, 3, 20), Color(message_color.r, message_color.g, message_color.b, a))
		_dtext_center(message, Vector2(vp.x * 0.5, box.position.y + 24), 13, Color(message_color.r, message_color.g, message_color.b, a))
	var focus_id := hovered_id
	if focus_id.is_empty() and keyboard_active:
		focus_id = keyboard_id
	if not focus_id.is_empty():
		_draw_details(focus_id, vp)
	_ptime("details", t0)

func _draw_header(vp: Vector2, col: Color) -> void:
	draw_rect(Rect2(0, 0, vp.x, TOP_H), Color(0.016, 0.023, 0.035, 0.98))
	draw_rect(Rect2(0, TOP_H - 1, vp.x, 1), Color(col.r, col.g, col.b, 0.32))
	draw_rect(Rect2(0, 0, vp.x, 2), Color(col.r, col.g, col.b, 0.55))
	_dtext("PERMANENT PROGRESSION", Vector2(164, 24), 9, Color(col.r, col.g, col.b, 0.92))
	_dtext("SKILL TREE", Vector2(162, 55), 26, Color("#f1f6fd"))
	_dtext(String(SkillTreeDatabase.BRANCH_IDENTITY.get(branch, "Buy a node to reveal the paths beyond it.")), Vector2(164, 74), 9, Color(0.48, 0.58, 0.70))
	# Souls pill behind the label.
	var pill := Rect2(vp.x - 336, 18, 318, 44)
	UiKit.draw_shadow(self, pill, 11, 0.35)
	UiKit.draw_panel(self, pill, Color(0.055, 0.068, 0.095, 0.96), Color(1.0, 0.84, 0.30, 0.32), 11, 1)
	var icon_c := Vector2(pill.position.x + 24, pill.position.y + 22)
	draw_circle(icon_c, 15.0, Color(1.0, 0.84, 0.30, 0.08))
	UiKit.draw_icon(self, icon_c, 10.5, Color("#ffd43b"), "soul")

func _draw_tabs(vp: Vector2, col: Color) -> void:
	var rects := _tab_rects()
	for i in rects.size():
		var b: String = String(SkillTreeDatabase.BRANCH_ORDER[i])
		var rr: Rect2 = rects[i]
		var bc := Color(SkillTreeDatabase.BRANCH_COLORS[b])
		var selected := b == branch
		var hovered := rr.has_point(get_local_mouse_position())
		var fill := Color(0.035, 0.047, 0.065, 0.96)
		if selected:
			fill = Color(bc.r * 0.16 + 0.025, bc.g * 0.16 + 0.03, bc.b * 0.16 + 0.045, 0.98)
		elif hovered:
			fill = Color(0.055, 0.07, 0.095, 0.98)
		UiKit.draw_panel(self, rr, fill, Color(bc.r, bc.g, bc.b, 0.8) if selected else Color(1, 1, 1, 0.07), 12, 1)
		if selected:
			draw_rect(Rect2(rr.position.x + 12, rr.position.y, rr.size.x - 24, 3), bc)
		var ico_c := Vector2(rr.position.x + 32, rr.position.y + rr.size.y * 0.5)
		draw_circle(ico_c, 17.0, Color(bc.r, bc.g, bc.b, 0.13 if selected else 0.07))
		draw_arc(ico_c, 17.0, 0, TAU, 26, Color(bc.r, bc.g, bc.b, 0.55 if selected else 0.22), 1.0, true)
		UiKit.draw_icon(self, ico_c, 9.0, bc if selected else bc.darkened(0.2), String(BRANCH_ICONS[b]))
		_dtext(SHORT_NAMES[b], Vector2(rr.position.x + 58, rr.position.y + 24), 13, UiKit.TEXT if selected else Color(0.62, 0.69, 0.78))
		var got := _branch_ranks(b)
		var total := _branch_total(b)
		_dtext("%d / %d RANKS" % [got, total], Vector2(rr.position.x + 58, rr.position.y + 40), 9, Color(bc.r, bc.g, bc.b, 0.9))
		var bar := Rect2(rr.position.x + 58, rr.position.y + 48, rr.size.x - 74, 4)
		draw_rect(bar, Color(1, 1, 1, 0.06))
		var pct := clampf(float(got) / maxf(1.0, float(total)), 0.0, 1.0)
		if pct > 0.0:
			draw_rect(Rect2(bar.position, Vector2(bar.size.x * pct, bar.size.y)), bc)

func _draw_canvas(col: Color) -> void:
	var area := _canvas_rect()
	var t0 := Time.get_ticks_usec()
	UiKit.draw_panel(self, area, Color(0.015, 0.022, 0.033, 0.96), Color(col.r, col.g, col.b, 0.14), 16, 1)
	_ptime("c_frame", t0)
	t0 = Time.get_ticks_usec()
	# Soft halo and starfield make the board feel less like a flat form.
	for i in 4:
		draw_circle(area.get_center() + Vector2(0, -40), 180.0 + float(i) * 120.0, Color(col.r, col.g, col.b, 0.008))
	for i in 46:
		var sx := area.position.x + fmod(float(i) * 137.31 + pan.x * 0.035, area.size.x)
		var sy := area.position.y + fmod(float(i) * 73.17 + pan.y * 0.035, area.size.y)
		var a := 0.05 + 0.05 * sin(t * 0.8 + float(i))
		draw_circle(Vector2(sx, sy), 1.0 if i % 7 else 1.6, Color(0.70, 0.82, 0.95, a))
	_ptime("c_dots", t0)
	t0 = Time.get_ticks_usec()
	_grid(area)
	_ptime("c_grid", t0)
	t0 = Time.get_ticks_usec()
	var vis_set := _visible_set()
	var vis := _visible_geom()
	# Links first (behind nodes). Skip anything fully outside the canvas.
	var view := area.grow(26.0)
	for g in vis:
		var pos: Vector2 = g.pos * zoom + pan
		if not view.has_point(pos):
			continue
		for parent in g.parents:
			if not vis_set.has(parent):
				continue
			var ppos: Vector2 = _node_geom[parent].pos * zoom + pan
			var bought: bool = GameState.skill_rank(String(parent)) > 0
			if bought:
				draw_line(ppos, pos, Color(0, 0, 0, 0.55), 6.0, true)
				draw_line(ppos, pos, Color(col.r, col.g, col.b, 0.13), 6.0, true)
				draw_line(ppos, pos, Color(col.r, col.g, col.b, 0.72), 2.0, true)
				var f := fmod(t * 0.22 + float(abs(String(g.id).hash()) % 100) * 0.01, 1.0)
				draw_circle(ppos.lerp(pos, f), 2.2, Color(1, 1, 1, 0.65))
			else:
				draw_dashed_line(ppos, pos, Color(0.45, 0.53, 0.64, 0.38), 1.4, 5.0, true, true)
	_ptime("c_links", t0)
	t0 = Time.get_ticks_usec()
	for g in vis:
		_draw_node(g, col)
	_ptime("c_nodes", t0)
	t0 = Time.get_ticks_usec()
	_dtext("DISCOVERED  %d / %d" % [vis.size(), branch_ids.get(branch, []).size()],
		Vector2(area.position.x + 18, area.position.y + 20), 9, Color(col.r, col.g, col.b, 0.8))
	var hint := "ZOOM IN TO READ NAMES  ·  DRAG TO PAN" if zoom < 0.58 else "CLICK TO BUY  ·  DRAG TO PAN  ·  WHEEL TO ZOOM"
	_dtext_right(hint, Vector2(area.end.x - 18, area.position.y + 20), 9, Color(0.40, 0.50, 0.62))
	_draw_bulk_selector(area)
	_ptime("c_misc", t0)

## v2.1: the 1x / 5x / MAX bulk-buy selector, pinned to the canvas bottom.
## Real hit rects, so mouse and touch both work; B cycles the same modes.
func _draw_bulk_selector(area: Rect2) -> void:
	_bulk_rects.clear()
	var col := Color(SkillTreeDatabase.BRANCH_COLORS[branch])
	var seg_w := 52.0
	var seg_h := 22.0
	var gap := 4.0
	var x := area.get_center().x - 44.0
	var y := area.end.y - seg_h - 14.0
	_dtext("BUY", Vector2(x - 40.0, y + 15.0), 10, Color(col.r, col.g, col.b, 0.85))
	for i in 3:
		var rr := Rect2(x, y, seg_w, seg_h)
		var on := i == bulk_mode
		var fill := Color(0.03, 0.045, 0.06, 0.95)
		if on:
			fill = Color(col.r * 0.18 + 0.02, col.g * 0.18 + 0.03, col.b * 0.18 + 0.05, 0.98)
		UiKit.draw_panel(self, rr, fill, col if on else Color(1, 1, 1, 0.12), 7, 1)
		_dtext_center(BULK_LABELS[i], rr.get_center() + Vector2(0, 4), 11, UiKit.TEXT if on else Color(0.55, 0.62, 0.72))
		_bulk_rects.append(rr)
		x += seg_w + gap

## One draw_multiline call for the whole dot field. Per-dot draw_circle() made
## the grid alone cost ~8ms/frame (measured), because every circle is its own
## render item; a single primitive batch is free by comparison and the field
## no longer scrolls with pan, so it cannot shimmer either.
func _grid(area: Rect2) -> void:
	var step := 46.0
	var x := area.position.x + 4.0
	var y0 := area.position.y + 30.0
	var line := ""
	while x < area.end.x - 2.0:
		line += "·   "
		x += step
	var y := y0
	while y < area.end.y - 4.0:
		draw_string(ThemeDB.fallback_font, Vector2(area.position.x + 6.0, y), line,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.36, 0.45, 0.58, 0.20))
		y += step

func _draw_node(g: Dictionary, branch_col: Color) -> void:
	var pos: Vector2 = g.pos * zoom + pan
	var r := float(g.r)
	var sr := r * zoom
	# Offscreen nodes cost nothing (the name text hangs a little below the hex).
	if pos.x < -90.0 or pos.x > _vp.x + 90.0 or pos.y < -110.0 or pos.y > _vp.y + 110.0:
		return
	var id := String(g.id)
	var def: Dictionary = SkillTreeDatabase.NODES[id]
	var bc := branch_col
	var rank := GameState.skill_rank(id)
	var max_rank := int(def.max_rank)
	var bought := rank > 0
	var maxed := rank >= max_rank
	var keystone := bool(g.keystone)
	var new_left := float(reveal_times.get(id, 0.0))
	var pop := 1.0
	if new_left > 2.7:
		pop = 1.0 + (new_left - 2.7) * 0.8
	if pop != 1.0:
		sr *= pop
	var hover := id == hovered_id or (keyboard_active and id == keyboard_id)
	var affordable := bool(_affordable.get(id, false))
	# Ambient ring and reveal bloom.
	if maxed:
		draw_circle(pos, sr + 15.0, Color(1.0, 0.82, 0.3, 0.10))
		draw_arc(pos, sr + 9.0, 0, TAU, 42, Color(1.0, 0.82, 0.3, 0.40), 1.0, true)
	elif bought:
		var pulse := 0.5 + 0.5 * sin(t * 2.2 + float(abs(id.hash()) % 100))
		draw_circle(pos, sr + 10.0 + pulse * 2.0, Color(bc.r, bc.g, bc.b, 0.07 + pulse * 0.02))
	else:
		var pulse := 0.5 + 0.5 * sin(t * 2.6 + float(abs(id.hash()) % 100))
		draw_circle(pos, sr + 9.0 + pulse * 2.0, Color(bc.r, bc.g, bc.b, (0.09 if affordable else 0.04) + pulse * 0.03))
	if new_left > 0.0:
		var na := 0.45 + 0.35 * sin(t * 7.0)
		draw_arc(pos, sr + 7.0 + new_left * 4.0, 0, TAU, 44, Color(1.0, 0.85, 0.35, na), 2.0, true)
	if hover:
		draw_circle(pos, sr + 10.0, Color(1, 1, 1, 0.06))
	# Hex body. Regular nodes use the cached flat-top ring; keystones spin.
	var rot := t * 0.08 if keystone else PI / 6.0
	draw_colored_polygon(_hex_scaled(pos + Vector2(0, 3), sr + 2.0, rot), Color(0, 0, 0, 0.48))
	var fill := Color(0.045, 0.062, 0.085)
	if bought:
		fill = bc.darkened(0.70)
	if maxed:
		fill = Color(0.22, 0.17, 0.06)
	draw_colored_polygon(_hex_scaled(pos, sr, rot), fill)
	draw_colored_polygon(_hex_scaled(pos, sr * 0.78, rot), Color(1, 1, 1, 0.025 if bought else 0.012))
	var border := Color(0.26, 0.33, 0.42)
	if bought:
		border = bc
	if maxed:
		border = Color("#fbbf24")
	if not bought:
		border = Color(bc.r, bc.g, bc.b, 0.50) if affordable else Color(0.32, 0.39, 0.49)
	draw_polyline(_outline_scaled(pos, sr, rot), border, 2.0 if bought or keystone else 1.4, true)
	if keystone:
		draw_arc(pos, sr + 6.0, t * 0.35, t * 0.35 + TAU * 0.78, 34, Color(bc.r, bc.g, bc.b, 0.55), 1.4, true)
	var icon_col := bc.lightened(0.25) if bought else Color(0.58, 0.67, 0.78)
	UiKit.draw_icon(self, pos, sr * 0.48, icon_col, String(g.icon))
	# Rank badge.
	if bought:
		var badge := pos + Vector2(sr * 0.70, -sr * 0.72)
		draw_circle(badge + Vector2(0, 1), 10.0, Color(0, 0, 0, 0.60))
		draw_circle(badge, 9.5, Color(0.035, 0.047, 0.065))
		draw_arc(badge, 9.5, 0, TAU, 24, Color("#fbbf24") if maxed else bc, 1.3, true)
		_dtext_center(str(rank), badge, 9, Color("#fbbf24") if maxed else UiKit.TEXT)
	# Below roughly two-thirds zoom the board is an overview: names would
	# collide, so reveal them only when the player zooms in or focuses one.
	var show_label := zoom >= 0.58 or hover
	if show_label:
		var name_col := Color(0.88, 0.93, 0.98) if bought else Color(0.62, 0.70, 0.80)
		var fs := int(round(11.0 * clampf(zoom, 0.82, 1.12)))
		var ly := pos.y + sr + 16.0
		var label := String(g.name)
		_dtext_center(label, Vector2(pos.x + 1.0, ly + 1.0), fs, Color(0, 0, 0, 0.9))
		_dtext_center(label, Vector2(pos.x, ly), fs, name_col)
		if keystone:
			_dtext_center("KEYSTONE", Vector2(pos.x, ly + 13.0), 8, Color(bc.r, bc.g, bc.b, 0.95))
	if new_left > 0.0:
		var tag := Rect2(pos.x - 23.0, pos.y - sr - 22.0, 46.0, 15.0)
		UiKit.draw_panel(self, tag, Color(0.30, 0.22, 0.04, 0.95), Color(1.0, 0.82, 0.3, 0.8), 5, 1)
		_dtext_center("NEW", tag.get_center() + Vector2(0, 4), 8, Color("#ffe08a"))
	if keyboard_active and id == keyboard_id:
		draw_arc(pos, sr + 7.0, 0, TAU, 44, Color.WHITE, 2.0, true)
		for i in 4:
			var a := t * 1.2 + float(i) * TAU / 4.0
			draw_circle(pos + Vector2(cos(a), sin(a)) * (sr + 12.0), 2.0, Color.WHITE)

func _draw_details(id: String, vp: Vector2) -> void:
	var def: Dictionary = SkillTreeDatabase.NODES[id]
	var bc := Color(SkillTreeDatabase.BRANCH_COLORS[String(def.get("branch", branch))])
	var rank := GameState.skill_rank(id)
	var max_rank := int(def.max_rank)
	var available := SkillTreeDatabase.is_available(id, SaveManager.data.skill_ranks)
	var cost := SkillTreeDatabase.rank_cost(id, rank, GameState.skill_cost_multiplier())
	var w := minf(384.0, vp.x - 32.0)
	var pad := 18.0
	var anchor := get_local_mouse_position()
	if hovered_id.is_empty() and keyboard_active:
		anchor = _world_to_screen(SkillTreeDatabase.NODES[id].pos)
	var x := anchor.x + 28.0
	if x + w > vp.x - 16.0:
		x = anchor.x - w - 28.0
	x = clampf(x, 16.0, vp.x - w - 16.0)
	var desc := String(def.get("desc", ""))
	var current := "Current: " + SkillTreeDatabase.total_effect_text(id, rank)
	var nxt := "Next: " + SkillTreeDatabase.next_effect_text(id, rank)
	var identity := SkillTreeDatabase.identity_text(id)
	var id_text := ("SIGNATURE / " + identity) if not identity.is_empty() else ""
	# The popup is anchored to the mouse and therefore moves every frame while
	# hovering; its measurements are cached instead of re-run per frame.
	var text_w := w - pad * 2.0
	var id_h := _text_height(id_text, text_w, 11, 0.0) if not id_text.is_empty() else 0.0
	var desc_h := _text_height(desc, text_w - 38.0, 13, 0.0)
	var desc_full_h := _text_height(desc, text_w, 13, 0.0)
	var cur_h := _text_height(current, text_w, 12, 0.0)
	var nxt_h := _text_height(nxt, text_w, 12, 0.0)
	var _unused := desc_full_h
	var h := pad + 46.0 + 10.0 + (id_h + 6.0 if id_h > 0.0 else 0.0) + desc_h + 12.0 + cur_h + 8.0 + nxt_h + 14.0 + 38.0 + pad
	var y := clampf(anchor.y - h * 0.5, CANVAS_TOP + 8.0, vp.y - BOTTOM_H - h - 8.0)
	var box := Rect2(x, y, w, h)
	UiKit.draw_shadow(self, box, 16, 0.55)
	UiKit.draw_panel(self, box, Color(0.028, 0.038, 0.055, 0.985), Color(bc.r, bc.g, bc.b, 0.60), 14, 1)
	draw_rect(Rect2(x + 1, y, w - 2, 3), bc)
	var ico_c := Vector2(x + pad + 15.0, y + pad + 16.0)
	draw_circle(ico_c, 16.0, Color(bc.r, bc.g, bc.b, 0.14))
	draw_arc(ico_c, 16.0, 0, TAU, 26, Color(bc.r, bc.g, bc.b, 0.55), 1.0, true)
	UiKit.draw_icon(self, ico_c, 8.0, bc.lightened(0.2), String(def.get("icon", "damage")))
	_dtext(String(def.get("name", id)), Vector2(x + pad + 38.0, y + pad + 15.0), 20, bc.lightened(0.22))
	var tag := String(SkillTreeDatabase.BRANCH_NAMES.get(String(def.get("branch", branch)), ""))
	_dtext(tag, Vector2(x + pad + 38.0, y + pad + 31.0), 9, Color(0.55, 0.65, 0.77))
	_dtext_right("RANK %d / %d" % [rank, max_rank], Vector2(x + w - pad, y + pad + 15.0), 10, bc)
	var cx := x + pad
	var cy := y + pad + 52.0
	draw_line(Vector2(cx, cy - 8.0), Vector2(x + w - pad, cy - 8.0), Color(1, 1, 1, 0.07), 1.0)
	if not id_text.is_empty():
		draw_multiline_string(ThemeDB.fallback_font, Vector2(cx, cy), id_text, HORIZONTAL_ALIGNMENT_LEFT, text_w, 11, -1, Color(0.92, 0.80, 1.0))
		cy += id_h + 6.0
	draw_multiline_string(ThemeDB.fallback_font, Vector2(cx, cy), desc, HORIZONTAL_ALIGNMENT_LEFT, text_w - 38.0, 13, -1, Color(0.72, 0.79, 0.88))
	cy += desc_h + 12.0
	draw_multiline_string(ThemeDB.fallback_font, Vector2(cx, cy), current, HORIZONTAL_ALIGNMENT_LEFT, text_w, 12, -1, Color(0.55, 0.92, 0.64))
	cy += cur_h + 8.0
	draw_multiline_string(ThemeDB.fallback_font, Vector2(cx, cy), nxt, HORIZONTAL_ALIGNMENT_LEFT, text_w, 12, -1, Color(0.48, 0.74, 0.98))
	cy += nxt_h + 14.0
	var status := ""
	var status_col := UiKit.MUTED
	if rank >= max_rank:
		status = "MAX RANK REACHED"
		status_col = Color("#fbbf24")
	elif not available:
		status = "LOCKED - buy every connected parent first"
		status_col = Color("#f87171")
	elif _souls_now < float(cost):
		status = "COST %d SOULS - finish a run to earn more" % cost
		status_col = Color("#f87171")
	else:
		# v2.1: preview what the current bulk mode would really spend, and
		# say so when Souls trim the stack.
		var bulk := _bulk_cost(id)
		if bulk_mode == 0 or int(bulk.ranks) <= 1:
			status = "COST %d SOULS - CLICK TO BUY" % cost
		else:
			status = "BUY %s FOR %d SOULS - CLICK" % [BULK_LABELS[bulk_mode], int(bulk.fits_cost)]
			if int(bulk.fits) < int(bulk.ranks):
				status += "  (SOULS RUN SHORT - %d OF %d FIT)" % [int(bulk.fits), int(bulk.ranks)]
		status_col = Color("#4ade80")
	UiKit.draw_panel(self, Rect2(cx, cy - 4.0, text_w, 30.0), Color(status_col.r, status_col.g, status_col.b, 0.08), Color(status_col.r, status_col.g, status_col.b, 0.28), 8, 1)
	_dtext_center(status, Vector2(x + w * 0.5, cy + 16.0), 12, status_col)

func _draw_footer(vp: Vector2, col: Color) -> void:
	draw_rect(Rect2(0, vp.y - BOTTOM_H, vp.x, BOTTOM_H), Color(0.016, 0.023, 0.035, 0.98))
	draw_rect(Rect2(0, vp.y - BOTTOM_H, vp.x, 1), Color(1, 1, 1, 0.06))
	if Mobile != null and Mobile.touch_ui:
		_dtext("Drag to pan  ·  Pinch to zoom  ·  Tap to inspect, tap again to buy  ·  BUY: 1x / 5x / MAX",
			Vector2(20, vp.y - 18), 11, UiKit.MUTED)
	else:
		_dtext("Drag to pan  ·  Wheel to zoom  ·  Click to buy  ·  Tab / Enter  ·  1-5 branches  ·  B buy mode  ·  N next affordable",
			Vector2(20, vp.y - 18), 11, UiKit.MUTED)
	_dtext_right("BRANCH RANKS  %d / %d" % [_branch_ranks(branch), _branch_total(branch)],
		Vector2(vp.x - 20, vp.y - 18), 10, Color(col.r, col.g, col.b, 0.9))

func _fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return ("-" if n < 0 else "") + out
