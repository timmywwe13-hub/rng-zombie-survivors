extends Node2D
## GAME - the arena orchestrator. Owns spawning, waves, pools, drops, targeting,
## boss events and menus. Gameplay nodes communicate through signals and the
## spatial grid rather than scanning each other every frame.

signal zombie_died(zombie)
signal wave_changed(wave: int, quota: int)
signal boss_spawned(boss)
signal boss_hp_changed(current: float, maximum: float)
signal boss_ended
signal speed_changed(speed: float)
signal upgraded(card: Dictionary)

const ZombieScene := preload("res://scenes/zombie.tscn")
const BulletScene := preload("res://scenes/bullet.tscn")
const GemScene := preload("res://scenes/xp_gem.tscn")
const SoulScene := preload("res://scenes/soul_drop.tscn")
const DamageScene := preload("res://scenes/damage_number.tscn")
const HUDScene := preload("res://scenes/hud.tscn")
const LevelUpScene := preload("res://scenes/level_up_menu.tscn")
const PauseScene := preload("res://scenes/pause_menu.tscn")
const DeathScene := preload("res://scenes/death_screen.tscn")
const ChestScript := preload("res://scripts/game/chest.gd")
const DebugPanelScript := preload("res://scripts/ui/debug_panel.gd")
const HazardFieldScript := preload("res://scripts/game/hazard_field.gd")
const TouchControlsScript := preload("res://scripts/ui/touch_controls.gd")
const SnowfallScript := preload("res://scripts/ui/snowfall.gd")
const BatchScript := preload("res://scripts/game/lowend_batch.gd")
const GateOverlayScript := preload("res://scripts/ui/gate_overlay.gd")
const VictoryOverlayScript := preload("res://scripts/ui/victory_overlay.gd")
const CoopCodec := preload("res://scripts/net/coop_codec.gd")

@onready var player: Node2D = $Player
@onready var arena: Node2D = $Arena
@onready var entities: Node2D = $Entities
@onready var fx: Node2D = $FX
@onready var ui: CanvasLayer = $UI
@onready var overlays: CanvasLayer = $Overlays

var grid := SpatialGrid.new(140.0)
var rng := RandomNumberGenerator.new()
## v1.9 deterministic gameplay streams. Both are references owned by GameState;
## seeding them once per run is enough.
var sim_rng: RandomNumberGenerator = null
var draft_rng: RandomNumberGenerator = null

## Stable entity ids (v1.8 S3). Pooled nodes are reused, so a Node pointer is
## never an identity; these ids are what the netcode talks about. Allocated
## once per spawn, never on a pool return, reset only at the start of a run.
const ENTITY_ID_BASE := 1000
var next_entity_id := ENTITY_ID_BASE
var zombies: Array = []

func _take_entity_id() -> int:
	var id := next_entity_id
	next_entity_id += 1
	return id
var zombie_pool: Array = []
var bullets: Array = []
var bullet_pool: Array = []
var gems: Array = []
var gem_pool: Array = []
var souls: Array = []
var soul_pool: Array = []
var damage_numbers: Array = []
var damage_pool: Array = []
var chain_meter := 0
var golden_alive := false
var chest_count := 0

# Scratch buffers for the hot area queries. Reusing them keeps a late wave
# (hundreds of explosions per second) from allocating a fresh Array per blast.
var _blast_buf: Array = []
var _blast_busy := false
var _sep_buf: Array = []
var _aoe_buf: Array = []
var _damage_frame := -1
var _damage_spawned := 0
# v1.6 keystone behaviours: EXTINCTION blasts are capped per physics frame.
var _achievement_timer := 0.0
var _extinction_frame := -1
var _extinction_count := 0
var _extinction_buf: Array = []
var _fortress_buf: Array = []

var wave := 1
var wave_quota := 10
var spawn_timer := 1.0
var spawn_interval := 1.5
var pending_spawns := 0
var grid_timer := 0.0
var target_timer := 0.0
var separation_timer := 0.0
var despawn_timer := 0.0
var pickup_timer := 0.0
var pickup_streak := 0
var elapsed := 0.0
var current_speed := 1.0
var speed_index := 0
## Set when the horde is big enough that halving zombie update rate pays off.
var crowd_stride := 1
var pickup_stride := 1
# Adaptive quality. When the frame budget cannot hold, the game gives up
# effects, not the frame rate: 0 = everything, 1 = fewer particles and no
# floating numbers, 2 = minimum effects.
var quality_level := 0
## When true, normal bodies/bullets stop drawing themselves and one batched
## layer paints them instead. This is the single biggest draw-call saving on
## weak GPUs, so the auto-quality ladder turns it on before it gives up gameplay.
var batch_render := false
var _body_batch: Node2D = null
var _bullet_batch: Node2D = null
var _quality_low := 0
var _quality_high := 0
var _quality_clock := 0.0
var boss_ref: Node2D = null
var hazards: Node2D = null
var wave_modifier_spawns := 0
var run_seed := 0
var wave_advance_pending := false
var wave_advance_timer := 0.0
var wave_announced := false
var is_dead := false
var menu_open := false
var pause_open := false
var death_open := false
var offer_queue: Array = []
var levelup_delay_active := false
var hud: Control = null
var touch_controls: Control = null
var gift_run := false
var gate_overlay: Control = null
var victory_overlay: Control = null
var victory_pending := false
var _boss_gate_queued := false
## Rarities owed to the player by card Boons taken at a Gate, paid by a real
## draft at the next quiet beat (see _queue_free_cards).
var _pending_card_boons: Array = []

var _smoke := false
var _smoke_timer := 0.0
var _start_timer := 0.0
var _smoke_level_timer := 0.0

# ---------------------------------------------------------------------------
# v2.2 ONLINE CO-OP (host side)
# ---------------------------------------------------------------------------
## peer id -> RemoteSurvivor body. The host simulates the guest's survivor in
## full: movement comes from the guest's input packets, and the body is a valid
## target for every zombie, blast, hazard and revive check on this machine.
const RemoteSurvivorScript := preload("res://scripts/game/remote_survivor.gd")
var remote_bodies: Dictionary = {}     # id -> RemoteSurvivor
var _guest_input: Dictionary = {}      # id -> last input packet
var _guest_gun_cd: Dictionary = {}     # id -> fire cooldown seconds
var _guest_shot_timer: Dictionary = {} # id -> last fire time (for sync test)
var _coop_host := false
var _coop_guest := false
var _coop_ready := false
var _coop_draft_active := false
var _coop_draft_queue: Array = []      # ids waiting for a draft when host drafts
var _coop_entities: Dictionary = {}    # guest: net entity id -> mirror zombie node
var _coop_guest_draft_open := false
var _coop_snap_tick := 0
var _coop_last_snap_ms := 0
var _coop_left_handled := false
var _coop_over_sent := false
var _coop_link_down := false
var _coop_link_left := 0
var _coop_pos_hist: Array = []   # guest: own positions {t, p} for lag-aware reconcile
var _coop_pos_hist_ms := 0
var _guest_target_clock := 0.0

func _ready() -> void:
	_apply_seed()
	Engine.time_scale = 1.0
	_smoke = "--smoke" in OS.get_cmdline_user_args()
	GameState.auto_gate = _smoke or "--descent" in OS.get_cmdline_user_args() or "--seedcheck" in OS.get_cmdline_user_args()
	if bool(GameState.run.get("daily", false)):
		current_speed = 1.0
		speed_index = 0
		Engine.time_scale = 1.0
	if bool(GameState.get_setting("low_end_mode", false)):
		quality_level = 2
		GameState.render_tier = 2
		batch_render = true
		_sync_physics_rate()
	# Gameplay RNG streams must exist before any node's _ready() can roll a
	# crit; attaching below only refreshes them after start_run() re-seeds.
	sim_rng = GameState.sim_rng
	draft_rng = GameState.draft_rng
	# Connect player.
	player.fire_requested.connect(_on_player_fire)
	player.orbit_damage_requested.connect(_on_orbit_damage)
	player.shockwave_requested.connect(_on_shockwave)
	# Connect global run state.
	GameState.level_up.connect(_on_level_up)
	GameState.player_died.connect(_on_player_died)
	GameState.second_wind_used.connect(_on_second_wind)
	GameState.notification.connect(_on_notification)
	GameState.upgrade_added.connect(_on_upgrade_added)
	GameState.shield_broken.connect(_on_shield_broken)
	GameState.last_stand_activated.connect(_on_last_stand_activated)
	GameState.last_stand_prompt.connect(_on_last_stand_prompt)

	_build_ui()
	Mobile.layout_changed.connect(_sync_touch_controls)
	_sync_touch_controls()
	_coop_host = Net.is_host() and Net.in_run
	_coop_guest = Net.is_guest() and Net.in_run
	GameState.survivor_pos_hook = _survivor_position
	GameState.start_run()
	if _coop_host:
		_coop_host_setup()
	elif _coop_guest:
		_coop_guest_setup()
	run_seed = GameState.run_seed
	sim_rng = GameState.sim_rng
	draft_rng = GameState.draft_rng
	rng.seed = run_seed
	# A scene reload is a new run: entity ids start over (S3).
	next_entity_id = ENTITY_ID_BASE
	hazards = HazardFieldScript.new()
	entities.add_child(hazards)
	hazards.setup(player)
	hazards.player_damage.connect(_on_hazard_damage)
	hazards.spawn_requested.connect(_on_hazard_spawn)
	if _coop_guest:
		hazards.set_sim_enabled(false)
	var biome_id := String(GameState.run.get("biome", "frostline"))
	gift_run = Seasonal.is_event_biome(biome_id) and Seasonal.is_active()
	arena.apply_biome(biome_id)
	hazards.start_biome(biome_id)
	var biome_data: Dictionary = Balance.BIOMES.get(biome_id, {})
	if not biome_data.is_empty():
		GameState.notification.emit("BIOME: %s" % String(biome_data.get("name", biome_id)).to_upper(), Color(String(biome_data.get("accent", "#89c2ff"))))
	if Seasonal.is_active():
		GameState.notification.emit("%s: %s" % [Seasonal.event_title(), Seasonal.countdown_text()], Color("#ffd166"))
	chain_meter = 0
	golden_alive = false
	chest_count = 0
	# The run is born on its real starting wave (1 = a fresh save, deeper with
	# Fast Forward in the skill tree or Fast Start from a rebirth). The run
	# state owns it; this only mirrors it, clamped to a sane value, so the
	# banner, the tracker, the quota and the spawn rate all describe one wave
	# from the first frame.
	wave = clampi(int(GameState.run.get("wave", 1)), 1, 9999)
	spawn_interval = Balance.spawn_interval(wave)
	if _coop_guest:
		# The guest does not run waves or its own boss spawns; the host's
		# snapshots drive the wave, quota and entities.
		spawn_timer = 9999.0
		GameState.run["elapsed"] = 0.0
		if hud != null:
			hud.on_wave_changed(wave, int(GameState.run.get("wave_quota", 1)))
		return
	_setup_wave(wave, true)
	spawn_timer = 0.9
	GameState.run["elapsed"] = 0.0
	# Free card choices from the meta tree / rebirth shop. A card Boon taken at a
	# Gate joins the same queue at its own fixed rarity.
	for i in int(GameState.stats.get("free_card", 0)):
		offer_queue.append({"title": "FREE CARD", "boosted": false, "forced": -1})
	_queue_free_cards()
	if _coop_host:
		# Host: send the guest the free card drafts the host's meta paid for?
		# No - those are personal. Instead the guest's own free cards were
		# baked into its meta blob (free_card_add) and are offered below.
		pass
	if _smoke:
		# Smoke mode never writes persistent unlocks; it only auto-picks cards.
		SaveManager.data.settings["screen_shake"] = 0.0
		_setup_smoke()

func _apply_seed() -> void:
	var args := OS.get_cmdline_user_args()
	var parsed := 0
	var idx := args.find("--seed")
	if idx >= 0 and idx + 1 < args.size():
		parsed = int(args[idx + 1])
	for a in args:
		if String(a).begins_with("--seed="):
			parsed = int(String(a).substr(7))
	if parsed != 0:
		run_seed = parsed
		GameState.run_seed = run_seed
		GameState.seed_locked = true
		seed(run_seed)
		rng.seed = run_seed
	else:
		# Cosmetic global RNG only. GameState owns the deterministic run seed and
		# initializes sim_rng/draft_rng in start_run() (a Daily needs the date).
		randomize()
		rng.seed = randi()
	# Gameplay RNG streams mirror GameState's, so gameplay files never touch the
	# global stream for a decision.
	sim_rng = GameState.sim_rng
	draft_rng = GameState.draft_rng

func _build_ui() -> void:
	if Seasonal.is_active():
		var snow := SnowfallScript.new()
		snow.setup(float(Seasonal.ambient().get("density", 0.55)))
		ui.add_child(snow)
	hud = HUDScene.instantiate()
	ui.add_child(hud)
	hud.setup(self)
	hud.pause_pressed.connect(toggle_pause)
	hud.speed_pressed.connect(cycle_speed)
	hud.restart_pressed.connect(restart_run)
	wave_changed.connect(hud.on_wave_changed)
	boss_spawned.connect(hud.on_boss_spawned)
	boss_hp_changed.connect(hud.on_boss_hp_changed)
	boss_ended.connect(hud.on_boss_ended)
	speed_changed.connect(hud.on_speed_changed)
	hud.on_speed_changed(current_speed)
	# Low-end batch layers. They are inert until quality hits tier 2.
	_body_batch = BatchScript.new()
	_body_batch.mode = "body"
	_body_batch.game = self
	_body_batch.z_index = 4
	add_child(_body_batch)
	_bullet_batch = BatchScript.new()
	_bullet_batch.mode = "bullet"
	_bullet_batch.game = self
	_bullet_batch.z_index = 12
	add_child(_bullet_batch)
	var debug := DebugPanelScript.new()
	overlays.add_child(debug)
	debug.setup(self)

## Show the floating movement stick whenever touch input is in use.
func _sync_touch_controls() -> void:
	if Mobile == null:
		return
	if Mobile.touch_ui and touch_controls == null:
		touch_controls = TouchControlsScript.new()
		ui.add_child(touch_controls)
		touch_controls.setup(player)
	elif not Mobile.touch_ui and touch_controls != null:
		touch_controls.queue_free()
		touch_controls = null

func _notification(what: int) -> void:
	# Phones can be locked or backgrounded mid-run: pause instead of dying.
	if what != NOTIFICATION_APPLICATION_FOCUS_OUT and what != NOTIFICATION_APPLICATION_PAUSED and what != NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		return
	if _smoke or not GameState.is_run_active() or menu_open or pause_open or death_open:
		return
	if get_tree().paused:
		return
	if Mobile == null or (not Mobile.touch_ui and not OS.has_feature("mobile")):
		return
	toggle_pause()

func _exit_tree() -> void:
	Engine.time_scale = 1.0
	Engine.physics_ticks_per_second = 60
	get_tree().paused = false
	if GameState.survivor_pos_hook == Callable(self, "_survivor_position"):
		GameState.survivor_pos_hook = Callable()
	if _coop_host or _coop_guest:
		# If the host just told the partner the run is over, give that packet
		# a beat to leave the socket before the room is torn down.
		if _coop_host and _coop_over_sent and Net.connected and not Net.in_run:
			get_tree().create_timer(0.45, true, false, true).timeout.connect(Net.leave)
		else:
			Net.leave()


# ---------------------------------------------------------------------------
# v2.2 ONLINE CO-OP WIRING
# ---------------------------------------------------------------------------
## Host: after start_run(), the start packet already carried the guest's meta
## and the shared seed/biome. Add the guest survivor, spawn its body at the
## arena centre next to the host's, and connect the network signals.
func _coop_host_setup() -> void:
	_coop_ready = true
	var start: Dictionary = Net._last_start
	var players_blob = start.get("players", {})
	var guest_id := int(Net.guest_id)
	if guest_id == 0 and players_blob is Dictionary and (players_blob as Dictionary).size() > 1:
		for k in players_blob:
			if int(k) != GameState.local_id:
				guest_id = int(k)
				break
	var gp := _coop_player_blob(players_blob, guest_id)
	if guest_id > 0 and not gp.is_empty():
		var gname := String(gp.get("name", "PARTNER")).to_upper()
		var my_blob := _coop_player_blob(players_blob, GameState.local_id)
		if not my_blob.is_empty():
			GameState.local_player().display_name = String(my_blob.get("name", "SURVIVOR")).to_upper()
		GameState.add_coop_guest(guest_id, gname, gp.get("meta", {}), String(gp.get("pact", "")))
		_spawn_remote_body(guest_id, gname)
		_coop_banner("PARTNER JOINED: %s" % gname)
	Net.input_received.connect(_on_net_input)
	Net.guest_action.connect(_on_guest_action)
	Net.draft_done_received.connect(_on_guest_draft_done)
	Net.lobby_changed.connect(_on_coop_lobby_changed)
	Net.error_occurred.connect(_on_coop_net_error)
	Net.host_left.connect(_on_coop_connection_lost)
	Net.link_changed.connect(_on_coop_link_changed)
	Net.link_warning.connect(_on_coop_link_warning)
	if guest_id > 0:
		# Make sure the HUD knows a teammate exists right away.
		GameState.stats_changed.emit()


## The start packet's players dictionary may have int keys (host-local) or
## string keys (guest, after JSON). Accept both.
func _coop_player_blob(players_blob, id: int) -> Dictionary:
	if not (players_blob is Dictionary):
		return {}
	if (players_blob as Dictionary).has(str(id)):
		return players_blob[str(id)]
	if (players_blob as Dictionary).has(id):
		return players_blob[id]
	return {}


## Guest: render-only mirror of the host's world. The local survivor is driven
## by the guest's own input locally (predicted movement) and snapped to the
## host's snapshot when it disagrees; everything else is fed from snapshots.
func _coop_guest_setup() -> void:
	_coop_ready = true
	_coop_pos_hist.clear()
	_coop_pos_hist_ms = 0
	var start: Dictionary = Net._last_start
	var players_blob = start.get("players", {})
	var my_blob := _coop_player_blob(players_blob, GameState.local_id)
	if not my_blob.is_empty():
		GameState.local_player().display_name = String(my_blob.get("name", "SURVIVOR")).to_upper()
	# The host survivor sits in the party too, so the HUD shows their row.
	var host_id := int(start.get("host", 1))
	var hp_blob := _coop_player_blob(players_blob, host_id)
	if host_id != GameState.local_id and not hp_blob.is_empty():
		var host_player := GameState.add_player(host_id, false, hp_blob.get("meta", {}), String(hp_blob.get("pact", "")))
		host_player.display_name = String(hp_blob.get("name", "HOST")).to_upper()
		host_player.run = GameState.run.duplicate(true)
		host_player.stats = GameState.stats.duplicate(true)
		# Anyone else in the start packet (future 3+ player rooms) also gets a
		# render-only body.
		for k in players_blob:
			if int(k) == GameState.local_id or int(k) == host_id:
				continue
			var ep: Dictionary = players_blob[k]
			GameState.add_coop_guest(int(k), String(ep.get("name", "PARTNER")).to_upper(), ep.get("meta", {}), String(ep.get("pact", "")))
			_spawn_remote_body(int(k), String(ep.get("name", "PARTNER")).to_upper())
		_spawn_remote_body(host_id, host_player.display_name)
	Net.snapshot_received.connect(_on_net_snapshot)
	Net.event_received.connect(_on_net_event)
	Net.draft_received.connect(_on_guest_draft)
	Net.run_over_received.connect(_on_net_run_over)
	Net.host_left.connect(_on_coop_connection_lost)
	Net.error_occurred.connect(_on_coop_net_error)
	Net.link_changed.connect(_on_coop_link_changed)
	Net.link_warning.connect(_on_coop_link_warning)
	# Guest world: nothing to simulate. Hazards/arena visuals still render the
	# biome so the arena looks right; the hazard field will not spawn or hurt.
	if hazards != null:
		hazards.set_sim_enabled(false)
	player.coop_no_sim = true
	# Guest does not run its own waves or boss spawns: start wave 1 visuals.
	_coop_banner("PARTNER: %s" % String(players_blob.get(str(host_id), {}).get("name", "HOST")).to_upper())


