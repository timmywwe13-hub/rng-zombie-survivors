extends Node
## GAME STATE - owns the current run, permanent meta data access, derived stats,
## card offers, damage, XP, Souls and rebirth logic. UI talks to this singleton
## through signals and small methods; gameplay nodes never own meta data.

signal run_started
signal run_ended(results)
signal souls_changed(amount: float, total: float)
signal meta_changed
signal xp_changed(xp: float, needed: float, level: int)
signal level_up(level: int)
signal player_hp_changed(hp: float, max_hp: float, shield: float)
signal stats_changed
signal player_died
signal second_wind_used(revives_left: int)
## v1.8 S4. Sent with the survivor's id, not "the player": a party downing one
## of its own is a different event from the run being over, and conflating the
## two is exactly what made a guest's death end the host's run.
signal player_downed(id: int)
signal player_revived(id: int)
signal player_out(id: int)
signal wave_changed(wave: int, quota: int)
signal upgrade_added(card: Dictionary)
signal notification(text: String, color: Color)
signal shield_broken
signal settings_changed
signal rebirth_unlocked
signal achievement_earned(id: String)
signal pact_changed(id: String)
signal presets_changed
## v1.9. The Gate and victory overlays are driven by game.gd, but the run
## state that decides whether they are allowed lives here.
signal gate_ready(act: int)
signal descent_cleared(results: Dictionary)
signal last_stand_prompt(seconds_left: float)
signal last_stand_activated

const RunPlayer := preload("res://scripts/game/run_player.gd")

## One RunPlayer per survivor in the current party. A solo run holds exactly
## one; the facade properties below keep every call site that reads "the run"
## working unchanged while v1.8 makes that plural.
var players: Dictionary = {}               # peer id -> RunPlayer
var local_id := 1
## Cached pointer to the local RunPlayer: the facade is read every frame by
## gems, souls and zombies, so it must not cost a dictionary lookup.
var _local: RunPlayer = null
## Set by the main menu before a scene change to force the next run's biome.
var forced_biome := ""
## v2.0: a decoded challenge code (seed / threat / pact / biome) applied to the
## next run. Empty for every ordinary run. Consumed once by start_run().
var forced_code: Dictionary = {}
const LivingGame := preload("res://data/living_game.gd")
## v1.9 run seed + deterministic streams. Gameplay uses sim_rng, drafts and
## Gates use draft_rng; bare randf() is cosmetic only.
var run_seed := 0
var seed_locked := false
var sim_rng := RandomNumberGenerator.new()
var draft_rng := RandomNumberGenerator.new()
var selected_threat := 0
var forced_daily_date := ""
var auto_gate := false
var daily_date := ""
var _daily_practice := false
var _finalized := false
## Party-shared counters as stated by the host (wave, kills, bosses, golden,
## start_wave). Empty in solo, where the local run is already the truth.
var _party_tallies: Dictionary = {}
## What the host has already told us about our own kills this run.
var _personal_applied: Dictionary = {}
## Runtime effects density (0.2 - 1.0), set by the adaptive quality ladder.
## Not saved: it is a consequence of the settings, not a setting itself.
var fx_scale := 1.0
## 0 = full, 1 = reduced, 2 = performance. Written by the arena's quality
## controller so purely cosmetic layers (snowfall) can drop themselves too.
var render_tier := 0
var _pending_damage: Dictionary = {}
var _pending_total := 0.0
var _fortress_cooldown := 0.0

const ACCUM_KEYS := [
	"damage_add", "damage_pct", "fire_rate_pct", "range_pct", "bullet_speed_pct",
	"projectile_add", "pierce_add", "crit_chance_add", "crit_mult_add",
	"max_hp_add", "max_hp_pct", "regen_add", "move_speed_pct",
	"pickup_radius_add", "xp_gain_pct", "luck_add", "armor_add",
	"invincibility_add", "lifesteal_add", "explosive_add", "ricochet_add",
	"slow_add", "burn_add", "chain_add", "second_wind_add", "orbit_add",
	"shockwave_add", "cluster_add", "cryo_add", "evolve_inferno", "evolve_sawblade",
	"evolve_railgun", "evolve_storm", "shield_add", "damage_reduction_add", "rerolls_add",
	"banishes_add", "start_level_add", "free_card_add", "auto_collect_add",
	"soul_gain_pct", "skill_cost_pct", "start_wave_add",
	# v2.1 Deep Constellation: Chaos draft odds and Descent payouts.
	"chest_pct", "golden_pct", "route_rerolls_add", "boon_pct",
	"threat_soul_pct", "contract_soul_pct", "act_soul_pct",
	# v2.5 The Arsenal: new evolutions and the RECKLESS / HARVESTER pacts.
	"evolve_absolute_zero", "evolve_carpet_bomb", "evolve_breach_volley",
	"healing_pct", "soul_drop_chance_add", "soul_drop_value_add",
]

## Second Wind is a self-revive. When it runs out a survivor goes DOWN rather
## than dying outright: on the floor at 0 hp, on a bleed-out clock, still in the
## run. `revive_player` brings them back at a fraction of their max hp.
const REVIVE_HP_FRACTION := 0.4
## How long a survivor stays down before the clock takes them out of the run.
const BLEED_OUT_S := 45.0
## How long a teammate must stand this close to finish a revive.
const REVIVE_RADIUS := 48.0
const REVIVE_RADIUS_SQ := REVIVE_RADIUS * REVIVE_RADIUS
const REVIVE_MS := 2500


func _ready() -> void:
	SaveManager.progress_reset.connect(_on_progress_reset)
	_sanitize_pact()
	local_player()
	stats = compute_stats()
	_apply_fps_cap()
	_sync_contrast()
	call_deferred("_backfill_achievements")

func _process(delta: float) -> void:
	flush_damage()
	_fortress_cooldown = maxf(0.0, _fortress_cooldown - delta)

func _on_progress_reset() -> void:
	run.clear()
	run_upgrades.clear()
	banished.clear()
	stats = compute_stats()
	emit_signal("meta_changed")
	emit_signal("stats_changed")

# ---------------------------------------------------------------------------
# PLAYERS + THE RUN FACADE
# ---------------------------------------------------------------------------
## `run`, `stats`, `run_upgrades`, `banished` and `active_synergies` used to be
## plain members of this singleton. They now belong to the local survivor, and
## these properties are the only thing that had to change for the ~120 call
## sites that read them: a Dictionary is a reference, so
## `GameState.run["hp"] = x` still writes straight through to its owner.
var run: Dictionary:
	get:
		return local_player().run
	set(value):
		local_player().run = value


var stats: Dictionary:
	get:
		return local_player().stats
	set(value):
		local_player().stats = value


var run_upgrades: Dictionary:
	get:
		return local_player().upgrades
	set(value):
		local_player().upgrades = value


var banished: Array:
	get:
		return local_player().banished
	set(value):
		local_player().banished = value


var active_synergies: Array:
	get:
		return local_player().synergies
	set(value):
		local_player().synergies = value


func local_player() -> RunPlayer:
	if _local == null:
		_local = add_player(local_id, true)
	return _local


func player(id: int) -> RunPlayer:
	return players.get(id)


func player_ids() -> Array:
	var ids := players.keys()
	ids.sort()
	return ids


## Adds a survivor. `meta` is a pre-aggregated ACCUM blob standing in for
## somebody else's save, which only the host ever needs; the local survivor
## keeps reading the live save instead.
func add_player(id: int, is_local_player: bool = false, meta: Dictionary = {}, pact_id: String = "") -> RunPlayer:
	var p: RunPlayer = players.get(id)
	if p == null:
		p = RunPlayer.new()
		p.id = id
		players[id] = p
	elif p.run.is_empty():
		# A survivor object that is between runs is a slot, not a state: its
		# upgrade list and banishes are already cleared by clear_run(), and the
		# run dictionary a new run builds replaces the old one wholesale.
		pass
	p.is_local = is_local_player
	if not meta.is_empty():
		p.meta = meta.duplicate(true)
	if not pact_id.is_empty():
		p.pact = pact_id
	if id == local_id:
		_local = p
	return p


func remove_player(id: int) -> void:
	players.erase(id)
	if id == local_id:
		_local = null


# ---------------------------------------------------------------------------
# v2.2 ONLINE CO-OP: each machine keeps ONE authoritative survivor list, but
# in a host-simulated run the host also holds a RunPlayer for the guest so it
# can resolve the guest's damage, cards and kills; the guest holds one for the
# host so its HUD and results read the same shape as solo play.
# ---------------------------------------------------------------------------

## Host: adds a remote survivor to the party after start_run() ran, with the
## guest's meta blob and pact. The guest's run dict starts from the local run's
## party values with its own hp/level/xp.
func add_coop_guest(id: int, display_name: String, meta: Dictionary, pact_id: String) -> RunPlayer:
	var p := add_player(id, false, meta, pact_id)
	p.display_name = display_name if not display_name.is_empty() else "SURVIVOR"
	p.pact = pact_id
	p.run = run.duplicate(true)
	if p.run.is_empty():
		p.run = {"active": true, "level": 1, "xp": 0.0, "xp_to_next": float(Balance.xp_required(1)),
			"wave": 1, "wave_kills": 0, "wave_quota": wave_quota_for(1), "kills": 0, "bosses": 0,
			"golden": 0, "golden_escaped": 0, "chests": 0, "souls_live": 0.0, "damage_dealt": 0.0,
			"damage_by": {}, "revives": 0, "revives_used": 0, "bonus_revives": 0, "hp": 1.0,
			"max_hp": 1.0, "shield": 0.0, "elapsed": 0.0, "downed": false, "downed_left": 0.0,
			"revive_ms": 0, "out": false, "last_stand": false, "last_stand_used": false}
	p.upgrades = {}
	p.banished = []
	p.synergies = []
	p.stats = compute_stats_for(p.meta, p.upgrades, p.pact)
	p.run["max_hp"] = float(p.stats.max_hp)
	p.run["hp"] = float(p.stats.max_hp)
	p.run["shield"] = float(p.stats.shield)
	p.run["revives"] = int(p.stats.second_wind)
	p.run["downed"] = false
	p.run["out"] = false
	return p


## Recomputes a remote survivor's stats from their own cards (host side).
func recompute_stats_for(id: int) -> void:
	var p := player(id)
	if p == null or p.id == local_id or p.run.is_empty():
		return
	var s := compute_stats_for(p.meta, p.upgrades, p.pact)
	s.damage = maxf(0.5, float(s.damage) * mod("damage"))
	var old_max := float(p.run.get("max_hp", float(s.max_hp)))
	p.run["max_hp"] = float(s.max_hp)
	if float(s.max_hp) > old_max and float(p.run.get("hp", 0.0)) > 0.0:
		p.run["hp"] = minf(float(s.max_hp), float(p.run.hp) + (float(s.max_hp) - old_max))
	else:
		p.run["hp"] = minf(float(p.run.get("hp", 0.0)), float(s.max_hp))
	p.run["revives"] = maxi(0, int(s.second_wind) + int(p.run.get("bonus_revives", 0)) - int(p.run.get("revives_used", 0)))
	p.stats = s
	p.synergies = _synergies_for(p.upgrades)


## Host: applies a draft result to a remote survivor's build. `pick` is the
## standard LevelUpMenu result ({"type":"card","card":{...}} / skip_heal /
## skip_xp). Returns true when the card was granted.
func apply_upgrade_to(id: int, card: Dictionary) -> bool:
	var p := player(id)
	if p == null or p.id == local_id or card.is_empty():
		return false
	if bool(card.get("special", false)):
		match String(card.get("id", "")):
			"_heal":
				var before := float(p.run.get("hp", 0.0))
				p.run["hp"] = minf(float(p.run.max_hp), before + float(p.run.max_hp) * 0.25)
			"_xp":
				add_coop_xp_pool(float(p.run.get("xp_to_next", 10.0)) * 0.30)
			"_souls":
				p.run["souls_live"] = float(p.run.get("souls_live", 0.0)) + 30.0
		return true
	var id_card := String(card.get("id", ""))
	if id_card.is_empty():
		return false
	if not p.upgrades.has(id_card):
		p.upgrades[id_card] = []
	p.upgrades[id_card].append(card.duplicate(true))
	recompute_stats_for(id)
	return true


## Host: heals a remote survivor (lifesteal, skip-heal).
func heal_player_id(id: int, amount: float) -> void:
	var p := player(id)
	if p == null or p.id == local_id or p.run.is_empty():
		return
	if p.is_downed() or p.is_out():
		return
	var heal := maxf(0.0, amount) * mod("healing") * float(p.stats.get("healing_mult", 1.0))
	p.run["hp"] = minf(float(p.run.max_hp), float(p.run.hp) + heal)


## Host: damage for any survivor, by id. The local survivor goes through
## damage_player() (unchanged solo rules); a remote survivor is resolved here
## with their own armor/DR/shield/Second Wind and downs like anyone else.
func damage_player_id(id: int, raw_amount: float) -> float:
	if not is_run_active():
		return 0.0
	if id == local_id:
		return damage_player(raw_amount)
	var p := player(id)
	if p == null or p.run.is_empty() or p.is_downed() or p.is_out():
		return 0.0
	var s: Dictionary = p.stats
	var after_armor := maxf(Balance.PLAYER_MIN_DAMAGE, raw_amount - float(s.get("armor", 0.0)))
	var amount := after_armor * (1.0 - float(s.get("damage_reduction", 0.0)))
	if float(p.run.get("shield", 0.0)) > 0.0:
		var absorbed := minf(float(p.run.shield), amount)
		p.run["shield"] = float(p.run.shield) - absorbed
		amount -= absorbed
		if amount <= 0.01:
			return 0.0
	p.run["hp"] = float(p.run.hp) - amount
	if float(p.run.hp) <= 0.0:
		if int(p.run.get("revives", 0)) > 0:
			p.run["revives"] = int(p.run.revives) - 1
			p.run["revives_used"] = int(p.run.get("revives_used", 0)) + 1
			p.run["hp"] = float(p.run.max_hp) * 0.5
			return 0.0
		p.run["hp"] = 0.0
		down_player(p)
		if party_wiped():
			player_died.emit()
	return amount


## Shared-xp helper for special cards that grant xp to a remote survivor.
func add_coop_xp_pool(amount: float) -> void:
	if not is_run_active() or amount <= 0.0:
		return
	run["xp"] = float(run.xp) + amount
	var safety := 0
	while float(run.xp) >= float(run.xp_to_next) and safety < 20:
		safety += 1
		run["xp"] = float(run.xp) - float(run.xp_to_next)
		run["level"] = int(run.level) + 1
		run["xp_to_next"] = float(Balance.xp_required(int(run.level)))
	for id2 in player_ids():
		var q := player(id2)
		if q == null or q.is_out():
			continue
		q.run["level"] = int(run.level)
		q.run["xp"] = float(run.xp)
		q.run["xp_to_next"] = float(run.xp_to_next)


## Host: where a survivor stands, so the host's game can resolve revives and
## zombie targeting for a remote survivor. game.gd sets this callable.
var survivor_pos_hook: Callable = Callable()

func survivor_position(id: int) -> Vector2:
	if survivor_pos_hook.is_valid():
		return survivor_pos_hook.call(id)
	return Vector2.ZERO


## Party-wide run values are copied into every survivor's dictionary, so a solo
## read of GameState.run still sees the wave, the timer and the Soul pot.
func _set_party(key: String, value) -> void:
	for p in players.values():
		p.run[key] = value

# ---------------------------------------------------------------------------
# META ACCESS
# ---------------------------------------------------------------------------
func meta() -> Dictionary:
	return SaveManager.data

func souls() -> float:
	return float(SaveManager.data.get("souls", 0.0))

func rebirth_points() -> int:
	return int(SaveManager.data.get("rebirth_points", 0))

func rebirth_count() -> int:
	return int(SaveManager.data.get("rebirth_count", 0))

func highest_wave() -> int:
	return int(SaveManager.data.get("highest_wave", 1))

func total_kills() -> int:
	return int(SaveManager.data.get("total_kills", 0))

func skill_rank(id: String) -> int:
	return int(SaveManager.data.get("skill_ranks", {}).get(id, 0))

func rebirth_rank(id: String) -> int:
	return int(SaveManager.data.get("rebirth_upgrades", {}).get(id, 0))

func skill_cost_multiplier() -> float:
	var reduction := 0.0
	for id in RebirthDatabase.UPGRADES:
		var rank := rebirth_rank(id)
		if rank <= 0:
			continue
		var effects: Dictionary = RebirthDatabase.UPGRADES[id].get("effects", {})
		reduction += float(effects.get("skill_cost_pct", 0.0)) * rank
	return clampf(1.0 - reduction, 0.20, 1.0)

func has_speed5() -> bool:
	return bool(SaveManager.data.unlocked.get("speed5", false)) or rebirth_rank("rb_speed5") > 0

func has_auto_pick() -> bool:
	return bool(SaveManager.data.unlocked.get("auto_pick", false)) or rebirth_rank("rb_auto_pick") > 0

func can_rebirth() -> bool:
	return bool(SaveManager.data.unlocked.get("rebirth", false))

func rebirth_gain() -> int:
	var life_souls := float(SaveManager.data.get("life_souls", 0.0))
	var life_wave := int(SaveManager.data.get("life_best_wave", 1))
	var from_souls := pow(maxf(0.0, life_souls) / Balance.REBIRTH_SOUL_DIVISOR, Balance.REBIRTH_SOUL_POWER)
	var from_wave := float(life_wave) / Balance.REBIRTH_WAVE_DIVISOR
	return maxi(1, int(floor(from_souls + from_wave + Balance.REBIRTH_BASE_POINTS)))

func global_multiplier() -> float:
	return RebirthDatabase.total_multiplier(SaveManager.data.get("rebirth_upgrades", {}))

func add_souls(amount: float) -> void:
	SaveManager.data["souls"] = maxf(0.0, souls() + amount)
	SaveManager.data["total_souls_earned"] = float(SaveManager.data.get("total_souls_earned", 0.0)) + maxf(0.0, amount)
	check_achievements("souls")
	SaveManager.save_game()
	souls_changed.emit(amount, souls())
	meta_changed.emit()

func buy_skill_node(id: String) -> Dictionary:
	var res := buy_skill_nodes(id, 1)
	if bool(res.get("ok", false)):
		return {"ok": true, "reason": "", "cost": res.get("cost", 0), "rank": res.get("rank", 1)}
	return res

## v2.1 bulk buy. `amount` ranks at once, or -1 for "as many as fit, up to
## max rank". The contract, word for word from the roadmap: bulk buy spends
## exactly the sum of the individual costs and never overspends; if Souls run
## out mid-way it buys what it can afford and says so (`bought` < asked).
## A 5x on a 3-rank node buys 3 - the clamp is the node's max rank, not a
## failure. One save, one signal batch, one sound, no matter the count.
func buy_skill_nodes(id: String, amount: int = 1) -> Dictionary:
	var def := SkillTreeDatabase.get_node_data(id)
	if def.is_empty():
		return {"ok": false, "bought": 0, "cost": 0, "rank": 0, "reason": "Unknown node."}
	var rank := skill_rank(id)
	var max_rank := int(def.max_rank)
	if rank >= max_rank:
		return {"ok": false, "bought": 0, "cost": 0, "rank": rank, "reason": "Already maxed."}
	if not SkillTreeDatabase.is_available(id, SaveManager.data.skill_ranks):
		return {"ok": false, "bought": 0, "cost": 0, "rank": rank, "reason": "Buy a connected parent node first."}
	var want := maxi(1, mini(amount if amount > 0 else max_rank - rank, max_rank - rank))
	var cost := 0
	for i in range(want):
		cost += SkillTreeDatabase.rank_cost(id, rank + i, skill_cost_multiplier())
	# Affordability: drop ranks from the top of the stack until the sum fits.
	while want > 0 and float(cost) > souls():
		want -= 1
		cost -= SkillTreeDatabase.rank_cost(id, rank + want, skill_cost_multiplier())
	if want <= 0:
		var need := SkillTreeDatabase.rank_cost(id, rank, skill_cost_multiplier())
		return {"ok": false, "bought": 0, "cost": 0, "rank": rank, "reason": "Need %d Souls." % need}
	SaveManager.data["souls"] = souls() - cost
	SaveManager.data.skill_ranks[id] = rank + want
	if SkillTreeDatabase.NODES[id].get("keystone", false):
		var seen: Array = SaveManager.data.get("keystones_seen", []).duplicate()
		if not id in seen:
			seen.append(id)
			SaveManager.data["keystones_seen"] = seen
	SaveManager.save_game()
	check_achievements("skill")
	souls_changed.emit(-cost, souls())
	meta_changed.emit()
	AudioManager.play("buy")
	return {"ok": true, "bought": want, "cost": cost, "rank": rank + want, "reason": ""}

func buy_rebirth_upgrade(id: String) -> Dictionary:
	var def := RebirthDatabase.get_upgrade(id)
	if def.is_empty():
		return {"ok": false, "reason": "Unknown upgrade."}
	var rank := rebirth_rank(id)
	if rank >= int(def.max_rank):
		return {"ok": false, "reason": "Already maxed."}
	var cost := RebirthDatabase.cost(id, rank)
	if rebirth_points() < cost:
		return {"ok": false, "reason": "Need %d RP." % cost}
	SaveManager.data["rebirth_points"] = rebirth_points() - cost
	if not SaveManager.data.has("rebirth_upgrades"):
		SaveManager.data["rebirth_upgrades"] = {}
	SaveManager.data.rebirth_upgrades[id] = rank + 1
	if id == "rb_speed5":
		SaveManager.data.unlocked["speed5"] = true
	if id == "rb_auto_pick":
		SaveManager.data.unlocked["auto_pick"] = true
	SaveManager.save_game()
	meta_changed.emit()
	AudioManager.play("buy")
	return {"ok": true, "reason": "", "cost": cost, "rank": rank + 1}

func do_rebirth() -> Dictionary:
	if not can_rebirth():
		return {"ok": false, "reason": "Rebirth is still locked."}
	if is_run_active():
		return {"ok": false, "reason": "Finish the current run first."}
	var gain := rebirth_gain()
	SaveManager.data["rebirth_points"] = rebirth_points() + gain
	SaveManager.data["rebirth_count"] = rebirth_count() + 1
	SaveManager.data["souls"] = 0.0
	SaveManager.data["skill_ranks"] = {}
	SaveManager.data["life_souls"] = 0.0
	SaveManager.data["life_best_wave"] = 1
	SaveManager.save_game()
	check_achievements("rebirth")
	meta_changed.emit()
	souls_changed.emit(0.0, 0.0)
	AudioManager.play("legendary")
	return {"ok": true, "gain": gain, "count": rebirth_count()}

# ---------------------------------------------------------------------------
# ACHIEVEMENTS (v1.6)
# ---------------------------------------------------------------------------
func achievements() -> Array:
	return SaveManager.data.get("achievements", []).duplicate()

func achievement_unlocked(id: String) -> bool:
	return id in SaveManager.data.get("achievements", [])

func unlock_achievement(id: String) -> bool:
	var def := AchievementDatabase.get_achievement(id)
	if def.is_empty() or achievement_unlocked(id):
		return false
	var list: Array = SaveManager.data.get("achievements", []).duplicate()
	list.append(id)
	SaveManager.data["achievements"] = list
	SaveManager.save_game()
	achievement_earned.emit(id)
	notification.emit("ACHIEVEMENT: %s" % String(def.get("name", id)), Color("#ffd166"))
	AudioManager.play("levelup", 1.2, -8.0)
	return true

func achievement_progress(id: String) -> Dictionary:
	var def := AchievementDatabase.get_achievement(id)
	if def.is_empty():
		return {"value": 0, "goal": 1, "unlocked": false}
	return {
		"value": mini(_achievement_value(id), int(def.get("goal", 1))),
		"goal": int(def.get("goal", 1)),
		"unlocked": achievement_unlocked(id),
	}

## Event-driven only. Call after kills, wave changes, chests, rebirths and
## purchases; there is no per-frame achievement scan.
func check_achievements(_source: String = "", announce: bool = true) -> Array:
	if SaveManager.data.is_empty():
		return []
	var earned_now: Array = []
	var known: Array = SaveManager.data.get("achievements", [])
	for id in AchievementDatabase.all_ids():
		if id in known:
			continue
		if not _achievement_satisfied(id):
			continue
		earned_now.append(id)
		known.append(id)
	if earned_now.is_empty():
		return []
	SaveManager.data["achievements"] = known
	SaveManager.save_game()
	for id in earned_now:
		achievement_earned.emit(id)
	if not announce:
		return earned_now
	# Same-frame unlocks coalesce into one banner instead of a stack of toasts.
	if earned_now.size() == 1:
		var one := AchievementDatabase.get_achievement(String(earned_now[0]))
		notification.emit("ACHIEVEMENT: %s" % String(one.get("name", earned_now[0])), Color("#ffd166"))
	else:
		var first := AchievementDatabase.get_achievement(String(earned_now[0]))
		notification.emit("%d ACHIEVEMENTS UNLOCKED - %s + %d more" % [
			earned_now.size(), String(first.get("name", earned_now[0])), earned_now.size() - 1], Color("#ffd166"))
	AudioManager.play("levelup", 1.15, -10.0)
	return earned_now

func _backfill_achievements() -> void:
	check_achievements("load", false)

## Keystone history plus an inherited tree: an old save that owns a keystone
## right now counts it without writing a new entry.
func _keystones_seen_count() -> int:
	var seen: Array = SaveManager.data.get("keystones_seen", []).duplicate()
	for k in SkillTreeDatabase.keystone_ids():
		if not k in seen and skill_rank(String(k)) > 0:
			seen.append(k)
	return seen.size()

func base_bestiary_count() -> int:
	var total := 0
	for id in Balance.ZOMBIE_TYPES:
		var def: Dictionary = Balance.ZOMBIE_TYPES[id]
		if String(def.get("event", "")) != "":
			continue
		if enemy_discovered(String(id)):
			total += 1
	return total

func _achievement_satisfied(id: String) -> bool:
	return _achievement_value(id) >= int(AchievementDatabase.get_achievement(id).get("goal", 1))

func _achievement_value(id: String) -> int:
	var wf: Dictionary = SaveManager.data.get("winterfest", {})
	match id:
		"elite_25":
			return int(SaveManager.data.get("total_elites", 0))
		"golden_5":
			return int(SaveManager.data.get("total_golden", 0))
		"boss_first":
			return int(SaveManager.data.get("total_bosses", 0))
		"alpha_down", "warden_down":
			return 1 if String(AchievementDatabase.get_achievement(id).get("boss", "")) in SaveManager.data.get("bosses_seen", []) else 0
		"bellbreaker", "sunless":
			return 1 if String(AchievementDatabase.get_achievement(id).get("boss", "")) in SaveManager.data.get("bosses_seen", []) else 0
		"first_gate":
			return int(SaveManager.data.get("descent", {}).get("gates_taken", 0))
		"act_three":
			return maxi(int(SaveManager.data.get("descent", {}).get("deepest_act", 0)), int(run.get("deepest_act", 0)))
		"descent_cleared":
			return 1 if bool(SaveManager.data.get("descent", {}).get("cleared", false)) else 0
		"threat_three":
			return maxi(0, int(SaveManager.data.get("descent", {}).get("threat_cleared", -1)))
		"threat_six":
			return maxi(0, int(SaveManager.data.get("descent", {}).get("threat_cleared", -1)))
		"contract_collector":
			return (SaveManager.data.get("descent", {}).get("contracts_seen", []) as Array).size()
		"daily_regular":
			return int(SaveManager.data.get("descent", {}).get("daily", {}).get("days", 0))
		"bone_orchard":
			return 1 if bool(SaveManager.data.get("descent", {}).get("bone_orchard_cleared", false)) else 0
		"evo_first", "evo_all":
			return discovered_evolutions().size()
		"synergy_first", "synergy_all":
			return discovered_synergies().size()
		"keystone_first":
			return _keystones_seen_count()
		"wave_10", "wave_20", "wave_30", "wave_40", "wave_60":
			return highest_wave()
		"bestiary_base":
			return base_bestiary_count()
		"event_cards_3", "event_cards_6":
			return event_cards_found().size()
		"event_bosses_both":
			var both := 0
			for bid in ["krampus", "frost_king"]:
				if bid in wf.get("bosses", []):
					both += 1
			return both
		"event_collection":
			return 1 if bool(wf.get("collection_claimed", false)) else 0
	return 0


# ---------------------------------------------------------------------------
# PACTS (v1.6)
# ---------------------------------------------------------------------------
func selected_pact() -> String:
	var id := String(SaveManager.data.get("selected_pact", ""))
	return id if PactDatabase.is_valid(id) else ""

func active_pact() -> String:
	var id := selected_pact()
	if id.is_empty() or not is_run_active() or not pact_available(id):
		return ""
	return id

func pact_available(id: String) -> bool:
	if id.is_empty():
		return true
	if not PactDatabase.is_valid(id):
		return false
	return rebirth_count() >= 1

func set_pact(id: String) -> Dictionary:
	if is_run_active():
		return {"ok": false, "reason": "Finish the run before changing pacts."}
	if not PactDatabase.is_valid(id):
		return {"ok": false, "reason": "Unknown pact."}
	if not pact_available(id):
		return {"ok": false, "reason": "Complete your first rebirth to unlock pacts."}
	SaveManager.data["selected_pact"] = id
	SaveManager.save_game()
	pact_changed.emit(id)
	meta_changed.emit()
	AudioManager.play("ui")
	return {"ok": true, "reason": "", "pact": id}

func _sanitize_pact() -> void:
	var id := String(SaveManager.data.get("selected_pact", ""))
	if not PactDatabase.is_valid(id) or (not id.is_empty() and not pact_available(id)):
		SaveManager.data["selected_pact"] = ""

# ---------------------------------------------------------------------------
# BUILD PRESETS (v1.6)
# ---------------------------------------------------------------------------
func presets() -> Array:
	return SaveManager.data.get("presets", [{}, {}, {}]).duplicate(true)

func active_preset() -> int:
	return int(SaveManager.data.get("active_preset", -1))

func preset_order(slot: int) -> Array:
	var all: Array = presets()
	if slot < 0 or slot >= all.size():
		return []
	var raw = all[slot].get("order", [])
	if typeof(raw) != TYPE_ARRAY:
		return []
	var order: Array = raw
	var out: Array = []
	for id in order:
		if typeof(id) == TYPE_STRING and SkillTreeDatabase.NODES.has(id) and not id in out:
			out.append(id)
	return out

func save_preset(slot: int, order: Array, auto_pick: Array, pact: String) -> Dictionary:
	if is_run_active():
		return {"ok": false, "reason": "FINISH THE RUN FIRST"}
	if slot < 0 or slot >= 3:
		return {"ok": false, "reason": "Preset slot out of range."}
	if not pact.is_empty() and not pact_available(pact):
		return {"ok": false, "reason": "That pact is still locked."}
	var clean_order: Array = []
	for id in order:
		if typeof(id) == TYPE_STRING and SkillTreeDatabase.NODES.has(id) and not id in clean_order:
			clean_order.append(id)
	var clean_picks: Array = []
	for id in auto_pick:
		if typeof(id) == TYPE_STRING and UpgradeDatabase.get_upgrade(id) != {} and not id in clean_picks:
			clean_picks.append(id)
	var all: Array = presets()
	while all.size() < 3:
		all.append({})
	all[slot] = {
		"order": clean_order,
		"auto_pick": clean_picks,
		"pact": pact,
		"saved_version": Balance.GAME_VERSION,
	}
	SaveManager.data["presets"] = all
	SaveManager.data["active_preset"] = slot
	SaveManager.save_game()
	presets_changed.emit()
	AudioManager.play("buy", 1.1, -4.0)
	return {"ok": true, "slot": slot, "reason": ""}