func _spawn_remote_body(id: int, display_name_text: String) -> Node2D:
	if remote_bodies.has(id):
		return remote_bodies[id]
	var body: Node2D = RemoteSurvivorScript.new()
	entities.add_child(body)
	body.set_meta("survivor_id", id)
	body.setup(id, display_name_text, 1.0, 1.0, 1, _coop_guest)
	var p = GameState.player(id)
	if p != null:
		body.host_set_vitals(float(p.run.get("hp", 1.0)), float(p.run.get("max_hp", 1.0)), int(p.run.get("level", 1)), p.is_downed(), p.is_out())
	body.global_position = _coop_spawn_offset(id)
	remote_bodies[id] = body
	return body


func _coop_spawn_offset(id: int) -> Vector2:
	if id == GameState.local_id:
		return Vector2.ZERO
	var idx := 0
	for k in remote_bodies:
		if int(k) < id:
			idx += 1
	return Vector2(58.0 * float(idx + 1), 22.0 * float(idx % 2 == 0))


## Called by GameState.survivor_position(): where survivor `id` stands. The
## local survivor is the player node; every other survivor has a body node
## (host: simulated remote; guest: snapshot-driven mirror).
func _survivor_position(pid: int) -> Vector2:
	if pid == GameState.local_id and player != null:
		return player.global_position
	if remote_bodies.has(pid):
		var b = remote_bodies[pid]
		if b != null and is_instance_valid(b):
			return b.global_position
	if player != null:
		return player.global_position
	return Vector2.ZERO


func _coop_banner(text: String, col: Color = Color("#7ee787")) -> void:
	if hud != null:
		hud.show_banner(text, col, false)


## HOST per-frame: move every remote body from its last input packet, fire its
## gun (same auto-target rules as the local survivor), tick its orbit blades
## and shockwave, mirror its vitals onto the body node, and push snapshots.
func _coop_host_process(delta: float) -> void:
	if hazards != null:
		var pts: Array = []
		for idh in GameState.player_ids():
			var ph = GameState.player(idh)
			if ph == null or ph.is_downed() or ph.is_out():
				continue
			var bh = _survivor_body(idh)
			if bh != null:
				pts.append(bh.global_position)
		hazards.body_points = pts
	for id2 in remote_bodies.keys():
		var body = remote_bodies[id2]
		var p = GameState.player(id2)
		if body == null or not is_instance_valid(body) or p == null:
			continue
		if p.disconnected:
			continue
		var inp: Dictionary = _guest_input.get(id2, {})
		# The partner's link went quiet (its own reconnect in progress): hold
		# its survivor still instead of walking it with the last input sent.
		var link_quiet := Net._last_guest_msg_ms > 0 and Time.get_ticks_msec() - Net._last_guest_msg_ms > 2500
		var dir := Vector2.ZERO if link_quiet else Vector2(float(inp.get("dx", 0.0)), float(inp.get("dy", 0.0)))
		var speed := float(p.stats.get("move_speed", Balance.BASE_STATS.move_speed))
		body.host_move(dir, speed, delta)
		var ang := float(inp.get("a", body.heading))
		body.set_heading(ang)
		var icd := float(body.get_meta("invincible_timer", 0.0))
		if icd > 0.0:
			body.set_meta("invincible_timer", maxf(0.0, icd - delta))
		# The guest's snapshots are authoritative for the host: if the guest
		# reports it is downed, trust the host's own state (damage is applied
		# here). Velocity is used to face the gun while idle.
		if not p.is_downed() and not p.is_out() and GameState.is_run_active() and not _coop_paused():
			_coop_tick_remote_gun(id2, p, body, delta)
		body.host_set_vitals(float(p.run.get("hp", 0.0)), float(p.run.get("max_hp", 1.0)),
			int(p.run.get("level", 1)), p.is_downed(), p.is_out())
		if Net.lobby_members.has(id2):
			p.ping_ms = float(Net.lobby_members[id2].get("ping_ms", -1.0))
			body.ping_ms = p.ping_ms


func _coop_paused() -> bool:
	return menu_open or pause_open or death_open or get_tree().paused


## Host: the guest's gun works like the local player's — nearest zombie in
## range, fire at its cadence, bullets tagged with the guest's id so kills and
## damage credit them.
func _coop_tick_remote_gun(id: int, p, body: Node2D, delta: float) -> void:
	var stats: Dictionary = p.stats
	var cd := float(_guest_gun_cd.get(id, 0.0)) - delta
	var target = null
	if body.has_meta("gun_target") and is_instance_valid(body.get_meta("gun_target")) and body.get_meta("gun_target").alive:
		target = body.get_meta("gun_target")
	var reach := float(stats.get("range", 450.0))
	var current = target
	if current != null and is_instance_valid(current) and current.get("alive") and current.get("targetable") != false:
		var dist: float = current.global_position.distance_to(body.global_position)
		if dist <= reach:
			var nearest := get_nearest_zombie(body.global_position, reach)
			if nearest != null and nearest != current and nearest.global_position.distance_to(body.global_position) < dist * Balance.TARGET_SWITCH_RATIO:
				target = nearest
		else:
			target = null
	else:
		target = get_nearest_zombie(body.global_position, reach)
	if target != null:
		body.set_meta("gun_target", target)
		var to_t: Vector2 = target.global_position - body.global_position
		if to_t.length() >= Balance.AIM_MIN_TARGET_DISTANCE:
			body.set_heading(to_t.angle())
		if cd <= 0.0:
			cd = 1.0 / maxf(0.2, float(stats.get("fire_rate", 2.0)))
			var count := int(stats.get("projectiles", 1))
			var spread := deg_to_rad(Balance.SPREAD_DEGREES)
			var dirs: Array = []
			for i in count:
				dirs.append(Vector2.from_angle(body.heading + (float(i) - (float(count) - 1.0) * 0.5) * spread))
			var muzzle: Vector2 = body.global_position + Vector2.from_angle(body.heading) * 42.0
			_on_player_fire(muzzle, dirs, stats, id)
			_guest_shot_timer[id] = Time.get_ticks_msec()
	# Orbit blades + shockwave for the remote survivor.
	_coop_tick_remote_orbit(id, p, body, delta)
	_guest_gun_cd[id] = maxf(cd, -0.25)


func _coop_tick_remote_orbit(id: int, p, body: Node2D, delta: float) -> void:
	var stats: Dictionary = p.stats
	var blades := int(stats.get("orbit", 0))
	if blades > 0:
		var key := "orbit_tick_%d" % id
		var ang: float = float(p.run.get("_orbit_angle", 0.0)) + delta * (1.7 + 0.08 * blades)
		var tick: float = float(p.run.get("_orbit_tick", 0.0)) - delta
		if tick <= 0.0:
			tick = Balance.ORBIT_TICK
			var saw := bool(stats.get("evolve_sawblade", false))
			var dmg := float(stats.damage) * Balance.ORBIT_DPS_FRACTION * float(blades) * Balance.ORBIT_TICK
			if sim_rng.randf() < float(stats.get("crit_chance", 0.0)):
				dmg *= float(stats.get("crit_mult", 1.0))
			var reach := Balance.ORBIT_RADIUS + blades * 3.0
			if saw:
				dmg *= Balance.SAWBLADE_DAMAGE_MULT
				reach += Balance.SAWBLADE_RADIUS_BONUS
			_coop_apply_aoe(body.global_position, reach, dmg, "orbit", id)
		p.run["_orbit_angle"] = ang
		p.run["_orbit_tick"] = tick
	if float(stats.get("shockwave", 0.0)) > 0.0:
		var sw: float = float(p.run.get("_shockwave_timer", Balance.SHOCKWAVE_INTERVAL)) - delta
		if sw <= 0.0:
			var rank := float(stats.get("shockwave", 1.0))
			sw = maxf(0.7, Balance.SHOCKWAVE_INTERVAL - Balance.SHOCKWAVE_RANK_INTERVAL_CUT * (rank - 1.0))
			var radius := Balance.SHOCKWAVE_BASE_RADIUS + float(stats.shockwave) * 22.0
			var dmg2 := float(stats.damage) * float(stats.shockwave) * Balance.SHOCKWAVE_DAMAGE_FRACTION
			fx.ring(body.global_position, Color(0.82, 0.72, 1.0, 0.8), radius, 0.4, 4.0)
			fx.burst(body.global_position, Color("#d0bfff"), 10, 200.0)
			_coop_apply_aoe(body.global_position, radius, dmg2, "shockwave", id)
		p.run["_shockwave_timer"] = sw


## Host: an area hit owned by a remote survivor. Same targets the local game
## would hit; `by_id` credits the guest in the kill/damage ledgers.
func _coop_apply_aoe(origin: Vector2, radius: float, damage: float, source: String, by_id: int) -> void:
	for z in grid.query_circle_into(origin, radius, _aoe_buf):
		if z == null or not is_instance_valid(z) or not z.alive or not bool(z.targetable):
			continue
		z.take_damage(damage, false, (z.global_position - origin).normalized(), 40.0, source, by_id)


## Host: the guest's input packet arrived.
func _on_net_input(from_id: int, data: Dictionary) -> void:
	if not _coop_host:
		return
	var id := int(data.get("id", from_id))
	if id <= 0:
		id = from_id
	_guest_input[id] = data


## Host: the guest clicked a card (or skipped) in its draft screen.
func _on_guest_draft_done(done: Dictionary) -> void:
	if not _coop_host:
		return
	_coop_draft_active = false
	if not _coop_draft_queue.is_empty():
		var nxt: Dictionary = _coop_draft_queue.pop_front()
		_coop_send_guest_draft_now(String(nxt.get("title", "LEVEL UP")), bool(nxt.get("boosted", false)), int(nxt.get("forced", -1)))
	var guest_id := int(Net.guest_id)
	if guest_id == 0:
		guest_id = 2
	var result: Dictionary = done.get("guest_result", {"type": "auto"})
	var rtype := String(result.get("type", "card"))
	if rtype == "card":
		var card: Dictionary = result.get("card", {})
		if not card.is_empty():
			GameState.apply_upgrade_to(guest_id, card)
	elif rtype == "skip_heal":
		var gp = GameState.player(guest_id)
		if gp != null:
			GameState.heal_player_id(guest_id, float(gp.run.get("max_hp", 1.0)) * GameState.skip_heal_fraction())
	elif rtype == "skip_xp":
		# The guest's XP bonus is shared: everyone gains the same level math.
		GameState.add_coop_xp_pool(float(GameState.run.get("xp_to_next", 10.0)) * GameState.skip_xp_fraction())
	if rtype != "banish":
		pass
	# Keep the host's next offer coming.
	_coop_host_continue_offer_queue()


## Guest ability requests from the guest (currently reserved: the guest's
## movement/aim is handled from input packets).
func _on_guest_action(action: String, data: Dictionary) -> void:
	if not _coop_host:
		return
	match action:
		"speed":
			# Guest asked for the next game speed; the next snapshot carries
			# it back so both players stay in sync.
			cycle_speed()
		"last_stand":
			pass
		_:
			pass


func _on_coop_lobby_changed() -> void:
	if not _coop_host:
		return
	if Net.guest_id == 0:
		if not _coop_left_handled:
			_coop_left_handled = true
			_coop_on_partner_left()
	elif _coop_left_handled or _coop_partner_flagged():
		# The partner's link came back: the survivor is simulated again.
		_coop_left_handled = false
		for id2 in remote_bodies.keys():
			var p = GameState.player(id2)
			if p != null:
				p.disconnected = false
		_coop_banner("PARTNER RECONNECTED", Color("#7ee787"))
		GameState.stats_changed.emit()


func _coop_partner_flagged() -> bool:
	for id2 in remote_bodies.keys():
		var p = GameState.player(id2)
		if p != null and p.disconnected:
			return true
	return false


## Net's link to the relay went down (false) or came back (true) mid-run.
## The run stays alive for a grace window; the HUD shows a banner instead of
## ending the round.
func _on_coop_link_changed(ok: bool) -> void:
	if not _coop_ready:
		return
	_coop_link_down = not ok
	if ok:
		_coop_refresh_link_banner()
		_coop_banner("CONNECTION RESTORED", Color("#7ee787"))
	else:
		_coop_link_left = 0
		_coop_refresh_link_banner()


func _on_coop_link_warning(seconds_left: int) -> void:
	if not _coop_ready:
		return
	_coop_link_left = seconds_left
	_coop_refresh_link_banner()


## Persistent strip under the wave banner while the co-op link is being
## restored (the run keeps going; nothing ends until the grace runs out).
func _coop_refresh_link_banner() -> void:
	if hud == null or not hud.has_method("set_link_banner"):
		return
	if not _coop_link_down:
		hud.set_link_banner("")
	elif _coop_link_left > 0:
		hud.set_link_banner("RECONNECTING... %ds" % _coop_link_left, Color("#ffa94d"))
	else:
		hud.set_link_banner("RECONNECTING...", Color("#ffa94d"))


## Partner lost (socket dropped, left the room, closed the tab).
func _coop_on_partner_left() -> void:
	_coop_banner("PARTNER DISCONNECTED - SOLO FOR NOW", Color("#ffa94d"))
	var lost_bodies: Array = []
	for id2 in remote_bodies.keys():
		var p = GameState.player(id2)
		if p != null:
			p.disconnected = true
		lost_bodies.append(remote_bodies[id2])
	# Zombies that were chasing the partner now come for the survivor who is
	# still here instead of crowding an empty spot.
	for z in zombies:
		if z != null and is_instance_valid(z) and z.player != null and lost_bodies.has(z.player):
			z.player = player
	for b in lost_bodies:
		if b != null and is_instance_valid(b) and b.has_meta("gun_target"):
			b.remove_meta("gun_target")


func _on_coop_connection_lost() -> void:
	if not _coop_ready:
		return
	if is_dead or death_open:
		return
	if _coop_guest:
		# The host went away mid-run: bank what was earned and show the screen.
		if GameState.is_run_active() and not _coop_over_sent:
			_coop_over_sent = true
			if gate_overlay != null and is_instance_valid(gate_overlay):
				gate_overlay.queue_free()
				gate_overlay = null
			menu_open = false
			var results := GameState.end_run()
			_coop_banner("HOST DISCONNECTED", Color("#ff6b6b"))
			is_dead = true
			_show_death_screen(results)
	else:
		_coop_on_partner_left()


## Net reported an error (socket closed, join refused, reconnect failure).
func _on_coop_net_error(text: String) -> void:
	if not _coop_ready:
		return
	if _coop_host:
		if _coop_left_handled:
			return
		_coop_left_handled = true
		_coop_on_partner_left()
	elif _coop_guest and not Net.connected and not Net.in_run:
		# Only a link that never came back (grace expired) ends the run; a
		# transient drop is reported through link_changed instead.
		_on_coop_connection_lost()


## Host: push the snapshot to the guest and keep the guest-looking drafts alive.
func _coop_host_tick_net(delta: float) -> void:
	if not _coop_ready:
		return
	Net.host_tick(self, Time.get_ticks_msec())


## Host: build the snapshot dictionary for Net (encoded by CoopCodec).
func coop_build_snapshot() -> Dictionary:
	if not _coop_host:
		return {}
	var now := Time.get_ticks_msec()
	var players_arr: Array = []
	for id2 in GameState.player_ids():
		var p = GameState.player(id2)
		if p == null:
			continue
		var flags := 0
		if p.is_downed():
			flags |= CoopCodec.P_DOWN
		if p.is_out():
			flags |= CoopCodec.P_OUT
		if p.disconnected:
			flags |= CoopCodec.P_LOST
		var pos: Vector2 = _survivor_position(id2)
		var aim := 0.0
		if id2 == GameState.local_id:
			aim = player.aim_angle
		elif remote_bodies.has(id2) and remote_bodies[id2] != null and is_instance_valid(remote_bodies[id2]):
			aim = remote_bodies[id2].heading
		players_arr.append({
			"id": id2, "flags": flags, "level": int(p.run.get("level", 1)),
			"hp": float(p.run.get("hp", 0.0)), "max_hp": float(p.run.get("max_hp", 1.0)),
			"x": snappedf(pos.x, 0.1), "y": snappedf(pos.y, 0.1),
			"aim": wrapf(aim, 0.0, TAU),
			"revive_ms": int(p.run.get("revive_ms", 0)),
			"downed_left": snappedf(float(p.run.get("downed_left", 0.0)), 0.1),
		})
	# Entities: nearest zombies to any survivor, capped so the frame stays small.
	var ents: Array = []
	var cap := 90
	var focus: Array = []
	for id3 in GameState.player_ids():
		if _survivor_position(id3) != Vector2.ZERO or id3 == GameState.local_id:
			focus.append(_survivor_position(id3))
	if zombies.size() <= cap:
		for z in zombies:
			ents.append(_coop_entity_snapshot(z))
	else:
		var scored: Array = []
		for z in zombies:
			if z == null or not is_instance_valid(z) or not z.alive:
				continue
			var best := INF
			for f in focus:
				best = minf(best, z.global_position.distance_squared_to(f))
			if z.is_boss:
				best = -1.0
			scored.append([best, z])
		scored.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
		for i in mini(cap, scored.size()):
			ents.append(_coop_entity_snapshot(scored[i][1]))
	var wflags := 0
	if _coop_paused():
		wflags |= CoopCodec.W_FROZEN
	var boss_up: bool = boss_ref != null and is_instance_valid(boss_ref) and boss_ref.alive
	if boss_up:
		wflags |= CoopCodec.W_BOSS
	if bool(GameState.run.get("cleared", false)):
		wflags |= CoopCodec.W_CLEARED
	var snap := {
		"tick": Net.tick,
		"wave": wave, "wave_kills": int(GameState.run.get("wave_kills", 0)),
		"quota": int(GameState.run.get("wave_quota", wave_quota)), "elapsed": snappedf(elapsed, 0.1),
		"flags": wflags,
		"level": int(GameState.run.get("level", 1)), "xp": float(GameState.run.get("xp", 0.0)),
		"xp_to_next": float(GameState.run.get("xp_to_next", 10.0)),
		"players": players_arr, "entities": ents,
		"biome": String(GameState.run.get("biome", "frostline")),
		"kills": int(GameState.run.get("kills", 0)), "bosses": int(GameState.run.get("bosses", 0)),
		"golden": int(GameState.run.get("golden", 0)), "souls_live": float(GameState.run.get("souls_live", 0.0)),
		"boss_hp": float(boss_ref.hp) if boss_up else -1.0, "boss_max": float(boss_ref.max_hp) if boss_up else 1.0,
		"boss_name": String(boss_ref.display_name) if boss_up else "",
		"ping_ms": float(Net.lobby_members.get(Net.guest_id, {}).get("ping_ms", -1.0)) if Net.guest_id > 0 else -1.0,
		"speed": current_speed,
	}
	return snap