## Clearing only empties the stored plan. Nothing is refunded because nothing
## is ever spent by saving.
func clear_preset(slot: int) -> Dictionary:
	if is_run_active():
		return {"ok": false, "reason": "FINISH THE RUN FIRST"}
	if slot < 0 or slot >= 3:
		return {"ok": false, "reason": "Preset slot out of range."}
	var all: Array = presets()
	while all.size() < 3:
		all.append({})
	all[slot] = {}
	SaveManager.data["presets"] = all
	if active_preset() == slot:
		SaveManager.data["active_preset"] = -1
	SaveManager.save_game()
	presets_changed.emit()
	AudioManager.play("ui", 0.9, -6.0)
	return {"ok": true, "slot": slot, "reason": ""}

## Loading a preset only selects its order. It never buys nodes and never
## spends Souls, so it is safe to try every slot at any time.
func load_preset(slot: int) -> Dictionary:
	if is_run_active():
		return {"ok": false, "reason": "FINISH THE RUN FIRST", "order": []}
	if slot < 0 or slot >= 3:
		return {"ok": false, "reason": "Preset slot out of range.", "order": []}
	var all: Array = presets()
	if slot >= all.size() or not all[slot] is Dictionary or all[slot].is_empty():
		return {"ok": false, "reason": "This preset slot is empty.", "order": []}
	if typeof(all[slot].get("order", [])) != TYPE_ARRAY:
		return {"ok": false, "reason": "This preset slot is corrupt.", "order": []}
	SaveManager.data["active_preset"] = slot
	SaveManager.save_game()
	presets_changed.emit()
	AudioManager.play("ui")
	return {"ok": true, "reason": "", "order": preset_order(slot), "preset": all[slot].duplicate(true)}

# ---------------------------------------------------------------------------
# REBIRTH PREVIEW + KEYSTONE BEHAVIOUR HELPERS (v1.6)
# ---------------------------------------------------------------------------
func rebirth_preview() -> Dictionary:
	var gain := rebirth_gain()
	var life_souls := float(SaveManager.data.get("life_souls", 0.0))
	var life_wave := int(SaveManager.data.get("life_best_wave", 1))
	var wave_part := float(life_wave) / float(Balance.REBIRTH_WAVE_DIVISOR)
	var base_part := wave_part + float(Balance.REBIRTH_BASE_POINTS)
	var need := 0.0
	if gain > 0 and float(Balance.REBIRTH_SOUL_POWER) > 0.0:
		var target := float(gain + 1) - base_part
		need = maxf(0.0, pow(maxf(0.0, target), 1.0 / float(Balance.REBIRTH_SOUL_POWER)) * float(Balance.REBIRTH_SOUL_DIVISOR) - life_souls)
	var pact := selected_pact()
	return {
		"can": can_rebirth(),
		"gain": gain,
		"next_point_souls": need,
		"life_souls": life_souls,
		"life_wave": life_wave,
		"resets": ["All Souls", "Every skill rank", "This life's stats"],
		"keeps": ["Rebirth Points and ranks", "Achievements and unlocks", "Pact choice and presets", "Lifetime statistics"],
		"pact_id": pact,
		"pact_name": String(PactDatabase.get_pact(pact).get("name", "NONE")) if not pact.is_empty() else "NONE",
	}

func has_keystone(id: String) -> bool:
	return skill_rank(id) > 0

func damage_vs_elite_multiplier(is_elite: bool, is_boss: bool) -> float:
	if not is_elite and not is_boss:
		return 1.0
	return 1.20 if has_keystone("o14") else 1.0

func skip_heal_fraction() -> float:
	return float(Balance.SKIP_HEAL_FRACTION) * (1.5 if has_keystone("u14") else 1.0)

func skip_xp_fraction() -> float:
	return float(Balance.SKIP_XP_FRACTION) * (1.5 if has_keystone("u14") else 1.0)

func golden_escape_seconds(base_seconds: float) -> float:
	return (base_seconds + (3.0 if has_keystone("u22") else 0.0)) * mod("golden_escape")

func bloodbound_overheal_cap() -> float:
	return 30.0 if has_keystone("d19") else 0.0

func dynasty_active() -> bool:
	return bool(run.get("dynasty_active", false))

## EXTINCTION: the blast carries half the killing hit, never less than 1.
func extinction_blast_damage(killing_damage: float) -> float:
	return maxf(1.0, killing_damage * 0.5)

func begin_level_draft() -> void:
	if run.is_empty():
		return
	if has_keystone("u24") and int(run.get("drafts_taken", 0)) <= 0:
		run["dynasty_active"] = true

func finish_level_draft() -> void:
	if run.is_empty():
		return
	run["drafts_taken"] = int(run.get("drafts_taken", 0)) + 1
	run["dynasty_active"] = false

func register_chest_opened() -> void:
	SaveManager.data["total_chests"] = int(SaveManager.data.get("total_chests", 0)) + 1
	# v2.1 CROOKED CROWN: the crown skims every chest it touches.
	if has_keystone("c23") and is_run_active():
		add_run_souls(25.0)
	check_achievements("chest")

func register_boss_seen(id: String) -> void:
	if id.is_empty():
		return
	var seen: Array = SaveManager.data.get("bosses_seen", []).duplicate()
	if not id in seen:
		seen.append(id)
		SaveManager.data["bosses_seen"] = seen
		SaveManager.save_game()

func on_wave_cleared(next_wave: int) -> void:
	if run.is_empty():
		return
	flush_damage()
	if has_keystone("d14") and float(stats.get("shield", 0.0)) > 0.0:
		var cap := float(stats.shield)
		var before := float(run.get("shield", 0.0))
		run["shield"] = minf(cap, before + 20.0)
		if float(run.shield) > before + 0.01:
			player_hp_changed.emit(run.hp, run.max_hp, run.shield)
			notification.emit("BASTION: shield restored", Color("#89c2ff"))
	check_achievements("wave")
	var season_id := String(run.get("event", ""))
	if not season_id.is_empty() and Seasonal.has(season_id):
		Seasonal.record_best_wave(season_id, next_wave, String(run.get("biome", "")) == Seasonal.biome(season_id))
		_sync_season_track(season_id)
	if next_wave > 1:
		notification.emit("WAVE %d CLEARED" % (next_wave - 1), Color("#7ee787"))

# ---------------------------------------------------------------------------
# SETTINGS
# ---------------------------------------------------------------------------
func get_setting(key: String, fallback = null):
	return SaveManager.setting(key, fallback)

func set_setting(key: String, value) -> void:
	SaveManager.set_setting(key, value)
	if key == "low_end_mode":
		Engine.max_fps = 0
	settings_changed.emit()

## True when the player picked the low-end preset. Read by every render-side
## budget (draw culling, redraw cadence, entity caps).
func is_low_end() -> bool:
	return bool(get_setting("low_end_mode", false))


func set_low_end_mode(enabled: bool) -> void:
	# One-touch preset for phones, laptops and older GPUs. It deliberately
	# trades visual flourish for a stable frame budget; gameplay is unchanged.
	SaveManager.set_setting("low_end_mode", enabled)
	Engine.max_fps = 0
	settings_changed.emit()

func _apply_fps_cap() -> void:
	# Low-end mode used to clamp the frame rate to 45, which capped a laptop that
	# could hit 60 and made the game feel worse than the hardware allowed. Visual
	# load is now reduced instead, so the cap stays off and V-Sync decides.
	Engine.max_fps = 0

func auto_pick_enabled() -> bool:
	return has_auto_pick() and bool(get_setting("auto_pick", false))

func get_auto_priority() -> Array:
	var raw: Array = get_setting("auto_pick_priority", Balance.DEFAULT_AUTO_PICK_PRIORITY)
	var out: Array = []
	for id in raw:
		if UpgradeDatabase.UPGRADES.has(id) and not (id in out):
			out.append(id)
	for id in UpgradeDatabase.UPGRADES:
		if not (id in out):
			out.append(id)
	return out

func set_auto_priority(priority: Array) -> void:
	set_setting("auto_pick_priority", priority)

# ---------------------------------------------------------------------------
# RUN LIFECYCLE
# ---------------------------------------------------------------------------
## Browser builds cannot pass command-line args. A past `?daily=YYYYMMDD` opens
## that local date as read-only practice; today's date starts the normal Daily.
func _web_daily_arg() -> String:
	var query := String(JavaScriptBridge.eval("window.location.search", true))
	for part in query.trim_prefix("?").split("&", false):
		if part.begins_with("daily="):
			return part.substr(6).uri_decode()
	return ""

## v2.2 CO-OP: a start packet prepared by Net for the host/guest. It carries
## the shared seed, the opening biome and the party roster (id, name, meta,
## pact) so both machines open the same run. Empty outside co-op.
var coop_start: Dictionary = {}

func start_run(force_biome: String = "", p_daily_date: String = "") -> void:
	_finalized = false
	_personal_applied = {}
	# v2.2 co-op: decide who "we" are before the run state is reset — the
	# reset builds the local survivor, so local_id must already be right.
	var coop: Dictionary = coop_start.duplicate(true)
	coop_start = {}
	if coop.is_empty():
		local_id = 1
	else:
		local_id = 1 if coop.get("host", true) else int(coop.get("guest_id", 2))
		if int(coop.get("seed", 0)) > 0:
			seed_locked = true
			run_seed = int(coop.get("seed", 0))
		if not String(coop.get("biome", "")).is_empty():
			force_biome = String(coop.get("biome", ""))
	# A run starts with exactly one survivor. Party tallies, stale survivor
	# dictionaries and a run that was never banked all used to survive a scene
	# reload, so RETRY could begin with the previous run's wave, quota or
	# counters still in place. Every start is a clean slate.
	_reset_run_state()
	# v2.0: a challenge code forces the seed, Threat, Pact and opening biome of
	# the next run, then is consumed. An ordinary run never sees it.
	var code: Dictionary = forced_code
	forced_code = {}
	var code_seed := 0
	if not code.is_empty():
		code_seed = maxi(1, int(code.get("seed", 1)))
		if not String(code.get("biome", "")).is_empty():
			forced_biome = String(code.get("biome", ""))
		var code_pact := String(code.get("pact", ""))
		if not code_pact.is_empty() and pact_available(code_pact):
			SaveManager.data["selected_pact"] = code_pact
	var args := OS.get_cmdline_user_args()
	var daily_arg := p_daily_date
	if daily_arg.is_empty():
		daily_arg = forced_daily_date
		forced_daily_date = ""
	if daily_arg.is_empty():
		var idx := args.find("--daily")
		if idx >= 0 and idx + 1 < args.size() and not String(args[idx + 1]).begins_with("--"):
			daily_arg = String(args[idx + 1])
		for a in args:
			if String(a).begins_with("--daily="):
				daily_arg = String(a).substr(8)
	if daily_arg.is_empty() and OS.has_feature("web"):
		daily_arg = _web_daily_arg()
	daily_date = DailyRun.normalize_date(daily_arg) if not daily_arg.is_empty() else ""
	var wants_daily := false
	for a in args:
		if String(a) == "--daily" or String(a).begins_with("--daily="):
			wants_daily = true
			break
	if daily_date.is_empty() and wants_daily:
		daily_date = DailyRun.today()
	# v1.9.1: a date that has not happened yet is not a Daily. Without this
	# `--daily 2099-01-01` wrote a record under a future date that today's real
	# Daily would then overwrite, and is_past()/is_future() could never agree.
	if not daily_date.is_empty() and DailyRun.is_future(daily_date):
		daily_date = ""
	_daily_practice = not daily_date.is_empty() and DailyRun.is_past(daily_date)
	if not daily_date.is_empty():
		# The date owns the seed; a repeat attempt gets the identical run.
		run_seed = DailyRun.seed_for(daily_date)
	elif code_seed > 0:
		# A challenge code owns the seed. It reproduces the run exactly.
		run_seed = code_seed
	elif not seed_locked:
		# A normal run rolls a fresh seed. Only --seed or a test lock keeps it.
		# The roll comes from a throwaway generator so it cannot consume the
		# global stream that drives cosmetic jitter.
		var seed_roll := RandomNumberGenerator.new()
		seed_roll.randomize()
		run_seed = seed_roll.randi() & 0x7fffffff
		seed_roll = null
	if run_seed == 0:
		run_seed = 1
	sim_rng.seed = run_seed
	draft_rng.seed = run_seed + 1
	var daily_route: Array = DailyRun.route_for(daily_date) if not daily_date.is_empty() else []
	var unlocked_threat := int(SaveManager.data.get("descent", {}).get("threat_unlocked", 0))
	var threat := DailyRun.DAILY_THREAT if not daily_date.is_empty() else clampi(selected_threat, 0, unlocked_threat)
	if daily_date.is_empty() and code_seed > 0:
		# The code's Threat, capped at what this save has actually unlocked.
		threat = clampi(int(code.get("threat", 0)), 0, unlocked_threat)
	if daily_date.is_empty():
		selected_threat = threat
	local_player()      # the run dictionaries below belong to somebody
	var chosen_biome := force_biome
	if chosen_biome.is_empty():
		chosen_biome = forced_biome
	forced_biome = ""
	if chosen_biome.is_empty() and not daily_date.is_empty():
		chosen_biome = String(DescentDatabase.NORMAL_BIOMES[draft_rng.randi_range(0, DescentDatabase.NORMAL_BIOMES.size() - 1)])
	run_upgrades = {}
	banished = []
	active_synergies = []
	run = {
		"active": true,
		"level": 1,
		"xp": 0.0,
		"xp_to_next": float(Balance.xp_required(1)),
		"wave": 1,
		"wave_kills": 0,
		"wave_quota": wave_quota_for(1),
		"kills": 0,
		"bosses": 0,
		"golden": 0,
		"golden_escaped": 0,
		"chests": 0,
		"souls_live": 0.0,
		"damage_dealt": 0.0,
		"damage_by": {},
		"rerolls": 0,
		"banishes": 0,
		"earned_reroll": false,
		"earned_banish": false,
		"revives": 0,
		"revives_used": 0,
		"bonus_revives": 0,
		"hp": 1.0,
		"max_hp": 1.0,
		"shield": 0.0,
		"elapsed": 0.0,
		"start_level": 1,
		"start_wave": 1,
		"biome": chosen_biome if not chosen_biome.is_empty() else Balance.pick_biome(draft_rng.randf(), Seasonal.active_id()),
		"event": Seasonal.active_id(),
		"event_cards_found": [],
		"event_bosses": [],
		"gifts": 0,
		"drafts_taken": 0,
		"dynasty_active": false,
		"elites": 0,
		# v1.9 Descent state.
		"act": 1,
		"threat": threat,
		"contracts": [],
		# v2.5 Endless Cursed Contracts: one active curse, deepest wave taken.
		"cursed_contract": {},
		"cursed_depth": 0,
		"boons": [],
		"gate_index": 0,
		"gate_pending": false,
		"route_rerolls": 0,
		"wild_counter": 0,
		"daily": not daily_date.is_empty(),
		"daily_date": daily_date,
		"daily_route": daily_route.duplicate(true),
		"cleared": false,
		"deepest_act": 1,
		"seed": run_seed,
		"last_stand_used": false,
		"last_stand_available": true,
		"last_stand": false,
	}
	stats = compute_stats()
	active_synergies = _synergies_owned()
	var start_level := int(stats.start_level)
	var start_wave := 1 + int(stats.start_wave_add)
	run["level"] = start_level
	run["start_level"] = start_level
	run["start_wave"] = start_wave
	run["wave"] = start_wave
	run["xp_to_next"] = float(Balance.xp_required(start_level))
	run["xp"] = 0.0
	run["wave_quota"] = wave_quota_for(start_wave)
	run["rerolls"] = int(stats.rerolls)
	run["banishes"] = int(stats.banishes)
	run["revives"] = int(stats.second_wind)
	run["shield"] = float(stats.shield)
	# v2.1 Descent branch: Gate route rerolls are run-scoped, granted at the
	# start and spent at the Gate overlay. Dailies keep their fixed route.
	run["route_rerolls"] = int(stats.get("route_rerolls", 0))
	# Head-start levels silently grant common upgrades so the run starts strong
	# without forcing a stack of menus on the player.
	if start_level > 1:
		for i in range(start_level - 1):
			var card := roll_random_card(0)
			if not card.is_empty():
				_apply_card(card, false)
		stats = compute_stats()
	run["max_hp"] = float(stats.max_hp)
	run["hp"] = float(stats.max_hp)
	if start_level > 1:
		notification.emit("Head start: level %d with %d free upgrades" % [start_level, start_level - 1], Color("#c3f584"))
	AudioManager.play("levelup")
	run_started.emit()
	_daily_begin()
	stats_changed.emit()
	player_hp_changed.emit(run.hp, run.max_hp, run.shield)
	xp_changed.emit(run.xp, run.xp_to_next, run.level)
	wave_changed.emit(run.wave, run.wave_quota)
	souls_changed.emit(0.0, souls())
	if can_rebirth():
		pass
	_check_rebirth_unlock(false)
	if not selected_pact().is_empty() and pact_available(selected_pact()):
		SaveManager.data["pact_runs"] = int(SaveManager.data.get("pact_runs", 0)) + 1
		SaveManager.save_game()
	check_achievements("run_start", false)
	# v2.4 season track: entering the season's own biome marks the first step.
	var season_id := String(run.get("event", ""))
	if not season_id.is_empty() and Seasonal.has(season_id):
		if String(run.get("biome", "")) == Seasonal.biome(season_id):
			Seasonal.mark_entered(season_id)
		_sync_season_track(season_id)