func _coop_entity_snapshot(z: Node2D) -> Dictionary:
	var flags := 0
	if z.elite:
		flags |= CoopCodec.Z_ELITE
	if z.is_boss:
		flags |= CoopCodec.Z_BOSS
	if z.is_golden:
		flags |= CoopCodec.Z_GOLDEN
	if bool(z.targetable):
		flags |= CoopCodec.Z_TARGETABLE
	if bool(z.burrowed):
		flags |= CoopCodec.Z_BURROWED
	if bool(z.hidden_entity):
		flags |= CoopCodec.Z_HIDDEN
	return {"id": int(z.net_id), "type_index": CoopCodec.type_to_index(String(z.type_key)), "flags": flags,
		"x": snappedf(z.global_position.x, 0.1), "y": snappedf(z.global_position.y, 0.1),
		"hp": snappedf(float(z.hp), 0.1), "max_hp": snappedf(float(z.max_hp), 0.1),
		"modifier_index": CoopCodec.modifier_to_int(String(z.modifier))}


## Host: host-side loop after each offer finishes. In co-op the host's draft
## never pauses the world (the guest is still playing), and the host hands the
## guest its own three cards at the same beat.
func _coop_host_continue_offer_queue() -> void:
	_coop_draft_active = false
	if GameState.is_run_active() and not offer_queue.is_empty():
		var t := Timer.new()
		t.wait_time = 0.06
		t.one_shot = true
		t.process_mode = Node.PROCESS_MODE_ALWAYS
		t.ignore_time_scale = true
		add_child(t)
		t.timeout.connect(_show_next_offer)
		t.start()


## GUEST per-frame: feed input to the host and keep local clocks sane.
func _coop_guest_process(delta: float) -> void:
	if not GameState.is_run_active():
		return
	elapsed = float(GameState.run.get("elapsed", elapsed))
	if _guest_target_clock <= 0.0:
		_guest_target_clock = 0.12
		_refresh_guest_target()
	else:
		_guest_target_clock -= delta
	if not death_open:
		Net.guest_tick(Time.get_ticks_msec(), player, player.aim_angle, player.downed, is_dead)
		_coop_record_pos()
	if _start_timer > 0.0:
		_start_timer -= delta


## Guest: remember where we were over the last couple of seconds so the host's
## snapshot can be compared with where we actually were when it was built
## (~one RTT ago) instead of dragging us back toward a stale position.
func _coop_record_pos() -> void:
	if player == null or not is_instance_valid(player):
		return
	var now := Time.get_ticks_msec()
	if now - _coop_pos_hist_ms < 40:
		return
	_coop_pos_hist_ms = now
	_coop_pos_hist.append({"t": now, "p": player.global_position})
	while _coop_pos_hist.size() > 64:
		_coop_pos_hist.pop_front()
	while _coop_pos_hist.size() > 0 and now - int(_coop_pos_hist[0].get("t", 0)) > 2600:
		_coop_pos_hist.pop_front()


func _coop_hist_pos_at(want_t: int) -> Vector2:
	var best_p := Vector2.ZERO
	var best_dt := 999999
	for h in _coop_pos_hist:
		var dt := absi(int(h.get("t", 0)) - want_t)
		if dt < best_dt:
			best_dt = dt
			best_p = h.get("p", Vector2.ZERO)
	if best_dt > 400:
		return Vector2.ZERO
	return best_p


## Guest: pick the nearest mirror zombie as the local gun's visual target so
## the body aims at the same thing the host fires it at.
func _refresh_guest_target() -> void:
	var reach := float(GameState.stats.get("range", 450.0))
	var best: Node2D = null
	var best_d := reach * reach
	for eid in _coop_entities:
		var z = _coop_entities[eid]
		if z == null or not is_instance_valid(z) or not z.visible:
			continue
		var d: float = z.global_position.distance_squared_to(player.global_position)
		if d < best_d:
			best_d = d
			best = z
	player.set_target(best)


## GUEST: a snapshot arrived from the host.
func _on_net_snapshot(snap: Dictionary) -> void:
	if not _coop_guest:
		return
	_coop_snap_tick = int(snap.get("tick", 0))
	_coop_last_snap_ms = Time.get_ticks_msec()
	# Shared game speed: the host owns the clock, the guest mirrors it.
	var host_speed := float(snap.get("speed", 1.0))
	if host_speed > 0.0 and not is_equal_approx(host_speed, current_speed):
		_apply_speed(host_speed, true)
	var prev_wave := wave
	var prev_kills := int(GameState.run.get("wave_kills", 0))
	var prev_level := int(GameState.run.get("level", 1))
	var w := int(snap.get("wave", 1))
	wave = w
	GameState.run["wave"] = w
	GameState.run["wave_kills"] = int(snap.get("wave_kills", 0))
	GameState.run["wave_quota"] = int(snap.get("quota", 1))
	GameState.run["elapsed"] = float(snap.get("elapsed", 0.0))
	elapsed = float(snap.get("elapsed", 0.0))
	GameState.run["kills"] = int(snap.get("kills", 0))
	GameState.run["bosses"] = int(snap.get("bosses", 0))
	GameState.run["golden"] = int(snap.get("golden", 0))
	GameState.run["souls_live"] = float(snap.get("souls_live", 0.0))
	var biome := String(snap.get("biome", ""))
	if not biome.is_empty() and biome != String(GameState.run.get("biome", "")):
		GameState.run["biome"] = biome
		arena.apply_biome(biome)
		if hazards != null:
			hazards.start_biome(biome)
		var bd: Dictionary = Balance.BIOMES.get(biome, {})
		if not bd.is_empty():
			GameState.notification.emit("BIOME: %s" % String(bd.get("name", biome)).to_upper(), Color(String(bd.get("accent", "#89c2ff"))))
	# Players.
	var players_arr = snap.get("players", [])
	for rec in players_arr:
		if not (rec is Dictionary):
			continue
		var rec_d: Dictionary = rec
		var id2 := int(rec_d.get("id", 0))
		var p = GameState.player(id2)
		if p == null:
			var host_id := int(Net._last_start.get("host", 1))
			var hp_blob: Dictionary = Net._last_start.get("players", {}).get(str(id2), {})
			p = GameState.add_player(id2, false, hp_blob.get("meta", {}), String(hp_blob.get("pact", "")))
			p.display_name = String(hp_blob.get("name", "HOST")).to_upper()
			p.run = GameState.run.duplicate(true)
			p.stats = GameState.stats.duplicate(true)
			_spawn_remote_body(id2, p.display_name)
		var flags := int(rec_d.get("flags", 0))
		var is_down := (flags & CoopCodec.P_DOWN) != 0
		var is_out := (flags & CoopCodec.P_OUT) != 0
		var is_lost := (flags & CoopCodec.P_LOST) != 0
		p.run["level"] = int(rec_d.get("level", 1))
		p.run["hp"] = float(rec_d.get("hp", 0.0))
		p.run["max_hp"] = float(rec_d.get("max_hp", 1.0))
		p.run["xp"] = float(GameState.run.get("xp", 0.0))
		p.run["xp_to_next"] = float(GameState.run.get("xp_to_next", 10.0))
		p.run["downed"] = is_down
		p.run["out"] = is_out
		p.run["revive_ms"] = int(rec_d.get("revive_ms", 0))
		p.run["downed_left"] = float(rec_d.get("downed_left", 0.0))
		p.disconnected = is_lost
		var rpos := Vector2(float(rec_d.get("x", 0.0)), float(rec_d.get("y", 0.0)))
		var raim := float(int(rec_d.get("aim", 0))) / 100.0 * TAU
		if id2 == GameState.local_id:
			# Local survivor: the host's snapshot shows us where we were about
			# one round trip ago, so compare it with our own position from
			# then. Only a real disagreement (wall, knockback, desync) moves
			# us, and by the correction vector - a slow connection no longer
			# drags the guest backwards every snapshot.
			var rtt := float(Net._guest_ping_ms)
			var corr := Vector2.ZERO
			var have_corr := false
			if rtt > 0.0 and _coop_pos_hist.size() > 0:
				var then_p := _coop_hist_pos_at(Time.get_ticks_msec() - int(clampf(rtt, 40.0, 1500.0)))
				if then_p != Vector2.ZERO:
					var derr := then_p.distance_to(rpos)
					if derr > 110.0:
						corr = (rpos - then_p) * 0.25
						have_corr = true
			if have_corr:
				player.global_position += corr
			else:
				var err := player.global_position.distance_to(rpos)
				if err > 140.0:
					player.global_position = player.global_position.lerp(rpos, 0.3)
			var was_down: bool = player.downed
			var was_dead_local := is_dead
			player.downed = is_down or is_out
			if is_down and not was_down:
				player.add_trauma(0.8)
				GameState.notification.emit("YOU ARE DOWN - BLEEDING OUT", Color("#ff6b6b"))
				AudioManager.play("death", 0.6)
			elif not is_down and was_down:
				player.invincible_timer = maxf(player.invincible_timer, 1.5)
				GameState.notification.emit("YOU ARE BACK UP", Color("#7ee787"))
				AudioManager.play("revive")
			if is_out and not was_dead_local:
				is_dead = true
				AudioManager.play("death", 0.5)
		else:
			if remote_bodies.has(id2) and remote_bodies[id2] != null and is_instance_valid(remote_bodies[id2]):
				remote_bodies[id2].net_set_state(rpos, raim, float(rec_d.get("hp", 1.0)), float(rec_d.get("max_hp", 1.0)),
					int(rec_d.get("level", 1)), is_down, is_out, int(rec_d.get("revive_ms", 0)))
		# Link latency as measured by the guest: the guest's own row stays -1
		# (the HUD never draws it), the host's row shows the number.
		if Net._guest_ping_ms >= 0.0:
			p.ping_ms = Net._guest_ping_ms
			if remote_bodies.has(id2) and remote_bodies[id2] != null and is_instance_valid(remote_bodies[id2]):
				remote_bodies[id2].ping_ms = p.ping_ms
	# Shared level.
	GameState.run["level"] = int(snap.get("level", 1))
	GameState.run["xp"] = float(snap.get("xp", 0.0))
	GameState.run["xp_to_next"] = float(snap.get("xp_to_next", 10.0))
	GameState.local_player().run["level"] = int(GameState.run.get("level", 1))
	# Entities: mirror zombies in the guest's scene.
	_coop_apply_entities(snap.get("entities", []), bool(int(snap.get("flags", 0)) & CoopCodec.W_FROZEN))
	# Boss bar.
	var boss_hp := float(snap.get("boss_hp", -1.0))
	if boss_hp >= 0.0 and hud != null:
		var boss_name := String(snap.get("boss_name", "BOSS")).to_upper()
		if not hud.boss_active:
			hud.boss_active = true
			hud.boss_name = boss_name
		hud.on_boss_hp_changed(boss_hp, float(snap.get("boss_max", 1.0)))
	elif hud != null and hud.boss_active:
		hud.on_boss_ended()
	# Banners from state changes.
	if w != prev_wave:
		if hud != null:
			hud.show_banner("WAVE %d" % w, Color("#e8eef7"), true)
		AudioManager.play("wave")
	elif int(GameState.run.get("wave_kills", 0)) != prev_kills and int(GameState.run.get("wave_kills", 0)) >= int(GameState.run.get("wave_quota", 0)) and hud != null:
		hud.show_banner("WAVE CLEAR", Color("#7ee787"), false)
		AudioManager.play("wave", 1.15)
	# HUD readouts refresh.
	hud.on_wave_changed(w, int(GameState.run.get("wave_quota", 1)))
	GameState.player_hp_changed.emit(float(GameState.local_player().run.get("hp", 1.0)), float(GameState.local_player().run.get("max_hp", 1.0)), 0.0)
	GameState.xp_changed.emit(float(GameState.run.get("xp", 0.0)), float(GameState.run.get("xp_to_next", 10.0)), int(GameState.run.get("level", 1)))


## Guest: reconcile the mirror zombies with the host's entity list. Entities
## arrive decoded as dictionaries: {id, type, flags, x, y, hp, max_hp,
## modifier}.
func _coop_apply_entities(list, frozen: bool) -> void:
	if not (list is Array):
		return
	var seen: Dictionary = {}
	for e in list:
		if not (e is Dictionary):
			continue
		var ed: Dictionary = e
		var eid := int(ed.get("id", 0))
		if eid <= 0:
			continue
		seen[eid] = true
		var node: Node2D = _coop_entities.get(eid)
		if node == null or not is_instance_valid(node):
			node = _coop_create_mirror(eid, int(ed.get("type", 0)), int(ed.get("flags", 0)))
		node.apply_net_state(Vector2(float(ed.get("x", 0.0)), float(ed.get("y", 0.0))),
			float(ed.get("hp", 1.0)), float(ed.get("max_hp", 1.0)), int(ed.get("flags", 0)), frozen)
	# Remove mirrors the host no longer lists (they died or despawned).
	for eid2 in _coop_entities.keys():
		if not seen.has(eid2):
			var n = _coop_entities[eid2]
			if n != null and is_instance_valid(n):
				n.queue_free()
			_coop_entities.erase(eid2)


func _coop_create_mirror(eid: int, type_idx: int, flags: int) -> Node2D:
	var z: Node2D = ZombieScene.instantiate()
	entities.add_child(z)
	z.set_mirror_mode(true)
	var type_key := CoopCodec.index_to_type(type_idx)
	z.setup(type_key, maxi(1, wave), (flags & CoopCodec.Z_ELITE) != 0, player, "", eid, sim_rng)
	z.set_mirror_mode(true)
	z.set_physics_process(false)
	_coop_entities[eid] = z
	return z


## GUEST: one-shot events from the host.
func _on_net_event(kind: String, data: Dictionary) -> void:
	if not _coop_guest:
		return
	match kind:
		"toast":
			GameState.notification.emit(String(data.get("text", "")), Color(String(data.get("color", "#7ee787"))))
		"banner":
			if hud != null:
				hud.show_banner(String(data.get("text", "")), Color(String(data.get("color", "#7ee787"))), bool(data.get("big", false)))
		"level_fx":
			player.level_glow()
			fx.ring(player.global_position, Color(0.5, 1.0, 0.65, 0.8), 90.0, 0.45, 4.0)
			fx.burst(player.global_position, Color("#7ee787"), 10, 180.0)
			AudioManager.play("levelup")
		"left":
			# The host's silence watchdog let go of us: its snapshots stop, our
			# own link-silence probe reconnects and the host accepts the rejoin
			# mid-run. Do not mark the host as gone or end the run here.
			if _coop_link_down:
				_coop_refresh_link_banner()
			else:
				_coop_banner("RECONNECTING...", Color("#ffa94d"))
		"cursed_offer":
			_on_cursed_offer(data)
		"cursed_choice":
			_on_cursed_choice(data)


## GUEST: the host opened an Endless Gate with a Cursed Contract on offer.
## Show the same bargain read-only while the host decides.
func _on_cursed_offer(data: Dictionary) -> void:
	if not _coop_guest:
		return
	var offer = data.get("offer", {})
	if typeof(offer) != TYPE_DICTIONARY or (offer as Dictionary).is_empty():
		return
	_cursed_offer = (offer as Dictionary).duplicate(true)
	if gate_overlay != null and is_instance_valid(gate_overlay):
		gate_overlay.queue_free()
		gate_overlay = null
	menu_open = true
	gate_overlay = GateOverlayScript.new()
	overlays.add_child(gate_overlay)
	gate_overlay.setup_guest_preview(self, _cursed_offer, int(data.get("wave", wave)))


## GUEST: the host decided the Cursed Contract. Mirror the choice locally so
## the guest's HUD, stats and records agree with the host's.
func _on_cursed_choice(data: Dictionary) -> void:
	if not _coop_guest:
		return
	if gate_overlay != null and is_instance_valid(gate_overlay):
		gate_overlay.queue_free()
		gate_overlay = null
	menu_open = false
	var accepted := bool(data.get("accepted", false))
	var offer = data.get("offer", {})
	if accepted and typeof(offer) == TYPE_DICTIONARY and not (offer as Dictionary).is_empty():
		GameState.apply_cursed_contract(offer)
	else:
		GameState.notification.emit("Cursed Contract declined", Color("#94a3b8"))
	_cursed_offer = {}


## GUEST: the host rolled three cards for this guest's level-up.
func _on_guest_draft(draft: Dictionary) -> void:
	if not _coop_guest:
		return
	if _coop_guest_draft_open or menu_open or death_open or not GameState.is_run_active():
		# Keep a pending draft for the next frame.
		await get_tree().process_frame
		if not _coop_guest_draft_open and not menu_open and not death_open and GameState.is_run_active():
			_open_guest_draft(draft)
		return
	_open_guest_draft(draft)


func _open_guest_draft(draft: Dictionary) -> void:
	_coop_guest_draft_open = true
	menu_open = true
	# The guest does NOT pause the world: the host keeps simulating while the
	# guest picks (20 s deadline).
	var cards: Array = draft.get("cards", [])
	var menu := LevelUpScene.instantiate()
	overlays.add_child(menu)
	menu.setup(cards, String(draft.get("title", "LEVEL UP")), self, false, false, -1, true)
	menu.coop_deadline = float(draft.get("deadline_ms", 0))
	menu.finished.connect(_on_guest_draft_finished)


func _on_guest_draft_finished(result: Dictionary) -> void:
	for child in overlays.get_children():
		if child is Control and child.has_method("is_level_up_menu"):
			child.queue_free()
	_coop_guest_draft_open = false
	menu_open = false
	# Mirror the pick locally so the guest's own build (stats, stacks, HUD)
	# moves now instead of waiting on the next snapshot; the host applies the
	# same card to its authoritative copy of this survivor.
	var kind := String(result.get("type", "card"))
	if kind == "card":
		var card: Dictionary = result.get("card", {})
		if bool(card.get("special", false)):
			GameState.apply_special(card)
		else:
			GameState.grant_upgrade(card)
		AudioManager.play("pickup", 1.25, -2.0)
	elif kind == "skip_heal":
		GameState.heal_fraction(GameState.skip_heal_fraction())
		AudioManager.play("heal")
	elif kind == "skip_xp":
		GameState.add_coop_xp_pool(float(GameState.run.xp_to_next) * GameState.skip_xp_fraction())
		AudioManager.play("pickup", 1.3)
	GameState.finish_level_draft()
	Net.send_draft_pick(result)
	AudioManager.play("ui")