func is_run_active() -> bool:
	return not run.is_empty() and bool(run.get("active", false))


## Wipes everything that belongs to a single run: the survivor list, the party
## tallies the host stated and any run dictionary that is still open. Called by
## start_run(), so a retry or a scene reload can never inherit the old run.
func _reset_run_state() -> void:
	_party_tallies = {}
	_pending_damage = {}
	_pending_total = 0.0
	for id in players.keys():
		var p: RunPlayer = players[id]
		if p != null:
			p.clear_run()
	players.clear()
	_local = null
	local_player()

# ---------------------------------------------------------------------------
# v1.9 DESCENT: modifiers, Gates, Boons, Daily bookkeeping
# ---------------------------------------------------------------------------
func threat_effects() -> Dictionary:
	return DescentDatabase.threat(int(run.get("threat", 0))).get("effects", {})

func contract_effects() -> Dictionary:
	var out: Dictionary = {}
	for id in run.get("contracts", []):
		var c := DescentDatabase.contract(String(id))
		for key in c.get("effects", {}):
			var v := float(c.effects[key])
			if key in ["elite_chance_bonus", "enemy_cap_add", "elite_souls_add", "golden_souls_add"]:
				out[key] = float(out.get(key, 0.0)) + v
			else:
				out[key] = float(out.get(key, 1.0)) * v
	return out

## v2.5: the active Cursed Contract's scaled effects (empty when none is active).
func cursed_effects() -> Dictionary:
	var c = run.get("cursed_contract", {})
	if typeof(c) != TYPE_DICTIONARY:
		return {}
	var effects = c.get("effects", {})
	return effects if typeof(effects) == TYPE_DICTIONARY else {}

## One modifier vocabulary for Threat, Contracts and Cursed Contracts.
## Multipliers start at 1.0; the additive keys start at 0. Values are clamps so
## a save or a future Contract cannot make a run unplayable or a cap negative.
func mod(key: String, default: float = 1.0) -> float:
	var value := default
	var sources: Array = [threat_effects(), contract_effects(), cursed_effects()]
	for source in sources:
		if not source.has(key):
			continue
		var v := float(source[key])
		if key in ["elite_chance_bonus", "enemy_cap_add", "elite_souls_add", "golden_souls_add"]:
			value += v
		else:
			value *= v
	if key in ["enemy_cap_add", "elite_chance_bonus", "elite_souls_add", "golden_souls_add"]:
		return value
	return clampf(value, 0.10, 8.0)

func souls_multiplier() -> float:
	var mult := 1.0
	var tier := int(run.get("threat", 0))
	mult *= 1.0 + float(DescentDatabase.threat(tier).get("souls", 0.0))
	var contracts: Array = run.get("contracts", [])
	for id in contracts:
		mult *= 1.0 + float(DescentDatabase.contract(String(id)).get("souls", 0.0))
	var cursed = run.get("cursed_contract", {})
	if typeof(cursed) == TYPE_DICTIONARY and not cursed.is_empty():
		mult *= 1.0 + float(cursed.get("souls", 0.0))
	# v2.1 Deep Constellation: the Descent branch pays you back for engaging
	# the Descent. Threat pays a flat bonus at Threat 1+, Contracts pay while
	# one is active, and cleared Acts pay per Act (gates passed + the clear).
	# Read from the meta aggregate, so cards, pacts and rebirth never feed it.
	var acts_cleared := int(run.get("gate_index", 0)) + (1 if bool(run.get("cleared", false)) else 0)
	if tier > 0 or not contracts.is_empty() or acts_cleared > 0:
		var meta := meta_effects()
		if tier > 0:
			mult *= 1.0 + float(meta.get("threat_soul_pct", 0.0))
		if not contracts.is_empty():
			mult *= 1.0 + float(meta.get("contract_soul_pct", 0.0))
		if acts_cleared > 0:
			mult *= 1.0 + float(meta.get("act_soul_pct", 0.0)) * float(acts_cleared)
	return mult

func next_daily_gate() -> Dictionary:
	if not bool(run.get("daily", false)):
		return {}
	var index := int(run.get("gate_index", 0))
	var route: Array = run.get("daily_route", [])
	if index < 0 or index >= route.size():
		return {}
	return route[index]

func think_contract_seen(id: String) -> void:
	if id.is_empty():
		return
	var descent: Dictionary = SaveManager.data.get("descent", {})
	var seen: Array = descent.get("contracts_seen", [])
	if id in seen:
		return
	seen.append(id)
	descent["contracts_seen"] = seen
	SaveManager.data["descent"] = descent
	check_achievements("descent", false)
	SaveManager.save_game()

func think_cursed_seen(id: String) -> void:
	if id.is_empty() or not DescentDatabase.CURSED_CONTRACTS.has(id):
		return
	var descent: Dictionary = SaveManager.data.get("descent", {})
	var seen: Array = descent.get("cursed_seen", [])
	if id in seen:
		return
	seen.append(id)
	descent["cursed_seen"] = seen
	SaveManager.data["descent"] = descent
	SaveManager.save_game()

## v2.5: take the Cursed Contract offered at an Endless Gate. One active per
## run: a new curse replaces the old one, and the deepest wave taken is written
## to the save for Records.
func apply_cursed_contract(offer: Dictionary) -> Dictionary:
	if not is_run_active() or offer.is_empty():
		return {}
	var id := String(offer.get("id", ""))
	if not DescentDatabase.CURSED_CONTRACTS.has(id):
		return {}
	var depth := clampi(int(offer.get("depth", 1)), 1, DescentDatabase.CURSED_MAX_DEPTH)
	var wave_taken := maxi(int(offer.get("wave", 0)),
		DescentDatabase.CURSED_DEPTH_START + (depth - 1) * DescentDatabase.CURSED_DEPTH_STEP)
	var scaled := DescentDatabase.cursed_contract(id, depth)
	scaled["wave"] = wave_taken
	scaled["replaces"] = String(offer.get("replaces", ""))
	run["cursed_contract"] = scaled
	run["cursed_depth"] = maxi(int(run.get("cursed_depth", 0)), wave_taken)
	SaveManager.data["cursed_depth"] = maxi(int(SaveManager.data.get("cursed_depth", 0)), wave_taken)
	think_cursed_seen(id)
	stats = compute_stats()
	notification.emit("CURSED CONTRACT: %s D%d - %s" % [String(scaled.name).to_upper(), depth, String(scaled.rule)], Color("#ff8787"))
	AudioManager.play("legendary", 0.7)
	stats_changed.emit()
	meta_changed.emit()
	SaveManager.save_game()
	return scaled

func apply_gate_choice(biome: String, contract_id: String, boon: Dictionary) -> void:
	if not is_run_active():
		return
	if not biome.is_empty():
		run["biome"] = biome
	if not contract_id.is_empty() and not contract_id in run.get("contracts", []):
		run.get("contracts", []).append(contract_id)
		var c := DescentDatabase.contract(contract_id)
		if int(c.get("gate_rerolls", 0)) > 0:
			run["rerolls"] = int(run.get("rerolls", 0)) + int(c.gate_rerolls)
		if int(c.get("gate_revives", 0)) > 0:
			run["bonus_revives"] = int(run.get("bonus_revives", 0)) + int(c.gate_revives)
			run["revives"] = int(run.get("revives", 0)) + int(c.gate_revives)
		if bool(c.get("guaranteed_rare", false)):
			run["rare_gate_pending"] = true
		think_contract_seen(contract_id)
	run["gate_index"] = int(run.get("gate_index", 0)) + 1
	# v2.1 DEEP DELVER: every Gate passed pays the delver's fee.
	if has_keystone("s12"):
		add_run_souls(100.0)
		notification.emit("DEEP DELVER: +100 Souls", Color("#38d9a9"))
	var descent: Dictionary = SaveManager.data.get("descent", {})
	descent["gates_taken"] = int(descent.get("gates_taken", 0)) + 1
	SaveManager.data["descent"] = descent
	run["gate_pending"] = false
	run["act"] = DescentDatabase.act_for_wave(int(run.get("wave", 1)) + 1)
	run["deepest_act"] = maxi(int(run.get("deepest_act", 1)), int(run.act))
	if not boon.is_empty():
		apply_boon(boon)
	if int(run.act) >= 2:
		check_achievements("descent", false)
	_unlock_threats()
	stats = compute_stats()
	run["max_hp"] = float(stats.max_hp)
	run["hp"] = minf(float(run.max_hp), float(run.get("hp", run.max_hp)))
	player_hp_changed.emit(float(run.hp), float(run.max_hp), float(run.shield))
	GameState.meta_changed.emit()
	SaveManager.save_game()

func apply_boon(boon: Dictionary) -> void:
	if not is_run_active() or boon.is_empty():
		return
	var kind := String(boon.get("kind", ""))
	var value := float(boon.get("value", 0.0))
	# v2.1: the Descent branch grows the payout Boons. Count Boons (reroll,
	# banish, revive, card, shield) stay exact - a fraction of a Second Wind
	# is not a thing.
	match kind:
		"souls", "heal", "max_hp":
			value *= 1.0 + float(stats.get("boon_pct", 0.0))
	run.get("boons", []).append(String(boon.get("id", "")))
	match kind:
		"souls":
			run["souls_live"] = float(run.get("souls_live", 0.0)) + value
			notification.emit("BOON: +%d Souls" % int(value), Color("#ffd43b"))
		"heal":
			heal_fraction(value)
			notification.emit("BOON: healed %d%%" % int(value * 100.0), Color("#7ee787"))
		"max_hp":
			run["boon_max_hp"] = float(run.get("boon_max_hp", 0.0)) + value
			stats = compute_stats()
			run["hp"] = minf(float(run.max_hp), float(run.hp) + value)
			player_hp_changed.emit(run.hp, run.max_hp, run.shield)
			notification.emit("BOON: +%d Max HP" % int(value), Color("#ff8787"))
		"reroll":
			run["rerolls"] = int(run.get("rerolls", 0)) + int(value)
			notification.emit("BOON: +%d Reroll" % int(value), Color("#89c2ff"))
		"banish":
			run["banishes"] = int(run.get("banishes", 0)) + int(value)
			notification.emit("BOON: +%d Banish" % int(value), Color("#b197fc"))
		"revive":
			run["bonus_revives"] = int(run.get("bonus_revives", 0)) + int(value)
			run["revives"] = int(run.get("revives", 0)) + int(value)
			notification.emit("BOON: +%d Second Wind" % int(value), Color("#ffe066"))
		"shield":
			run["shield"] = float(stats.get("shield", 0.0))
			player_hp_changed.emit(run.hp, run.max_hp, run.shield)
			notification.emit("BOON: full shield", Color("#74c0fc"))
		"card":
			# v1.9.1: a card Boon is a DRAFT, not a silent roll. The old code
			# rolled a card here, applied it and moved on, so a "Free Rare Card"
			# Boon never showed a card screen - the card simply appeared in the
			# build. This only reports the rarity; the world turns it into a real
			# draft (Game._claim_boon_card -> Game._queue_free_cards) and clears
			# the report when it inspects it. Never write a flag here: apply_boon
			# also runs for every other Boon kind, so a write would leak the last
			# card's rarity into the next Gate's heals and Souls.
			var label := String(boon.get("name", "Free Card (rarity %d)" % int(value)))
			notification.emit("BOON: %s - draft it now" % label, Color("#b197fc"))
	stats_changed.emit()

## Called by the world when the Act boss falls. The Gate itself is opened by the
## wave-clear path, never from the death handler.
func mark_gate_pending() -> void:
	if not is_run_active():
		return
	run["gate_pending"] = true

func clear_pending_gate() -> void:
	run["gate_pending"] = false

func mark_cleared(results: Dictionary) -> void:
	if not is_run_active():
		return
	run["cleared"] = true
	var descent: Dictionary = SaveManager.data.get("descent", {})
	descent["cleared"] = true
	descent["clears"] = int(descent.get("clears", 0)) + 1
	descent["deepest_act"] = maxi(int(descent.get("deepest_act", 0)), 4)
	if String(run.get("biome", "")) == "bone_orchard":
		descent["bone_orchard_cleared"] = true
	var tier := int(run.get("threat", 0))
	descent["threat_cleared"] = maxi(int(descent.get("threat_cleared", -1)), tier)
	var titles: Array = descent.get("titles", [])
	for title in _titles_for_clear(tier):
		if not title in titles:
			titles.append(title)
	descent["titles"] = titles
	SaveManager.data["descent"] = descent
	_unlock_threats()
	check_achievements("descent", false)
	SaveManager.save_game()
	descent_cleared.emit(results)

func _titles_for_clear(tier: int) -> Array:
	var out: Array = ["bellbreaker", "sunless"]
	if tier >= 5:
		out.append("bell_march")
	if tier >= 10:
		out.append("nightfall")
	return out

func _unlock_threats() -> void:
	var descent: Dictionary = SaveManager.data.get("descent", {})
	var unlocked := int(descent.get("threat_unlocked", 0))
	var deepest := int(run.get("deepest_act", 1)) if not run.is_empty() else 0
	if deepest >= 2 and unlocked < 1:
		descent["threat_unlocked"] = 1
	if bool(run.get("cleared", false)):
		var tier := int(run.get("threat", 0))
		if tier >= int(descent.get("threat_cleared", -1)):
			descent["threat_cleared"] = tier
			descent["threat_unlocked"] = mini(10, maxi(int(descent.get("threat_unlocked", 0)), tier + 1))
	descent["deepest_act"] = maxi(int(descent.get("deepest_act", 0)), deepest)
	SaveManager.data["descent"] = descent