## GUEST: run over (party wiped). Bank locally with the host's tallies.
func _on_net_run_over(data: Dictionary) -> void:
	if not _coop_guest:
		return
	if _coop_over_sent:
		return
	_coop_over_sent = true
	if not GameState.is_run_active():
		return
	var tallies = data.get("tallies", {})
	if tallies is Dictionary:
		GameState.set_party_tallies(tallies)
	var personal = data.get("personal", {})
	if personal is Dictionary:
		GameState.apply_personal_totals(personal)
	# Copy the party counters the host stated into the local run so end_run()'s
	# arithmetic (wave, kills, bosses, golden) matches the host's tally.
	if tallies is Dictionary:
		for key in ["wave", "kills", "bosses", "golden", "start_wave"]:
			if (tallies as Dictionary).has(key):
				GameState.run[key] = int(tallies[key])
	is_dead = true
	get_tree().paused = false
	Engine.time_scale = 1.0
	if gate_overlay != null and is_instance_valid(gate_overlay):
		gate_overlay.queue_free()
		gate_overlay = null
	menu_open = false
	if victory_overlay != null and is_instance_valid(victory_overlay):
		victory_overlay.queue_free()
		victory_overlay = null
	if _coop_guest_draft_open:
		for child in overlays.get_children():
			if child is Control and child.has_method("is_level_up_menu"):
				child.queue_free()
		_coop_guest_draft_open = false
		menu_open = false
	var results := GameState.end_run()
	_show_death_screen(results)

# ---------------------------------------------------------------------------
# MAIN LOOP
# ---------------------------------------------------------------------------
func _process(delta: float) -> void:
	if _coop_guest:
		_coop_guest_process(delta)
		return
	if not GameState.is_run_active():
		return
	# The world owns every survivor's bleed-out clock and every revive in
	# progress.
	_tick_downed(delta)
	_tick_boss_aggro(delta)
	_tick_carpet(delta)
	elapsed += delta
	GameState.run["elapsed"] = elapsed
	if _coop_host:
		_coop_host_process(delta)
	_achievement_timer -= delta
	if _achievement_timer <= 0.0:
		_achievement_timer = 10.0
		GameState.check_achievements("time", false)
	pickup_timer = maxf(0.0, pickup_timer - delta)
	if pickup_timer <= 0.0:
		pickup_streak = 0
	if _start_timer > 0.0:
		_start_timer -= delta
		if _start_timer <= 0.0:
			_show_next_offer()
	# Crowd throttles: once the arena is packed, each body only needs half the
	# update rate to look right, and pickups can tick slower still.
	var alive_cap_now := maxi(1, _alive_cap())
	var occupancy := float(zombies.size()) / float(alive_cap_now)
	crowd_stride = 2 if (zombies.size() > 140 or occupancy > 0.7) else 1
	pickup_stride = 2 if gems.size() + souls.size() > 110 else 1
	# Fast-forward is paid for in AI ticks: at 3x and 5x the crowd updates every
	# third body tick instead of every second, so speed costs the same CPU.
	var stride_bonus := 0
	if Engine.time_scale >= 2.5:
		stride_bonus += 1
	if quality_level >= 2:
		stride_bonus += 1
	if stride_bonus > 0:
		crowd_stride = mini(3, crowd_stride + stride_bonus)
		pickup_stride = mini(3, pickup_stride + stride_bonus)
	_update_quality(delta)
	# Slow grid/target refresh so targeting is not a per-frame full scan.
	grid_timer -= delta
	if grid_timer <= 0.0:
		grid_timer = 0.11
		grid.rebuild(zombies)
	target_timer -= delta
	if target_timer <= 0.0:
		target_timer = 0.09
		_refresh_player_target()
	separation_timer -= delta
	if separation_timer <= 0.0:
		separation_timer = Balance.SEPARATION_TICK * (2.0 if batch_render else 1.0)
		_separation_pass()
	despawn_timer -= delta
	if despawn_timer <= 0.0:
		despawn_timer = 2.0
		_reposition_stragglers()

	# Spawn queue.
	spawn_timer -= delta
	if spawn_timer <= 0.0:
		spawn_timer += maxf(0.05, spawn_interval)
		# Only queue while there is room. This prevents a hidden backlog from
		# dumping dozens of zombies into one frame after a big kill streak.
		if zombies.size() < _alive_cap():
			var batch := maxi(1, int(round(float(1 + int(wave / 10)) * GameState.mod("spawn_count"))))
			pending_spawns = mini(Balance.SPAWN_QUEUE_CAP, pending_spawns + batch)
	var drained := 0
	while pending_spawns > 0 and zombies.size() < _alive_cap() and drained < _spawn_drain_cap():
		pending_spawns -= 1
		drained += 1
		_spawn_one()
	# Wave progress / advance. A living boss holds the clear until it dies, so a
	# Gate can never open mid-fight and a boss killed after quota still counts.
	# The quota is read from the run (GameState.set_wave is its only writer); a
	# stale local copy here could end a wave the HUD was still counting.
	var wk := int(GameState.run.get("wave_kills", 0))
	wave_quota = int(GameState.run.get("wave_quota", wave_quota))
	var boss_up: bool = boss_ref != null and is_instance_valid(boss_ref) and boss_ref.alive
	if not wave_advance_pending and wk >= wave_quota and not boss_up and not victory_pending:
		wave_advance_pending = true
		wave_advance_timer = 1.1
		if hud != null:
			hud.show_banner("WAVE CLEAR", Color("#7ee787"), false)
		AudioManager.play("wave", 1.15)
	if wave_advance_pending:
		wave_advance_timer -= delta
		if wave_advance_timer <= 0.0:
			wave_advance_pending = false
			# A draft pauses the world too. Wait for it rather than layering the
			# Gate underneath a card screen.
			if menu_open or not offer_queue.is_empty():
				wave_advance_pending = true
				wave_advance_timer = 0.25
			elif victory_pending:
				# Act IV boss down: the clear panel owns the next beat.
				wave_advance_pending = true
				wave_advance_timer = 0.25
			elif bool(GameState.run.get("gate_pending", false)):
				_open_gate()
			else:
				_setup_wave(wave + 1, true)
	elif victory_pending and not menu_open:
		_open_victory()
	if _coop_host:
		_coop_host_tick_net(delta)
	if _smoke:
		_update_smoke(delta)

func _setup_smoke() -> void:
	# Runs for ~18 seconds, auto-picks, then reports counts and exits.
	_smoke_timer = 0.0
	var t := Timer.new()
	t.wait_time = 18.0
	t.one_shot = true
	t.process_mode = Node.PROCESS_MODE_ALWAYS
	t.ignore_time_scale = true
	add_child(t)
	t.timeout.connect(func():
		print("SMOKE_RESULT wave=%d kills=%d level=%d zombies=%d bullets=%d gems=%d souls_live=%s" % [
			wave, int(GameState.run.get("kills", 0)), int(GameState.run.get("level", 1)),
			zombies.size(), bullets.size(), gems.size(), str(GameState.run.get("souls_live", 0.0))
		])
		get_tree().quit(0)
	)
	t.start()

func _update_smoke(delta: float) -> void:
	_smoke_timer += delta
	# Move in a circle so gems are collected and the auto-shoot target changes.
	player.external_move_enabled = true
	player.external_move = Vector2.from_angle(_smoke_timer * 1.4)
	_smoke_level_timer += delta
	if _smoke_level_timer > 1.4 and GameState.is_run_active() and offer_queue.is_empty() and not menu_open:
		_smoke_level_timer = 0.0
		GameState.add_xp(float(GameState.run.get("xp_to_next", 10.0)))


## A card Boon at a Gate used to roll its card right then, with no offer and no
## screen: the card existed in the save but the player never picked or saw it.
## v1.9.1 queues a real draft at the fixed rarity, and the offer's title carries
## the name of the Boon that paid for it.
func _queue_free_cards() -> void:
	while not _pending_card_boons.is_empty():
		var rarity := int(_pending_card_boons.pop_front())
		offer_queue.append({
			"title": DescentDatabase.boon_name_for_rarity(rarity).to_upper(),
			"boosted": false,
			"forced": rarity,
		})
	if not offer_queue.is_empty() and _start_timer <= 0.0:
		_start_timer = 0.8


func _setup_wave(w: int, announce: bool) -> void:
	wave = w
	wave_modifier_spawns = 0
	# set_wave() owns the wave, the quota and the kill counter. Game only
	# mirrors them: computing the quota here as well is what let the HUD and
	# the wave-clear check disagree about which wave they were describing.
	GameState.set_wave(w)
	GameState.grant_wave_draft_rewards(w)
	# Debug harness only (--playtest-miss-quota): simulate a save whose run
	# starts on the right wave with another wave's kill goal, so the HUD's
	# repair can be proven. Only the FIRST wave is doctored; after that the
	# real state is correct and every wave of the run is checked normally.
	if bool(GameState.get_setting("debug_miss_start_quota", false)) and w == int(GameState.run.get("start_wave", 1)):
		GameState.run["wave_quota"] = 10
	wave_quota = int(GameState.run.get("wave_quota", wave_quota))
	spawn_interval = Balance.spawn_interval(w) * GameState.mod("spawn_interval")
	spawn_timer = minf(spawn_timer, spawn_interval)
	wave_advance_pending = false
	pending_spawns = mini(pending_spawns, 40)
	if announce and hud != null:
		hud.show_banner("WAVE %d" % w, Color("#e8eef7"), true)
	AudioManager.play("wave")
	if int(GameState.stats.get("auto_collect", 0)) > 0 and w > 1:
		_auto_collect_all()
	if w % Balance.BOSS_EVERY_WAVES == 0:
		call_deferred("_spawn_boss_after_delay")

func _spawn_boss_after_delay() -> void:
	await get_tree().create_timer(0.9, true, false, true).timeout
	if is_inside_tree() and GameState.is_run_active():
		_spawn_boss()

# ---------------------------------------------------------------------------
# SPAWNING
# ---------------------------------------------------------------------------
func _spawn_one() -> void:
	if zombies.size() >= _alive_cap():
		return
	var pos := _spawn_ring_position()
	# At most one golden is alive, so high spawn volumes cannot flood the arena.
	# v2.1: the Chaos branch multiplies the roll; the one-alive cap still holds.
	var golden_chance := Balance.GOLDEN_CHANCE * GameState.mod("golden_chance") * (1.0 + float(GameState.stats.get("golden_chance_pct", 0.0)))
	if not golden_alive and sim_rng.randf() < golden_chance:
		var golden := _create_zombie("golden", false, pos)
		if golden != null:
			GameState.notification.emit("GOLDEN ZOMBIE! Hunt it before it escapes!", Color("#ffd43b"))
			AudioManager.play("golden")
		return
	var type_key := _roll_zombie_type()
	if type_key.is_empty():
		return
	var elite_bonus := GameState.mod("elite_chance_bonus", 0.0)
	var elite := sim_rng.randf() < Balance.elite_chance(wave) + elite_bonus
	var z := _create_zombie(type_key, elite, pos)
	if z == null:
		return
	var pack := 0
	if type_key == "runner":
		pack = sim_rng.randi_range(int(z.data.get("pack_min", 3)), int(z.data.get("pack_max", 5))) - 1
	for i in pack:
		if zombies.size() >= _alive_cap():
			break
		var p2 := pos + Vector2.from_angle(sim_rng.randf() * TAU) * sim_rng.randf_range(30.0, 85.0)
		p2 = _clamp_to_arena(p2)
		_create_zombie(type_key, sim_rng.randf() < (Balance.elite_chance(wave) + elite_bonus) * 0.5, p2)

func _type_weight(key: String, d: Dictionary) -> float:
	var w := float(d.get("weight", 0.0))
	if w <= 0.0:
		return 0.0
	var growth := float(d.get("weight_growth", 0.0))
	if growth > 0.0:
		w *= 1.0 + growth * float(maxi(0, wave - int(d.get("from_wave", 1))))
	var biome_id := String(GameState.run.get("biome", "frostline"))
	if (biome_id == "bone_orchard" or biome_id == "crimson_mire") and (key == "censer" or key == "stalker"):
		w *= 1.8
	elif biome_id == "the_hive" and key in ["stalker", "censer", "shrieker"]:
		w *= 1.6
	return w

func _roll_zombie_type() -> String:
	var options: Array = []
	var total := 0.0
	for key in Balance.ZOMBIE_TYPES:
		var d: Dictionary = Balance.ZOMBIE_TYPES[key]
		if int(d.get("from_wave", 1)) > wave:
			continue
		var w := _type_weight(key, d)
		if w <= 0.0:
			continue
		options.append(key)
		total += w
	if options.is_empty():
		return "walker"
	var roll := sim_rng.randf() * total
	var acc := 0.0
	for key in options:
		acc += _type_weight(key, Balance.ZOMBIE_TYPES[key])
		if roll <= acc:
			return key
	return options[options.size() - 1]

func _spawn_ring_position() -> Vector2:
	var angle := sim_rng.randf() * TAU
	var dist := Balance.SPAWN_RING_RADIUS + sim_rng.randf_range(0.0, Balance.SPAWN_RING_JITTER)
	# v2.2 co-op: the ring is centred on the midpoint of the upright party, so
	# with two survivors the horde closes in from around both of them.
	var centre: Vector2 = player.global_position
	if _coop_host and not remote_bodies.is_empty():
		var sum := Vector2.ZERO
		var n := 0
		for id2 in GameState.player_ids():
			var p = GameState.player(id2)
			if p == null or not p.is_upright() or p.disconnected:
				continue
			var b = _survivor_body(id2)
			if b != null:
				sum += b.global_position
				n += 1
		if n > 0:
			centre = sum / float(n)
	return _clamp_to_arena(centre + Vector2.from_angle(angle) * dist)

func _clamp_to_arena(p: Vector2) -> Vector2:
	var half := Balance.ARENA_SIZE * 0.5 - Vector2(60, 60)
	return Vector2(clampf(p.x, -half.x, half.x), clampf(p.y, -half.y, half.y))

func _create_zombie(type_key: String, elite: bool, pos: Vector2, modifier: String = "") -> Node2D:
	var z: Node2D
	if not zombie_pool.is_empty():
		z = zombie_pool.pop_back()
	else:
		z = ZombieScene.instantiate()
		entities.add_child(z)
		z.died.connect(_on_zombie_died)
		z.escaped.connect(_on_zombie_escaped)
		z.damaged.connect(_on_zombie_damaged)
		z.health_changed.connect(_on_zombie_health_changed)
		z.contact_player.connect(_on_zombie_contact)
		z.request_projectile.connect(_on_zombie_projectile)
		z.slam_attack.connect(_on_boss_slam)
		z.explosion_requested.connect(_on_zombie_exploded)
		z.blocked.connect(_on_zombie_blocked)
		z.erupted.connect(_on_zombie_erupted)
		z.lane_strike.connect(_on_warden_lane_strike)
		z.aura_pulse.connect(_on_shrieker_aura)
		z.pack_call.connect(_on_shrieker_pack_call)
		z.censer_pulse.connect(_on_censer_pulse)
		z.ring_strike.connect(_on_boss_ring)
		z.summon_requested.connect(_on_boss_summon)
		z.shatter_requested.connect(_on_frozen_shatter)
	z.global_position = pos
	z.game = self
	if elite and modifier.is_empty() and wave >= Balance.ELITE_MODIFIER_MIN_WAVE:
		if wave_modifier_spawns < Balance.ELITE_MODIFIER_CAP and sim_rng.randf() < Balance.ELITE_MODIFIER_CHANCE:
			modifier = _roll_modifier()
			if not modifier.is_empty():
				wave_modifier_spawns += 1
	var target_body = _nearest_upright_body(pos) if (_coop_host and not remote_bodies.is_empty()) else null
	if target_body == null:
		target_body = player
	z.setup(type_key, wave, elite, target_body, modifier, _take_entity_id(), sim_rng)
	# Bosses keep the full per-node path; deciding after setup avoids reusing a
	# stale is_boss from a pooled zombie node.
	z.render_batched = batch_render and not z.is_boss
	zombies.append(z)
	if type_key == "golden":
		golden_alive = true
	if z.is_boss:
		boss_ref = z
		boss_spawned.emit(z)
		boss_hp_changed.emit(z.hp, z.max_hp)
		if hud != null:
			hud.show_banner("BOSS: %s" % z.display_name.to_upper(), Color("#ff6b6b"), false)
		AudioManager.play("boss_warning")
		_boss_tell_later(z.display_name, String(z.data.get("counter", "")))
	GameState.discover_enemy(type_key)
	return z

func _boss_tell_later(boss_name: String, tell: String) -> void:
	await get_tree().create_timer(1.5, true, false, true).timeout
	if not is_inside_tree() or tell.is_empty():
		return
	GameState.notification.emit("%s: %s" % [boss_name, tell], Color("#ffb4a2"))

func _roll_modifier() -> String:
	var pool: Array = []
	for id in Balance.ELITE_MODIFIERS:
		var m: Dictionary = Balance.ELITE_MODIFIERS[id]
		if wave >= int(m.get("from_wave", 999)):
			pool.append(id)
	if pool.is_empty():
		return ""
	return String(pool[sim_rng.randi_range(0, pool.size() - 1)])

func _spawn_boss() -> void:
	if boss_ref != null and is_instance_valid(boss_ref) and boss_ref.alive:
		return
	var key := Balance.boss_type_for_wave(wave, Seasonal.active_id())
	if key.is_empty():
		key = "boss"
	_create_zombie(key, false, _spawn_ring_position())

# ---------------------------------------------------------------------------
# DROPS / DEATH
# ---------------------------------------------------------------------------
func _on_zombie_died(z: Node2D) -> void:
	if z == null or not is_instance_valid(z):
		return
	var idx := zombies.find(z)
	if idx == -1:
		return
	zombies.remove_at(idx)
	var pos: Vector2 = z.global_position
	var was_boss: bool = z.is_boss
	var was_golden: bool = z.is_golden
	if was_golden:
		golden_alive = false
	var elite: bool = z.elite
	var type_key: String = z.type_key
	var mod: String = z.modifier
	if was_boss and not String(z.data.get("event", "")).is_empty():
		GameState.record_event_boss(type_key)
	if was_boss:
		GameState.register_boss_seen(type_key)
		GameState.check_achievements("kill")
		# Act boundaries are resolved by the wave clear, never from here.
		if type_key == "hollow_sun" and not bool(GameState.run.get("cleared", false)):
			victory_pending = true
	# Exploder death blast, or the Volatile elite's version of it.
	if type_key == "exploder" and not bool(z.explosion_done):
		_do_exploder_blast(z)
	elif mod == "volatile":
		_do_volatile_blast(z)
	# Hive elites split before the node goes back to the pool.
	if mod == "hive":
		_spawn_hive_children(pos)
	# Lifesteal on kill.
	var lifesteal := float(GameState.stats.get("lifesteal", 0.0))
	if lifesteal > 0.0:
		GameState.heal_player(lifesteal)
	# v2.5 HARVESTER: Soul drop rolls belong to the survivor who landed the
	# killing blow, so a party member's pact works on their own kills.
	var killer_stats: Dictionary = GameState.stats
	if int(z.last_hitter) > 0:
		var killer = GameState.player(int(z.last_hitter))
		if killer != null:
			killer_stats = killer.stats
	var drop_chance_add := float(killer_stats.get("soul_drop_chance_add", 0.0))
	var drop_value_add := float(killer_stats.get("soul_drop_value_add", 0.0))
	var luck := float(killer_stats.get("luck", 0.0))
	# Soul pickup from normal/elite kills.
	var soul_chance := Balance.soul_pickup_chance(luck, drop_chance_add)
	if elite:
		soul_chance = 1.0
	if not was_boss and not was_golden and not z.no_souls and sim_rng.randf() < soul_chance:
		var sv := Balance.soul_pickup_value(wave, drop_value_add) * (Balance.ELITE_SOUL_MULT if elite else 1.0)
		if elite:
			sv += GameState.mod("elite_souls_add", 0.0)
		_spawn_soul(pos + _rand_offset(20.0), sv)
	# Experience.
	if was_boss:
		_drop_xp_pile(pos, z.xp_value, 14, 90.0)
		_spawn_soul_pile(pos, 10, (5.0 + wave * 0.4) * GameState.mod("boss_souls") + drop_value_add)
		_spawn_chest(pos)
		if gift_run and Seasonal.is_active():
			_spawn_chest(pos + Vector2(54, 18))
		var gift_label := String(Seasonal.active().get("gift_label", "Event gifts"))
		GameState.notification.emit("BOSS SLAIN - %s dropped!" % (gift_label if gift_run else "Treasure chest"), Color("#ffd43b"))
		boss_ref = null
		boss_ended.emit()
		boss_hp_changed.emit(0.0, 1.0)
		AudioManager.play("legendary")
		if DescentDatabase.is_act_boss_wave(wave) and wave < 40 and int(GameState.run.get("act", 1)) <= 3:
			GameState.mark_gate_pending()
			_boss_gate_queued = true
		var cleared_now := bool(GameState.run.get("cleared", false))
		if wave >= 40 and not cleared_now:
			call_deferred("_queue_descent_clear")
		elif wave >= 50 and cleared_now and DescentDatabase.is_act_boss_wave(wave):
			# v2.5 Endless: every 10th wave past 40 is a Gate, never a second clear.
			GameState.mark_gate_pending()
			_boss_gate_queued = true
	elif was_golden:
		_drop_xp_pile(pos, z.xp_value, 12, 80.0)
		_spawn_soul_pile(pos, 12, 6.0 + wave * 0.5 + drop_value_add)
		GameState.run["souls_live"] = float(GameState.run.get("souls_live", 0.0)) + GameState.mod("golden_souls_add", 0.0)
		GameState.notification.emit("GOLDEN ZOMBIE CAUGHT! Big rewards!", Color("#ffd43b"))
		AudioManager.play("legendary")
	else:
		_drop_xp(pos, z.xp_value)
		if elite and sim_rng.randf() < 0.5:
			_spawn_soul(pos + _rand_offset(24.0), Balance.soul_pickup_value(wave, drop_value_add) * 2.0)
		# v2.1: the Chaos branch multiplies the chest roll (capped alive below).
		if not elite and sim_rng.randf() < (Balance.CHEST_DROP_CHANCE + luck * 0.0004) * GameState.mod("chest_chance") * (1.0 + float(killer_stats.get("chest_chance_pct", 0.0))):
			_spawn_chest(pos)
	# Particles + sound.
	var col := Balance.type_color(type_key)
	if elite:
		col = col.lerp(Color("#ffe066"), 0.5)
	if not mod.is_empty():
		col = col.lerp(Color(Balance.ELITE_MODIFIERS[mod].get("color", "#ffe066")), 0.5)
	fx.burst(pos, col, 12 if was_boss else 5, 220.0 if was_boss else 150.0)
	fx.ring(pos, Color(col.r, col.g, col.b, 0.5), 40.0 if was_boss else 22.0, 0.3, 2.0)
	AudioManager.play("death", randf_range(0.85, 1.15), -4.0 if not was_boss else 0.0)
	if was_boss:
		player.add_trauma(0.9)
	var owner_id: int = int(z.last_hitter) if int(z.last_hitter) > 0 else GameState.local_id
	GameState.register_kill(type_key, elite, was_boss, was_golden, z.last_hitter)
	if z.last_hit_was_crit and z.last_hit_source == "bullet" and GameState.has_keystone("o24"):
		_extinction_blast(pos, z.last_hit_damage)
	zombie_died.emit(z)
	# Recycle.
	z.visible = false
	z.set_physics_process(false)
	z.hidden_entity = true
	zombie_pool.append(z)

# ---------------------------------------------------------------------------
# v1.9 GATE / CLEAR FLOW
# ---------------------------------------------------------------------------
var _gate_options: Array = []
## v2.5: the Cursed Contract rolled for the current Endless Gate ({} when none).
var _cursed_offer: Dictionary = {}
## v2.5 Carpet Bomb: delayed bomblets waiting to detonate.
var _carpet_queue: Array = []
## v2.5 Absolute Zero: per-frame shatter budget so a chain of frozen deaths
## cannot cascade into an unbounded number of blasts in one frame.
var _shatter_frame := -1
var _shatter_count := 0

func _open_gate(keep_cursed: bool = false) -> void:
	if gate_overlay != null or death_open or not GameState.is_run_active():
		return
	var daily := bool(GameState.run.get("daily", false))
	if daily:
		var route := GameState.next_daily_gate()
		_gate_options = [route.duplicate(true)] if not route.is_empty() else []
		_cursed_offer = {}
	else:
		_gate_options = _build_gate_options()
		if not keep_cursed:
			_cursed_offer = _build_cursed_offer()
	if _gate_options.is_empty():
		_cursed_offer = {}
		return
	wave_advance_pending = false
	menu_open = true
	if _coop_host:
		# Co-op: the guest is still playing, so the world keeps running and the
		# network keeps ticking while the host picks a road.
		Engine.time_scale = current_speed * 0.55
	else:
		get_tree().paused = true
	gate_overlay = GateOverlayScript.new()
	overlays.add_child(gate_overlay)
	gate_overlay.setup(self, _gate_options, daily, GameState.auto_gate and not daily, _cursed_offer)
	gate_overlay.route_chosen.connect(_on_gate_chosen)
	gate_overlay.reroll_requested.connect(_on_gate_reroll)
	if _coop_host and not _cursed_offer.is_empty():
		Net.send_event("cursed_offer", {"offer": _cursed_offer.duplicate(true), "wave": wave})
	AudioManager.play("legendary", 0.85)

## v2.5: roll the Cursed Contract offered at this Gate. Only Endless Gates on
## waves 50, 60, 70, ... offer one; the active curse is never re-offered.
func _build_cursed_offer() -> Dictionary:
	if bool(GameState.run.get("daily", false)):
		return {}
	var w := int(GameState.run.get("wave", wave))
	if not DescentDatabase.is_cursed_gate_wave(w):
		return {}
	var active := String((GameState.run.get("cursed_contract", {}) as Dictionary).get("id", ""))
	var offer := DescentDatabase.cursed_offer(w, active, GameState.draft_rng)
	if not offer.is_empty():
		GameState.think_cursed_seen(String(offer.get("id", "")))
	return offer

## v2.1 Descent branch: spend a route reroll to rebuild the three Gate offers.
## The draft_rng keeps rolling forward, so a rerolled Gate is a fresh draw,
## never a copy - and like any build, a reroll marks the contracts it shows as
## seen. Daily routes are fixed and never offer this button.
func _on_gate_reroll() -> void:
	if not GameState.is_run_active() or death_open:
		return
	if int(GameState.run.get("route_rerolls", 0)) <= 0:
		return
	GameState.run["route_rerolls"] = int(GameState.run.get("route_rerolls", 0)) - 1
	if gate_overlay != null and is_instance_valid(gate_overlay):
		gate_overlay.queue_free()
		gate_overlay = null
	menu_open = false
	_open_gate(true)

func _build_gate_options() -> Array:
	var gates := int(GameState.run.get("gate_index", 0))
	var current := String(GameState.run.get("biome", "frostline"))
	var rng := GameState.draft_rng
	var candidates := DescentDatabase.gate_biomes(current, Seasonal.active_id())
	candidates = candidates.filter(func(b): return String(b) != current)
	if candidates.is_empty():
		candidates = ["frostline"]
	var used_biomes: Array = []
	var used_contracts: Array = GameState.run.get("contracts", []).duplicate()
	var out: Array = []
	# Safe route. The first two Gates lead with a gate-only biome, so the new
	# content is met even by a player who always takes the safe road.
	var safe_biome := ""
	if gates < 2:
		for id in DescentDatabase.GATE_BIOMES:
			if id in candidates and not id in used_biomes:
				safe_biome = id
				break
	if safe_biome.is_empty():
		safe_biome = String(candidates[rng.randi_range(0, candidates.size() - 1)])
	used_biomes.append(safe_biome)
	out.append(_gate_option(safe_biome, "", 0, rng))
	var definitions := [
		{"min": 1, "max": 2, "tier": 1},
		{"min": 2, "max": 3, "tier": 2},
	]
	for spec in definitions:
		var ids := DescentDatabase.contract_ids_for_risk(int(spec.min), int(spec.max), used_contracts)
		if ids.is_empty():
			out.append(_gate_option(_next_gate_biome(candidates, used_biomes, rng), "", 0, rng))
			continue
		var cid := String(ids[rng.randi_range(0, ids.size() - 1)])
		used_contracts.append(cid)
		var c := DescentDatabase.contract(cid)
		var tier := clampi(int(c.get("boon_tier", spec.tier)), 0, 3)
		var biome := _next_gate_biome(candidates, used_biomes, rng)
		used_biomes.append(biome)
		out.append(_gate_option(biome, cid, int(c.get("risk", spec.tier)), rng, tier))
	# v1.9.1: Famine's promise is NOT spent here. Building the offer is not
	# taking the route: the player may walk past the risky one, and the old code
	# cleared the flag the moment the three cards were made, so the Rare card
	# Boon vanished for the rest of the run. The flag stays armed until a Gate
	# actually carries it (Game._gate_pick_skipped_contract hands it back).
	if bool(GameState.run.get("rare_gate_pending", false)):
		var rare := {"id": "card_rare", "name": DescentDatabase.boon_name_for_rarity(2), "kind": "card", "value": 2}
		var paid := false
		for option in out:
			if int(option.get("risk", 0)) > 0:
				option["boon"] = rare.duplicate(true)
				paid = true
				break
		if not paid and not out.is_empty():
			out[0]["boon"] = rare.duplicate(true)
	return out

func _next_gate_biome(candidates: Array, used: Array, rng: RandomNumberGenerator) -> String:
	var pool: Array = candidates.filter(func(b): return not (b in used))
	if pool.is_empty():
		pool = candidates
	return String(pool[rng.randi_range(0, pool.size() - 1)])

func _gate_option(biome: String, contract_id: String, risk: int, rng: RandomNumberGenerator, boon_tier: int = -1) -> Dictionary:
	if not contract_id.is_empty():
		GameState.think_contract_seen(contract_id)
	var tier := boon_tier
	if tier < 0:
		tier = 0 if risk <= 0 else (1 if risk == 1 else (2 if risk == 2 else 3))
	# v2.1 GATE MASTER: Boons at your Gates roll one tier higher.
	if GameState.has_keystone("s23"):
		tier = mini(3, tier + 1)
	return {
		"biome": biome,
		"contract": contract_id,
		"risk": risk,
		"boon": DescentDatabase.boon_for_tier(tier, rng),
	}

func _on_gate_chosen(index: int) -> void:
	var cursed_ok := gate_overlay != null and is_instance_valid(gate_overlay) and bool(gate_overlay.cursed_accepted)
	_commit_gate_choice(index, cursed_ok)

## v2.5: split out so the harness and the co-op guest path can commit a choice
## with an explicit Cursed Contract decision.
func _commit_gate_choice(index: int, cursed_accepted: bool) -> void:
	if index < 0 or index >= _gate_options.size() or not GameState.is_run_active():
		return
	var option: Dictionary = _gate_options[index]
	if gate_overlay != null and is_instance_valid(gate_overlay):
		gate_overlay.queue_free()
		gate_overlay = null
	menu_open = false
	if _coop_host:
		Engine.time_scale = current_speed
	else:
		get_tree().paused = false
	var old_biome := String(GameState.run.get("biome", ""))
	var new_biome := String(option.get("biome", old_biome))
	# v1.9.1: hold a stable reference to the Boon. apply_boon() erases the
	# consumed "card" key from the dictionary it is given, so reading
	# option["boon"] back afterwards can miss the card that was claimed.
	var boon: Dictionary = option.get("boon", {})
	# Famine's rare card promise: only claim it if this gate carries it.
	# Walking past it spends the promise with no card draft.
	var rare_pending := bool(GameState.run.get("rare_gate_pending", false))
	if rare_pending and String(boon.get("id", "")) != "card_rare":
		boon = {}
	_claim_boon_card(boon)
	# v1.9.1: only a Gate that actually carries Famine's Rare card Boon spends
	# the promise; walking the safe road keeps it armed for the next Gate.
	if String(boon.get("id", "")) == "card_rare":
		_gate_promise_taken()
	GameState.apply_gate_choice(new_biome, String(option.get("contract", "")), boon)
	if cursed_accepted and not _cursed_offer.is_empty():
		GameState.apply_cursed_contract(_cursed_offer)
	if _coop_host:
		Net.send_event("cursed_choice", {
			"accepted": cursed_accepted,
			"offer": _cursed_offer.duplicate(true),
			"wave": int(GameState.run.get("wave", wave)),
		})
	_cursed_offer = {}
	if new_biome != old_biome:
		arena.apply_biome(new_biome)
		if hazards != null:
			hazards.start_biome(new_biome)
		var bd: Dictionary = Balance.BIOMES.get(new_biome, {})
		GameState.notification.emit("BIOME: %s" % String(bd.get("name", new_biome)).to_upper(), Color(String(bd.get("accent", "#89c2ff"))))
	_boss_gate_queued = false
	_setup_wave(wave + 1, true)
	# After _setup_wave: a wave announcement focuses the HUD and can pull the
	# offer queue forward, clearing it (clear_offers) on the way.
	_queue_free_cards()

## Records the draft a card Boon owes. The card itself is never rolled here: the
## offer is built by make_offer() at the Boon's rarity when _queue_free_cards()
## shows it, so the player actually drafts the card they were paid.
func _claim_boon_card(boon: Dictionary) -> void:
	if String(boon.get("kind", "")) != "card":
		return
	var rarity := DescentDatabase.rarity_for_boon(boon)
	if rarity >= 0:
		_pending_card_boons.append(rarity)


## v1.9.1: Famine's `rare_gate_pending` is only spent when the player takes the
## Gate that carries the Rare card Boon (_build_gate_options no longer clears
## it). Taking the safe road past it hands the promise to the next Gate instead
## of losing the Boon for the rest of the run.
func _gate_promise_taken() -> void:
	GameState.run["rare_gate_pending"] = false

func _queue_descent_clear() -> void:
	await get_tree().create_timer(1.1, true, false, true).timeout
	if not is_inside_tree() or not GameState.is_run_active() or is_dead:
		return
	GameState.mark_cleared({})
	_open_victory()

func _open_victory() -> void:
	if victory_overlay != null or death_open or not GameState.is_run_active():
		return
	victory_pending = false
	menu_open = true
	get_tree().paused = true
	victory_overlay = VictoryOverlayScript.new()
	overlays.add_child(victory_overlay)
	var daily := bool(GameState.run.get("daily", false))
	var results := {
		"threat": int(GameState.run.get("threat", 0)),
		"act": int(GameState.run.get("act", 4)),
		"wave": int(GameState.run.get("wave", 40)),
		"run_souls": int(round(float(GameState.run.get("souls_live", 0.0)))),
		"clear_bonus": Balance.CLEAR_SOUL_BONUS,
		"contracts": GameState.run.get("contracts", []).size(),
		"boons": GameState.run.get("boons", []).size(),
		"total": 0,
		"daily_share": DailyRun.share_code(String(GameState.run.get("daily_date", ""))) if daily else "",
	}
	victory_overlay.setup(results, GameState.auto_gate)
	victory_overlay.continue_requested.connect(_continue_endless)
	victory_overlay.end_requested.connect(_bank_descent)
	victory_overlay.menu_requested.connect(_bank_and_menu)
	AudioManager.play("legendary")

## Bank the cleared run first so the clear, its Souls and its record are written,
## then leave for the lobby. A clear is never lost because the player pressed
## MAIN MENU instead of BANK RUN.
func _bank_and_menu() -> void:
	if victory_overlay != null and is_instance_valid(victory_overlay):
		victory_overlay.queue_free()
		victory_overlay = null
	menu_open = false
	get_tree().paused = false
	if GameState.is_run_active():
		is_dead = true
		GameState.end_run()
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

func _continue_endless() -> void:
	if victory_overlay != null and is_instance_valid(victory_overlay):
		victory_overlay.queue_free()
		victory_overlay = null
	menu_open = false
	get_tree().paused = false
	victory_pending = false
	GameState.run["cleared"] = true
	GameState.run["act"] = DescentDatabase.act_for_wave(wave + 1)
	GameState.run["deepest_act"] = maxi(int(GameState.run.get("deepest_act", 1)), int(GameState.run.act))
	GameState.notification.emit("ENDLESS - the Descent continues", Color("#ffd166"))
	_setup_wave(wave + 1, true)
	_queue_free_cards()

func _bank_descent() -> void:
	if victory_overlay != null and is_instance_valid(victory_overlay):
		victory_overlay.queue_free()
		victory_overlay = null
	menu_open = false
	get_tree().paused = false
	if not GameState.is_run_active():
		return
	is_dead = true
	var results := GameState.end_run()
	_show_death_screen(results)

func _on_zombie_escaped(z: Node2D) -> void:
	var idx := zombies.find(z)
	if idx != -1:
		zombies.remove_at(idx)
	golden_alive = false
	GameState.register_golden_escape()
	GameState.notification.emit("The Golden Zombie escaped...", Color("#ffa94d"))
	z.visible = false
	zombie_pool.append(z)

func _do_exploder_blast(z: Node2D) -> void:
	var pos: Vector2 = z.global_position
	var radius := float(z.data.get("explode_radius", 115.0))
	var dmg := float(z.data.get("explode_damage", 30.0)) * Balance.damage_scale(wave) * GameState.mod("enemy_damage")
	_hurt_survivors_in_radius(pos, radius, dmg)
	fx.ring(pos, Color(1.0, 0.72, 0.2, 0.8), radius, 0.35, 4.0)
	fx.burst(pos, Color("#ffa94d"), 10, 200.0)
	player.add_trauma(0.35)
	AudioManager.play("explosion", 0.9)

func _on_zombie_exploded(pos: Vector2, radius: float, damage: float) -> void:
	_hurt_survivors_in_radius(pos, radius, damage)
	fx.ring(pos, Color(1.0, 0.72, 0.2, 0.8), radius, 0.35, 4.0)
	fx.burst(pos, Color("#ffa94d"), 10, 220.0)
	player.add_trauma(0.35)
	AudioManager.play("explosion", 0.9)

func _on_hazard_spawn(pos: Vector2, type_key: String) -> void:
	if not GameState.is_run_active() or zombies.size() >= _alive_cap():
		return
	var z := _create_zombie(type_key, false if type_key != "censer" else sim_rng.randf() < 0.25, pos)
	if z == null:
		return
	fx.burst(pos, Balance.type_color(type_key), 8, 90.0)
	AudioManager.play("spawn", 0.9, -8.0)


func _on_hazard_damage(amount: float, hit_positions: Array = []) -> void:
	if not GameState.is_run_active():
		return
	if not _coop_host or hit_positions.is_empty():
		player.try_take_damage(amount)
		player.add_trauma(0.14)
		return
	for id2 in GameState.player_ids():
		var p = GameState.player(id2)
		if p == null or p.is_downed() or p.is_out():
			continue
		var b = _survivor_body(id2)
		if b == null:
			continue
		for hp_pos in hit_positions:
			if b.global_position.distance_squared_to(hp_pos) < 4.0:
				_hurt_body(b, amount)
				break
	player.add_trauma(0.14)