func _daily_begin() -> void:
	if daily_date.is_empty() or _daily_practice:
		return
	var descent: Dictionary = SaveManager.data.get("descent", {})
	var daily: Dictionary = descent.get("daily", {})
	# v1.9.1: the record belongs to the date the Daily was rolled from, not to
	# whatever date the clock reads when the run ends. A Daily started at 23:58
	# UTC used to be counted against tomorrow, so its result could never pay.
	var day := daily_date
	if String(daily.get("date", "")) != day:
		daily["date"] = day
		daily["seed"] = DailyRun.seed_for(day)
		daily["attempts"] = 0
		daily["best_wave"] = 0
		daily["best_act"] = 0
		daily["best_souls"] = 0
		daily["best_cleared"] = false
		daily["banked"] = false
	daily["attempts"] = int(daily.get("attempts", 0)) + 1
	daily["total_attempts"] = int(daily.get("total_attempts", 0)) + 1
	if String(daily.get("last_day", "")) != day:
		daily["days"] = int(daily.get("days", 0)) + 1
		daily["last_day"] = day
	daily["build"] = Balance.GAME_VERSION
	descent["daily"] = daily
	SaveManager.data["descent"] = descent
	SaveManager.save_game()

func daily_record() -> Dictionary:
	return SaveManager.data.get("descent", {}).get("daily", {})

## Updates today's best and reports whether this attempt is the one allowed to
## bank Souls. Past-date practice writes nothing at all.
func _daily_finish(results: Dictionary) -> bool:
	if daily_date.is_empty() or _daily_practice:
		return false
	var descent: Dictionary = SaveManager.data.get("descent", {})
	var daily: Dictionary = descent.get("daily", {})
	# v1.9.1: the attempt pays under the date it was dealt. A run that began
	# before the UTC rollover still finished that date's Daily, and _daily_begin()
	# has already written it; it must not be refused because the clock moved on
	# mid-run. The next date's real Daily re-opens the record in _daily_begin(),
	# which is what keeps "one bank per day" true.
	if String(daily.get("date", "")) != daily_date:
		return false
	var paid := not bool(daily.get("banked", false))
	daily["date"] = daily_date
	daily["seed"] = DailyRun.seed_for(daily_date)
	daily["best_wave"] = maxi(int(daily.get("best_wave", 0)), int(results.get("wave", 1)))
	daily["best_act"] = maxi(int(daily.get("best_act", 0)), int(results.get("act", 1)))
	daily["best_souls"] = maxi(int(daily.get("best_souls", 0)), int(results.get("total", 0)))
	daily["best_cleared"] = bool(daily.get("best_cleared", false)) or bool(results.get("cleared", false))
	daily["banked"] = bool(daily.get("banked", false)) or paid
	daily["build"] = Balance.GAME_VERSION
	descent["daily"] = daily
	SaveManager.data["descent"] = descent
	return paid

func is_daily_practice() -> bool:
	return _daily_practice

## The ONE place a wave's kill quota is decided. The HUD, the pause menu, the
## results screen and the wave-clear check all read run.wave_quota, so anything
## that computed it separately (Game._setup_wave used the party-scaled quota
## while set_wave wrote the solo one) could leave the wave number and the
## "N / M KILLS" tracker describing two different waves.
func wave_quota_for(w: int) -> int:
	return Balance.party_wave_quota(maxi(1, w), Balance.party_size())


func set_wave(w: int) -> void:
	if run.is_empty():
		return
	# A wave is a fresh start for its quota: whatever the previous wave had
	# counted (including a boss killed after the quota) does not carry over.
	# Written through the facade so every survivor in the party agrees.
	run["wave_kills"] = 0
	if w > int(run.get("wave", 1)):
		on_wave_cleared(w)
	_set_party("wave", w)
	_set_party("wave_kills", 0)
	_set_party("wave_quota", wave_quota_for(w))
	if w > int(SaveManager.data.get("highest_wave", 1)):
		SaveManager.data["highest_wave"] = w
	if w > int(SaveManager.data.get("life_best_wave", 1)):
		SaveManager.data["life_best_wave"] = w
	if w >= Balance.REBIRTH_MIN_WAVE:
		_check_rebirth_unlock(true)
	wave_changed.emit(w, int(run.wave_quota))
	stats_changed.emit()

func _check_rebirth_unlock(announce: bool) -> void:
	if can_rebirth():
		return
	if int(SaveManager.data.get("highest_wave", 1)) < Balance.REBIRTH_MIN_WAVE:
		return
	SaveManager.data.unlocked["rebirth"] = true
	SaveManager.save_game()
	rebirth_unlocked.emit()
	if announce:
		notification.emit("REBIRTH UNLOCKED - reach the main menu to prestige", Color("#ffd43b"))
		AudioManager.play("legendary")

## `by_id` is the survivor whose shot landed, 0 meaning "the machine that
## simulated it". Party counters always rise - a kill is a kill and everyone
## fought for it - but the *save* totals belong to one person. In a party the
## host simulates every kill, so without this it would bank the whole party's
## history into its own save and everyone else would bank nothing.
func register_kill(type: String, elite: bool, boss: bool, golden: bool, by_id: int = 0) -> void:
	if run.is_empty():
		return
	run["kills"] = int(run.kills) + 1
	run["wave_kills"] = int(run.wave_kills) + 1
	if elite and not boss:
		run["elites"] = int(run.get("elites", 0)) + 1
	if boss:
		run["bosses"] = int(run.bosses) + 1
	if golden:
		run["golden"] = int(run.golden) + 1
	# v2.2 co-op: per-survivor credit, so the guest's own kills can be told to
	# the guest's save when the run ends (the host simulated them).
	if by_id > 0 and by_id != local_id and players.has(by_id):
		var kp: RunPlayer = players[by_id]
		kp.run["coop_kills"] = int(kp.run.get("coop_kills", 0)) + 1
		if elite and not boss:
			kp.run["coop_elites"] = int(kp.run.get("coop_elites", 0)) + 1
		if boss:
			kp.run["coop_bosses"] = int(kp.run.get("coop_bosses", 0)) + 1
		if golden:
			kp.run["coop_golden"] = int(kp.run.get("coop_golden", 0)) + 1
	if not _kill_credits_local(by_id):
		stats_changed.emit()
		return
	SaveManager.data["total_kills"] = int(SaveManager.data.get("total_kills", 0)) + 1
	if elite and not boss:
		SaveManager.data["total_elites"] = int(SaveManager.data.get("total_elites", 0)) + 1
	if boss:
		SaveManager.data["total_bosses"] = int(SaveManager.data.get("total_bosses", 0)) + 1
	if golden:
		SaveManager.data["total_golden"] = int(SaveManager.data.get("total_golden", 0)) + 1
	check_achievements("kill")
	stats_changed.emit()

## A kill counts toward the local save only when the local survivor earned it.
## Id 0 is the simulating machine, which is the local survivor in solo play and
## on the host's own shots.
func _kill_credits_local(by_id: int) -> bool:
	if by_id <= 0:
		return true
	return by_id == local_id


func register_golden_escape() -> void:
	if run.is_empty():
		return
	run["golden_escaped"] = int(run.golden_escaped) + 1

func grant_wave_draft_rewards(w: int) -> void:
	if run.is_empty():
		return
	if w >= 5 and not bool(run.get("earned_reroll", false)):
		run["earned_reroll"] = true
		run["rerolls"] = int(run.get("rerolls", 0)) + 1
		stats_changed.emit()
		notification.emit("DRAFT AGENCY: +1 reroll earned - press R during a draft", Color("#7ee787"))
		AudioManager.play("levelup")
	if w >= 10 and not bool(run.get("earned_banish", false)):
		run["earned_banish"] = true
		run["banishes"] = int(run.get("banishes", 0)) + 1
		stats_changed.emit()
		notification.emit("DRAFT AGENCY: +1 banish earned - press B during a draft", Color("#ff8787"))
		AudioManager.play("levelup")

func add_run_souls(amount: float) -> void:
	if run.is_empty() or amount <= 0:
		return
	var gain := amount * float(stats.get("soul_gain", 1.0))
	run["souls_live"] = float(run.souls_live) + gain
	souls_changed.emit(gain, souls())
	stats_changed.emit()

## Damage arrives thousands of times per second in a big wave, so hits are
## tallied in locals and folded into the run dictionaries once per frame.
func record_damage(source: String, amount: float) -> void:
	if run.is_empty() or amount <= 0.0:
		return
	var key := source if not source.is_empty() else "bullet"
	_pending_damage[key] = float(_pending_damage.get(key, 0.0)) + amount
	_pending_total += amount

func flush_damage() -> void:
	if _pending_total <= 0.0:
		return
	if run.is_empty():
		_pending_damage.clear()
		_pending_total = 0.0
		return
	run["damage_dealt"] = float(run.get("damage_dealt", 0.0)) + _pending_total
	var by: Dictionary = run.get("damage_by", {})
	for key in _pending_damage:
		by[key] = float(by.get(key, 0.0)) + float(_pending_damage[key])
	run["damage_by"] = by
	_pending_damage.clear()
	_pending_total = 0.0

## v1.8 S4: shared XP.
##
## In a party the run has ONE xp bar. The team kills a zombie together and the
## team levels together - per-player xp would mean four different level curves
## in one run, and a player who joined the fight late would watch everyone else
## draft while they did nothing.
##
## What differs per player is the PICK: one level-up gives every survivor a
## card of their own. That is what makes a party a party - four builds growing
## side by side instead of four copies of the host's build.
##
## The level lives on the run (party-wide); only upgrades are per player.
func add_party_xp(amount: float) -> void:
	if not is_run_active() or amount <= 0.0:
		return
	var gain := amount * float(stats.get("xp_gain", 1.0)) * mod("xp_gain")
	run["xp"] = float(run.xp) + gain
	var levels := 0
	var safety := 0
	while float(run.xp) >= float(run.xp_to_next) and safety < 200:
		safety += 1
		run["xp"] = float(run.xp) - float(run.xp_to_next)
		run["level"] = int(run.level) + 1
		run["xp_to_next"] = float(Balance.xp_required(int(run.level)))
		levels += 1
	# Everybody levels together: give each survivor the same level...
	for id2 in player_ids():
		var p := player(id2)
		if p == null or p.is_out():
			continue
		p.run["level"] = int(run.level)
		p.run["xp"] = float(run.xp)
		p.run["xp_to_next"] = float(run.xp_to_next)
	# ...and one draft per level, not one per survivor: two survivors
	# levelling together share one draft beat, and the host hands the guest
	# its own three cards through Net. In solo play this still emits once.
	for i in maxi(1, levels):
		level_up.emit(int(run.level))
	if levels > 0:
		AudioManager.play("levelup")
	xp_changed.emit(float(run.xp), float(run.xp_to_next), int(run.level))

func add_xp(amount: float) -> void:
	if not is_run_active() or amount <= 0.0:
		return
	var gain := amount * float(stats.get("xp_gain", 1.0)) * mod("xp_gain")
	run["xp"] = float(run.xp) + gain
	var safety := 0
	while float(run.xp) >= float(run.xp_to_next) and safety < 200:
		safety += 1
		run["xp"] = float(run.xp) - float(run.xp_to_next)
		run["level"] = int(run.level) + 1
		run["xp_to_next"] = float(Balance.xp_required(int(run.level)))
		level_up.emit(int(run.level))
		AudioManager.play("levelup")
	xp_changed.emit(float(run.xp), float(run.xp_to_next), int(run.level))

func heal_player(amount: float, apply_mult: bool = true) -> void:
	if run.is_empty():
		return
	var heal := maxf(0.0, amount)
	if apply_mult:
		heal *= mod("healing") * float(stats.get("healing_mult", 1.0))
	if heal <= 0.0:
		return
	var before := float(run.hp)
	run["hp"] = minf(float(run.max_hp), before + heal)
	var overheal := maxf(0.0, before + heal - float(run.max_hp))
	if overheal > 0.0 and has_keystone("d19"):
		var cap := float(stats.get("shield", 0.0)) + bloodbound_overheal_cap()
		if float(run.shield) < cap:
			run["shield"] = minf(cap, float(run.shield) + overheal)
	player_hp_changed.emit(run.hp, run.max_hp, run.shield)

func heal_fraction(fraction: float) -> void:
	heal_player(float(run.max_hp) * fraction)

func damage_player(raw_amount: float) -> float:
	if not is_run_active():
		return 0.0
	# A downed survivor is not a punching bag: hits land on them already at 0
	# hp, and only the bleed-out clock decides what happens next.
	if local_player().is_downed() or local_player().is_out():
		return 0.0
	var after_armor := maxf(Balance.PLAYER_MIN_DAMAGE, raw_amount - float(stats.armor))
	var amount := after_armor * (1.0 - float(stats.damage_reduction))
	var shield_before := float(run.shield)
	if float(run.shield) > 0.0:
		var absorbed := minf(float(run.shield), amount)
		run["shield"] = float(run.shield) - absorbed
		amount -= absorbed
		if amount <= 0.01:
			player_hp_changed.emit(run.hp, run.max_hp, run.shield)
			AudioManager.play("shield")
			return 0.0
	if shield_before > 0.0 and float(run.shield) <= 0.0 and has_keystone("d24") and _fortress_cooldown <= 0.0:
		_fortress_cooldown = 0.75
		shield_broken.emit()
	run["hp"] = float(run.hp) - amount
	player_hp_changed.emit(run.hp, run.max_hp, run.shield)
	if float(run.hp) <= 0.0:
		if int(run.revives) > 0:
			run["revives"] = int(run.revives) - 1
			run["revives_used"] = int(run.revives_used) + 1
			run["hp"] = float(run.max_hp) * 0.5
			player_hp_changed.emit(run.hp, run.max_hp, run.shield)
			second_wind_used.emit(int(run.revives))
			notification.emit("SECOND WIND! Revived with 50% HP", Color("#ffe066"))
			AudioManager.play("revive")
			return 0.0
		# v1.8 S4: this used to be the end of the run. Now it is the end of
		# this survivor's turn standing up; the run continues for the party,
		# and GameState.player_died only fires when NOBODY is left.
		run["hp"] = 0.0
		var here := player(local_id)
		if here == null:
			here = local_player()
		down_player(here)
		if player_ids().size() == 1 and here != null:
			var can_stand := not bool(here.run.get("last_stand_used", false))
			if can_stand:
				here.run["last_stand"] = true
				here.run["downed_left"] = Balance.LAST_STAND_SECONDS
				last_stand_prompt.emit(Balance.LAST_STAND_SECONDS)
				notification.emit("LAST STAND - SPACE / TAP TO GET UP", Color("#ffe066"))
			else:
				here.run["downed_left"] = Balance.SOLO_FAILED_STAND_SECONDS
		if party_wiped():
			player_died.emit()
	return amount


## Solo only. Consumes the one Last Stand, returns at 30% HP, and leaves the
## world invulnerable for two seconds (the game applies that to the body).
##
## It raises `player_revived` as well as its own signal. The body carries a
## second `downed` flag of its own and only clears it on that signal, so a Last
## Stand that did not raise it left the survivor back in the run while the body
## still believed it was on the floor: no movement, no firing, and - because the
## invincibility timer only ticks while the body is upright - a timer that never
## ran down. That is a survivor who can no longer be hurt, which is a run that
## can no longer end.
func activate_last_stand() -> bool:
	var p := local_player()
	if p == null or not is_run_active() or not p.is_downed():
		return false
	if not bool(p.run.get("last_stand", false)) or bool(p.run.get("last_stand_used", false)):
		return false
	p.run["last_stand_used"] = true
	p.run["last_stand_available"] = false
	p.run["last_stand"] = false
	p.run["downed"] = false
	p.run["downed_left"] = 0.0
	p.run["revive_ms"] = 0
	p.run["hp"] = maxf(1.0, float(p.run.get("max_hp", 1.0)) * Balance.LAST_STAND_HP_FRACTION)
	player_hp_changed.emit(p.run.hp, p.run.max_hp, p.run.shield)
	player_revived.emit(p.id)
	last_stand_activated.emit()
	notification.emit("LAST STAND - you are back up", Color("#7ee787"))
	AudioManager.play("revive")
	return true


## Puts a survivor on the floor instead of ending the run at once.
##
## They stay in the party at 0 hp on the bleed-out clock. A teammate standing in
## reach for REVIVE_MS brings them back; when the clock runs out out_player()
## takes them out for good, and only a wipe ends the run.
func down_player(p: RunPlayer) -> void:
	if p == null or p.run.is_empty() or p.is_downed() or p.is_out():
		return
	p.run["downed"] = true
	p.run["hp"] = 0.0
	p.run["downed_left"] = BLEED_OUT_S
	p.run["revive_ms"] = 0
	player_downed.emit(p.id)
	player_hp_changed.emit(float(p.run.hp), float(p.run.max_hp), float(p.run.shield))
	if p.is_local:
		notification.emit("YOU ARE DOWN - BLEEDING OUT", Color("#ff6b6b"))
	AudioManager.play("death", 0.6)


func revive_player(p: RunPlayer) -> void:
	if p == null or not p.is_downed():
		return
	p.run["downed"] = false
	p.run["downed_left"] = 0.0
	p.run["revive_ms"] = 0
	p.run["hp"] = maxf(1.0, float(p.run.max_hp) * REVIVE_HP_FRACTION)
	player_hp_changed.emit(p.run.hp, p.run.max_hp, p.run.shield)
	player_revived.emit(p.id)
	notification.emit("%s IS BACK UP" % String(p.display_name).to_upper(), Color("#7ee787"))
	AudioManager.play("revive")


func out_player(p: RunPlayer) -> void:
	if p == null or p.run.is_empty() or p.is_out():
		return
	p.run["downed"] = false
	p.run["downed_left"] = 0.0
	p.run["revive_ms"] = 0
	p.run["out"] = true
	player_out.emit(p.id)
	AudioManager.play("death", 0.5)
	# The wipe check belongs HERE, not only on the damage path: a survivor can
	# reach "out" by bleeding out, which never passes through damage_player.
	# --smokedeath caught exactly that - the party was wiped and the run kept
	# going because nothing ever asked.
	if party_wiped():
		player_died.emit()


## Advances every downed survivor's clock. Called once per frame by the host.
## Returns the ids that bled out this tick, so the caller can check for a wipe.
func tick_downed(delta: float) -> Array:
	var bled: Array = []
	for id in player_ids():
		var p: RunPlayer = player(id)
		if p == null or not p.is_downed():
			continue
		p.run["downed_left"] = maxf(0.0, float(p.run.downed_left) - delta)
		if float(p.run.downed_left) <= 0.0:
			out_player(p)
			bled.append(id)
	return bled


## True when every survivor is out. An empty party counts as wiped: the run
## has nobody left to play.
## True when nobody who is still *playing* can carry the run.
## A held survivor does not block a wipe: nobody is playing them, and letting
## a disconnected teammate pin the run open would mean the party could never
## lose. They are still in the party, just not in the fight.
func party_wiped() -> bool:
	for id in player_ids():
		var p: RunPlayer = player(id)
		if p == null or p.disconnected:
			continue
		if not p.is_out():
			return false
	return true

func add_revive_charge() -> void:
	pass

func use_reroll() -> bool:
	if run.is_empty() or int(run.get("rerolls", 0)) <= 0:
		return false
	run["rerolls"] = int(run.rerolls) - 1
	AudioManager.play("reroll")
	return true

func use_banish() -> bool:
	if run.is_empty() or int(run.get("banishes", 0)) <= 0:
		return false
	run["banishes"] = int(run.banishes) - 1
	return true

func add_banished(id: String) -> void:
	if not (id in banished):
		banished.append(id)

func card_stacks(id: String) -> int:
	return stack_count_in(run_upgrades, id)


## Same count against an arbitrary card set, so the host can price a remote
## survivor's cards without touching the local run.
func stack_count_in(upgrades_by_id: Dictionary, id: String) -> int:
	var cards = upgrades_by_id.get(id, [])
	return cards.size() if cards is Array else 0

func has_upgrade(id: String) -> bool:
	return card_stacks(id) > 0

func roll_random_card(rarity: int = -1) -> Dictionary:
	var eligible := UpgradeDatabase.eligible_ids(banished, _stack_counts(), rarity)
	if eligible.is_empty():
		return {}
	var id: String = UpgradeDatabase.pick_weighted(eligible, draft_rng)
	var r: int = rarity
	if r < 0:
		r = UpgradeDatabase.roll_rarity(float(stats.get("luck", 0.0)), false, draft_rng)
	return UpgradeDatabase.make_card(id, r, card_stacks(id))

func grant_upgrade(card: Dictionary) -> void:
	if card.is_empty() or bool(card.get("special", false)):
		return
	_apply_card(card, true)
	stats_changed.emit()
	upgrade_added.emit(card)

func _apply_card(card: Dictionary, announce_synergy: bool) -> void:
	var id: String = card.get("id", "")
	if id.is_empty():
		return
	var before: Array = _synergies_owned()
	if not run_upgrades.has(id):
		run_upgrades[id] = []
	run_upgrades[id].append(card.duplicate(true))
	stats = compute_stats()
	var after: Array = _synergies_owned()
	active_synergies = after
	for sid in after:
		if not (sid in before):
			var syn := _get_synergy(sid)
			if not syn.is_empty():
				notification.emit("SYNERGY: %s - %s" % [syn.name, syn.desc], Color("#ffd43b"))
				AudioManager.play("legendary")
				var found = SaveManager.data.get("discovered_synergies", [])
				if not (sid in found):
					found.append(sid)
					SaveManager.data["discovered_synergies"] = found
					SaveManager.save_game()
	if bool(card.get("evolution", false)):
		var evolutions = SaveManager.data.get("discovered_evolutions", [])
		if not (id in evolutions):
			evolutions.append(id)
			SaveManager.data["discovered_evolutions"] = evolutions
			SaveManager.save_game()
		notification.emit("EVOLUTION: %s" % String(card.get("name", id)), Color("#ffb86b"))
		AudioManager.play("legendary")
	var ev := String(card.get("event", ""))
	if not ev.is_empty() and Seasonal.has(ev):
		_track_event_card(ev, id, String(card.get("name", id)))
	if announce_synergy:
		pass

## v2.4 season framework: one tracker for every season. Winterfest keeps its
## legacy `event_cards_found` list; newer seasons keep `cards` in their block.
func _track_event_card(season_id: String, id: String, display_name: String) -> void:
	if not run.is_empty():
		var in_run = run.get("event_cards_found", [])
		if not (id in in_run):
			in_run.append(id)
			run["event_cards_found"] = in_run
	if not Seasonal.add_card_found(season_id, id):
		return
	SaveManager.save_game()
	check_achievements("event_card")
	var s := Seasonal.season(season_id)
	var theme: Dictionary = s.get("theme", {})
	notification.emit(String(s.get("card_notification", "EVENT CARD: %s")) % display_name,
		theme.get("ice", Color("#9be7ff")))
	AudioManager.play("chest", 1.15, -2.0)
	_check_event_collection_reward(season_id)
	_sync_season_track(season_id)

func _check_event_collection_reward(season_id: String) -> void:
	var s := Seasonal.season(season_id)
	if s.is_empty() or Seasonal.collection_claimed(season_id):
		return
	var found := Seasonal.cards_found(season_id)
	var target := int(s.get("collection_target", 3))
	if found.size() < target:
		return
	Seasonal.claim_collection(season_id)
	SaveManager.save_game()
	var reward := float(s.get("collection_reward", 120.0))
	if is_run_active():
		add_run_souls(reward)
	notification.emit(String(s.get("collection_notification", "EVENT COLLECTION: %d cards found - +%d Souls!" % [target, int(reward)])), Color("#ffd166"))
	AudioManager.play("legendary")

func record_event_boss(type_id: String) -> void:
	var def: Dictionary = Balance.ZOMBIE_TYPES.get(type_id, {})
	var season_id := String(def.get("event", ""))
	if season_id.is_empty() or not Seasonal.has(season_id):
		return
	var s := Seasonal.season(season_id)
	var first := Seasonal.record_boss(season_id, type_id)
	if first:
		SaveManager.save_game()
		check_achievements("event_boss")
	if not run.is_empty():
		var in_run = run.get("event_bosses", [])
		if not (type_id in in_run):
			in_run.append(type_id)
			run["event_bosses"] = in_run
	if first:
		add_run_souls(float(s.get("boss_reward", 80.0)))
		notification.emit(String(s.get("boss_notification", "EVENT BOSS: %s")) % type_id.capitalize(), Color("#ffd166"))
		AudioManager.play("legendary")
	_sync_season_track(season_id)

func record_event_gift(season_id: String) -> void:
	check_achievements("gift")
	if run.is_empty():
		return
	run["gifts"] = int(run.get("gifts", 0)) + 1
	Seasonal.record_gift(season_id)
	_sync_season_track(season_id)

func record_winter_gift() -> void:
	record_event_gift(Seasonal.WINTERFEST)

## v2.4 season track: pay newly completed steps once, then the badge + title
## once the whole track is done. Rewards are Souls only - never stats.
func _sync_season_track(season_id: String) -> void:
	if season_id.is_empty() or not Seasonal.has(season_id):
		return
	var res := Seasonal.sync_track(season_id)
	var s := Seasonal.season(season_id)
	var season_name := String(s.get("name", season_id)).to_upper()
	for step in res.get("new_steps", []):
		var souls := float(step.get("souls", 0.0))
		if souls > 0.0:
			if is_run_active():
				add_run_souls(souls)
			else:
				SaveManager.data["souls"] = souls() + souls
				SaveManager.save_game()
		notification.emit("%s: %s  +%d Souls" % [season_name, String(step.get("label", "")), int(souls)], Color("#ffd166"))
		AudioManager.play("levelup", 1.1, -8.0)
	if bool(res.get("just_completed", false)) and Seasonal.claim_track(season_id):
		SaveManager.save_game()
		var bonus := float(s.get("track_reward", 0.0))
		if bonus > 0.0:
			if is_run_active():
				add_run_souls(bonus)
			else:
				SaveManager.data["souls"] = souls() + bonus
				SaveManager.save_game()
		notification.emit(String(s.get("track_notification", "%s TRACK COMPLETE!" % season_name)), Color("#ffd166"))
		AudioManager.play("legendary")

func event_cards_found() -> Array:
	return SaveManager.data.get("event_cards_found", [])

func season_cards_found(season_id: String) -> Array:
	return Seasonal.cards_found(season_id)

func season_data(season_id: String) -> Dictionary:
	return Seasonal.block(season_id)

func winterfest_data() -> Dictionary:
	return SaveManager.data.get("winterfest", {})

# ---------------------------------------------------------------------------
# STAT COMPUTATION
# ---------------------------------------------------------------------------
func _empty_accum() -> Dictionary:
	var acc: Dictionary = {}
	for key in ACCUM_KEYS:
		acc[key] = 0.0
	return acc

func _add_effects(acc: Dictionary, effects: Dictionary, multiplier: float = 1.0) -> void:
	for key in effects:
		if not acc.has(key):
			acc[key] = 0.0
		acc[key] = float(acc[key]) + float(effects[key]) * multiplier

func meta_effects() -> Dictionary:
	var acc := _empty_accum()
	for id in SaveManager.data.get("skill_ranks", {}):
		var rank := skill_rank(id)
		if rank <= 0:
			continue
		var def := SkillTreeDatabase.get_node_data(id)
		if def.is_empty():
			continue
		_add_effects(acc, def.get("effects", {}), float(rank))
	for id in SaveManager.data.get("rebirth_upgrades", {}):
		var rank := rebirth_rank(id)
		if rank <= 0:
			continue
		var def := RebirthDatabase.get_upgrade(id)
		if def.is_empty():
			continue
		_add_effects(acc, def.get("effects", {}), float(rank))
	return acc

## Stats for the local survivor, with the mid-run HP correction applied.
func compute_stats() -> Dictionary:
	var s := compute_stats_for(meta_effects(), run_upgrades, active_pact())
	# v1.9 run modifiers apply after cards and meta, so a Threat or Contract
	# multiplier is legible on the stat sheet.
	s.max_hp = maxf(10.0, round((float(s.max_hp) + float(run.get("boon_max_hp", 0.0))) * mod("max_hp")))
	s.damage = maxf(0.5, float(s.damage) * mod("damage"))
	_sync_hp_with_stats(s)
	return s


## v2.2 co-op: run-wide modifiers (Threat, Contracts, Boons, enemy scaling) are
## stored in the LOCAL survivor's run and mirrored to every survivor's run
## dict by _set_party(), so `mod()` can stay a single read. The host applies the
## same party-wide multipliers to a remote survivor's stats so their damage and
## HP match the run's rules.
func _coop_sync_remote_stats() -> void:
	for id2 in player_ids():
		if id2 == local_id:
			continue
		recompute_stats_for(id2)


## Adds a whole new level to every active survivor's shared level and returns
## how many levels were gained. Used by the co-op host when the guest's draft
## card or skip grants XP.
func coop_grant_shared_level(levels: int = 1) -> int:
	if run.is_empty() or levels <= 0:
		return 0
	run["level"] = int(run.level) + levels
	run["xp_to_next"] = float(Balance.xp_required(int(run.level)))
	for id2 in player_ids():
		var q := player(id2)
		if q == null or q.is_out():
			continue
		q.run["level"] = int(run.level)
		q.run["xp"] = float(run.xp)
		q.run["xp_to_next"] = float(run.xp_to_next)
	xp_changed.emit(float(run.xp), float(run.xp_to_next), int(run.level))
	return levels