func _on_zombie_blocked(z: Node2D, hit_dir: Vector2) -> void:
	var spark: Vector2 = z.global_position - hit_dir.normalized() * (z.radius + 4.0)
	fx.burst(spark, Color("#dbeafe"), 4, 170.0)
	fx.ring(spark, Color(0.75, 0.86, 1.0, 0.55), 14.0, 0.18, 2.0)
	player.add_trauma(0.03)

func _on_zombie_erupted(pos: Vector2, radius: float) -> void:
	fx.ring(pos, Color(0.85, 0.62, 0.35, 0.9), radius, 0.32, 4.0)
	fx.burst(pos, Color("#c9a26b"), 10, 200.0)
	player.add_trauma(0.22)

func _on_warden_lane_strike(pos: Vector2, telegraph: float, duration: float,
		damage: float, width: float) -> void:
	if hazards != null:
		hazards.add_lane_cross(pos, telegraph, duration, damage, width)

func _on_shrieker_aura(pos: Vector2, radius: float, haste: float, duration: float) -> void:
	var affected := 0
	for z in query_zombies(pos, radius):
		if z == null or not is_instance_valid(z) or not z.alive:
			continue
		if z.is_boss or z.is_golden:
			continue
		z.apply_haste(haste, duration)
		affected += 1
	if affected > 0 and randf() < 0.18:
		fx.ring(pos, Color(0.72, 0.55, 1.0, 0.28), radius, 0.4, 2.0)

func _on_shrieker_pack_call(pos: Vector2, count: int, pack_type: String = "") -> void:
	# The caller names its pack type: Krampus and the Sanguine Stag call their
	# data summon_type, a Shrieker calls its own runner/walker mix. Never read
	# the live boss's summon_type here - a Shrieker alive during the Bellkeeper
	# fight would otherwise call censers.
	for i in count:
		if zombies.size() >= _alive_cap():
			break
		var key := pack_type if not pack_type.is_empty() else ("runner" if i % 2 == 0 else "walker")
		var p := _clamp_to_arena(pos + Vector2.from_angle(sim_rng.randf() * TAU) * sim_rng.randf_range(70.0, 150.0))
		var child := _create_zombie(key, false, p)
		if child != null:
			child.no_souls = true
	var ring_col := Color(1.0, 0.35, 0.28, 0.62) if not pack_type.is_empty() else Color(0.72, 0.55, 1.0, 0.55)
	fx.ring(pos, ring_col, 150.0, 0.45, 3.0)

func _on_censer_pulse(pos: Vector2, radius: float, damage: float) -> void:
	_hurt_survivors_in_radius(pos, radius, damage)
	fx.ring(pos, Color(0.55, 0.95, 0.5, 0.18), radius, 0.35, 2.0)

func _on_boss_ring(pos: Vector2, inner: float, outer: float, band: float,
		telegraph: float, expand: float, damage: float) -> void:
	if hazards != null:
		hazards.add_ring_strike(pos, inner, outer, band, telegraph, expand, damage)
	AudioManager.play("boss_warning", 0.8, -6.0)

func _on_boss_summon(type_key: String, count: int) -> void:
	if boss_ref == null or not is_instance_valid(boss_ref):
		return
	var pos: Vector2 = boss_ref.global_position
	for i in count:
		if zombies.size() >= _alive_cap():
			break
		var p := _clamp_to_arena(pos + Vector2.from_angle(sim_rng.randf() * TAU) * sim_rng.randf_range(80.0, 170.0))
		var child := _create_zombie(type_key, false, p)
		if child != null:
			child.no_souls = true
	fx.ring(pos, Color("#ffd166") if type_key == "censer" else Color("#c084fc"), 170.0, 0.5, 3.0)

func _do_volatile_blast(z: Node2D) -> void:
	var m: Dictionary = Balance.ELITE_MODIFIERS.get("volatile", {})
	var pos: Vector2 = z.global_position
	var radius := float(m.get("explode_radius", 105.0))
	var dmg := float(m.get("explode_damage", 26.0)) * Balance.damage_scale(wave) * GameState.mod("enemy_damage")
	_hurt_survivors_in_radius(pos, radius, dmg)
	fx.ring(pos, Color(1.0, 0.45, 0.15, 0.9), radius, 0.34, 4.0)
	fx.burst(pos, Color("#ff922b"), 12, 220.0)
	player.add_trauma(0.32)
	AudioManager.play("explosion", 1.1)

func _spawn_hive_children(pos: Vector2) -> void:
	var m: Dictionary = Balance.ELITE_MODIFIERS.get("hive", {})
	var count := int(m.get("spawn_count", 2))
	var key := String(m.get("spawn_type", "runner"))
	for i in count:
		if zombies.size() >= _alive_cap():
			break
		var p := _clamp_to_arena(pos + Vector2.from_angle(sim_rng.randf() * TAU) * sim_rng.randf_range(20.0, 48.0))
		var child := _create_zombie(key, false, p)
		if child != null:
			child.no_souls = true
			child.color = child.color.lerp(Color("#8ce99a"), 0.35)
			child.queue_redraw()

func _drop_xp(pos: Vector2, total_value: float) -> void:
	var v := maxi(1, int(round(total_value)))
	var tier := _tier_for_value(v)
	_spawn_gem(pos + _rand_offset(14.0), v, tier)

func _drop_xp_pile(pos: Vector2, total_value: float, count: int, spread: float) -> void:
	var each := maxf(1.0, total_value / float(maxi(1, count)))
	for i in count:
		var p := pos + Vector2.from_angle(sim_rng.randf() * TAU) * sim_rng.randf_range(12.0, spread)
		_spawn_gem(p, maxi(1, int(round(each))), 0)

func _tier_for_value(v: int) -> int:
	if v >= 8:
		return 2
	if v >= 3:
		return 1
	return 0

func _spawn_gem(pos: Vector2, value: int, tier: int) -> void:
	if gems.size() >= _gem_limit():
		# Merge into an existing gem to protect performance.
		if not gems.is_empty():
			var target: Node2D = gems[sim_rng.randi_range(0, gems.size() - 1)]
			if is_instance_valid(target) and target.active:
				target.value += value
				target.queue_redraw()
				return
	var g: Node2D
	if not gem_pool.is_empty():
		g = gem_pool.pop_back()
	else:
		g = GemScene.instantiate()
		entities.add_child(g)
		g.collected.connect(_on_gem_collected)
	g.global_position = _clamp_to_arena(pos)
	g.setup(value, tier, self, _take_entity_id())
	gems.append(g)

func _on_gem_collected(g: Node2D) -> void:
	if not GameState.is_run_active():
		return
	GameState.add_xp(float(g.value))
	pickup_streak = mini(18, pickup_streak + 1)
	pickup_timer = 1.1
	AudioManager.play("pickup", 1.0 + pickup_streak * 0.045, -6.0)

func release_gem(g: Node2D) -> void:
	var idx := gems.find(g)
	if idx != -1:
		gems.remove_at(idx)
	if not gem_pool.has(g):
		gem_pool.append(g)

func _spawn_soul(pos: Vector2, value: float) -> void:
	# Keep the pickup layer bounded. Excess souls merge into an existing one.
	if souls.size() >= _soul_limit() and not souls.is_empty():
		var target: Node2D = souls[sim_rng.randi_range(0, souls.size() - 1)]
		if is_instance_valid(target) and target.active:
			target.value += value
			return
	var s: Node2D
	if not soul_pool.is_empty():
		s = soul_pool.pop_back()
	else:
		s = SoulScene.instantiate()
		entities.add_child(s)
		s.collected.connect(_on_soul_collected)
	s.global_position = _clamp_to_arena(pos)
	s.setup(value, self, _take_entity_id())
	souls.append(s)

func _spawn_soul_pile(pos: Vector2, count: int, each: float) -> void:
	for i in count:
		var p := pos + Vector2.from_angle(sim_rng.randf() * TAU) * sim_rng.randf_range(18.0, 110.0)
		_spawn_soul(p, each)

func _on_soul_collected(s: Node2D) -> void:
	if not GameState.is_run_active():
		return
	GameState.add_run_souls(float(s.value))
	AudioManager.play("soul", randf_range(0.95, 1.12), -4.0)
	pickup_streak = mini(18, pickup_streak + 1)
	pickup_timer = 1.1

func release_soul(s: Node2D) -> void:
	var idx := souls.find(s)
	if idx != -1:
		souls.remove_at(idx)
	if not soul_pool.has(s):
		soul_pool.append(s)

func _spawn_chest(pos: Vector2) -> void:
	if chest_count >= Balance.CHEST_CAP:
		return
	chest_count += 1
	GameState.run["chests"] = int(GameState.run.get("chests", 0)) + 1
	var c := ChestScript.new()
	c.global_position = _clamp_to_arena(pos)
	c.gift_skin = gift_run
	entities.add_child(c)
	c.game = self
	c.opened.connect(_on_chest_opened)
	AudioManager.play("chest")

func _on_chest_opened() -> void:
	chest_count = maxi(0, chest_count - 1)
	GameState.register_chest_opened()
	if gift_run and Seasonal.is_active():
		var season := Seasonal.active()
		GameState.record_event_gift(String(season.get("id", "")))
		GameState.add_run_souls(float(season.get("gift_souls", 25.0)) + float(wave) * float(season.get("gift_souls_per_wave", 2.0)))
		offer_queue.append({"title": String(season.get("gift_offer_title", "EVENT GIFT")), "boosted": true, "forced": -1})
		GameState.notification.emit(String(season.get("gift_notification", "Event gift opened! Bonus Souls!")),
			season.get("theme", {}).get("ice", Color("#9be7ff")))
	else:
		GameState.add_run_souls(15.0 + float(wave) * 2.0)
		offer_queue.append({"title": "TREASURE CHEST", "boosted": true, "forced": -1})
		GameState.notification.emit("Treasure chest opened! Bonus Souls!", Color("#ffd43b"))
	AudioManager.play("chest")
	_show_next_offer()

func _rand_offset(radius: float) -> Vector2:
	return Vector2.from_angle(sim_rng.randf() * TAU) * sim_rng.randf_range(0.0, radius)

# ---------------------------------------------------------------------------
# COMBAT HELPERS
# ---------------------------------------------------------------------------
func query_zombies(pos: Vector2, radius: float) -> Array:
	var out: Array = []
	return grid.query_circle_into(pos, radius, out)

func query_zombies_into(pos: Vector2, radius: float, out: Array) -> Array:
	return grid.query_circle_into(pos, radius, out)

## Applies explosion damage to everything in radius. Re-entrant calls (an
## explosion that kills an exploder, which detonates in turn) fall back to a
## private array so the shared buffer is never stomped mid-loop.
func _damage_in_blast(pos: Vector2, radius: float, damage: float, exclude: Node2D) -> void:
	var targets: Array
	if _blast_busy:
		targets = []
		grid.query_circle_into(pos, radius, targets)
		_apply_blast_damage(targets, pos, radius, damage, exclude)
		return
	_blast_busy = true
	grid.query_circle_into(pos, radius, _blast_buf)
	_apply_blast_damage(_blast_buf, pos, radius, damage, exclude)
	_blast_busy = false

func _apply_blast_damage(targets: Array, pos: Vector2, radius: float, damage: float,
		exclude: Node2D) -> void:
	var stats: Dictionary = GameState.stats
	var burn_base := float(stats.get("burn", 0.0))
	var inferno := bool(stats.get("evolve_inferno", false))
	var r := maxf(1.0, radius)
	var cap := Balance.EXPLOSION_MAX_TARGETS
	var hit := 0
	for z in targets:
		if hit >= cap:
			break
		if z == null or not is_instance_valid(z) or not z.alive or not bool(z.targetable) or z == exclude:
			continue
		hit += 1
		var falloff := clampf(1.0 - z.global_position.distance_to(pos) / r, 0.25, 1.0)
		var dmg := damage * falloff
		if burn_base > 0.0:
			z.apply_burn((burn_base + dmg * Balance.BURN_HIT_DAMAGE_FRACTION) * (1.75 if inferno else 1.0),
				Balance.BURN_DURATION)
		z.take_damage(dmg, false, (z.global_position - pos).normalized(), 80.0, "explosive")

## EXTINCTION: a direct crit kill detonates a small non-crit blast. At most
## eight blasts per physics frame; the excess is dropped, never queued.
func _extinction_blast(pos: Vector2, killing_damage: float) -> void:
	var frame := Engine.get_physics_frames()
	if frame != _extinction_frame:
		_extinction_frame = frame
		_extinction_count = 0
	if _extinction_count >= 8:
		return
	_extinction_count += 1
	var amount := GameState.extinction_blast_damage(killing_damage)
	_damage_in_blast(pos, 95.0, amount, null)
	fx.ring(pos, Color("#ff9f43"), 26.0, 0.25, 2.0)
	fx.burst(pos, Color("#ffb86b"), 4, 120.0)
	AudioManager.play("explosion", randf_range(0.9, 1.1), -12.0)

## FORTRESS: a true shield break pulses around the player once per 0.75 s.
func _on_shield_broken() -> void:
	if player == null or not is_instance_valid(player):
		return
	var center: Vector2 = player.global_position
	var radius := 180.0
	_fortress_buf.clear()
	grid.query_circle_into(center, radius, _fortress_buf)
	for z in _fortress_buf:
		if z == null or not is_instance_valid(z) or not z.alive:
			continue
		var away: Vector2 = z.global_position - center
		if away.length_squared() <= 0.001:
			away = Vector2.RIGHT
		z.knockback += away.normalized() * 260.0
	fx.ring(center, Color("#96f2d7"), radius, 0.3, 3.0)
	AudioManager.play("shield", 0.8, -4.0)

## v1.8: who is a zombie chasing?
##
## Every zombie holds a reference to ONE body, which was correct while there
## was one survivor. With revives in play a downed survivor should not keep
## holding a boss's attention, so each boss re-aims at the nearest UPRIGHT
## survivor on a slow timer, and falls back to the body it holds when nobody
## else is standing.
const BOSS_RETARGET_MS := 750
var boss_retarget_ms := 0

func _tick_boss_aggro(delta: float) -> void:
	boss_retarget_ms -= int(delta * 1000.0)
	if boss_retarget_ms > 0:
		return
	boss_retarget_ms = BOSS_RETARGET_MS
	for z in zombies:
		if z == null or not is_instance_valid(z) or not z.alive or not z.is_boss:
			continue
		var body = _nearest_upright_body(z.global_position)
		if body != null and body != z.player:
			z.player = body


## The closest body belonging to an upright survivor, or null. In co-op the
## guest's body is a valid chaser target too.
func _nearest_upright_body(from: Vector2):
	var best = null
	var best_d := INF
	for id in GameState.player_ids():
		var p = GameState.player(id)
		if p == null or not p.is_upright() or p.disconnected:
			continue
		var body = _survivor_body(id)
		if body == null or not is_instance_valid(body):
			continue
		var d := from.distance_squared_to(body.global_position)
		if d < best_d:
			best_d = d
			best = body
	return best


## The node for a survivor: the local player node, or a remote body.
func _survivor_body(id: int):
	if id == GameState.local_id and player != null:
		return player
	if remote_bodies.has(id):
		var b = remote_bodies[id]
		if b != null and is_instance_valid(b):
			return b
	return null


func _refresh_player_target() -> void:
	var reach := float(GameState.stats.get("range", 450.0))
	# Untyped on purpose: during teardown player.target can already be freed,
	# and assigning a freed instance to a typed Node2D raises before the
	# is_instance_valid() guard below ever gets to run.
	var current = player.target
	if current != null and is_instance_valid(current) and current.get("alive") and current.get("targetable") != false:
		var current_dist: float = current.global_position.distance_to(player.global_position)
		if current_dist <= reach:
			# Keep the current target unless another zombie is clearly closer;
			# otherwise targets of equal distance flicker and the gun spins.
			var nearest := get_nearest_zombie(player.global_position, reach)
			if nearest != null and nearest != current:
				var nearest_dist := nearest.global_position.distance_to(player.global_position)
				if nearest_dist < current_dist * Balance.TARGET_SWITCH_RATIO:
					player.set_target(nearest)
			return
	player.set_target(get_nearest_zombie(player.global_position, reach))

func get_nearest_zombie(pos: Vector2, radius: float) -> Node2D:
	var best: Node2D = null
	var best_d := radius * radius
	for z in grid.query_circle(pos, radius):
		if z == null or not is_instance_valid(z) or not z.alive or not bool(z.targetable):
			continue
		var d: float = z.global_position.distance_squared_to(pos)
		if d < best_d:
			best_d = d
			best = z
	return best

func get_nearest_zombie_excluding(pos: Vector2, radius: float, exclude: Array) -> Node2D:
	var best: Node2D = null
	var best_d := radius * radius
	for z in grid.query_circle(pos, radius):
		if z == null or not is_instance_valid(z) or not z.alive or not bool(z.targetable):
			continue
		if z in exclude:
			continue
		var d: float = z.global_position.distance_squared_to(pos)
		if d < best_d:
			best_d = d
			best = z
	return best

func _on_player_fire(origin: Vector2, directions: Array, stats: Dictionary, owner_id := 0) -> void:
	if _coop_guest:
		# The guest's gun is simulated by the host from the snapshots.
		return
	if bullets.size() >= _bullet_cap():
		return
	var dirs: Array = directions
	if bool(stats.get("evolve_breach_volley", false)):
		# v2.5 Breach Volley: every shot fans into a tight three-bolt volley.
		dirs = []
		for dir in directions:
			var base := (dir as Vector2).angle()
			for i in Balance.BREACH_VOLLEY_BOLTS:
				var off := (float(i) - float(Balance.BREACH_VOLLEY_BOLTS - 1) * 0.5) * deg_to_rad(Balance.BREACH_SPREAD_DEGREES)
				dirs.append(Vector2.from_angle(base + off))
	for dir in dirs:
		if bullets.size() >= _bullet_cap():
			break
		var b: Node2D
		if not bullet_pool.is_empty():
			b = bullet_pool.pop_back()
		else:
			b = BulletScene.instantiate()
			entities.add_child(b)
			b.expired.connect(_on_bullet_expired)
		b.render_batched = batch_render
		b.setup_friendly(origin, dir, stats, self, _take_entity_id(), owner_id)
		bullets.append(b)
	fx.burst(origin, Color("#ffe066"), 2, 80.0)

func _on_bullet_expired(b: Node2D) -> void:
	var idx := bullets.find(b)
	if idx != -1:
		bullets.remove_at(idx)
	if not bullet_pool.has(b):
		bullet_pool.append(b)

func on_bullet_hit(_z: Node2D, _damage: float, is_crit: bool, _pos: Vector2) -> void:
	if is_crit:
		player.add_trauma(0.04)

func spawn_damage(pos: Vector2, amount: float, is_crit: bool) -> void:
	if quality_level >= 2:
		return
	if bool(GameState.get_setting("low_end_mode", false)) or not bool(GameState.get_setting("damage_numbers", true)):
		return
	if GameState.fx_scale < 0.5:
		return
	if damage_numbers.size() >= Balance.DAMAGE_NUMBER_CAP:
		return
	# Thousands of hits per second would otherwise instantiate a number for every
	# one of them; a few per frame is all the eye can read anyway.
	var frame := Engine.get_process_frames()
	if frame != _damage_frame:
		_damage_frame = frame
		_damage_spawned = 0
	if _damage_spawned >= 6:
		return
	_damage_spawned += 1
	var d: Node2D
	if not damage_pool.is_empty():
		d = damage_pool.pop_back()
	else:
		d = DamageScene.instantiate()
		entities.add_child(d)
		d.expired.connect(_on_damage_expired)
	d.setup(amount, pos, is_crit)
	damage_numbers.append(d)

func _on_damage_expired(d: Node2D) -> void:
	var idx := damage_numbers.find(d)
	if idx != -1:
		damage_numbers.remove_at(idx)
	if not damage_pool.has(d):
		damage_pool.append(d)

func explode_at(pos: Vector2, radius: float, damage: float, exclude: Node2D = null, depth: int = 0, carpet: bool = false) -> void:
	var inferno := bool(GameState.stats.get("evolve_inferno", false))
	if inferno:
		radius *= 1.25
	fx.ring(pos, Color(1.0, 0.55, 0.2, 0.7), radius, 0.3, 3.0)
	fx.burst(pos, Color("#ff922b"), 8 + (6 if inferno else 0), 180.0)
	player.add_trauma(0.10)
	AudioManager.play("explosion", randf_range(0.9, 1.1), -8.0)
	_damage_in_blast(pos, radius, damage, exclude)
	if depth == 0:
		var cluster := int(GameState.stats.get("cluster", 0))
		var bomblets := cluster
		for i in bomblets:
			var angle := TAU * float(i + 1) / float(bomblets + 1)
			angle += (sim_rng.randf_range(-0.25, 0.25) if sim_rng != null else randf_range(-0.25, 0.25))
			var off := Vector2.from_angle(angle) * radius * 0.48
			explode_at(pos + off, radius * 0.55, damage * 0.48, exclude, 1)
		if carpet:
			_queue_carpet(pos, radius, damage)

## v2.5 Carpet Bomb: each depth-0 explosion queues delayed bomblets across the
## blast area. The queue is capped so a dense wave cannot snowball into an
## unbounded number of pending blasts.
func _queue_carpet(pos: Vector2, radius: float, damage: float) -> void:
	var room := Balance.CARPET_MAX_ACTIVE - _carpet_queue.size()
	if room <= 0:
		return
	var count := mini(Balance.CARPET_BOMBLETS, room)
	for i in count:
		var angle := TAU * float(i) / float(Balance.CARPET_BOMBLETS)
		angle += (sim_rng.randf_range(-0.2, 0.2) if sim_rng != null else randf_range(-0.2, 0.2))
		var off := Vector2.from_angle(angle) * radius * Balance.CARPET_OFFSET_FRACTION
		_carpet_queue.append({
			"pos": pos + off,
			"radius": radius * Balance.CARPET_RADIUS_FRACTION,
			"damage": damage * Balance.CARPET_DAMAGE_FRACTION,
			"delay": Balance.CARPET_DELAY_STEP * float(i + 1),
		})

func _tick_carpet(delta: float) -> void:
	if _carpet_queue.is_empty():
		return
	var i := _carpet_queue.size() - 1
	while i >= 0:
		var c: Dictionary = _carpet_queue[i]
		c["delay"] = float(c.delay) - delta
		if float(c.delay) <= 0.0:
			_carpet_queue.remove_at(i)
			explode_at(c.pos, float(c.radius), float(c.damage), null, 1)
		i -= 1

## v2.5 Absolute Zero: a frozen zombie that dies shatters, dealing a fraction
## of the killing hit to nearby bodies. Capped per frame and per target.
func _on_frozen_shatter(pos: Vector2, damage: float, by_id: int) -> void:
	var frame := Engine.get_physics_frames()
	if frame != _shatter_frame:
		_shatter_frame = frame
		_shatter_count = 0
	if _shatter_count >= Balance.ABSOLUTE_ZERO_SHATTER_FRAME_CAP:
		return
	_shatter_count += 1
	var amount := maxf(1.0, damage * Balance.ABSOLUTE_ZERO_SHATTER_FRACTION)
	fx.ring(pos, Color(0.65, 0.9, 1.0, 0.75), Balance.ABSOLUTE_ZERO_SHATTER_RADIUS, 0.28, 3.0)
	fx.burst(pos, Color("#a5d8ff"), 8, 170.0)
	AudioManager.play("explosion", randf_range(1.35, 1.55), -11.0)
	var targets: Array = []
	grid.query_circle_into(pos, Balance.ABSOLUTE_ZERO_SHATTER_RADIUS, targets)
	var hit := 0
	for z in targets:
		if hit >= Balance.ABSOLUTE_ZERO_SHATTER_MAX_TARGETS:
			break
		if z == null or not is_instance_valid(z) or not z.alive or not bool(z.targetable):
			continue
		hit += 1
		var dir := Vector2.ZERO
		if z.global_position.distance_squared_to(pos) > 0.01:
			dir = (z.global_position - pos).normalized()
		z.take_damage(amount, false, dir, 70.0, "shatter", by_id)

func try_chain(from_z: Node2D, damage: float, exclude: Array) -> void:
	# Deterministic proc: every Nth weapon hit calls one chain. No hidden roll.
	var rate := float(GameState.stats.get("chain", 0.0))
	if rate <= 0.0:
		chain_meter = 0
		return
	chain_meter += 1
	if chain_meter < Balance.chain_interval(rate):
		return
	chain_meter = 0
	chain_lightning(from_z, damage, exclude)

func chain_lightning(from_z: Node2D, damage: float, exclude: Array) -> void:
	if from_z == null or not is_instance_valid(from_z):
		return
	var used := exclude.duplicate()
	used.append(from_z)
	var current: Node2D = from_z
	# Every chain rank adds a jump, not just cadence.
	var jumps := Balance.CHAIN_MAX_TARGETS + int(round(float(GameState.stats.get("chain", 0.0)) * 2.0))
	for i in jumps:
		var next := get_nearest_zombie_excluding(current.global_position, Balance.CHAIN_RANGE, used)
		if next == null:
			break
		fx.lightning(current.global_position, next.global_position, Color("#74c0fc"))
		next.take_damage(damage, false, Vector2.ZERO, 0.0, "chain")
		used.append(next)
		current = next

# --- Adaptive quality -------------------------------------------------------
const QUALITY_LADDER := [1.0, 0.55, 0.30]

func _update_quality(delta: float) -> void:
	var low_end := bool(GameState.get_setting("low_end_mode", false))
	var density := clampf(float(GameState.get_setting("effects_density", Balance.EFFECTS_DENSITY_DEFAULT)), 0.2, 1.0)
	var auto := bool(GameState.get_setting("auto_quality", true)) or low_end
	if low_end:
		# The explicit low-end preset is always the full performance tier: fewer
		# bodies, no floating numbers, batched drawing and a 30 Hz simulation.
		density = minf(density, 0.35)
		if quality_level != 2:
			_set_quality(2)
		GameState.fx_scale = density * float(QUALITY_LADDER[2])
		return
	if auto:
		_quality_clock += delta
		if _quality_clock >= 0.5:
			_quality_clock = 0.0
			var fps := Engine.get_frames_per_second()
			if fps < 50:
				_quality_high = 0
				_quality_low += 1
				if _quality_low >= 2 and quality_level < 2:
					_set_quality(quality_level + 1)
					_quality_low = 0
			elif fps > 58:
				_quality_low = 0
				_quality_high += 1
				if _quality_high >= 10 and quality_level > 0:
					_set_quality(quality_level - 1)
					_quality_high = 0
			else:
				_quality_low = 0
				_quality_high = 0
	elif quality_level != 0:
		_set_quality(0)
	GameState.fx_scale = density * float(QUALITY_LADDER[quality_level])


func _set_quality(level: int) -> void:
	level = clampi(level, 0, 2)
	var want_batch := GameState.is_low_end() or level >= 2
	if level == quality_level and want_batch == batch_render:
		_sync_physics_rate()
		return
	var previous := quality_level
	quality_level = level
	GameState.render_tier = level
	if want_batch != batch_render:
		batch_render = want_batch
		_refresh_entity_draws()
	_sync_physics_rate()
	if quality_level > previous:
		# The performance tier drops the live-body ceiling. Remove stragglers
		# immediately instead of waiting for them to die under a frame budget
		# they already blow through.
		_trim_horde()


func _sync_physics_rate() -> void:
	# At 15 FPS a 60 Hz simulation runs several ticks per rendered frame and
	# multiplies the exact cost that is already too high. 30 Hz is still fluid
	# for this game and halves bullet/zombie work on weak machines.
	var want := 30 if (batch_render or quality_level >= 2) else 60
	if Engine.physics_ticks_per_second != want:
		Engine.physics_ticks_per_second = want


func _alive_cap() -> int:
	var base := Balance.alive_cap(wave)
	var cap := base + int(round(GameState.mod("enemy_cap_add", 0.0)))
	cap = maxi(40, mini(cap, base))
	if GameState.is_low_end():
		return mini(cap, Balance.ZOMBIE_CAP_LOW_END)
	if quality_level >= 2:
		return mini(cap, 120)
	if quality_level >= 1:
		return mini(cap, 165)
	return cap


func _bullet_cap() -> int:
	if GameState.is_low_end() or quality_level >= 2:
		return Balance.BULLET_CAP_LOW_END
	return Balance.BULLET_CAP


func _gem_limit() -> int:
	if GameState.is_low_end() or quality_level >= 2:
		return 48
	return Balance.GEM_MERGE_LIMIT


func _soul_limit() -> int:
	if GameState.is_low_end() or quality_level >= 2:
		return 24
	return Balance.SOUL_MERGE_LIMIT


func _spawn_drain_cap() -> int:
	return 3 if (GameState.is_low_end() or quality_level >= 2) else 6


func _trim_horde() -> void:
	var cap := _alive_cap()
	if zombies.size() <= cap:
		return
	var excess := zombies.size() - cap
	for i in range(zombies.size() - 1, -1, -1):
		if excess <= 0:
			break
		var z = zombies[i]
		if z == null or not is_instance_valid(z) or bool(z.is_boss) or bool(z.is_golden):
			continue
		zombies.remove_at(i)
		z.alive = false
		z.targetable = false
		z.hidden_entity = true
		z.render_batched = true
		z.visible = false
		z.set_physics_process(false)
		if not zombie_pool.has(z):
			zombie_pool.append(z)
		excess -= 1


func _refresh_entity_draws() -> void:
	# Nodes cache the batch flag so their hot draw rhyme is a plain bool read.
	for z in zombies:
		if z != null and is_instance_valid(z):
			z.render_batched = batch_render and not bool(z.is_boss)
			if not batch_render:
				z.queue_redraw()
	for b in bullets:
		if b != null and is_instance_valid(b):
			b.render_batched = batch_render
			if not batch_render:
				b.queue_redraw()


func _on_zombie_damaged(z: Node2D, amount: float, is_crit: bool) -> void:
	spawn_damage(z.global_position, amount, is_crit)

func _on_zombie_health_changed(z: Node2D) -> void:
	if z == boss_ref:
		boss_hp_changed.emit(z.hp, z.max_hp)

func _on_zombie_contact(damage: float, body: Node2D = null) -> void:
	_hurt_body(body, damage)


## v2.2: apply enemy damage to whichever body was hit. The local survivor
## goes through its i-frames + GameState.damage_player(); a remote survivor is
## resolved by id through GameState.damage_player_id() (host-side).
func _hurt_body(body, damage: float) -> void:
	if body == null or not is_instance_valid(body):
		body = player
	if body == player:
		player.try_take_damage(damage)
		return
	var pid := int(body.get_meta("survivor_id", 0))
	var p = GameState.player(pid) if pid > 0 else null
	if p == null or not p.is_upright():
		return
	# The remote survivor's i-frames are tracked with a short timer on the body
	# node (the same idea as Player.invincible_timer).
	var icd := float(body.get_meta("invincible_timer", 0.0))
	if icd > 0.0:
		return
	var inv := maxf(0.08, float(p.stats.get("invincibility", 0.5)))
	body.set_meta("invincible_timer", inv)
	var actual := GameState.damage_player_id(pid, damage)
	if actual > 0.0:
		AudioManager.play("hurt", randf_range(0.9, 1.1))
		body.add_trauma(minf(0.55, 0.2 + actual * 0.012))


## The upright survivor body nearest to `pos`: the local player, or in co-op
## any survivor's body (host). Gems and soul drops chase this so both players
## share the pickups.
func nearest_survivor_body(pos: Vector2) -> Node2D:
	if _coop_guest:
		return player
	if not _coop_host or remote_bodies.is_empty():
		return player
	var best: Node2D = null
	var best_d := INF
	for id2 in GameState.player_ids():
		var p = GameState.player(id2)
		if p == null or not p.is_upright() or p.disconnected:
			continue
		var b = _survivor_body(id2)
		if b == null:
			continue
		var d := pos.distance_squared_to(b.global_position)
		if d < best_d:
			best_d = d
			best = b
	return best if best != null else player


## Distance from `pos` to the closest upright survivor (the local player in
## solo play). Used for straggler teleports in co-op.
func _dist_to_nearest_survivor(pos: Vector2) -> float:
	var best := pos.distance_to(player.global_position)
	if not _coop_host:
		return best
	for id2 in GameState.player_ids():
		if id2 == GameState.local_id:
			continue
		var p = GameState.player(id2)
		if p == null or not p.is_upright() or p.disconnected:
			continue
		var b = _survivor_body(id2)
		if b != null:
			best = minf(best, pos.distance_to(b.global_position))
	return best


## v2.2: apply an area/point enemy attack to every upright survivor within
## `radius` of `pos` (host side). Shape of the area blast, the boss slam and
## hazard rings: every survivor gets hit, not just the local one.
func _hurt_survivors_in_radius(pos: Vector2, radius: float, damage: float) -> void:
	for id2 in GameState.player_ids():
		var p = GameState.player(id2)
		if p == null or p.is_downed() or p.is_out() or p.disconnected:
			continue
		var b = _survivor_body(id2)
		if b == null:
			continue
		if b.global_position.distance_to(pos) <= radius + Balance.PLAYER_RADIUS:
			_hurt_body(b, damage)

func _on_zombie_projectile(origin: Vector2, dir: Vector2, damage: float, speed: float) -> void:
	if bullets.size() >= _bullet_cap():
		return
	var b: Node2D
	if not bullet_pool.is_empty():
		b = bullet_pool.pop_back()
	else:
		b = BulletScene.instantiate()
		entities.add_child(b)
		b.expired.connect(_on_bullet_expired)
	b.render_batched = batch_render
	b.setup_hostile(origin, dir, damage, speed, self, _take_entity_id())
	bullets.append(b)

func _on_boss_slam(pos: Vector2, radius: float, damage: float) -> void:
	fx.ring(pos, Color(1.0, 0.35, 0.2, 0.9), radius, 0.45, 6.0)
	fx.burst(pos, Color("#ff6b6b"), 16, 260.0)
	player.add_trauma(0.65)
	AudioManager.play("boss_slam")
	_hurt_survivors_in_radius(pos, radius, damage)

func _on_orbit_damage(origin: Vector2, radius: float, damage: float) -> void:
	if _coop_guest:
		return
	var saw := bool(GameState.stats.get("evolve_sawblade", false))
	var spark := Color("#ffd166") if saw else Color("#dbe8ff")
	for z in grid.query_circle_into(origin, radius, _aoe_buf):
		if z == null or not is_instance_valid(z) or not z.alive or not bool(z.targetable):
			continue
		z.take_damage(damage, false, (z.global_position - origin).normalized(), 40.0, "orbit")
		# Blades were silent. A single spark per contact reads as "it hit".
		if GameState.fx_scale >= 0.5 and fx != null:
			fx.burst(z.global_position, spark, 1, 80.0)

func _on_shockwave(origin: Vector2, radius: float, damage: float) -> void:
	if _coop_guest:
		return
	fx.ring(origin, Color(0.82, 0.72, 1.0, 0.8), radius, 0.4, 4.0)
	fx.burst(origin, Color("#d0bfff"), 10, 200.0)
	player.add_trauma(0.18)
	AudioManager.play("explosion", 1.2, -8.0)
	var nearest: Node2D = null
	var best_d := INF
	for z in grid.query_circle_into(origin, radius, _aoe_buf):
		if z == null or not is_instance_valid(z) or not z.alive or not bool(z.targetable):
			continue
		z.take_damage(damage, false, (z.global_position - origin).normalized(), 120.0, "shockwave")
		var d: float = z.global_position.distance_squared_to(origin)
		if d < best_d:
			best_d = d
			nearest = z
	var storm_evolved := bool(GameState.stats.get("evolve_storm", false))
	if nearest != null and ("storm" in GameState.active_synergies or storm_evolved):
		chain_lightning(nearest, damage * (1.0 if storm_evolved else 0.7), [nearest])
		if storm_evolved:
			var second := get_nearest_zombie_excluding(nearest.global_position, Balance.CHAIN_RANGE, [nearest])
			if second != null:
				chain_lightning(second, damage * 0.65, [nearest, second])

func cryo_burst(pos: Vector2, power: int) -> void:
	var radius := 68.0 + float(power) * 20.0
	var slow := clampf(0.16 + float(power) * 0.055, 0.0, 0.55)
	for z in grid.query_circle_into(pos, radius, _aoe_buf):
		if z == null or not is_instance_valid(z) or not z.alive or not bool(z.targetable):
			continue
		z.apply_slow(slow, Balance.SLOW_DURATION * 1.35)

# ---------------------------------------------------------------------------
# STRAYS / SEPARATION
# ---------------------------------------------------------------------------
func _separation_pass() -> void:
	for z in zombies:
		if z == null or not is_instance_valid(z) or not z.alive:
			continue
		if z.is_boss:
			continue
		var push := Vector2.ZERO
		var neighbors := grid.query_circle_into(z.global_position, 52.0, _sep_buf)
		for other in neighbors:
			if other == z or not is_instance_valid(other):
				continue
			var d: Vector2 = z.global_position - other.global_position
			var dist := d.length()
			var min_dist: float = float(z.radius) + float(other.radius)
			if dist <= 0.01:
				# Perfectly stacked zombies never separate otherwise; nudge them
				# apart using their animation phase so piles can break up.
				push += Vector2.from_angle(float(z.wobble_phase)) * min_dist * 0.25
			elif dist < min_dist:
				push += d.normalized() * (min_dist - dist) * 0.5
		if push.length() > 0.0:
			z.global_position += push * 0.55
			var half := Balance.ARENA_SIZE * 0.5 - Vector2(24, 24)
			z.global_position.x = clampf(z.global_position.x, -half.x, half.x)
			z.global_position.y = clampf(z.global_position.y, -half.y, half.y)

func _reposition_stragglers() -> void:
	if zombies.size() < 20:
		return
	for z in zombies:
		if z == null or not is_instance_valid(z) or not z.alive:
			continue
		if z.is_boss or z.is_golden or z.burrowed:
			continue
		var d := _dist_to_nearest_survivor(z.global_position)
		if d > Balance.DESPAWN_DISTANCE:
			z.global_position = _spawn_ring_position()
		elif d > Balance.TELEPORT_DISTANCE and zombies.size() > 90:
			z.global_position = _spawn_ring_position()