## Pure version: any survivor's stats from a meta aggregate, their cards and
## their pact. The host will resolve remote survivors with this in v1.8, so
## nothing in here may read or write a run.
func compute_stats_for(meta_acc: Dictionary, upgrades_by_id: Dictionary, pact_id: String) -> Dictionary:
	var acc := _empty_accum()
	for key in meta_acc:
		acc[key] = float(acc.get(key, 0.0)) + float(meta_acc[key])
	for id in upgrades_by_id:
		for card in upgrades_by_id[id]:
			_add_effects(acc, card.get("effects", {}))
	for sid in _synergies_for(upgrades_by_id):
		var syn := _get_synergy(sid)
		if not syn.is_empty():
			_add_effects(acc, syn.get("effects", {}))
	if not pact_id.is_empty():
		_add_effects(acc, PactDatabase.get_pact(pact_id).get("effects", {}))
	var b: Dictionary = Balance.BASE_STATS
	var healing_mult := clampf(1.0 + float(acc.get("healing_pct", 0.0)), 0.2, 2.0)
	var s := {
		"max_hp": maxf(10.0, round((float(b.max_hp) + acc.max_hp_add) * (1.0 + acc.max_hp_pct))),
		"hp_regen": maxf(0.0, (float(b.hp_regen) + acc.regen_add) * mod("healing") * healing_mult),
		"healing_mult": healing_mult,
		"move_speed": maxf(40.0, float(b.move_speed) * (1.0 + acc.move_speed_pct)),
		"damage": maxf(0.5, (float(b.damage) + acc.damage_add) * (1.0 + acc.damage_pct)),
		"fire_rate": clampf(float(b.fire_rate) * (1.0 + acc.fire_rate_pct), 0.2, Balance.FIRE_RATE_CAP),
		"range": maxf(80.0, float(b.range) * (1.0 + acc.range_pct)),
		"bullet_speed": maxf(120.0, float(b.bullet_speed) * (1.0 + acc.bullet_speed_pct)),
		"projectiles": clampi(int(b.projectiles) + int(round(acc.projectile_add)), 1, Balance.PROJECTILE_CAP),
		"pierce": clampi(int(b.pierce) + int(round(acc.pierce_add)), 0, Balance.PIERCE_CAP),
		"crit_chance": clampf(float(b.crit_chance) + acc.crit_chance_add, 0.0, 1.0),
		"crit_mult": maxf(1.2, float(b.crit_mult) + acc.crit_mult_add),
		"pickup_radius": maxf(20.0, float(b.pickup_radius) + acc.pickup_radius_add),
		"xp_gain": maxf(0.05, float(b.xp_gain) * (1.0 + acc.xp_gain_pct)),
		"luck": maxf(0.0, float(b.luck) + acc.luck_add),
		"armor": maxf(0.0, float(b.armor) + acc.armor_add),
		"invincibility": maxf(0.1, float(b.invincibility) + acc.invincibility_add),
		"lifesteal": maxf(0.0, float(b.lifesteal) + acc.lifesteal_add),
		"sunder": maxf(0.0, float(b.sunder) + float(acc.get("sunder_add", 0.0))),
		"explosive": maxf(0.0, float(b.explosive) + acc.explosive_add),
		"ricochet": maxi(0, int(b.ricochet) + int(round(acc.ricochet_add))),
		"slow": clampf(float(b.slow) + acc.slow_add, 0.0, 0.85),
		"burn": maxf(0.0, float(b.burn) + acc.burn_add),
		"chain": clampf(float(b.chain) + acc.chain_add, 0.0, Balance.CHAIN_RATE_CAP),
		"second_wind": maxi(0, int(b.second_wind) + int(round(acc.second_wind_add))),
		"orbit": maxi(0, int(b.orbit) + int(round(acc.orbit_add))),
		"shockwave": maxf(0.0, float(b.shockwave) + acc.shockwave_add),
		"cluster": maxi(0, int(round(acc.cluster_add))),
		"cryo": maxi(0, int(round(acc.cryo_add))),
		"evolve_inferno": float(acc.evolve_inferno) > 0.0,
		"evolve_railgun": float(acc.evolve_railgun) > 0.0,
		"evolve_storm": float(acc.evolve_storm) > 0.0,
		"evolve_sawblade": float(acc.evolve_sawblade) > 0.0,
		"evolve_absolute_zero": float(acc.get("evolve_absolute_zero", 0.0)) > 0.0,
		"evolve_carpet_bomb": float(acc.get("evolve_carpet_bomb", 0.0)) > 0.0,
		"evolve_breach_volley": float(acc.get("evolve_breach_volley", 0.0)) > 0.0,
		"soul_drop_chance_add": maxf(0.0, float(acc.get("soul_drop_chance_add", 0.0))),
		"soul_drop_value_add": maxf(0.0, float(acc.get("soul_drop_value_add", 0.0))),
		"shield": maxf(0.0, float(b.shield) + acc.shield_add),
		"damage_reduction": clampf(float(b.damage_reduction) + acc.damage_reduction_add, 0.0, 0.80),
		"soul_gain": maxf(0.05, float(b.soul_gain) * (1.0 + acc.soul_gain_pct)),
		"rerolls": maxi(0, Balance.REROLLS_BASE + int(round(acc.rerolls_add))),
		"banishes": maxi(0, Balance.BANISHES_BASE + int(round(acc.banishes_add))),
		"start_level": maxi(1, int(b.start_level) + int(round(acc.start_level_add))),
		"free_card": maxi(0, int(round(acc.free_card_add))),
		"auto_collect": int(round(acc.auto_collect_add)),
		"skill_cost_mult": clampf(1.0 - acc.skill_cost_pct, 0.20, 1.0),
		"start_wave_add": maxi(0, int(round(acc.start_wave_add))),
		# v2.1: Chaos multiplies the chest and Golden roll odds; Descent grows
		# Boons and holds the run-scoped Gate route rerolls. The soul payout
		# keys (threat/contract/act) are read by souls_multiplier(), not here.
		"chest_chance_pct": maxf(0.0, acc.chest_pct),
		"golden_chance_pct": maxf(0.0, acc.golden_pct),
		"route_rerolls": maxi(0, int(round(acc.route_rerolls_add))),
		"boon_pct": maxf(0.0, acc.boon_pct),
		"_acc": acc,
	}
	return s


## Keep the current HP valid when max HP changes mid-run. Only the survivor
## being computed for needs this, so it stays out of compute_stats_for().
func _sync_hp_with_stats(s: Dictionary) -> void:
	if run.is_empty() or not run.has("max_hp"):
		return
	var old_max := float(run.max_hp)
	var new_max := float(s.max_hp)
	run["max_hp"] = new_max
	if not bool(run.get("active", false)) or float(run.get("hp", 0.0)) <= 0.0:
		pass
	elif new_max > old_max:
		run["hp"] = minf(new_max, float(run.hp) + (new_max - old_max))
	else:
		run["hp"] = minf(float(run.hp), new_max)
	run["revives"] = maxi(0, int(s.second_wind) + int(run.get("bonus_revives", 0)) - int(run.get("revives_used", 0)))
	player_hp_changed.emit(run.hp, run.max_hp, run.shield)

func discovered_synergies() -> Array:
	return SaveManager.data.get("discovered_synergies", []).duplicate()

func discovered_evolutions() -> Array:
	return SaveManager.data.get("discovered_evolutions", []).duplicate()

func enemy_discovered(id: String) -> bool:
	return id in SaveManager.data.get("discovered_enemies", [])

func discover_enemy(id: String) -> void:
	if id.is_empty() or enemy_discovered(id):
		return
	var found: Array = SaveManager.data.get("discovered_enemies", []).duplicate()
	found.append(id)
	SaveManager.data["discovered_enemies"] = found
	var d: Dictionary = Balance.ZOMBIE_TYPES.get(id, {})
	if d.is_empty() or bool(d.get("is_boss", false)):
		return
	notification.emit("NEW ENEMY: %s - %s" % [String(d.get("name", id)), String(d.get("counter", ""))], Color("#89c2ff"))
	AudioManager.play("pickup", 1.15, -8.0)

func _stack_counts() -> Dictionary:
	var out: Dictionary = {}
	for id in run_upgrades:
		out[id] = run_upgrades[id].size()
	return out

func _synergies_owned() -> Array:
	return _synergies_for(run_upgrades)


func _synergies_for(upgrades_by_id: Dictionary) -> Array:
	var out: Array = []
	for syn in Balance.SYNERGIES:
		var ok := true
		for uid in syn.get("upgrades", []):
			if stack_count_in(upgrades_by_id, uid) <= 0:
				ok = false
				break
		if ok:
			out.append(syn.id)
	return out

func _get_synergy(id: String) -> Dictionary:
	for syn in Balance.SYNERGIES:
		if syn.id == id:
			return syn
	return {}

# ---------------------------------------------------------------------------
# CARD OFFERS / SPECIAL CARDS
# ---------------------------------------------------------------------------
func make_offer(boosted: bool = false, forced_rarity: int = -1) -> Array:
	# DYNASTY: the first draft of a run, including its rerolls, uses chest odds.
	if dynasty_active():
		boosted = true
	var cards: Array = []
	var used: Array = []
	var eligible := UpgradeDatabase.eligible_ids(banished, _stack_counts(), forced_rarity)
	for i in Balance.CARD_COUNT:
		var remaining: Array = []
		for id in eligible:
			if not (id in used):
				remaining.append(id)
		if remaining.is_empty():
			cards.append(_special_card(cards.size()))
			continue
		var id: String = UpgradeDatabase.pick_weighted(remaining, draft_rng)
		used.append(id)
		var rarity := forced_rarity
		if rarity < 0:
			rarity = UpgradeDatabase.roll_rarity(float(stats.get("luck", 0.0)), boosted, draft_rng)
			# v2.1 WILD CARD: every fourth card offered, counted across the
			# whole run (drafts, rerolls and chests alike), rolls one tier
			# higher. The counter lives on the run, so it resets per run.
			if has_keystone("c12") and not run.is_empty():
				run["wild_counter"] = int(run.get("wild_counter", 0)) + 1
				if int(run["wild_counter"]) % 4 == 0:
					rarity = mini(Balance.RARITY_NAMES.size() - 1, rarity + 1)
		var card: Dictionary = UpgradeDatabase.make_card(id, rarity, card_stacks(id))
		if id == "chain_lightning":
			# Show the cadence the player will actually have after taking the card.
			var total_chain := minf(Balance.CHAIN_RATE_CAP,
				float(stats.get("chain", 0.0)) + float(card.effects.get("chain_add", 0.0)))
			card["value_text"] = "Chain every %d hits" % Balance.chain_interval(total_chain)
		cards.append(card)
	return cards

func _special_card(index: int) -> Dictionary:
	var options := [
		{
			"id": "_heal", "name": "Field Dressing", "icon": "regen", "color": "#63e6be",
			"flavor": "Patch up and keep moving.", "value_text": "+25% max HP healed",
			"rarity": 0, "rarity_name": "Common", "rarity_color": Balance.rarity_color(0),
			"power": 1.0, "effects": {}, "stacks": 0, "max_stacks": 0, "special": true,
		},
		{
			"id": "_xp", "name": "Combat Lessons", "icon": "xp", "color": "#6ee7ff",
			"flavor": "Learn from what just happened.", "value_text": "Gain 30% of a level's XP",
			"rarity": 1, "rarity_name": "Uncommon", "rarity_color": Balance.rarity_color(1),
			"power": 1.5, "effects": {}, "stacks": 0, "max_stacks": 0, "special": true,
		},
		{
			"id": "_souls", "name": "Soul Cache", "icon": "soul", "color": "#ffd43b",
			"flavor": "Someone else's bad day.", "value_text": "+30 Souls this run",
			"rarity": 2, "rarity_name": "Rare", "rarity_color": Balance.rarity_color(2),
			"power": 2.25, "effects": {}, "stacks": 0, "max_stacks": 0, "special": true,
		},
	]
	return options[index % options.size()].duplicate(true)

func apply_special(card: Dictionary) -> void:
	match String(card.get("id", "")):
		"_heal":
			heal_fraction(0.25)
		"_xp":
			add_xp(float(run.get("xp_to_next", 10.0)) * 0.30)
		"_souls":
			add_run_souls(30.0)
	AudioManager.play("pickup")

# ---------------------------------------------------------------------------
# RESULTS / DEATH
# ---------------------------------------------------------------------------
## v1.8 S5: the arithmetic half of end_run(), for one survivor. Results are
## per-player because the multiplier, the cards and the save are per-player;
## the counters they act on are the party's, which is why a party agrees on
## the wave and disagrees on the total.
func compute_results_for(p: RunPlayer) -> Dictionary:
	if p == null or p.run.is_empty():
		return {}
	var soul_mult: float = float(p.stats.get("soul_gain", 1.0))
	var wave_souls := float(_run_counter("wave", 1)) * Balance.SOUL_WAVE_VALUE
	var kill_souls := float(_run_counter("kills", 0)) * Balance.SOUL_KILL_VALUE
	var boss_souls := float(_run_counter("bosses", 0)) * Balance.SOUL_BOSS_VALUE
	var golden_souls := float(_run_counter("golden", 0)) * Balance.SOUL_GOLDEN_VALUE
	var drop_souls := float(p.run.get("souls_live", 0.0))
	var subtotal := wave_souls + kill_souls + boss_souls + golden_souls
	var total: int = int(floor(subtotal * soul_mult + drop_souls))
	return {
		"wave": int(_run_counter("wave", 1)),
		"kills": int(_run_counter("kills", 0)),
		"bosses": int(_run_counter("bosses", 0)),
		"golden": int(_run_counter("golden", 0)),
		"level": int(p.run.get("level", 1)),
		"soul_mult": soul_mult,
		"wave_souls": wave_souls,
		"kill_souls": kill_souls,
		"boss_souls": boss_souls,
		"golden_souls": golden_souls,
		"drop_souls": drop_souls,
		"subtotal": subtotal,
		"total": total,
		"cursed_depth": int(p.run.get("cursed_depth", 0)),
		"cursed_soul_mult": 1.0 + float((p.run.get("cursed_contract", {}) as Dictionary).get("souls", 0.0)),
	}


## Party-shared counters, as agreed by the host. A client's own run dict is
## authoritative for *its* survivor (hp, cards, position) but the wave and the
## kill counts are one story that the whole party shares, so the host states
## them once and everybody computes their own rewards from the same numbers.
func set_party_tallies(tallies: Dictionary) -> void:
	if tallies.is_empty():
		return
	_party_tallies = tallies.duplicate(true)


func party_tallies() -> Dictionary:
	return _party_tallies.duplicate(true)


func _run_counter(key: String, fallback: int) -> int:
	if _party_tallies.has(key):
		return int(_party_tallies[key])
	if run.is_empty():
		return fallback
	return int(run.get(key, fallback))


## A guest's own kills, as counted by the host. Lifetime totals are written on
## the machine that owns the save, so the host tells each guest its own numbers
## and the guest banks the difference. This is the only path by which one
## machine's kills reach another machine's save, and it is always the machine
## that owns the save doing the writing.
func apply_personal_totals(personal: Dictionary) -> void:
	if personal.is_empty() or run.is_empty():
		return
	var moved := false
	for pair in [["kills", "total_kills"], ["elites", "total_elites"], ["bosses", "total_bosses"], ["golden", "total_golden"]]:
		var key := String(pair[0])
		var save_key := String(pair[1])
		var now := int(personal.get(key, 0))
		var done := int(_personal_applied.get(key, 0))
		var delta := now - done
		if delta <= 0:
			continue
		_personal_applied[key] = now
		SaveManager.data[save_key] = int(SaveManager.data.get(save_key, 0)) + delta
		moved = true
	if moved:
		check_achievements("kill")
		stats_changed.emit()