func _auto_collect_all() -> void:
	for g in gems.duplicate():
		if is_instance_valid(g) and g.active:
			GameState.add_xp(float(g.value))
			fx.burst(g.global_position, Color("#7ee787"), 4, 80.0)
			g._retire(false)
	if not gems.is_empty():
		AudioManager.play("pickup", 0.8)
		GameState.notification.emit("Vacuum: all gems collected", Color("#7ee787"))

# ---------------------------------------------------------------------------
# LEVEL UPS / OFFERS / PAUSE
# ---------------------------------------------------------------------------
func _on_level_up(_level: int) -> void:
	offer_queue.append({"title": "LEVEL UP", "boosted": false, "forced": -1})
	player.level_glow()
	fx.ring(player.global_position, Color(0.5, 1.0, 0.65, 0.8), 90.0, 0.45, 4.0)
	fx.burst(player.global_position, Color("#7ee787"), 10, 180.0)
	player.add_trauma(0.15)
	if not menu_open and not pause_open and not death_open and not levelup_delay_active:
		levelup_delay_active = true
		Engine.time_scale = current_speed * 0.30
		var t := Timer.new()
		t.wait_time = 0.13
		t.one_shot = true
		t.process_mode = Node.PROCESS_MODE_ALWAYS
		t.ignore_time_scale = true
		add_child(t)
		t.timeout.connect(func():
			Engine.time_scale = current_speed
			levelup_delay_active = false
			_show_next_offer()
		)
		t.start()

func _show_next_offer() -> void:
	if _start_timer > 0.0:
		return
	if offer_queue.is_empty() or menu_open or pause_open or death_open:
		return
	if not GameState.is_run_active():
		return
	menu_open = true
	if _coop_host:
		# Co-op: the world keeps running for the partner. Slight slowdown is
		# enough to feel the beat, never a full pause.
		Engine.time_scale = current_speed * 0.55
	else:
		get_tree().paused = true
	if not bool(offer_queue[0].get("forced_no_dynasty", false)):
		GameState.begin_level_draft()
	var offer: Dictionary = offer_queue.pop_front()
	var cards: Array = GameState.make_offer(bool(offer.get("boosted", false)), int(offer.get("forced", -1)))
	var menu := LevelUpScene.instantiate()
	overlays.add_child(menu)
	menu.setup(cards, String(offer.get("title", "LEVEL UP")), self, _smoke, bool(offer.get("boosted", false)), int(offer.get("forced", -1)))
	menu.finished.connect(_on_offer_finished)
	var top_rarity := 0
	for c in cards:
		top_rarity = maxi(top_rarity, int(c.get("rarity", 0)))
	if top_rarity >= 4:
		AudioManager.play("legendary")
	elif top_rarity >= 3:
		AudioManager.play("chest")
	if _coop_host:
		# The guest's card comes from the same beat, its own roll.
		_coop_send_guest_draft(String(offer.get("title", "LEVEL UP")), bool(offer.get("boosted", false)), int(offer.get("forced", -1)))
	GameState.stats_changed.emit()


## Host: roll three cards for the guest's own build and send them over. If
## the guest is still picking its previous draft, the new one is queued.
func _coop_send_guest_draft(title: String, boosted: bool, forced: int) -> void:
	if not _coop_host or Net.guest_id == 0:
		return
	if _coop_draft_active or Net.draft_pending:
		_coop_draft_queue.append({"title": title, "boosted": boosted, "forced": forced})
		return
	_coop_send_guest_draft_now(title, boosted, forced)


func _coop_send_guest_draft_now(title: String, boosted: bool, forced: int) -> void:
	var guest = GameState.player(Net.guest_id)
	if guest == null:
		return
	# Rolled from the guest's perspective: its own stats (luck) and its own
	# stack counts / banishes decide the offer.
	var cards: Array = _coop_make_offer_for(guest, boosted, forced)
	Net.send_draft(cards, title, 20000, int(guest.run.get("level", 1)))
	_coop_draft_active = true


## Like GameState.make_offer() but for a remote survivor's build.
func _coop_make_offer_for(p, boosted: bool, forced_rarity: int) -> Array:
	var cards: Array = []
	var used: Array = []
	var eligible := UpgradeDatabase.eligible_ids(p.banished, _coop_stack_counts(p.upgrades), forced_rarity)
	for i in Balance.CARD_COUNT:
		var remaining: Array = []
		for id2 in eligible:
			if not (id2 in used):
				remaining.append(id2)
		if remaining.is_empty():
			cards.append(GameState._special_card(cards.size()))
			continue
		var id3: String = UpgradeDatabase.pick_weighted(remaining, draft_rng)
		used.append(id3)
		var rarity := forced_rarity
		if rarity < 0:
			rarity = UpgradeDatabase.roll_rarity(float(p.stats.get("luck", 0.0)), boosted, draft_rng)
		var card: Dictionary = UpgradeDatabase.make_card(id3, rarity, GameState.stack_count_in(p.upgrades, id3))
		if id3 == "chain_lightning":
			var total_chain := minf(Balance.CHAIN_RATE_CAP,
				float(p.stats.get("chain", 0.0)) + float(card.effects.get("chain_add", 0.0)))
			card["value_text"] = "Chain every %d hits" % Balance.chain_interval(total_chain)
		cards.append(card)
	return cards


func _coop_stack_counts(upgrades_by_id: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for id2 in upgrades_by_id:
		out[id2] = upgrades_by_id[id2].size()
	return out


func _on_offer_finished(result: Dictionary) -> void:
	for child in overlays.get_children():
		if child is Control and child.has_method("is_level_up_menu"):
			child.queue_free()
	menu_open = false
	var kind := String(result.get("type", "card"))
	if kind == "card":
		var card: Dictionary = result.get("card", {})
		if bool(card.get("special", false)):
			GameState.apply_special(card)
		else:
			GameState.grant_upgrade(card)
			upgraded.emit(card)
		AudioManager.play("pickup", 1.25, -2.0)
	elif kind == "skip_heal":
		GameState.heal_fraction(GameState.skip_heal_fraction())
		AudioManager.play("heal")
	elif kind == "skip_xp":
		if _coop_host:
			# Shared XP: add the fractional amount without a duplicate level-up
			# (the host's add_xp would emit a second draft for both players).
			GameState.add_coop_xp_pool(float(GameState.run.xp_to_next) * GameState.skip_xp_fraction())
		else:
			GameState.add_xp(float(GameState.run.xp_to_next) * GameState.skip_xp_fraction())
		AudioManager.play("pickup", 1.3)
	if kind != "banish":
		GameState.finish_level_draft()
	if _coop_host:
		# Co-op: restore the slight slowdown, never unpause a paused tree.
		Engine.time_scale = current_speed
		_coop_host_continue_offer_queue()
	else:
		# Unpause, then show the next offer if levels queued up.
		get_tree().paused = false
		if GameState.is_run_active() and not offer_queue.is_empty():
			var t := Timer.new()
			t.wait_time = 0.06
			t.one_shot = true
			t.process_mode = Node.PROCESS_MODE_ALWAYS
			t.ignore_time_scale = true
			add_child(t)
			t.timeout.connect(_show_next_offer)
			t.start()
	GameState.stats_changed.emit()

func _on_upgrade_added(_card: Dictionary) -> void:
	if hud != null:
		hud.flash_upgrade()

func toggle_pause() -> void:
	if menu_open or death_open or not GameState.is_run_active():
		return
	if pause_open:
		_close_pause()
		return
	pause_open = true
	get_tree().paused = true
	var menu := PauseScene.instantiate()
	overlays.add_child(menu)
	menu.setup(self)
	menu.resume_requested.connect(_close_pause)
	menu.restart_requested.connect(restart_run)
	menu.quit_requested.connect(quit_to_menu)
	menu.closed.connect(_close_pause)

func _close_pause() -> void:
	pause_open = false
	get_tree().paused = false
	for child in overlays.get_children():
		if child is Control and child.has_method("is_pause_menu"):
			child.queue_free()

func restart_run() -> void:
	# Restarting mid-run still banks the current run; otherwise players lose
	# their Souls by using the pause menu instead of dying.
	if _coop_host or _coop_guest:
		# Co-op runs are shared: a retry cannot recreate the partner's session
		# from one machine, so leave the room (in _exit_tree) and go to the menu.
		if _coop_host and not _coop_over_sent and Net.in_run:
			_coop_over_sent = true
			var tallies2 := {
				"wave": int(GameState.run.get("wave", 1)), "kills": int(GameState.run.get("kills", 0)),
				"bosses": int(GameState.run.get("bosses", 0)), "golden": int(GameState.run.get("golden", 0)),
				"start_wave": int(GameState.run.get("start_wave", 1)),
			}
			Net.send_run_over({"tallies": tallies2, "personal": {}})
		if GameState.is_run_active():
			GameState.end_run()
		get_tree().paused = false
		Engine.time_scale = 1.0
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
		return
	if GameState.is_run_active():
		GameState.end_run()
	# A retry is a brand-new run. GameState.start_run() (called by the fresh
	# scene) rebuilds the survivor list and the run dictionary, so nothing from
	# this run - wave, quota, kills or a half-finished draft - can leak in.
	offer_queue.clear()
	menu_open = false
	pause_open = false
	death_open = false
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file("res://scenes/game.tscn")

func quit_to_menu() -> void:
	if _coop_host and not _coop_over_sent and Net.in_run:
		# Leaving mid-run ends the shared run for the partner too.
		_coop_over_sent = true
		var tallies := {
			"wave": int(GameState.run.get("wave", 1)), "kills": int(GameState.run.get("kills", 0)),
			"bosses": int(GameState.run.get("bosses", 0)), "golden": int(GameState.run.get("golden", 0)),
			"start_wave": int(GameState.run.get("start_wave", 1)),
		}
		Net.send_run_over({"tallies": tallies, "personal": {}})
	if GameState.is_run_active():
		GameState.end_run()
	# Co-op room teardown happens in _exit_tree (deferred for the host so the
	# "over" packet reaches the partner before the socket closes).
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

func _speed_options() -> Array:
	var options: Array = [1.0, 2.0, 3.0]
	if Capture != null and Capture._speed5:
		options.append(5.0)
	return options

## Apply a game speed locally (host: authoritative; guest: mirrored from the
## host's snapshot) and refresh the HUD readout.
func _apply_speed(value: float, announce: bool = true) -> void:
	var options := _speed_options()
	speed_index = 0
	var applied := float(options[0])
	var known := false
	for i in options.size():
		if is_equal_approx(float(options[i]), value):
			speed_index = i
			applied = float(options[i])
			known = true
			break
	if not known:
		# A speed the local option list does not know (e.g. the host's 5x):
		# mirror it anyway so both screens run at the same rate.
		applied = clampf(value, 1.0, 5.0)
	current_speed = applied
	Engine.time_scale = current_speed
	speed_changed.emit(current_speed)
	if announce:
		GameState.notification.emit("Game speed: %sx" % str(current_speed), Color("#89c2ff"))

func cycle_speed() -> void:
	if bool(GameState.run.get("daily", false)):
		GameState.notification.emit("DAILY DESCENT - locked at 1x", Color("#89c2ff"))
		return
	if _coop_guest:
		# The host owns the world clock: ask it to cycle, and the new speed
		# comes back in the snapshots so both players run at the same rate.
		Net.send_action("speed", {})
		AudioManager.play("ui")
		return
	var options := _speed_options()
	for i in options.size():
		if is_equal_approx(float(options[i]), current_speed):
			speed_index = (i + 1) % options.size()
			break
	_apply_speed(float(options[speed_index]), true)
	AudioManager.play("ui")

## Bleed-out and revive, resolved host-side every frame.
##
## Revive is proximity, not a button: standing next to a downed teammate for
## REVIVE_MS brings them back. The progress rides in the snapshot, so a client
## that is still walking toward its friend sees the ring filling.
func _tick_downed(delta: float) -> void:
	GameState.tick_downed(delta)
	var dt_ms := int(delta * 1000.0)
	for id in GameState.player_ids():
		var p = GameState.player(id)
		if p == null or not p.is_downed():
			continue
		# Anyone upright and within reach is reviving. Positions come from the
		# same place the snapshot reads them, so what the host decides and what
		# clients draw can never disagree.
		if not _near_upright_teammate(id):
			p.run["revive_ms"] = 0
			continue
		p.run["revive_ms"] = int(p.run.get("revive_ms", 0)) + dt_ms
		if int(p.run.revive_ms) >= GameState.REVIVE_MS:
			GameState.revive_player(p)


## True when some upright survivor is standing within REVIVE_RADIUS of the
## given survivor.
func _near_upright_teammate(id: int) -> bool:
	var mine := _survivor_position(id)
	for other_id in GameState.player_ids():
		if other_id == id:
			continue
		var other = GameState.player(other_id)
		if other == null or not other.is_upright():
			continue
		if mine.distance_squared_to(_survivor_position(other_id)) <= GameState.REVIVE_RADIUS_SQ:
			return true
	return false


## Test hook: drops a boss for the aggro gate without waiting for wave 10.
func _netcoop_spawn_boss(at: Vector2):
	_create_zombie("boss", false, at, "")
	var z = zombies.back() if not zombies.is_empty() else null
	return z


func _on_player_died() -> void:
	# Only a wipe gets here. One survivor going down is handled by
	# GameState.down_player and the revive rules above.
	if is_dead:
		return
	is_dead = true
	get_tree().paused = false
	Engine.time_scale = 1.0
	if gate_overlay != null and is_instance_valid(gate_overlay):
		gate_overlay.queue_free()
		gate_overlay = null
	if victory_overlay != null and is_instance_valid(victory_overlay):
		victory_overlay.queue_free()
		victory_overlay = null
	if _coop_host and not _coop_over_sent:
		_coop_over_sent = true
		var tallies := {
			"wave": int(GameState.run.get("wave", 1)), "kills": int(GameState.run.get("kills", 0)),
			"bosses": int(GameState.run.get("bosses", 0)), "golden": int(GameState.run.get("golden", 0)),
			"start_wave": int(GameState.run.get("start_wave", 1)),
		}
		var guest_id := int(Net.guest_id)
		var guest = GameState.player(guest_id) if guest_id > 0 else null
		var personal := {}
		if guest != null:
			personal = {"kills": int(guest.run.get("coop_kills", 0)), "elites": int(guest.run.get("coop_elites", 0)),
				"bosses": int(guest.run.get("coop_bosses", 0)), "golden": int(guest.run.get("coop_golden", 0))}
		Net.send_run_over({"tallies": tallies, "personal": personal})
	var results: Dictionary = GameState.end_run()
	_show_death_screen(results)

func _show_death_screen(results: Dictionary) -> void:
	await get_tree().create_timer(0.55, true, false, true).timeout
	if not is_inside_tree():
		return
	death_open = true
	get_tree().paused = true
	var screen := DeathScene.instantiate()
	overlays.add_child(screen)
	screen.setup(results, self)
	screen.retry_requested.connect(restart_run)
	screen.menu_requested.connect(func():
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	)
	screen.skill_tree_requested.connect(func():
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/skill_tree.tscn")
	)
	screen.rebirth_requested.connect(func():
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/rebirth_menu.tscn")
	)

func _on_last_stand_prompt(_seconds: float) -> void:
	if hud != null:
		hud.show_banner("LAST STAND", Color("#ffe066"), true)

func _on_last_stand_activated() -> void:
	player.invincible_timer = maxf(player.invincible_timer, Balance.LAST_STAND_INVULN)
	player.level_glow()
	fx.ring(player.global_position, Color(1.0, 0.88, 0.4, 0.9), 150.0, 0.5, 6.0)
	fx.burst(player.global_position, Color("#ffe066"), 18, 260.0)
	var push := 150.0
	for z in query_zombies(player.global_position, 190.0):
		if z == null or not is_instance_valid(z) or not z.alive or z.is_boss:
			continue
		var away: Vector2 = z.global_position - player.global_position
		z.knockback += away.normalized() * push
	player.add_trauma(0.5)
	AudioManager.play("revive")

func _on_second_wind(_left: int) -> void:
	player.level_glow()
	fx.ring(player.global_position, Color(1.0, 0.88, 0.4, 0.9), 120.0, 0.5, 5.0)
	fx.burst(player.global_position, Color("#ffe066"), 16, 230.0)
	player.add_trauma(0.6)

func _on_notification(text: String, color: Color) -> void:
	if hud != null:
		hud.show_toast(text, color)

func _unhandled_input(event: InputEvent) -> void:
	if GameState.is_run_active() and not death_open:
		var me := GameState.local_player()
		if me != null and me.is_last_stand():
			var wants_stand := false
			if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
				wants_stand = true
			elif event is InputEventScreenTouch and event.pressed:
				wants_stand = true
			elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and Mobile.touch_ui:
				wants_stand = true
			if wants_stand:
				GameState.activate_last_stand()
				get_viewport().set_input_as_handled()
				return
	if event.is_action_pressed("ui_cancel"):
		toggle_pause()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_T:
			cycle_speed()
		elif event.keycode == KEY_F9:
			# The harness owns the key so a bench can start from any screen.
			Capture.start_web_bench()

# ---------------------------------------------------------------------------
# DEBUG / HUD SUPPORT
# ---------------------------------------------------------------------------
## One thin debug tool the AI playtest bot uses to see where everyone stands.
## Everything the bot *does* goes through the same input a player uses.
func bot_trace() -> Dictionary:
	var in_range := 0
	if player != null:
		var reach := float(GameState.stats.get("range", 450.0))
		for z in zombies:
			if z != null and is_instance_valid(z) and z.alive and z.global_position.distance_to(player.global_position) <= reach:
				in_range += 1
	var target_pos := Vector2.INF
	if player != null and player.target != null and is_instance_valid(player.target):
		target_pos = player.target.global_position
	return {
		"player": player.global_position if player != null else Vector2.ZERO,
		"zombies": zombies.size(),
		"target": target_pos,
		"bullets": bullets.size(),
		"in_range": in_range,
	}

func debug_skip_wave() -> void:
	if not GameState.is_run_active():
		return
	# Skipping a wave is still clearing it: the boss it was holding (and the
	# Gate that boss owes) must not follow the run into the next wave.
	if boss_ref != null and is_instance_valid(boss_ref) and boss_ref.alive:
		boss_ref._die()
	_setup_wave(wave + 1, true)
	GameState.notification.emit("DEBUG: skipped to wave %d" % wave, Color("#ff922b"))

func debug_spawn_boss() -> void:
	if not GameState.is_run_active():
		return
	_spawn_boss()
	GameState.notification.emit("DEBUG: boss spawned", Color("#ff922b"))

func debug_spawn_enemy(type_key: String, elite: bool = false, modifier: String = "") -> void:
	if not GameState.is_run_active() or not Balance.ZOMBIE_TYPES.has(type_key):
		return
	_create_zombie(type_key, elite, _spawn_ring_position(), modifier)

func debug_give_legendary() -> void:
	offer_queue.append({"title": "DEBUG: LEGENDARY", "boosted": true, "forced": 4})
	_show_next_offer()

func debug_toggle_counters() -> void:
	var v := not bool(GameState.get_setting("show_counters", false))
	GameState.set_setting("show_counters", v)
	GameState.notification.emit("Counters %s" % ("ON" if v else "OFF"), Color("#89c2ff"))

func get_zombie_count() -> int:
	return zombies.size()

func get_bullet_count() -> int:
	return bullets.size()

func get_gem_count() -> int:
	return gems.size()