func end_run() -> Dictionary:
	if run.is_empty():
		return {}
	if _finalized:
		return run.get("results", {})
	_finalized = true
	flush_damage()
	var soul_mult: float = float(stats.get("soul_gain", 1.0))
	var wave_souls := float(_run_counter("wave", 1)) * Balance.SOUL_WAVE_VALUE
	var kill_souls := float(_run_counter("kills", 0)) * Balance.SOUL_KILL_VALUE
	var boss_souls := float(_run_counter("bosses", 0)) * Balance.SOUL_BOSS_VALUE * mod("boss_souls")
	var golden_souls := float(_run_counter("golden", 0)) * Balance.SOUL_GOLDEN_VALUE
	var drop_souls := float(run.get("souls_live", 0.0))
	var subtotal := wave_souls + kill_souls + boss_souls + golden_souls
	var threat_soul := 1.0 + float(DescentDatabase.threat(int(run.get("threat", 0))).get("souls", 0.0))
	var contract_soul := 1.0
	for cid in run.get("contracts", []):
		contract_soul *= 1.0 + float(DescentDatabase.contract(String(cid)).get("souls", 0.0))
	var multiplied := subtotal * soul_mult * souls_multiplier()
	var clear_bonus := Balance.CLEAR_SOUL_BONUS if bool(run.get("cleared", false)) else 0
	var total: int = int(floor(multiplied + drop_souls)) + clear_bonus
	var active_cursed = run.get("cursed_contract", {})
	if typeof(active_cursed) != TYPE_DICTIONARY:
		active_cursed = {}
	var results := {
		"wave": int(_run_counter("wave", 1)),
		"kills": int(_run_counter("kills", 0)),
		"bosses": int(_run_counter("bosses", 0)),
		"golden": int(_run_counter("golden", 0)),
		"golden_escaped": int(run.get("golden_escaped", 0)),
		"level": int(run.get("level", 1)),
		"elapsed": float(run.get("elapsed", 0.0)),
		"start_wave": int(_run_counter("start_wave", 1)),
		"wave_souls": wave_souls,
		"kill_souls": kill_souls,
		"boss_souls": boss_souls,
		"golden_souls": golden_souls,
		"drop_souls": drop_souls,
		"soul_mult": soul_mult,
		"threat_soul_mult": threat_soul,
		"contract_soul_mult": contract_soul,
		"souls_mult": souls_multiplier(),
		"clear_bonus": clear_bonus,
		"subtotal": subtotal,
		"total": total,
		"act": int(run.get("act", 1)),
		"deepest_act": int(run.get("deepest_act", 1)),
		"threat": int(run.get("threat", 0)),
		"contracts": run.get("contracts", []).duplicate(),
		"cursed_contract": active_cursed.duplicate(true),
		"cursed_depth": int(run.get("cursed_depth", 0)),
		"cursed_soul_mult": 1.0 + float(active_cursed.get("souls", 0.0)),
		"boons": run.get("boons", []).duplicate(),
		"daily": bool(run.get("daily", false)),
		"daily_date": String(run.get("daily_date", "")),
		"daily_practice": _daily_practice,
		"cleared": bool(run.get("cleared", false)),
		"seed": int(run.get("seed", run_seed)),
		"upgrades": run_upgrades.duplicate(true),
		"damage_dealt": float(run.get("damage_dealt", 0.0)),
		"damage_by": run.get("damage_by", {}).duplicate(true),
		"biome": String(run.get("biome", "")),
		"event": String(run.get("event", "")),
		"event_cards": run.get("event_cards_found", []).duplicate(),
		"event_bosses": run.get("event_bosses", []).duplicate(),
		"gifts": int(run.get("gifts", 0)),
	}
	# The Daily is local. Only the first completed attempt of today banks Souls;
	# practice on a past date writes no record at all.
	var banked_total := total
	if bool(run.get("daily", false)):
		var paid := _daily_finish(results)
		results["daily_paid"] = paid
		results["unbanked_souls"] = total
		if not paid:
			banked_total = 0
			results["total"] = 0
	SaveManager.data["total_runs"] = int(SaveManager.data.get("total_runs", 0)) + 1
	# Lifetime kills are already banked live by register_kill(), one per kill,
	# on the machine that earned them. Adding run.kills here too counted every
	# kill twice; a guest's own numbers arrive through apply_personal_totals().
	SaveManager.data["highest_wave"] = maxi(int(SaveManager.data.get("highest_wave", 1)), int(run.get("wave", 1)))
	SaveManager.data["life_best_wave"] = maxi(int(SaveManager.data.get("life_best_wave", 1)), int(run.get("wave", 1)))
	SaveManager.data["life_souls"] = float(SaveManager.data.get("life_souls", 0.0)) + banked_total
	# v1.9.1: lifetime play time is banked in record_run_history() below, next to
	# the per-biome bests, and nowhere else. It used to be added here as well, so
	# every finished run counted its elapsed seconds twice on RECORDS.
	SaveManager.data["souls"] = souls() + banked_total
	SaveManager.data["total_souls_earned"] = float(SaveManager.data.get("total_souls_earned", 0.0)) + banked_total
	var season_id := String(run.get("event", ""))
	if not season_id.is_empty() and Seasonal.has(season_id):
		Seasonal.record_run(season_id)
		Seasonal.record_best_run(season_id, results)
		_sync_season_track(season_id)
	run["results"] = results
	run["active"] = false
	record_run_history(results)
	check_achievements("run_end")
	SaveManager.save_game()
	run_ended.emit(results)
	# Online ladder: best-effort, never blocks the local result. The Online node
	# ignores practice/past-date Dailies and does nothing in headless harnesses.
	var online_node := get_node_or_null("/root/Online")
	if online_node != null and online_node.has_method("submit_run"):
		online_node.call("submit_run", results)
	souls_changed.emit(banked_total, souls())
	meta_changed.emit()
	return results

# ---------------------------------------------------------------------------
# v1.7 - RUN HISTORY & LOBBY READOUTS
# ---------------------------------------------------------------------------
## Keep the five most recent finished runs for the lobby's records page. The
## list is newest first, trimmed in place, and written with the normal save.
func record_run_history(results: Dictionary) -> void:
	if results.is_empty():
		return
	var history: Array = SaveManager.data.get("run_history", [])
	if typeof(history) != TYPE_ARRAY:
		history = []
	var entry := {
		"wave": maxi(1, _to_int(results.get("wave", 1), 1)),
		"souls": int(results.get("total", 0)),
		"biome": String(results.get("biome", "")),
		"time": int(round(float(results.get("elapsed", 0.0)))),
		"level": int(results.get("level", 1)),
		"cause": String(results.get("cause", "")),
		"bosses": int(results.get("bosses", 0)),
		"stamp": int(Time.get_unix_time_from_system()),
		"act": int(results.get("act", 1)),
		"threat": int(results.get("threat", 0)),
		"daily": bool(results.get("daily", false)),
		"contracts": (results.get("contracts", []) as Array).duplicate(),
		"cleared": bool(results.get("cleared", false)),
		"cursed_depth": maxi(0, int(results.get("cursed_depth", 0))),
		"cursed_id": String((results.get("cursed_contract", {}) as Dictionary).get("id", "")),
	}
	history.push_front(entry)
	while history.size() > 5:
		history.pop_back()
	SaveManager.data["run_history"] = history
	# v1.7 records pass. Lifetime time and per-biome bests are written here
	# because this is the one place every finished run passes through. v1.9.1:
	# this is now the ONLY writer of total_play_seconds, so a run is counted once.
	var spent := int(round(float(results.get("elapsed", 0.0))))
	if spent > 0:
		SaveManager.data["total_play_seconds"] = float(total_play_time() + spent)
	_touch_day()
	var bests: Dictionary = SaveManager.data.get("biome_bests", {})
	if typeof(bests) != TYPE_DICTIONARY:
		bests = {}
	var biome_key := _biome_key(String(entry.get("biome", "")))
	if not biome_key.is_empty():
		bests[biome_key] = maxi(int(bests.get(biome_key, 0)), int(entry.get("wave", 1)))
		SaveManager.data["biome_bests"] = bests
	# v2.0: the local Daily archive. Record-only - it raises the local best for
	# the date and never pays Souls. Practice and replay both land here.
	if not daily_date.is_empty():
		var descent: Dictionary = SaveManager.data.get("descent", {})
		if typeof(descent) != TYPE_DICTIONARY:
			descent = {}
		var archive = descent.get("daily_archive", {})
		if typeof(archive) != TYPE_DICTIONARY:
			archive = {}
		descent["daily_archive"] = LivingGame.record_into(archive, daily_date,
			int(entry.get("wave", 1)), int(entry.get("act", 1)), int(entry.get("souls", 0)),
			bool(entry.get("cleared", false)))
		SaveManager.data["descent"] = descent
	SaveManager.save_game()


func run_history() -> Array:
	var raw = SaveManager.data.get("run_history", [])
	if typeof(raw) != TYPE_ARRAY:
		return []
	return raw


## Per-biome best waves. Keys are lower-case biome ids, values are the highest
## wave reached there, so RECORDS can say where you are strong and where you are not.
## Biome ids arrive as "ash_yard", "ashyard" or "Ash Yard" depending on where a
## run ended, so both the write and the read normalise through one key.
func _biome_key(id: String) -> String:
	return id.to_lower().replace("_", "").replace(" ", "").strip_edges()


func biome_bests() -> Dictionary:
	var raw = SaveManager.data.get("biome_bests", {})
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var out := {}
	for k in raw:
		var key := _biome_key(String(k))
		out[key] = maxi(int(out.get(key, 0)), maxi(0, _to_int(raw[k])))
	return out


func biome_best(biome_id: String) -> int:
	return int(biome_bests().get(_biome_key(biome_id), 0))


## Lifetime run time in seconds, across every finished run.
func total_play_time() -> int:
	return _to_int(SaveManager.data.get("total_play_seconds", 0))


## Saves are plain JSON and anyone can open one. Everything numeric that the
## RECORDS pane reads goes through here so a string, a bool or a stray array
## degrades to the fallback instead of raising in the middle of a draw.
func _to_int(value, fallback: int = 0) -> int:
	match typeof(value):
		TYPE_INT, TYPE_FLOAT, TYPE_BOOL:
			return int(value)
		TYPE_STRING:
			return int(String(value))
	return fallback


## "4h 12m" style lifetime clock; the lobby has no room for seconds.
func playtime_string() -> String:
	var total := maxi(0, total_play_time())
	if total < 60:
		return "%ds" % total
	var mins := total / 60
	if mins < 60:
		return "%dm" % mins
	var hours := mins / 60
	if hours < 100:
		return "%dh %dm" % [hours, mins % 60]
	return "%dh" % hours


func day_streak() -> int:
	return maxi(0, _to_int(get_setting("day_streak", 0)))


## Counts one "played today" against the streak. Called once per finished run;
## the guard is the date string, so ten runs in a day still count as one.
## v1.9.1: the day is the same UTC day the Daily Descent rolls over on. This used
## to read the local date, so a player west of UTC who chained a Daily at 20:00
## and again at 22:00 local (one afternoon, two Dailies) got their streak reset
## because the two runs landed on either side of local midnight.
func _touch_day() -> void:
	var today := DailyRun.today()
	var last := String(get_setting("last_play_day", ""))
	if last == today:
		return
	var streak := int(get_setting("day_streak", 0))
	var gap := 0
	if not last.is_empty():
		var a := Time.get_unix_time_from_datetime_string(last + "T00:00:00")
		var b := Time.get_unix_time_from_datetime_string(today + "T00:00:00")
		gap = int(round((b - a) / 86400.0))
	# A clock set backwards (or a save carried over from a timezone east of
	# here) must not wipe a streak: only a real missed day restarts it.
	streak = streak + 1 if gap <= 1 else 1
	set_setting("day_streak", streak)
	set_setting("last_play_day", today)


## Best wave across the stored history; the lobby uses it for the "recent form"
## line without spending a whole page on numbers.
func recent_best_wave() -> int:
	var best := 0
	for entry in run_history():
		if typeof(entry) == TYPE_DICTIONARY:
			best = maxi(best, int(entry.get("wave", 0)))
	return best


## Closest unearned achievement, by fractional progress. Returns an empty
## dictionary when every achievement is already earned.
func closest_goal() -> Dictionary:
	var best := {}
	var best_frac := -1.0
	for id in AchievementDatabase.all_ids():
		if achievement_unlocked(id):
			continue
		var prog := achievement_progress(id)
		var have := float(prog.get("value", 0))
		var need := maxf(1.0, float(prog.get("goal", 1)))
		var frac := clampf(have / need, 0.0, 0.999)
		if frac > best_frac:
			best_frac = frac
			var def := AchievementDatabase.get_achievement(id)
			best = {
				"id": id,
				"name": String(def.get("name", id)),
				"value": int(have),
				"target": int(maxf(1.0, need)),
			}
	return best


## Everything the lobby needs to caption the next run in one call, so the menu
## never recomputes stats per frame.
func next_run_briefing() -> Dictionary:
	var pact := selected_pact()
	var stats_now := compute_stats()
	var season_id := Seasonal.active_id()
	var season := Seasonal.season(season_id)
	var biome_name := ""
	var first_boss := "ALPHA BRUTE"
	if not season.is_empty():
		biome_name = String(Balance.BIOMES.get(String(season.get("biome", "")), {}).get("name", "")).to_upper()
		var bosses: Array = season.get("bosses", [])
		if not bosses.is_empty():
			first_boss = String(Balance.ZOMBIE_TYPES.get(String(bosses[0]), {}).get("name", "ALPHA BRUTE")).to_upper()
	return {
		"biome": biome_name,
		"season": season_id,
		"season_name": String(season.get("name", "")),
		"rule": Seasonal.rule(season_id),
		"pact": pact,
		"pact_name": String(PactDatabase.get_pact(pact).get("name", "")) if not pact.is_empty() else "",
		"pact_bonus": String(PactDatabase.get_pact(pact).get("bonus", "")) if not pact.is_empty() else "",
		"pact_cost": String(PactDatabase.get_pact(pact).get("cost", "")) if not pact.is_empty() else "",
		"pact_desc": String(PactDatabase.get_pact(pact).get("desc", "")) if not pact.is_empty() else "",
		"pact_color": String(PactDatabase.get_pact(pact).get("color", "#ffffff")) if not pact.is_empty() else "",
		"start_wave": int(stats_now.get("start_wave_add", 0)) + 1,
		"start_level": int(stats_now.get("start_level", 1)),
		"first_boss": first_boss,
		"rerolls": int(stats_now.get("rerolls", 0)),
		"banishes": int(stats_now.get("banishes", 0)),
		"souls": souls(),
		"rebirth_points": rebirth_points(),
		"best_wave": highest_wave(),
		"goal": closest_goal(),
	}


# ---------------------------------------------------------------------------
# v1.7 - ACCESS SETTINGS (presentation only; never touches gameplay numbers)
# ---------------------------------------------------------------------------
func reduced_motion() -> bool:
	return bool(get_setting("reduced_motion", false))


func signal_mode() -> bool:
	return bool(get_setting("signal_mode", false))


func ui_text_scale() -> float:
	var raw := float(get_setting("ui_scale", 1.0))
	return clampf(raw, 1.0, 1.3)


func flourishes_enabled() -> bool:
	return bool(get_setting("flourishes", true))


func high_contrast() -> bool:
	return bool(get_setting("high_contrast", false))


func ui_sounds() -> bool:
	return bool(get_setting("ui_sounds", true))


func set_access(key: String, value) -> void:
	set_setting(key, value)
	if key == "high_contrast":
		_sync_contrast()


## Pushes the contrast level into the shared draw helpers, so every panel, pill
## and progress bar across the lobby, HUD and overlays thickens at once.
func _sync_contrast() -> void:
	UiKit.contrast = 2.4 if high_contrast() else 1.0
	# Rebuild the shared theme in place so open screens follow the switch
	# without a restart. No-op before the first screen has asked for a theme.
	UiKit.refresh_theme()


## One-tap audio mixes for the lobby's options page. They only rewrite the two
## volume settings, so nothing else in the mixer has to understand presets.
func apply_audio_preset(preset: String) -> void:
	var music := Balance.MUSIC_VOLUME_DEFAULT
	var sfx := Balance.SFX_VOLUME_DEFAULT
	match preset:
		"quiet":
			music = 0.32
			sfx = 0.60
		"loud":
			music = 0.75
			sfx = 1.0
		"standard":
			pass
		_:
			preset = "standard"
	SaveManager.set_setting("music_volume", music)
	SaveManager.set_setting("sfx_volume", sfx)
	SaveManager.set_setting("audio_preset", preset)
	if AudioManager.has_method("apply_settings"):
		AudioManager.apply_settings()
	settings_changed.emit()


func audio_preset() -> String:
	return String(get_setting("audio_preset", "standard"))


# ---------------------------------------------------------------------------
# DEBUG SUPPORT
# ---------------------------------------------------------------------------
func debug_add_souls(amount: float = 1000.0) -> void:
	add_souls(amount)
	notification.emit("+%d Souls" % int(amount), Color("#ffd43b"))

func debug_grant_levels(amount: int = 10) -> void:
	if run.is_empty():
		return
	for i in amount:
		run["level"] = int(run.level) + 1
		run["xp"] = 0.0
		run["xp_to_next"] = float(Balance.xp_required(int(run.level)))
		level_up.emit(int(run.level))
	xp_changed.emit(run.xp, run.xp_to_next, run.level)
	notification.emit("DEBUG: +%d levels" % amount, Color("#ff922b"))

func debug_unlock_rebirth() -> void:
	SaveManager.data.unlocked["rebirth"] = true
	SaveManager.data["highest_wave"] = maxi(highest_wave(), Balance.REBIRTH_MIN_WAVE)
	SaveManager.data["life_best_wave"] = maxi(int(SaveManager.data.get("life_best_wave", 1)), Balance.REBIRTH_MIN_WAVE)
	SaveManager.save_game()
	meta_changed.emit()
	rebirth_unlocked.emit()
	notification.emit("DEBUG: Rebirth unlocked", Color("#ffd43b"))
