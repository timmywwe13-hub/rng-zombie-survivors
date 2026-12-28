extends Node
## Temporary developer harness: run with `-- --capture`. Not part of gameplay.

var active := false
## Fastest speed the run itself can offer. Decided once by _ready() so a test
## harness that forces speed for its own duration (--sim) is left alone.
var _speed5 := false

func _ready() -> void:
	_speed5 = GameState.has_speed5()
	# Test-only: --biome <id> forces the next run's biome (playtest harnesses).
	var uargs := OS.get_cmdline_user_args()
	for i in uargs.size():
		if String(uargs[i]) == "--biome" and i + 1 < uargs.size():
			GameState.forced_biome = String(uargs[i + 1])
	# AI playtest bot: plays a real run through real input. See playtest_bot.gd.
	if "--playtest" in OS.get_cmdline_user_args():
		var bot_script: Script = load("res://scripts/debug/playtest_bot.gd")
		var bot: Node = bot_script.new()
		bot.name = "PlaytestBot"
		add_child(bot)
		return
	if "--mobile" in OS.get_cmdline_user_args():
		call_deferred("_mobile")
		return
	if "--codex" in OS.get_cmdline_user_args():
		call_deferred("_codex")
		return
	if "--migration" in OS.get_cmdline_user_args():
		call_deferred("_migration")
		return
	if "--gallery" in OS.get_cmdline_user_args():
		call_deferred("_gallery")
		return
	if "--perf" in OS.get_cmdline_user_args():
		call_deferred("_perf")
		return
	if "--stress" in OS.get_cmdline_user_args():
		call_deferred("_stress")
		return
	if "--weapons" in OS.get_cmdline_user_args():
		call_deferred("_weapons")
		return
	if "--bench30" in OS.get_cmdline_user_args():
		call_deferred("_bench30")
		return
	# Browser builds cannot pass cmdline args: ?bench30=1 in the URL starts the
	# same saturated late-wave benchmark (the tab needs no focus for that).
	if OS.has_feature("web") and _web_bench_requested():
		call_deferred("_bench30")
		return
	if "--simlong" in OS.get_cmdline_user_args():
		call_deferred("_simlong")
		return
	if "--sim" in OS.get_cmdline_user_args():
		call_deferred("_sim")
		return
	if "--eventmenu" in OS.get_cmdline_user_args():
		call_deferred("_eventmenu")
		return
	if "--eventfest" in OS.get_cmdline_user_args():
		call_deferred("_eventfest")
		return
	if "--eventmoon" in OS.get_cmdline_user_args():
		call_deferred("_eventmoon")
		return
	if "--date" in OS.get_cmdline_user_args():
		call_deferred("_date")
		return
	if "--season" in OS.get_cmdline_user_args():
		call_deferred("_season")
		return
	if "--achievements" in OS.get_cmdline_user_args():
		call_deferred("_achievements")
		return
	if "--audio" in OS.get_cmdline_user_args() or _web_audio_requested():
		call_deferred("_audio")
	if _web_audio_watch_requested():
		call_deferred("_audio_watch")
		return
	if "--profile-small" in OS.get_cmdline_user_args():
		call_deferred("_profile")
		return
	if "--profile" in OS.get_cmdline_user_args():
		call_deferred("_profile")
		return
	if "--meta" in OS.get_cmdline_user_args():
		call_deferred("_meta")
		return
	if "--lobby" in OS.get_cmdline_user_args():
		call_deferred("_lobby")
		return
	if "--smokedeath" in OS.get_cmdline_user_args():
		call_deferred("_smokedeath")
		return
	if "--downed" in OS.get_cmdline_user_args():
		call_deferred("_downed")
		return
	if "--living" in OS.get_cmdline_user_args():
		call_deferred("_living")
		return
	if "--online" in OS.get_cmdline_user_args():
		call_deferred("_online")
		return
	if "--seedcheck" in OS.get_cmdline_user_args():
		call_deferred("_seedcheck")
		return
	if "--gates" in OS.get_cmdline_user_args():
		call_deferred("_gates")
		return
	if "--endless" in OS.get_cmdline_user_args():
		call_deferred("_endless")
		return
	if "--arsenal" in OS.get_cmdline_user_args():
		call_deferred("_arsenal")
		return
	if "--descent" in OS.get_cmdline_user_args():
		call_deferred("_descent")
		return
	if "--threat" in OS.get_cmdline_user_args():
		call_deferred("_threat")
		return
	if "--contract" in OS.get_cmdline_user_args():
		call_deferred("_contract")
		return
	if "--daily" in OS.get_cmdline_user_args():
		call_deferred("_daily")
		return
	if "--tree" in OS.get_cmdline_user_args():
		call_deferred("_tree")
		return
	if "--coop-lobby-gate" in OS.get_cmdline_user_args():
		call_deferred("_coop_lobby_gate")
		return
	if "--treeperf" in OS.get_cmdline_user_args():
		call_deferred("_treeperf")
		return
	if "--saveaudit" in OS.get_cmdline_user_args():
		call_deferred("_saveaudit")
		return
	if "--dayclock" in OS.get_cmdline_user_args():
		call_deferred("_dayclock")
		return
	if "--boons" in OS.get_cmdline_user_args():
		call_deferred("_boons")
		return
	if "--bench40" in OS.get_cmdline_user_args():
		call_deferred("_bench40")
		return
	if "--entityids" in OS.get_cmdline_user_args():
		call_deferred("_entityids")
		return
	if "--smoke" in OS.get_cmdline_user_args():
		call_deferred("_smoke")
		return
	if "--coop-gate" in OS.get_cmdline_user_args() or "--coop-endless" in OS.get_cmdline_user_args():
		call_deferred("_coop_gate")
		return
	if "--combat" in OS.get_cmdline_user_args():
		call_deferred("_combat")
		return
	if "--boss" in OS.get_cmdline_user_args():
		call_deferred("_boss")
		return
	active = "--capture" in OS.get_cmdline_user_args()
	if active:
		call_deferred("_run")

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		await _frames(2)
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := ProjectSettings.globalize_path("res://tests/%s.png" % name)
	img.save_png(path)
	print("CAPTURE ", path)

func _run() -> void:
	await _frames(40)
	await _shot("01_menu")
	var menu := get_tree().current_scene
	# RECORDS is only worth shooting with something in it.
	if menu != null and OS.get_cmdline_user_args().has("--test-save"):
		GameState.record_run_history({"wave": 31, "total": 4820, "biome": "frostline",
			"elapsed": 1140.0, "level": 24, "bosses": 2, "cause": "swarm"})
		GameState.record_run_history({"wave": 18, "total": 2110, "biome": "ash_yard",
			"elapsed": 640.0, "level": 17, "bosses": 1, "cause": "elite"})
		GameState.record_run_history({"wave": 9, "total": 740, "biome": "frostfall",
			"elapsed": 300.0, "level": 11, "bosses": 0, "cause": "swarm"})
	# One frame per lobby pane, so a layout regression shows up in the gallery.
	if menu != null and menu.has_method("_set_page"):
		var panes := ["play", "prep", "records", "options"]
		for i in panes.size():
			menu.call("_set_page", i, false)
			await _frames(4)
			await _shot("01p_%d_%s" % [i, String(panes[i])])
			# High contrast is the one access mode you have to see to judge, so it
			# gets its own frame instead of a paragraph in the changelog.
			if i == 3:
				GameState.set_access("high_contrast", true)
				menu.call("_apply_contrast")
				await _frames(3)
				await _shot("01p_3_options_hc")
				GameState.set_access("high_contrast", false)
				menu.call("_apply_contrast")
				await _frames(2)
		menu.call("_set_page", 0, false)
		await _frames(3)
	if menu != null:
		var event_hub = load("res://scripts/ui/event_overlay.gd").new()
		menu.add_child(event_hub)
		event_hub.open()
		await _frames(14)
		await _shot("01f_winterfest_hub")
		event_hub.queue_free()
		await _frames(4)
		var credits_hub = load("res://scripts/ui/credits_overlay.gd").new()
		menu.add_child(credits_hub)
		credits_hub.open()
		await _frames(12)
		await _shot("01g_credits")
		credits_hub.queue_free()
		await _frames(4)
		# Preview every tutorial page without touching the real save. The overlay
		# is added directly and freed, so its close callback never fires.
		var tutorial = load("res://scripts/ui/tutorial_overlay.gd").new()
		menu.add_child(tutorial)
		tutorial.open(false)
		for page in 4:
			tutorial.call("_set_page", page)
			await _frames(18)
			await _shot("01b_tutorial_%d" % (page + 1))
		tutorial.queue_free()
		await _frames(4)
		var settings = load("res://scenes/settings_menu.tscn").instantiate()
		menu.add_child(settings)
		settings.setup(false)
		await _frames(12)
		await _shot("02_settings")
		if settings.scroll != null:
			settings.scroll.scroll_vertical = 100000
			await _frames(10)
			await _shot("02c_settings_access")
			settings.scroll.scroll_vertical = 0
			await _frames(4)
		settings._open_credits()
		await _frames(10)
		await _shot("02b_settings_credits")
		if settings.credits_overlay != null:
			settings.credits_overlay.queue_free()
		settings.queue_free()
		var syn_backup: Array = SaveManager.data.get("discovered_synergies", []).duplicate()
		var evo_backup: Array = SaveManager.data.get("discovered_evolutions", []).duplicate()
		SaveManager.data["discovered_synergies"] = ["inferno", "railbounce", "executioner", "storm", "glacier"]
		SaveManager.data["discovered_evolutions"] = ["inferno_engine"]
		var codex = load("res://scripts/ui/codex_overlay.gd").new()
		menu.add_child(codex)
		codex.open()
		await _frames(14)
		await _shot("01c_codex_synergies")
		codex.call("_set_tab", 1)
		await _frames(10)
		await _shot("01d_codex_evolutions")
		var enemy_backup: Array = SaveManager.data.get("discovered_enemies", []).duplicate()
		var all_enemies: Array = Balance.ZOMBIE_TYPES.keys()
		SaveManager.data["discovered_enemies"] = all_enemies
		codex.call("_set_tab", 2)
		await _frames(10)
		await _shot("01e_codex_bestiary")
		var card_backup: Array = SaveManager.data.get("event_cards_found", []).duplicate()
		var wf_backup: Dictionary = SaveManager.data.get("winterfest", {}).duplicate(true)
		SaveManager.data["event_cards_found"] = UpgradeDatabase.event_ids().slice(0, 4)
		SaveManager.data["winterfest"] = {"runs": 1, "gifts": 3, "bosses": ["krampus"], "collection_claimed": true}
		codex.call("_set_tab", 3)
		await _frames(10)
		await _shot("01h_codex_winterfest")
		codex.queue_free()
		SaveManager.data["discovered_synergies"] = syn_backup
		SaveManager.data["discovered_evolutions"] = evo_backup
		SaveManager.data["discovered_enemies"] = enemy_backup
		SaveManager.data["event_cards_found"] = card_backup
		SaveManager.data["winterfest"] = wf_backup
	# Keep the capture deterministic: drafts stay open for the screenshot even
	# if the local save has auto-pick enabled.
	SaveManager.data.settings["auto_pick"] = false
	SaveManager.data.settings["screen_shake"] = 0.0
	await _frames(4)
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _frames(30)
	var game := get_tree().current_scene
	if game != null:
		game.cycle_speed()
		game.cycle_speed()
		await _frames(330)
		await _shot("03_game")
		GameState.debug_grant_levels(1)
		await _frames(30)
		await _shot("04_levelup")
		game._on_offer_finished({"type": "skip_heal"})
		await _frames(10)
		# Evolution card preview with the real card renderer.
		var evo_menu = load("res://scripts/ui/level_up_menu.gd").new()
		game.overlays.add_child(evo_menu)
		evo_menu.setup([
			UpgradeDatabase.make_card("inferno_engine", 3),
			UpgradeDatabase.make_card("railgun_engine", 3),
			UpgradeDatabase.make_card("storm_engine", 3),
		], "EVOLUTION DRAFT", game)
		await _frames(16)
		await _shot("04b_evolutions")
		evo_menu.queue_free()
		await _frames(4)
		var pause = load("res://scenes/pause_menu.tscn").instantiate()
		game.overlays.add_child(pause)
		pause.setup(game)
		await _frames(10)
		await _shot("05_pause")
		pause.queue_free()
		var fake := {
			"wave": 27, "kills": 1483, "bosses": 2, "golden": 1, "golden_escaped": 1,
			"level": 31, "elapsed": 1284.0, "start_wave": 1,
			"wave_souls": 270.0, "kill_souls": 370.75, "boss_souls": 120.0,
			"golden_souls": 150.0, "drop_souls": 88.0, "soul_mult": 1.35,
			"subtotal": 910.75, "total": 1317.0,
			"damage_dealt": 1284500.0,
			"damage_by": {"bullet": 612300.0, "explosive": 288400.0, "burn": 164200.0,
				"chain": 98500.0, "orbit": 76300.0, "shockwave": 44800.0},
		}
		var death = load("res://scenes/death_screen.tscn").instantiate()
		game.overlays.add_child(death)
		death.setup(fake, game)
		await _frames(80)
		await _shot("06_death")
	GameState.forced_biome = "frostfall"
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _frames(80)
	await _shot("10_frostfall")
	await _frames(3)
	get_tree().change_scene_to_file("res://scenes/skill_tree.tscn")
	await _frames(30)
	await _shot("07_skilltree")
	get_tree().change_scene_to_file("res://scenes/rebirth_menu.tscn")
	await _frames(30)
	await _shot("08_rebirth")
	await _frames(3)
	get_tree().quit()

func _eventmenu() -> void:
	await _frames(20)
	var menu := get_tree().current_scene
	if menu == null or not menu.has_method("_open_event"):
		print("EVENT_MENU_FAIL no menu")
		get_tree().quit(1)
		return
	menu._open_event()
	await _frames(10)
	if menu.event_overlay == null:
		print("EVENT_MENU_FAIL overlay missing")
		get_tree().quit(1)
		return
	print("EVENT_MENU overlay=%s active=%s season=%s disabled=%s" % [menu.event_overlay.name, str(Seasonal.is_active()),
		Seasonal.featured_id(), str(menu.event_overlay._play_btn.disabled)])
	print("EVENT_MENU_RECORD %s" % menu.event_overlay._record_text(Seasonal.featured_id()))
	var rec_pos: Vector2 = menu.event_overlay._record_pos()
	var btn_rect := Rect2(menu.event_overlay._play_btn.position, menu.event_overlay._play_btn.size)
	var rec_rect := Rect2(rec_pos.x, rec_pos.y - 9.0, 320.0, 12.0)
	if rec_rect.intersects(btn_rect):
		print("EVENT_MENU_FAIL record line overlaps the ENTER button")
		get_tree().quit(1)
		return
	if not Seasonal.is_active():
		if not menu.event_overlay._play_btn.disabled:
			print("EVENT_MENU_FAIL off-season button is enabled")
			get_tree().quit(1)
			return
		print("EVENT_MENU_RESULT off-season locked season=%s" % Seasonal.featured_id())
		get_tree().quit(0)
		return
	menu.event_overlay._start_event()
	await _frames(45)
	var game := get_tree().current_scene
	var want_biome := Seasonal.biome(Seasonal.active_id())
	print("EVENT_MENU_RESULT scene=%s biome=%s season=%s want_biome=%s" % [game.name if game != null else "null",
		String(GameState.run.get("biome", "")), Seasonal.active_id(), want_biome])
	if String(GameState.run.get("biome", "")) != want_biome:
		print("EVENT_MENU_FAIL hub started biome %s, want %s" % [String(GameState.run.get("biome", "")), want_biome])
		get_tree().quit(1)
		return
	get_tree().quit(0)

func _eventfest() -> void:
	SaveManager.data.settings["auto_pick"] = false
	SaveManager.data.settings["screen_shake"] = 0.0
	GameState.forced_biome = Seasonal.biome(Seasonal.WINTERFEST)
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _frames(40)
	var game := get_tree().current_scene
	if game == null or not game.has_method("_create_zombie"):
		print("EVENT_FAIL scene did not load")
		get_tree().quit(1)
		return
	print("EVENT_STATE active=%s season=%s title=%s biome=%s" % [str(Seasonal.is_active()), Seasonal.active_id(), Seasonal.event_title(), String(GameState.run.get("biome", ""))])
	print("EVENT_CARDS %s" % str(UpgradeDatabase.event_ids(Seasonal.WINTERFEST)))
	print("EVENT_ROTATION wave10=%s wave20=%s wave30=%s" % [
		Balance.boss_type_for_wave(10, Seasonal.WINTERFEST), Balance.boss_type_for_wave(20, Seasonal.WINTERFEST), Balance.boss_type_for_wave(30, Seasonal.WINTERFEST)])
	game.player.invincible_timer = 999999.0
	var krampus = game._create_zombie("krampus", false, game.player.global_position + Vector2(180, 0))
	var frost = game._create_zombie("frost_king", false, game.player.global_position + Vector2(-180, 0))
	await _frames(180)
	if krampus != null and is_instance_valid(krampus) and krampus.alive:
		print("EVENT_KRAMPUS hp=%.0f behavior=%s" % [float(krampus.hp), String(krampus.behavior)])
		krampus.take_damage(999999.0, false, Vector2.RIGHT, 0.0, "test")
	await _frames(20)
	if frost != null and is_instance_valid(frost) and frost.alive:
		print("EVENT_FROST hp=%.0f behavior=%s" % [float(frost.hp), String(frost.behavior)])
		frost.take_damage(999999.0, false, Vector2.LEFT, 0.0, "test")
	await _frames(20)
	for id in UpgradeDatabase.event_ids(Seasonal.WINTERFEST):
		var card := UpgradeDatabase.make_card(String(id), 3)
		GameState._apply_card(card, false)
	await _frames(10)
	GameState.record_winter_gift()
	GameState.record_winter_gift()
	var found: Array = GameState.event_cards_found()
	var wf: Dictionary = GameState.winterfest_data()
	print("EVENT_RESULT cards=%d bosses=%s claimed=%s gifts=%d" % [found.size(), str(wf.get("bosses", [])),
		str(wf.get("collection_claimed", false)), int(wf.get("gifts", 0))])
	var results: Dictionary = GameState.end_run()
	print("EVENT_END biome=%s event=%s cards=%d gifts=%d souls=%d" % [
		String(results.get("biome", "")), String(results.get("event", "")),
		(results.get("event_cards", []) as Array).size(), int(results.get("gifts", 0)), int(results.get("total", 0))])
	get_tree().quit(0)

## v2.4 --eventmoon: Blood Moon content end to end. Enters Crimson Mire on an
## October date, meets both bosses and proves their counters fire, collects all
## six cards, gifts, the Act II track step, the collection reward, the track
## reward and the badge + title, then ends the run and restores the save.
func _eventmoon() -> void:
	Seasonal.set_test_date("2026-10-15")
	var saved_data: Dictionary = SaveManager.data.duplicate(true)
	var saved_run: Dictionary = GameState.run.duplicate(true)
	var saved_stats: Dictionary = GameState.stats.duplicate(true)
	var saved_upgrades: Dictionary = GameState.run_upgrades.duplicate(true)
	var saved_banished: Array = GameState.banished.duplicate()
	var saved_synergies: Array = GameState.active_synergies.duplicate()
	var saved_seed: int = GameState.run_seed
	var saved_forced_biome: String = GameState.forced_biome
	SaveManager.data.settings["auto_pick"] = false
	SaveManager.data.settings["screen_shake"] = 0.0
	GameState.forced_biome = Seasonal.biome(Seasonal.active_id())
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _frames(40)
	var game := get_tree().current_scene
	if game == null or not game.has_method("_create_zombie"):
		print("EVENT_FAIL scene did not load")
		get_tree().quit(1)
		return
	var fail: Array = []
	print("EVENT_STATE active=%s season=%s title=%s biome=%s" % [str(Seasonal.is_active()), Seasonal.active_id(), Seasonal.event_title(), String(GameState.run.get("biome", ""))])
	print("EVENT_CARDS %s" % str(UpgradeDatabase.event_ids(Seasonal.BLOOD_MOON)))
	print("EVENT_ROTATION wave10=%s wave20=%s wave30=%s" % [
		Balance.boss_type_for_wave(10, Seasonal.active_id()), Balance.boss_type_for_wave(20, Seasonal.active_id()), Balance.boss_type_for_wave(30, Seasonal.active_id())])
	if Seasonal.active_id() != Seasonal.BLOOD_MOON:
		fail.append("not_active")
	if String(GameState.run.get("biome", "")) != "crimson_mire":
		fail.append("biome_%s" % String(GameState.run.get("biome", "")))
	if String(GameState.run.get("event", "")) != Seasonal.BLOOD_MOON:
		fail.append("run_event_%s" % String(GameState.run.get("event", "")))
	if Balance.boss_type_for_wave(10, Seasonal.active_id()) != "sanguine_stag" or Balance.boss_type_for_wave(20, Seasonal.active_id()) != "mire_sovereign":
		fail.append("rotation")
	if UpgradeDatabase.event_ids(Seasonal.BLOOD_MOON).size() != 6:
		fail.append("card_count")
	if String(game.hazards.biome) != "crimson_mire" or game.hazards.hazards.is_empty():
		fail.append("biome_hazard_missing")
	game.player.invincible_timer = 999999.0
	# Sanguine Stag: antler lanes + runner pack call.
	var stag = game._create_zombie("sanguine_stag", false, game.player.global_position + Vector2(180, 0))
	await _frames(30)
	if stag == null or not is_instance_valid(stag) or not stag.alive:
		fail.append("stag_missing")
	else:
		print("EVENT_STAG hp=%.0f behavior=%s" % [float(stag.hp), String(stag.behavior)])
		stag.set_physics_process(false)
		var lanes_before: int = game.hazards.lanes.size()
		var crowd_before: int = game.zombies.size()
		stag.lane_cooldown = 0.0
		stag.summon_cooldown = 0.0
		stag._process_stag(500.0, Vector2.ZERO, 0.016)
		var stag_lanes: int = game.hazards.lanes.size() - lanes_before
		var stag_runners := 0
		for z in game.zombies:
			if z != null and is_instance_valid(z) and String(z.type_key) == "runner":
				stag_runners += 1
		print("EVENT_STAG_ACT lanes=%d runners=%d" % [stag_lanes, stag_runners])
		if stag_lanes < 2:
			fail.append("stag_no_lane")
		if game.zombies.size() <= crowd_before or stag_runners < 1:
			fail.append("stag_no_pack")
		stag.take_damage(999999.0, false, Vector2.RIGHT, 0.0, "test")
	await _frames(20)
	# Mire Sovereign: player-centered ring, blood volley, stalker summons, phase 2.
	var sov = game._create_zombie("mire_sovereign", false, game.player.global_position + Vector2(-180, 0))
	await _frames(30)
	if sov == null or not is_instance_valid(sov) or not sov.alive:
		fail.append("sovereign_missing")
	else:
		print("EVENT_SOVEREIGN hp=%.0f behavior=%s" % [float(sov.hp), String(sov.behavior)])
		sov.set_physics_process(false)
		var rings_before: int = game.hazards.rings.size()
		var bullets_before: int = game.bullets.size()
		var crowd_before2: int = game.zombies.size()
		sov.ring_cooldown = 0.0
		sov.volley_cooldown = 0.0
		sov.summon_cooldown = 0.0
		sov._process_sovereign(500.0, Vector2.ZERO, 0.016)
		var sov_rings: int = game.hazards.rings.size() - rings_before
		var sov_bullets: int = game.bullets.size() - bullets_before
		var sov_stalkers := 0
		for z in game.zombies:
			if z != null and is_instance_valid(z) and String(z.type_key) == "stalker":
				sov_stalkers += 1
		print("EVENT_SOVEREIGN_ACT rings=%d bullets=%d stalkers=%d phase=%d" % [sov_rings, sov_bullets, sov_stalkers, int(sov.phase)])
		if sov_rings < 1:
			fail.append("sovereign_no_ring")
		if sov_bullets < 5:
			fail.append("sovereign_no_volley")
		if game.zombies.size() <= crowd_before2 or sov_stalkers < 1:
			fail.append("sovereign_no_summon")
		sov.hp = sov.max_hp * 0.45
		sov._process_sovereign(500.0, Vector2.ZERO, 0.016)
		if int(sov.phase) != 2:
			fail.append("sovereign_no_phase2")
		sov.take_damage(999999.0, false, Vector2.LEFT, 0.0, "test")
	await _frames(20)
	# Cards, gifts, the Act II track step, collection reward, track reward.
	for id in UpgradeDatabase.event_ids(Seasonal.BLOOD_MOON):
		var card := UpgradeDatabase.make_card(String(id), 3)
		GameState._apply_card(card, false)
	await _frames(10)
	GameState.record_event_gift(Seasonal.BLOOD_MOON)
	GameState.record_event_gift(Seasonal.BLOOD_MOON)
	GameState.record_event_gift(Seasonal.BLOOD_MOON)
	GameState.on_wave_cleared(21)
	var found: Array = GameState.season_cards_found(Seasonal.BLOOD_MOON)
	var bm: Dictionary = GameState.season_data(Seasonal.BLOOD_MOON)
	var prog: Dictionary = Seasonal.track_progress(Seasonal.BLOOD_MOON)
	print("EVENT_RESULT cards=%d bosses=%s claimed=%s gifts=%d track=%d/%d track_claimed=%s badge=%s title=%s" % [
		found.size(), str(bm.get("bosses", [])), str(bm.get("collection_claimed", false)), int(bm.get("gifts", 0)),
		int(prog.get("done", 0)), int(prog.get("total", 0)), str(Seasonal.track_claimed(Seasonal.BLOOD_MOON)),
		str(Seasonal.badge_earned(Seasonal.BLOOD_MOON)), str(Seasonal.title_earned(Seasonal.BLOOD_MOON))])
	if found.size() != 6:
		fail.append("cards_%d" % found.size())
	if not bool(bm.get("collection_claimed", false)):
		fail.append("collection_not_claimed")
	if not bool(prog.get("complete", false)) or not Seasonal.track_claimed(Seasonal.BLOOD_MOON):
		fail.append("track_incomplete_%d_%d" % [int(prog.get("done", 0)), int(prog.get("total", 0))])
	if not Seasonal.badge_earned(Seasonal.BLOOD_MOON) or not Seasonal.title_earned(Seasonal.BLOOD_MOON):
		fail.append("badge_or_title_missing")
	if Seasonal.badge_name(Seasonal.BLOOD_MOON) != "BLOOD MOON" or Seasonal.title_name(Seasonal.BLOOD_MOON) != "Mirewalker":
		fail.append("badge_title_names")
	var results: Dictionary = GameState.end_run()
	print("EVENT_END biome=%s event=%s cards=%d gifts=%d souls=%d" % [
		String(results.get("biome", "")), String(results.get("event", "")),
		(results.get("event_cards", []) as Array).size(), int(results.get("gifts", 0)), int(results.get("total", 0))])
	if String(results.get("event", "")) != Seasonal.BLOOD_MOON:
		fail.append("results_event")
	var best: Dictionary = Seasonal.best_run(Seasonal.BLOOD_MOON)
	if int(best.get("wave", 0)) < 21 or int(best.get("act", 0)) < 1 or int(best.get("souls", 0)) <= 0:
		fail.append("best_run_%s" % str(best))
	if not Seasonal.codex_complete(Seasonal.BLOOD_MOON):
		fail.append("codex_not_complete")
	if int(Seasonal.block(Seasonal.BLOOD_MOON).get("runs", 0)) < 1:
		fail.append("runs_not_recorded")
	# v2.4.2: the hub record line must not show an empty track for a season
	# that has none (Winterfest); it falls back to the collection state.
	var hub = load("res://scripts/ui/event_overlay.gd").new()
	add_child(hub)
	await _frames(2)
	var bm_record: String = hub._record_text(Seasonal.BLOOD_MOON)
	var wf_record: String = hub._record_text(Seasonal.WINTERFEST)
	hub.queue_free()
	print("EVENT_RECORD blood_moon=%s winterfest=%s" % [bm_record, wf_record])
	if bm_record.contains("TRACK 0/0") or wf_record.contains("TRACK 0/0"):
		fail.append("record_empty_track")
	# Restore state so the harness leaves the test save as it found it.
	SaveManager.data = saved_data
	SaveManager.save_game()
	GameState.run = saved_run
	GameState.stats = saved_stats
	GameState.run_upgrades = saved_upgrades
	GameState.banished = saved_banished
	GameState.active_synergies = saved_synergies
	GameState.run_seed = saved_seed
	GameState.forced_biome = saved_forced_biome
	Seasonal.clear_test_overrides()
	print("EVENT_RESULT fail=%s" % str(fail))
	print("EVENTMOON_OK" if fail.is_empty() else "EVENTMOON_FAIL")
	get_tree().quit(0 if fail.is_empty() else 1)

func _codex() -> void:
	await _frames(2)
	var fail: Array = []
	var c = load("res://scripts/ui/codex_overlay.gd").new()
	add_child(c)
	await _frames(2)
	var want_tabs := 3 + Seasonal.season_ids().size() + 2
	if c._tab_buttons.size() != want_tabs:
		fail.append("tab_count_%d_want_%d" % [c._tab_buttons.size(), want_tabs])
	for sid in Seasonal.season_ids():
		var label := Seasonal.codex_tab(String(sid))
		if not (label in c._tabs):
			fail.append("missing_tab_%s" % label)
	c.open(9)
	if int(c.tab) != want_tabs - 1:
		fail.append("open_clamp_%d" % int(c.tab))
	await _frames(2)
	c.tab = want_tabs - 1
	c.queue_redraw()
	await _frames(3)
	await _shot("16_codex_descent")
	var descent_ok: bool = c.has_method("_draw_descent")
	for i in want_tabs + 1:
		c._set_tab(i)
		await _frames(1)
		if int(c.tab) != mini(i, want_tabs - 1):
			fail.append("tab_%d_landed_%d" % [i, int(c.tab)])
			break
	if int(c.tab) != want_tabs - 1:
		fail.append("tab_clamp_%d" % int(c.tab))
	if not descent_ok:
		fail.append("descent_draw_missing")
	for sid in Seasonal.season_ids():
		var idx := 3 + Seasonal.season_ids().find(sid)
		c._set_tab(idx)
		await _frames(2)
		if int(c.tab) != idx:
			fail.append("season_tab_%s_landed_%d" % [String(sid), int(c.tab)])
		if String(sid) == Seasonal.BLOOD_MOON:
			# v2.4.3: the Blood Moon Blessing card must show its crescent icon.
			await _shot("16c_codex_bloodmoon")
	# v2.4.2: the bestiary paginates so every counter note fits inside its card,
	# the evolution flavor wraps inside its card, and the event card value text
	# wraps above its description.
	c._set_tab(2)
	await _frames(2)
	await _shot("16b_codex_bestiary")
	var body: Rect2 = c._codex_body()
	var rows_per_page: int = c._bestiary_rows_per_page(body)
	var pages: int = c._bestiary_page_count(body)
	var per_page: int = 4 * rows_per_page
	var card_h: float = c._bestiary_card_h(body)
	var card_w: float = (body.size.x - 10.0 * 3.0) / 4.0
	if pages * per_page < Balance.ZOMBIE_TYPES.size():
		fail.append("bestiary_pages_%d_%d" % [pages, per_page])
	if card_h < 104.0:
		fail.append("bestiary_card_h_%.1f" % card_h)
	for id in Balance.ZOMBIE_TYPES:
		var counter := String(Balance.ZOMBIE_TYPES[id].get("counter", ""))
		var text_h := ThemeDB.fallback_font.get_multiline_string_size(counter, HORIZONTAL_ALIGNMENT_LEFT, card_w - 28.0, 8).y
		if 88.0 + text_h - 9.0 > card_h + 0.5:
			fail.append("bestiary_counter_overflow_%s_%.1f_%.1f" % [String(id), 88.0 + text_h - 9.0, card_h])
	c._bestiary_page = 0
	c._bestiary_turn(1)
	if pages > 1 and int(c._bestiary_page) != 1:
		fail.append("bestiary_page_turn_%d" % int(c._bestiary_page))
	c._bestiary_turn(-1)
	if int(c._bestiary_page) != 0:
		fail.append("bestiary_page_back_%d" % int(c._bestiary_page))
	c._set_tab(1)
	await _frames(2)
	# v2.5: nine evolutions live in a paged grid (3x2 wide, 1x3 on a phone).
	var evo_ids: Array = UpgradeDatabase.evolution_ids()
	if evo_ids.size() != 9:
		fail.append("evolution_count_%d" % evo_ids.size())
	var evo_pages: int = c._evolution_page_count(body)
	var evo_cols: int = c._evolution_cols(body)
	var evo_rows: int = c._evolution_rows(body)
	if evo_pages * evo_cols * evo_rows < evo_ids.size():
		fail.append("evolution_pages_%d_%d_%d" % [evo_pages, evo_cols, evo_rows])
	var seen_evo: Dictionary = {}
	for page in evo_pages:
		c._evo_page = page
		var evo_cards: Array = c._evolution_card_rects(body)
		for entry in evo_cards:
			var id := String(entry.id)
			var r: Rect2 = entry.rect
			seen_evo[id] = true
			if r.position.x < body.position.x - 0.5 or r.end.x > body.end.x + 0.5 \
					or r.position.y < body.position.y - 0.5 or r.end.y > body.end.y + 0.5:
				fail.append("evolution_card_outside_%s" % id)
			var compact := r.size.y < 140.0
			var pad := 12.0
			var icon_r := 15.0 if compact else 19.0
			var tx := r.position.x + pad + icon_r + 2.0 + icon_r + 8.0
			var tw := r.end.x - tx - pad
			var flavor := String(UpgradeDatabase.get_upgrade(id).get("flavor", ""))
			var flavor_h := ThemeDB.fallback_font.get_multiline_string_size(flavor, HORIZONTAL_ALIGNMENT_LEFT, tw, 7).y
			var flavor_limit := (62.0 - 39.0) if compact else (84.0 - 50.0)
			if flavor_h > flavor_limit + 0.5:
				fail.append("evolution_flavor_overflow_%s_%.1f" % [id, flavor_h])
			var effect_h := ThemeDB.fallback_font.get_multiline_string_size(c._evolution_effect_text(id), HORIZONTAL_ALIGNMENT_LEFT, r.size.x - pad * 2.0, 7).y
			var effect_limit := (r.size.y - (88.0 if compact else 133.0)) + 0.5
			if effect_h > effect_limit:
				fail.append("evolution_effect_overflow_%s_%.1f_%.1f" % [id, effect_h, effect_limit])
	if seen_evo.size() != evo_ids.size():
		fail.append("evolution_pages_missing_%d" % seen_evo.size())
	c._evo_page = 0
	if evo_pages > 1:
		c._evolution_turn(1)
		if int(c._evo_page) != 1:
			fail.append("evolution_page_turn_%d" % int(c._evo_page))
		c._evolution_turn(-1)
		if int(c._evo_page) != 0:
			fail.append("evolution_page_back_%d" % int(c._evo_page))
	if DescentDatabase.CURSED_CONTRACTS.size() != 5:
		fail.append("cursed_contract_count_%d" % DescentDatabase.CURSED_CONTRACTS.size())
	for sid in Seasonal.season_ids():
		var season_id := String(sid)
		var ev_w: float = (body.size.x - 10.0 * 2.0) / 3.0
		for id in UpgradeDatabase.event_ids(season_id):
			var def: Dictionary = UpgradeDatabase.get_upgrade(String(id))
			var card := UpgradeDatabase.make_card(String(id), maxi(2, int(def.get("min_rarity", 2))))
			var value_h := ThemeDB.fallback_font.get_multiline_string_size(String(card.get("value_text", "")), HORIZONTAL_ALIGNMENT_LEFT, ev_w - 28.0, 9).y
			if value_h > 40.5:
				fail.append("event_value_overflow_%s_%.1f" % [String(id), value_h])
	# v2.4.3: the Blood Moon moon icon must be a simple polygon. The v2.4
	# crescent crossed itself (its inner arc reached x = 1.14r, outside the
	# outer circle), so Godot logged "triangulation failed" and skipped it,
	# leaving the Blood Moon Blessing card without its icon.
	var moon_pts: PackedVector2Array = UiKit.moon_polygon(Vector2.ZERO, 20.0)
	var moon_crossings: Array = _polygon_self_intersections(moon_pts)
	var moon_area := 0.0
	for i in moon_pts.size():
		var p1: Vector2 = moon_pts[i]
		var p2: Vector2 = moon_pts[(i + 1) % moon_pts.size()]
		moon_area += p1.x * p2.y - p2.x * p1.y
	moon_area *= 0.5
	var moon_rmax := 0.0
	for p in moon_pts:
		moon_rmax = maxf(moon_rmax, p.length())
	print("MOON_POLY points=%d area=%.2f rmax=%.2f crossings=%d" % [moon_pts.size(), moon_area, moon_rmax, moon_crossings.size()])
	if moon_pts.size() < 8:
		fail.append("moon_poly_points_%d" % moon_pts.size())
	if moon_crossings.size() > 0:
		fail.append("moon_poly_self_intersects_%s" % str(moon_crossings.slice(0, 3)))
	if absf(moon_area) < 100.0:
		fail.append("moon_poly_area_%.1f" % moon_area)
	if moon_rmax > 20.0 * 1.001:
		fail.append("moon_poly_rmax_%.2f" % moon_rmax)
	var old_vp: Vector2i = get_viewport().size
	for size in [Vector2i(1280, 720), Vector2i(1024, 768), Vector2i(390, 844)]:
		get_viewport().size = size
		c.tab = want_tabs - 1
		c.queue_redraw()
		await _frames(3)
	get_viewport().size = old_vp
	c.queue_redraw()
	await _frames(2)
	print("CODEX_RESULT fail=%s tabs=%d tab=%d" % [str(fail), c._tab_buttons.size(), int(c.tab)])
	c.queue_free()
	if fail.is_empty():
		print("CODEX_OK")
		get_tree().quit(0)
	else:
		print("CODEX_FAIL")
		get_tree().quit(1)

func _migration() -> void:
	await _frames(2)
	var fail: Array = []
	var path := "user://rng_migration_test.json"
	var legacy := {
		"version": 1,
		"souls": 42.0,
		"highest_wave": 17,
		"run_history": [{"wave": 9, "souls": 5, "biome": "frostline"}],
		"descent": {"deepest_act": 2, "threat_unlocked": 1, "contracts_seen": ["iron_horde"]},
	}
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		fail.append("could_not_write")
	else:
		f.store_string(JSON.stringify(legacy))
		f.close()
	var old_file := SaveManager.save_file
	SaveManager.save_file = path
	var loaded: Dictionary = SaveManager._load_or_default()
	SaveManager.save_file = old_file
	if int(loaded.get("version", 0)) != 2:
		fail.append("version_not_upgraded")
	if absf(float(loaded.get("souls", 0.0)) - 42.0) > 0.01:
		fail.append("souls_lost")
	if int(loaded.get("highest_wave", 0)) != 17:
		fail.append("highest_lost")
	var descent: Dictionary = loaded.get("descent", {})
	if int(descent.get("deepest_act", 0)) != 2 or int(descent.get("threat_unlocked", 0)) != 1:
		fail.append("descent_lost")
	if not descent.has("daily") or not descent.daily.has("total_attempts"):
		fail.append("daily_defaults_missing")
	if int(descent.get("threat_selected", -1)) != 0:
		fail.append("threat_selected_default")
	var history: Array = loaded.get("run_history", [])
	if history.is_empty() or int(history[0].get("act", 0)) != 1:
		fail.append("history_not_sanitized")
	# v2.4: a v2.3.1-shaped save keeps its Winterfest progress and old badges,
	# and gains the new season blocks/keys with defaults (backfill, never rewrite).
	var v231_path := "user://rng_migration_v231_test.json"
	var v231 := {
		"version": 2,
		"souls": 1234.0,
		"highest_wave": 41,
		"achievements": ["event_cards_3", "event_bosses_both", "wave_40"],
		"event_cards_found": ["xmas_gift", "xmas_spirit", "xmas_candy_cane"],
		"winterfest": {"runs": 4, "gifts": 7, "bosses": ["krampus", "frost_king"], "collection_claimed": true},
		"descent": {"deepest_act": 4, "cleared": true, "titles": ["bellbreaker"], "threat_unlocked": 3},
	}
	var f2 := FileAccess.open(v231_path, FileAccess.WRITE)
	if f2 == null:
		fail.append("v231_could_not_write")
	else:
		f2.store_string(JSON.stringify(v231))
		f2.close()
		var old_file2 := SaveManager.save_file
		SaveManager.save_file = v231_path
		var loaded2: Dictionary = SaveManager._load_or_default()
		SaveManager.save_file = old_file2
		var wf2: Dictionary = loaded2.get("winterfest", {})
		if int(wf2.get("runs", -1)) != 4 or int(wf2.get("gifts", -1)) != 7 \
				or (wf2.get("bosses", []) as Array) != ["krampus", "frost_king"] \
				or not bool(wf2.get("collection_claimed", false)):
			fail.append("v231_winterfest_lost")
		if bool(wf2.get("entered", true)) or int(wf2.get("best_wave", -1)) != 0 \
				or int(wf2.get("biome_best_wave", -1)) != 0 or not (wf2.get("track_paid", [1]) as Array).is_empty() \
				or bool(wf2.get("badge", true)) or bool(wf2.get("title", true)):
			fail.append("v231_winterfest_backfill")
		var bm2: Dictionary = loaded2.get("blood_moon", {})
		if bm2.is_empty() or int(bm2.get("runs", -1)) != 0 or not (bm2.get("cards", [1]) as Array).is_empty() \
				or bool(bm2.get("badge", true)) or bool(bm2.get("track_claimed", true)) or bool(bm2.get("entered", true)):
			fail.append("v231_blood_moon_defaults")
		var ach2: Array = loaded2.get("achievements", [])
		if not ("event_cards_3" in ach2) or not ("event_bosses_both" in ach2) or not ("wave_40" in ach2):
			fail.append("v231_badges_lost")
		if (loaded2.get("event_cards_found", []) as Array).size() != 3:
			fail.append("v231_event_cards_lost")
		if absf(float(loaded2.get("souls", 0.0)) - 1234.0) > 0.01:
			fail.append("v231_souls_lost")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(v231_path))
	# v2.5: an old save without cursed_depth backfills to 0; a v2.5 save keeps
	# its depth and cursed_seen; malformed values sanitize to 0 / [].
	if int(loaded.get("cursed_depth", -1)) != 0:
		fail.append("cursed_depth_backfill_%s" % str(loaded.get("cursed_depth", null)))
	if not (loaded.get("descent", {}).get("cursed_seen", [1]) as Array).is_empty():
		fail.append("cursed_seen_backfill")
	var v25_path := "user://rng_migration_v25_test.json"
	var v25 := {
		"version": 2,
		"souls": 500.0,
		"cursed_depth": 60,
		"run_history": [{"wave": 62, "souls": 900, "biome": "frostline", "cursed_depth": 60, "cursed_id": "ember_storm"}],
		"descent": {"deepest_act": 5, "cleared": true, "cursed_seen": ["ember_storm", "bogus_curse"]},
	}
	var f3 := FileAccess.open(v25_path, FileAccess.WRITE)
	if f3 == null:
		fail.append("v25_could_not_write")
	else:
		f3.store_string(JSON.stringify(v25))
		f3.close()
		var old_file3 := SaveManager.save_file
		SaveManager.save_file = v25_path
		var loaded3: Dictionary = SaveManager._load_or_default()
		SaveManager.save_file = old_file3
		if int(loaded3.get("cursed_depth", 0)) != 60:
			fail.append("v25_cursed_depth_lost")
		var h3: Array = loaded3.get("run_history", [])
		if h3.is_empty() or int(h3[0].get("cursed_depth", 0)) != 60 or String(h3[0].get("cursed_id", "")) != "ember_storm":
			fail.append("v25_history_cursed_lost")
		var seen3: Array = loaded3.get("descent", {}).get("cursed_seen", [])
		if seen3 != ["ember_storm"]:
			fail.append("v25_cursed_seen_%s" % str(seen3))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(v25_path))
	var bad_path := "user://rng_migration_bad_cursed_test.json"
	var bad := {
		"version": 2,
		"cursed_depth": "abc",
		"descent": {"cursed_seen": "nope"},
		"run_history": [{"wave": 5, "cursed_depth": -9, "cursed_id": "nope"}],
	}
	var f4 := FileAccess.open(bad_path, FileAccess.WRITE)
	if f4 == null:
		fail.append("bad_cursed_could_not_write")
	else:
		f4.store_string(JSON.stringify(bad))
		f4.close()
		var old_file4 := SaveManager.save_file
		SaveManager.save_file = bad_path
		var loaded4: Dictionary = SaveManager._load_or_default()
		SaveManager.save_file = old_file4
		if int(loaded4.get("cursed_depth", -1)) != 0:
			fail.append("bad_cursed_depth_%s" % str(loaded4.get("cursed_depth", null)))
		if not (loaded4.get("descent", {}).get("cursed_seen", [1]) as Array).is_empty():
			fail.append("bad_cursed_seen")
		var h4: Array = loaded4.get("run_history", [])
		if h4.is_empty() or int(h4[0].get("cursed_depth", -1)) != 0 or not String(h4[0].get("cursed_id", "x")).is_empty():
			fail.append("bad_history_cursed")
		DirAccess.remove_absolute(ProjectSettings.globalize_path(bad_path))
	print("MIGRATION_RESULT fail=%s version=%d descent=%s" % [str(fail), int(loaded.get("version", 0)),
		str(descent.keys())])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if fail.is_empty():
		print("MIGRATION_OK")
		get_tree().quit(0)
	else:
		print("MIGRATION_FAIL")
		get_tree().quit(1)

func _date() -> void:
	await _frames(2)
	print("DATE_RESULT active=%s season=%s title=%s days_left=%d next=%s" % [str(Seasonal.is_active()),
		Seasonal.active_id(), Seasonal.event_title(), Seasonal.days_left(), Seasonal.next_id()])
	get_tree().quit(0)

## v2.4 --season: the season framework matrix in one process. Proves both
## windows on their boundaries, one season at a time, no event content leaking
## into normal runs or the other season, Winterfest parity, and that every
## registered season row carries its tag. Restores the save when done.
func _season() -> void:
	await _frames(2)
	var fail: Array = []
	var notes: Array = []
	var saved_data: Dictionary = SaveManager.data.duplicate(true)
	var saved_run: Dictionary = GameState.run.duplicate(true)
	var saved_stats: Dictionary = GameState.stats.duplicate(true)
	var saved_upgrades: Dictionary = GameState.run_upgrades.duplicate(true)
	var saved_banished: Array = GameState.banished.duplicate()
	var saved_synergies: Array = GameState.active_synergies.duplicate()
	var saved_seed: int = GameState.run_seed
	var saved_forced_biome: String = GameState.forced_biome
	# 1. Window boundaries: Sep 30 / Oct 1 / Oct 31 / Nov 1 and Nov 30 / Dec 1 / Jan 6 / Jan 7.
	var matrix := [
		["2026-09-30", "", "blood_moon"],
		["2026-10-01", "blood_moon", "winterfest"],
		["2026-10-31", "blood_moon", "winterfest"],
		["2026-11-01", "", "winterfest"],
		["2026-11-30", "", "winterfest"],
		["2026-12-01", "winterfest", "blood_moon"],
		["2026-12-15", "winterfest", "blood_moon"],
		["2027-01-06", "winterfest", "blood_moon"],
		["2027-01-07", "", "blood_moon"],
	]
	for row in matrix:
		var date := String(row[0])
		Seasonal.set_test_date(date)
		var want_active := String(row[1])
		var want_next := String(row[2])
		var got_active := Seasonal.active_id()
		var got_next := Seasonal.next_id()
		if got_active != want_active:
			fail.append("date %s active=%s want=%s" % [date, got_active, want_active])
		if got_next != want_next:
			fail.append("date %s next=%s want=%s" % [date, got_next, want_next])
		var want_featured := want_active if not want_active.is_empty() else want_next
		if Seasonal.featured_id() != want_featured:
			fail.append("date %s featured=%s want=%s" % [date, Seasonal.featured_id(), want_featured])
		print("SEASON_DATE date=%s active=%s next=%s title=%s days_left=%d" % [date, got_active, got_next, Seasonal.event_title(), Seasonal.days_left()])
	# Countdown / year text at the edges.
	Seasonal.set_test_date("2026-12-15")
	if Seasonal.event_title() != "WINTERFEST 2026" or Seasonal.days_left() != 23 or Seasonal.countdown_text() != "23 DAYS LEFT" or Seasonal.date_range_text() != "DEC 1 - JAN 6":
		fail.append("winterfest_parity_text")
	Seasonal.set_test_date("2027-01-06")
	if Seasonal.event_title() != "WINTERFEST 2026" or Seasonal.days_left() != 1 or Seasonal.countdown_text() != "1 DAY LEFT":
		fail.append("winterfest_last_day")
	Seasonal.set_test_date("2026-10-01")
	if Seasonal.event_title() != "BLOOD MOON 2026" or Seasonal.days_left() != 31 or Seasonal.countdown_text() != "31 DAYS LEFT" or Seasonal.date_range_text() != "OCT 1 - OCT 31":
		fail.append("blood_moon_open_text")
	Seasonal.set_test_date("2026-10-31")
	if Seasonal.days_left() != 1 or Seasonal.countdown_text() != "1 DAY LEFT":
		fail.append("blood_moon_last_day")
	Seasonal.set_test_date("2026-09-30")
	if Seasonal.countdown_text("blood_moon") != "RETURNS OCTOBER 1" or Seasonal.event_title("blood_moon") != "BLOOD MOON 2026":
		fail.append("blood_moon_off_text")
	Seasonal.set_test_date("2026-12-23")
	if Seasonal.event_title("blood_moon") != "BLOOD MOON 2027":
		fail.append("blood_moon_next_year_title_%s" % Seasonal.event_title("blood_moon"))
	# 2. One season at a time across two full years.
	var d := {"year": 2026, "month": 1, "day": 1, "hour": 0, "minute": 0, "second": 0}
	var overlap := 0
	for i in 730:
		var open := 0
		for sid in Seasonal.season_ids():
			if Seasonal.is_window_open(String(sid), d):
				open += 1
		if open > 1:
			overlap += 1
		d = Time.get_datetime_dict_from_unix_time(Time.get_unix_time_from_datetime_dict(d) + 86400)
	if overlap > 0:
		fail.append("windows_overlap_%d" % overlap)
	# 3. Off-date leak checks: no event biome, boss, card, gate, Daily route or
	#    briefing entry from any season while no window is open.
	var event_biomes: Array = []
	var event_bosses: Array = []
	var event_cards: Array = []
	for sid in Seasonal.season_ids():
		var s := Seasonal.season(String(sid))
		if not event_biomes.has(String(s.get("biome", ""))):
			event_biomes.append(String(s.get("biome", "")))
		for b in s.get("bosses", []):
			if not event_bosses.has(String(b)):
				event_bosses.append(String(b))
		for c in s.get("cards", []):
			if not event_cards.has(String(c)):
				event_cards.append(String(c))
	for off_date in ["2026-09-30", "2026-11-01", "2026-11-30", "2027-01-07", "2026-06-15"]:
		Seasonal.set_test_date(String(off_date))
		if Seasonal.is_active():
			fail.append("off_date_active_%s" % String(off_date))
		for i in 120:
			var b := Balance.pick_biome(float(i) / 119.0, Seasonal.active_id())
			if b in event_biomes:
				fail.append("off_biome_leak_%s_%s" % [String(off_date), b])
				break
		for w in [10, 20, 30, 40, 50, 60]:
			var boss := Balance.boss_type_for_wave(int(w), Seasonal.active_id())
			if boss in event_bosses:
				fail.append("off_boss_leak_%s_w%d_%s" % [String(off_date), int(w), boss])
		var elig := UpgradeDatabase.eligible_ids([], {})
		for cid in event_cards:
			if cid in elig:
				fail.append("off_card_leak_%s_%s" % [String(off_date), cid])
		var gates := DescentDatabase.gate_biomes("frostline", Seasonal.active_id())
		for eb in event_biomes:
			if eb in gates:
				fail.append("off_gate_leak_%s_%s" % [String(off_date), eb])
		for gate in DailyRun.route_for(String(off_date)):
			if String(gate.get("biome", "")) in event_biomes:
				fail.append("off_daily_leak_%s_%s" % [String(off_date), String(gate.get("biome", ""))])
		var briefing := GameState.next_run_briefing()
		if not String(briefing.get("biome", "")).is_empty() or String(briefing.get("first_boss", "")) != "ALPHA BRUTE":
			fail.append("off_briefing_leak_%s" % String(off_date))
		GameState.start_run("", "")
		if not String(GameState.run.get("event", "")).is_empty():
			fail.append("off_run_event_%s" % String(off_date))
		if String(GameState.run.get("biome", "")) in event_biomes:
			fail.append("off_run_biome_%s" % String(off_date))
		GameState.run = {}
	# 4. On-date activation for each season: its biome, bosses, cards and gates
	#    appear; the other season's do not.
	for sid in Seasonal.season_ids():
		var season_id := String(sid)
		var s := Seasonal.season(season_id)
		var on_date := "2026-12-15" if season_id == "winterfest" else "2026-10-15"
		Seasonal.set_test_date(on_date)
		if Seasonal.active_id() != season_id:
			fail.append("on_date_active_%s_%s" % [season_id, Seasonal.active_id()])
		var biome := String(s.get("biome", ""))
		var content_ready := Balance.BIOMES.has(biome)
		var seen_biome := false
		for i in 200:
			var b := Balance.pick_biome(float(i) / 199.0, Seasonal.active_id())
			if b == biome:
				seen_biome = true
			for other in Seasonal.season_ids():
				if String(other) != season_id and b == Seasonal.biome(String(other)):
					fail.append("cross_biome_%s_%s" % [season_id, b])
		if content_ready and not seen_biome:
			fail.append("on_biome_never_rolled_%s" % season_id)
		var bosses: Array = s.get("bosses", [])
		if content_ready and bosses.size() >= 2:
			if Balance.boss_type_for_wave(10, Seasonal.active_id()) != String(bosses[0]):
				fail.append("on_boss10_%s_%s" % [season_id, Balance.boss_type_for_wave(10, Seasonal.active_id())])
			if Balance.boss_type_for_wave(20, Seasonal.active_id()) != String(bosses[1]):
				fail.append("on_boss20_%s_%s" % [season_id, Balance.boss_type_for_wave(20, Seasonal.active_id())])
		if Balance.boss_type_for_wave(30, Seasonal.active_id()) != "bellkeeper" or Balance.boss_type_for_wave(40, Seasonal.active_id()) != "hollow_sun":
			fail.append("on_shared_finale_%s" % season_id)
		var elig := UpgradeDatabase.eligible_ids([], {})
		for cid in s.get("cards", []):
			if UpgradeDatabase.UPGRADES.has(String(cid)) and not (String(cid) in elig):
				fail.append("on_card_missing_%s_%s" % [season_id, String(cid)])
		for other in Seasonal.season_ids():
			if String(other) == season_id:
				continue
			for cid in Seasonal.cards(String(other)):
				if String(cid) in elig:
					fail.append("cross_card_%s_%s" % [season_id, String(cid)])
		var gates := DescentDatabase.gate_biomes("frostline", Seasonal.active_id())
		if content_ready and not (biome in gates):
			fail.append("on_gate_missing_%s" % season_id)
		var briefing := GameState.next_run_briefing()
		var want_biome := String(Balance.BIOMES.get(biome, {}).get("name", "")).to_upper()
		if content_ready and String(briefing.get("biome", "")) != want_biome:
			fail.append("on_briefing_biome_%s_%s" % [season_id, String(briefing.get("biome", ""))])
		if content_ready and bosses.size() >= 1:
			var want_boss := String(Balance.ZOMBIE_TYPES.get(String(bosses[0]), {}).get("name", "")).to_upper()
			if String(briefing.get("first_boss", "")) != want_boss:
				fail.append("on_briefing_boss_%s_%s" % [season_id, String(briefing.get("first_boss", ""))])
		GameState.start_run("", "")
		if String(GameState.run.get("event", "")) != season_id:
			fail.append("on_run_event_%s_%s" % [season_id, String(GameState.run.get("event", ""))])
		GameState.run = {}
	# 5. Winterfest parity on its own date.
	Seasonal.set_test_date("2026-12-15")
	if Balance.pick_biome(0.0, "winterfest") != "frostline" or Balance.pick_biome(0.99, "winterfest") != "frostfall":
		fail.append("winterfest_biome_parity")
	if Balance.boss_type_for_wave(10, "winterfest") != "krampus" or Balance.boss_type_for_wave(20, "winterfest") != "frost_king":
		fail.append("winterfest_boss_parity")
	if UpgradeDatabase.event_ids("winterfest").size() != 6:
		fail.append("winterfest_card_count_%d" % UpgradeDatabase.event_ids("winterfest").size())
	if not ("frostfall" in DescentDatabase.gate_biomes("frostline", "winterfest")):
		fail.append("winterfest_gate_parity")
	if Balance.boss_type_for_wave(10, true) != "krampus":
		fail.append("legacy_bool_boss")
	# 6. Force switches.
	Seasonal.set_test_date("2026-06-15")
	Seasonal.set_test_force("off")
	if Seasonal.is_active():
		fail.append("force_off_failed")
	Seasonal.set_test_force("winterfest")
	if Seasonal.active_id() != "winterfest":
		fail.append("force_winterfest_failed")
	Seasonal.set_test_force("blood_moon")
	if Seasonal.active_id() != "blood_moon":
		fail.append("force_blood_moon_failed")
	Seasonal.set_test_force("on")
	if Seasonal.active_id() != "winterfest":
		fail.append("force_on_failed")
	Seasonal.clear_test_overrides()
	# 7. Registry completeness: every registered row exists and carries its tag.
	for sid in Seasonal.season_ids():
		var season_id := String(sid)
		var s := Seasonal.season(season_id)
		var missing: Array = []
		if not Balance.BIOMES.has(String(s.get("biome", ""))):
			missing.append("biome:%s" % String(s.get("biome", "")))
		for b in s.get("bosses", []):
			if not Balance.ZOMBIE_TYPES.has(String(b)):
				missing.append("boss:%s" % String(b))
		for c in s.get("cards", []):
			if not UpgradeDatabase.UPGRADES.has(String(c)):
				missing.append("card:%s" % String(c))
		if missing.is_empty():
			if String(Balance.BIOMES.get(String(s.biome), {}).get("event", "")) != season_id:
				fail.append("biome_tag_%s" % season_id)
			for b in s.get("bosses", []):
				if String(Balance.ZOMBIE_TYPES.get(String(b), {}).get("event", "")) != season_id:
					fail.append("boss_tag_%s_%s" % [season_id, String(b)])
			for c in s.get("cards", []):
				if String(UpgradeDatabase.UPGRADES.get(String(c), {}).get("event", "")) != season_id:
					fail.append("card_tag_%s_%s" % [season_id, String(c)])
		else:
			fail.append("%s missing %s" % [season_id, str(missing)])
	# Restore state.
	SaveManager.data = saved_data
	SaveManager.save_game()
	GameState.run = saved_run
	GameState.stats = saved_stats
	GameState.run_upgrades = saved_upgrades
	GameState.banished = saved_banished
	GameState.active_synergies = saved_synergies
	GameState.run_seed = saved_seed
	GameState.forced_biome = saved_forced_biome
	print("SEASON_RESULT fail=%s notes=%s" % [str(fail), str(notes)])
	if fail.is_empty():
		print("SEASON_OK")
		get_tree().quit(0)
	else:
		print("SEASON_FAIL")
		get_tree().quit(1)

func _audio() -> void:
	var cap := AudioEffectCapture.new()
	AudioServer.add_bus_effect(0, cap)
	await _frames(12)
	var mp: AudioStreamPlayer = AudioManager.music_player
	var mi := AudioServer.get_bus_index(AudioManager.MUSIC_BUS)
	var stream_ok := mp != null and mp.stream != null
	var playing_ok := mp != null and mp.playing
	var pos0 := mp.get_playback_position() if mp != null else -1.0
	var vol := AudioServer.get_bus_volume_db(mi) if mi != -1 else -99.0
	var muted := AudioServer.is_bus_mute(mi) if mi != -1 else true
	print("AUDIO_RESULT playing=%s stream=%s pos=%.3f db=%.2f muted=%s" % [str(playing_ok), stream_ok, pos0, vol, str(muted)])
	if not stream_ok or not playing_ok or muted or vol < -60.0:
		print("AUDIO_FAIL")
		get_tree().quit(1)
		return
	var pos1 := mp.get_playback_position()
	var peak := 0.0
	var progress_until := Time.get_ticks_msec() + 1500
	while Time.get_ticks_msec() < progress_until:
		await get_tree().process_frame
		pos1 = mp.get_playback_position()
		var avail := cap.get_frames_available()
		if avail > 0:
			var buf := cap.get_buffer(avail)
			for frame in buf:
				peak = maxf(peak, absf(frame.x))
	print("AUDIO_PROGRESS pos=%.3f peak=%.4f" % [pos1, peak])
	if pos1 <= pos0:
		print("AUDIO_FAIL advancing")
		get_tree().quit(1)
		return
	if peak < 0.01:
		print("AUDIO_FAIL silent")
		get_tree().quit(1)
		return
	var song_len := mp.stream.get_length()
	mp.seek(maxf(0.0, song_len - 1.0))
	var loop_start := mp.get_playback_position()
	var wrapped := false
	var loop_until := Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < loop_until:
		await get_tree().process_frame
		var p := mp.get_playback_position()
		if p >= 0.0 and p < 1.5:
			wrapped = true
			break
	var loop_peak := 0.0
	if wrapped:
		var post_until := Time.get_ticks_msec() + 1000
		while Time.get_ticks_msec() < post_until:
			await get_tree().process_frame
			var avail2 := cap.get_frames_available()
			if avail2 > 0:
				var buf2 := cap.get_buffer(avail2)
				for frame in buf2:
					loop_peak = maxf(loop_peak, absf(frame.x))
	print("AUDIO_LOOP length=%.2f start=%.2f end=%.2f wrapped=%s peak=%.4f" % [song_len, loop_start, mp.get_playback_position(), str(wrapped), loop_peak])
	if not wrapped or loop_peak < 0.01:
		print("AUDIO_FAIL loop")
		get_tree().quit(1)
		return
	print("AUDIO_OK")
	get_tree().quit(0)

func _achievements() -> void:
	await _frames(2)
	SaveManager.data["achievements"] = []
	SaveManager.data["total_bosses"] = 1
	SaveManager.data["total_elites"] = 25
	SaveManager.data["total_golden"] = 5
	SaveManager.data["highest_wave"] = 30
	var toasts := [0]
	GameState.notification.connect(func(_text, _color): toasts[0] += 1)
	var earned := GameState.check_achievements("test", true)
	print("ACHIEVEMENT_RESULT earned=%d unlocked=%d toasts=%d" % [earned.size(), GameState.achievements().size(), int(toasts[0])])
	if earned.size() < 6 or GameState.achievements().size() < 6 or int(toasts[0]) != 1:
		print("ACHIEVEMENT_FAIL")
		get_tree().quit(1)
		return
	print("ACHIEVEMENT_OK")
	get_tree().quit(0)

func _profile() -> void:
	if "--profile-small" in OS.get_cmdline_user_args():
		DisplayServer.window_set_size(Vector2i(960, 540))
	await _frames(5)
	var overlay = load("res://scripts/ui/profile_overlay.gd").new()
	var host := get_tree().current_scene
	if host == null:
		host = self
	host.add_child(overlay)
	await _frames(12)
	await _shot("16_profile")
	if "--profile-small" in OS.get_cmdline_user_args():
		overlay._scroll_by(9999.0)
		await _frames(3)
		await _shot("17_profile_scrolled")
	var badges := AchievementDatabase.count()
	var season_rows: int = overlay._season_rows().size()
	print("PROFILE_RESULT badges=%d unlocked=%d panel=%s season_rows=%d" % [badges, GameState.achievements().size(), str(overlay._panel.size), season_rows])
	if badges != AchievementDatabase.count() or overlay.back_btn == null or overlay._panel.size.x <= 0.0:
		print("PROFILE_FAIL")
		get_tree().quit(1)
	if season_rows != Seasonal.season_ids().size() * 3:
		print("PROFILE_FAIL season_rows=%d" % season_rows)
		get_tree().quit(1)
	overlay.queue_free()
	await _frames(2)
	print("PROFILE_OK")
	get_tree().quit(0)

## v2.4 slice 0: one release-truth assertion. The in-game display, project
## settings, README, GAME-GUIDE, site and roadmap must all name the same
## version, so drift fails a harness instead of shipping.
func _version_truth_fail() -> String:
	var v := String(Balance.GAME_VERSION)
	var proj := String(ProjectSettings.get_setting("application/config/version", ""))
	if proj != v:
		return "project.godot version %s != GAME_VERSION %s" % [proj, v]
	var checks := [
		["res://README.md", "**Version %s" % v],
		["res://GAME-GUIDE.txt", "Version %s" % v],
		["res://site/index.html", "v%s" % v],
		["res://site/data.js", "(v%s)" % v],
		["res://ROADMAP.md", "**Current release:** v%s" % v],
	]
	for c in checks:
		var f := FileAccess.open(String(c[0]), FileAccess.READ)
		if f == null:
			return "cannot read %s" % String(c[0])
		var text := f.get_as_text()
		f.close()
		if not text.contains(String(c[1])):
			return "%s does not mention %s" % [String(c[0]), String(c[1])]
	return ""

func _meta() -> void:
	var fail := ""
	var version_fail := _version_truth_fail()
	print("META_VERSION game=%s project=%s truth=%s" % [String(Balance.GAME_VERSION),
		String(ProjectSettings.get_setting("application/config/version", "")),
		"ok" if version_fail.is_empty() else version_fail])
	var ids := AchievementDatabase.all_ids()
	print("META_ACHIEVEMENTS count=%d" % ids.size())
	if ids.size() != AchievementDatabase.count():
		fail = "achievement count"
	var keystones := SkillTreeDatabase.keystone_ids()
	print("META_KEYSTONES count=%d" % keystones.size())
	# v2.1 Deep Constellation added four keystones (Chaos c12/c23, Descent
	# s12/s23) to the legacy eight. Their behaviour is gated by --tree.
	if keystones.size() != 12:
		fail = "keystone count"
	for k in keystones:
		if SkillTreeDatabase.identity_text(String(k)).is_empty():
			fail = "missing identity %s" % k
	# Pacts unlock only after one rebirth; test-save only.
	SaveManager.data["rebirth_count"] = maxi(1, int(SaveManager.data.get("rebirth_count", 0)))
	var pact_res := GameState.set_pact("pact_berserker")
	print("META_PACT select=%s active=%s" % [str(pact_res.get("ok", false)), GameState.selected_pact()])
	if not bool(pact_res.get("ok", false)) or GameState.selected_pact() != "pact_berserker":
		fail = "pact selection"
	var bad := GameState.set_pact("pact_unknown")
	if bool(bad.get("ok", false)):
		fail = "unknown pact accepted"
	# Presets: one valid slot, one corrupt slot, no Souls are spent.
	# A preset stores a PLAN, not progress. Loading one never buys nodes, so the
	# ranks in the save must be exactly the same before and after. Compare the
	# contents, not "is empty": this save may legitimately own skill ranks
	# (Fast Forward and friends), and the old emptiness check failed only when
	# this harness happened to run after one that had reset the save.
	var souls_before := GameState.souls()
	var ranks_before: Dictionary = SaveManager.data.skill_ranks.duplicate(true)
	var order: Array = SkillTreeDatabase.build_order()
	var save_res := GameState.save_preset(0, order, ["bullet_damage"], "")
	var pdata: Array = GameState.presets()
	pdata[1] = {"order": "not-an-array"}
	SaveManager.data["presets"] = pdata
	var load_res := GameState.load_preset(0)
	print("META_PRESET save=%s load=%s nodes=%d" % [str(save_res.get("ok", false)), str(load_res.get("ok", false)), GameState.preset_order(0).size()])
	if not bool(save_res.get("ok", false)) or not bool(load_res.get("ok", false)):
		fail = "preset save/load"
	if GameState.preset_order(0).size() != order.size():
		fail = "preset order lost"
	if GameState.preset_order(1).size() != 0:
		fail = "corrupt preset not isolated"
	var clear_res := GameState.clear_preset(1)
	if not bool(clear_res.get("ok", false)) or not GameState.presets()[1].is_empty():
		fail = "preset clear"
	if not is_equal_approx(GameState.souls(), souls_before) or SaveManager.data.skill_ranks != ranks_before:
		fail = "preset spent resources"
	print("META_PRESET_RANKS before=%s after=%s souls_start=%.0f souls_end=%.0f" % [
		str(ranks_before), str(SaveManager.data.skill_ranks), souls_before, GameState.souls()])
	# Preview must agree with the real rebirth, which is called once on test-save.
	SaveManager.data["life_souls"] = 5000.0
	SaveManager.data["life_best_wave"] = 20
	SaveManager.data["highest_wave"] = maxi(20, int(SaveManager.data.get("highest_wave", 1)))
	SaveManager.data.unlocked["rebirth"] = true
	SaveManager.data["souls"] = 123.0
	var preview := GameState.rebirth_preview()
	var gain_before := int(preview.get("gain", 0))
	var result := GameState.do_rebirth()
	print("META_PREVIEW gain=%d real=%d next=%s" % [gain_before, int(result.get("gain", 0)), str(preview.get("next_point_souls", 0.0))])
	if gain_before != int(result.get("gain", 0)) or gain_before < 1:
		fail = "preview gain mismatch"
	if GameState.souls() != 0.0 or GameState.rebirth_count() < 1:
		fail = "rebirth reset mismatch"
	# Event-driven achievement checks, no per-frame scan.
	SaveManager.data["total_bosses"] = maxi(1, int(SaveManager.data.get("total_bosses", 0)))
	SaveManager.data["total_elites"] = maxi(25, int(SaveManager.data.get("total_elites", 0)))
	SaveManager.data["total_golden"] = maxi(5, int(SaveManager.data.get("total_golden", 0)))
	GameState.check_achievements("meta", false)
	print("META_AWARDS count=%d" % GameState.achievements().size())
	if GameState.achievements().size() < 4:
		fail = "achievement backfill"
	# Every keystone must produce a visible, checkable effect once owned.
	var ks_checks := []
	for k in keystones:
		SaveManager.data.skill_ranks[String(k)] = 1
	GameState.stats = GameState.compute_stats()
	ks_checks.append(["o14", is_equal_approx(GameState.damage_vs_elite_multiplier(true, false), 1.20)])
	ks_checks.append(["d19", is_equal_approx(GameState.bloodbound_overheal_cap(), 30.0)])
	ks_checks.append(["d14", float(GameState.stats.get("shield", 0.0)) > 0.0])
	ks_checks.append(["u22", GameState.golden_escape_seconds(7.0) > 7.0])
	ks_checks.append(["u14", GameState.skip_heal_fraction() > float(Balance.SKIP_HEAL_FRACTION)])
	ks_checks.append(["o24", is_equal_approx(GameState.extinction_blast_damage(100.0), 50.0)])
	# FORTRESS: breaking a true shield pulses; test the signal once on a scratch run.
	var saved_run: Dictionary = GameState.run.duplicate(true)
	var saved_stats: Dictionary = GameState.stats.duplicate(true)
	GameState.run = {"active": true, "hp": 100.0, "max_hp": 100.0, "shield": 1.0, "revives": 0, "revives_used": 0}
	GameState.stats["armor"] = 0.0
	GameState.stats["damage_reduction"] = 0.0
	GameState._fortress_cooldown = 0.0
	var broke := [false]
	var on_broke := func() -> void: broke[0] = true
	GameState.shield_broken.connect(on_broke)
	GameState.damage_player(50.0)
	GameState.shield_broken.disconnect(on_broke)
	ks_checks.append(["d24", bool(broke[0])])
	# DYNASTY: only the first draft of a run is boosted, rerolls included.
	GameState.run = {"drafts_taken": 0}
	GameState.begin_level_draft()
	var dynasty_first := GameState.dynasty_active()
	GameState.finish_level_draft()
	ks_checks.append(["u24", dynasty_first and not GameState.dynasty_active()])
	GameState.run = saved_run
	GameState.stats = saved_stats
	for k in keystones:
		if SkillTreeDatabase.identity_text(String(k)).is_empty():
			fail = "identity %s" % k
	for entry in ks_checks:
		if not bool(entry[1]):
			fail = "keystone effect %s" % String(entry[0])
	for k in keystones:
		SaveManager.data.skill_ranks.erase(String(k))
	GameState.stats = GameState.compute_stats()
	print("META_KEYSTONE_EFFECTS checked=%d ok=%s" % [ks_checks.size(), str(fail.is_empty())])
	# A pact applies once per run and survives a save round-trip.
	var damage_before := float(GameState.compute_stats().get("damage", 0.0))
	SaveManager.save_game()
	var reloaded := SaveManager._load_or_default()
	var damage_after := float(GameState.compute_stats().get("damage", 0.0))
	var pact_ok := GameState.selected_pact() == "pact_berserker" and is_equal_approx(damage_before, damage_after) and String(reloaded.get("selected_pact", "")) == "pact_berserker"
	print("META_PACT_PERSIST active=%s once=%s" % [GameState.selected_pact(), str(pact_ok)])
	if not pact_ok:
		fail = "pact doubled or lost"
	# v2.5: six pacts, and the two new ones apply their bonus and cost once.
	var pact_ids: Array = PactDatabase.all_ids()
	print("META_PACTS count=%d ids=%s" % [pact_ids.size(), str(pact_ids)])
	if pact_ids.size() != 6:
		fail = "pact count %d" % pact_ids.size()
	for pid in ["pact_reckless", "pact_harvester"]:
		var pdef: Dictionary = PactDatabase.get_pact(pid)
		if pdef.is_empty() or String(pdef.get("bonus", "")).is_empty() or String(pdef.get("cost", "")).is_empty():
			fail = "missing pact %s" % pid
	var base_stats := GameState.compute_stats_for({}, {}, "")
	var reckless := GameState.compute_stats_for({}, {}, "pact_reckless")
	var reckless_ok := is_equal_approx(float(reckless.damage), float(base_stats.damage) * 1.60) \
		and is_equal_approx(float(reckless.fire_rate), float(base_stats.fire_rate) * 1.20) \
		and is_equal_approx(float(reckless.max_hp), round(float(base_stats.max_hp) * 0.60)) \
		and is_equal_approx(float(reckless.healing_mult), 0.70)
	var harvester := GameState.compute_stats_for({}, {}, "pact_harvester")
	var harvester_ok := is_equal_approx(float(harvester.soul_drop_chance_add), 0.06) \
		and is_equal_approx(float(harvester.soul_drop_value_add), 1.0) \
		and is_equal_approx(float(harvester.damage), float(base_stats.damage) * 0.80) \
		and is_equal_approx(float(harvester.max_hp), round(float(base_stats.max_hp) * 0.85)) \
		and is_equal_approx(float(harvester.soul_gain), float(base_stats.soul_gain))
	print("META_PACT_V25 reckless=%s harvester=%s" % [str(reckless_ok), str(harvester_ok)])
	if not reckless_ok:
		fail = "reckless pact effects"
	if not harvester_ok:
		fail = "harvester pact effects"
	if not is_equal_approx(Balance.soul_pickup_chance(0.0, 0.06), Balance.SOUL_PICKUP_CHANCE + 0.06):
		fail = "harvester drop chance"
	if Balance.soul_pickup_value(10, 1.0) != Balance.soul_pickup_value(10) + 1:
		fail = "harvester drop value"
	GameState.set_pact("")
	if fail.is_empty() and not version_fail.is_empty():
		fail = "version truth: %s" % version_fail
	if fail.is_empty():
		print("META_OK")
		get_tree().quit(0)
	else:
		print("META_FAIL %s" % fail)
		get_tree().quit(1)

## v1.7 - LOBBY. Boots the real main scene and drives every lobby surface:
## page switching, the access toggles, audio presets, run history, the goal
## readout and the persistent side panel. Fails loudly instead of silently.
func _find_check(node: Node, prefix: String) -> bool:
	if node is CheckButton and (node as CheckButton).text.begins_with(prefix):
		return true
	for child in node.get_children():
		if _find_check(child, prefix):
			return true
	return false


func _find_check_node(node: Node, prefix: String) -> CheckButton:
	if node is CheckButton and (node as CheckButton).text.begins_with(prefix):
		return node
	for child in node.get_children():
		var hit := _find_check_node(child, prefix)
		if hit != null:
			return hit
	return null


func _find_button(node: Node, text: String) -> Button:
	if node is Button and not (node is CheckButton) and (node as Button).text == text:
		return node
	for child in node.get_children():
		var hit := _find_button(child, text)
		if hit != null:
			return hit
	return null


## What a lobby toggle card currently says. The subtitle reads
## "ON  -  SHAKE, FLASHES & AMBIENCE" or "OFF  -  ...", so the first whitespace
## token is the state; the rest is a fixed description. Comparing the whole
## string against a fresh repaint would always differ (colours, "nothing changed"
## paths), and searching for "ON" as a substring is wrong: the signal-mode
## subtitle ends in "COLOUR ONLY", so it contains "ON" whenever it is OFF.
func _toggle_says_on(label: Label) -> bool:
	return String(label.text).strip_edges().split(" ", false)[0] == "ON"


func _lobby() -> void:
	await _frames(8)
	var menu := get_tree().current_scene
	if menu == null or not menu.has_method("_set_page"):
		print("LOBBY_FAIL no_lobby_scene")
		get_tree().quit(1)
		return
	var fail := ""
	# Every page must swap cleanly and leave the right cards visible.
	for i in 4:
		menu.call("_set_page", i, false)
		await _frames(2)
		var visible := 0
		for id in menu.cards:
			if (menu.cards[id] as Button).visible:
				visible += 1
		if visible < 1:
			fail = "page %d has no cards" % i
	# Hotkeys route through the same page setter.
	menu.call("_set_page", 0, false)
	menu.call("_cycle_page", 1)
	await _frames(1)
	var tab_page := int(menu.page)
	for i in 4:
		menu.call("_set_page", i, false)
		await _frames(2)
	# No card may spill out of the content column or under the side panel.
	menu.call("_set_page", 3, false)
	await _frames(3)
	var column_right := 0.0
	for id in menu.cards:
		var b: Button = menu.cards[id]
		if not b.visible:
			continue
		var right: float = b.position.x + b.size.x
		column_right = maxf(column_right, right)
		if right > float(menu._side_rect.position.x) - 1.0 and float(menu._side_rect.size.x) > 0.0:
			fail = "card %s overflows the content column (%.0f > %.0f)" % [
				String(id), right, float(menu._side_rect.position.x)]
	# Every visible card's copy must fit inside the card, at every text size.
	for scale in [1.0, 1.3]:
		GameState.set_access("ui_scale", scale)
		menu.call("_refresh_all_copy")
		menu._dirty = true
		menu.call("_layout")
		await _frames(1)
		var chip: Label = menu.sub_labels.get("ui_scale", null)
		if chip != null and not chip.text.contains("%d%%" % int(round(scale * 100.0))):
			fail = "text scale chip did not follow the setting at %d%%" % int(round(scale * 100.0))
		for p in 4:
			menu.call("_set_page", p, false)
			await _frames(2)
			for id in menu.cards:
				var card: Button = menu.cards[id]
				if not card.visible:
					continue
				for part in ["Title", "Subtitle"]:
					var lab := card.get_node_or_null(part) as Label
					if lab == null:
						continue
					if lab.get_minimum_size().x > card.size.x - 18.0:
						fail = "card copy overflows at %d%%: %s/%s (%.0f > %.0f)" % [
							int(round(scale * 100.0)), String(id), part,
							lab.get_minimum_size().x, card.size.x - 18.0]
	GameState.set_access("ui_scale", 1.0)
	# Paging by keyboard must land focus somewhere you can actually see
	# and press, otherwise Enter does nothing after a page switch.
	menu.call("_set_page", 3, true, true)
	await _frames(2)
	var focus_owner := menu.get_viewport().gui_get_focus_owner()
	if focus_owner == null:
		fail = "keyboard paging left no focused control"
	elif not focus_owner.visible or not menu.is_ancestor_of(focus_owner):
		fail = "keyboard paging focused a hidden control"
	# Toggles.
	var before := bool(GameState.get_setting("reduced_motion", false))
	menu.call("_toggle", "reduced_motion")
	await _frames(1)
	var after := bool(GameState.get_setting("reduced_motion", false))
	if before == after:
		fail = "reduced_motion toggle did not stick"
	if not after and GameState.reduced_motion():
		fail = "reduced_motion readback mismatch"
	menu.call("_toggle", "signal_mode")
	await _frames(1)
	var signal_ok := bool(GameState.get_setting("signal_mode", false))
	# The options footer must describe the switches, not a hard-coded default.
	for pair in [[false, false], [true, false], [false, true], [true, true]]:
		var line := String(menu.call("_options_note", pair[0], pair[1])).to_lower()
		if bool(pair[0]) and not line.contains("reduced"):
			fail = "options note omits reduced motion while it is on"
		if not bool(pair[0]) and line.contains("reduced"):
			fail = "options note claims reduced motion while it is off"
		if bool(pair[1]) and not line.contains("signal"):
			fail = "options note omits signal mode while it is on"
	# A setting changed from outside the lobby (the pause menu, the harness) must
	# still update the card copy, otherwise the pane contradicts itself.
	GameState.set_access("reduced_motion", true)
	await _frames(1)
	var motion_sub := menu.cards["motion"].get_node_or_null("Subtitle") as Label
	if motion_sub != null and not motion_sub.text.begins_with("ON"):
		fail = "card copy ignored an external settings change"
	GameState.set_access("reduced_motion", false)
	# The same must hold for every switch: after a flip from anywhere, the card's
	# subtitle has to agree with the setting again. This is silent and sticky -
	# later checks run after this point and would only mask an earlier failure -
	# so a mismatch is queued and applied at the very end instead of overwriting
	# `fail` here.
	var stale_toggles: Array = []
	for key in menu.TOGGLE_KEYS:
		var was := bool(GameState.get_setting(key, false))
		GameState.set_access(key, not was)
		await _frames(1)
		var sub: Label = menu.sub_labels.get(key, null)
		if sub == null:
			stale_toggles.append("%s has no subtitle" % key)
			GameState.set_access(key, was)
			await _frames(1)
			continue
		var said_on := _toggle_says_on(sub)
		# Verdict first, restore second. Writing the verdict after the restore
		# would test nothing: set_access() saves the game, and the save write
		# reaches back into the lobby, so by the time the restore returns the
		# subtitle may have been repainted by the restore's own save. The queue
		# exists because `fail` is overwritten by later checks; the restore still
		# has to happen immediately so the flipped value leaks nowhere.
		if said_on != (not was):
			stale_toggles.append("%s left saying %s after turning %s" % [
				key, "ON" if said_on else "OFF", "ON" if not was else "OFF"])
		GameState.set_access(key, was)
		await _frames(1)
		if _toggle_says_on(sub) != was:
			stale_toggles.append("%s left saying %s after turning back %s" % [
				key, "ON" if _toggle_says_on(sub) else "OFF", "ON" if was else "OFF"])
	# Text scale cycles 100 -> 115 -> 130 -> 100, in that order.
	GameState.set_access("ui_scale", 1.0)
	var expected := [115, 130, 100]
	for i in expected.size():
		menu.call("_cycle_text_scale")
		await _frames(1)
		var got := int(round(GameState.ui_text_scale() * 100.0))
		if got != int(expected[i]):
			fail = "ui text scale step %d was %d, expected %d" % [i, got, int(expected[i])]
	# Audio presets rewrite both volumes and persist their name.
	GameState.apply_audio_preset("quiet")
	var quiet_ok := is_equal_approx(float(GameState.get_setting("music_volume", 1.0)), 0.32) 		and GameState.audio_preset() == "quiet"
	GameState.apply_audio_preset("standard")
	# Run history: recorded, capped at five, newest first.
	GameState.record_run_history({"wave": 12, "total": 340, "biome": "frostline", "elapsed": 300.0}) 
	GameState.record_run_history({"wave": 27, "total": 910, "biome": "ash", "elapsed": 812.0})
	var history := GameState.run_history()
	var history_ok := history.size() == 2 and int(history[0].get("wave", 0)) == 27 		and GameState.recent_best_wave() == 27
	for i in 9:
		GameState.record_run_history({"wave": 3, "total": 10, "elapsed": 60.0})
	# The RECORDS pane must draw what was actually recorded, not a stale copy.
	menu.call("_set_page", 2, false)
	await _frames(2)
	if (menu._history as Array).size() != GameState.run_history().size():
		fail = "records pane history is stale (%d vs %d)" % [
			(menu._history as Array).size(), GameState.run_history().size()]
	if GameState.run_history().size() != 5:
		fail = "run history not capped at 5"
	if GameState.run_history()[0].get("wave", 0) != 3:
		fail = "run history newest-first ordering broken"
	# v2.4.4: the five Descent band cards must sit on one row inside the content
	# column. The draw loop used to advance y inside the loop, so the cards
	# cascaded diagonally and pushed RECENT RUNS / BIOME BESTS off the pane.
	var band_rects: Array = menu.call("_records_band_rects", float(menu._content_x), float(menu._content_w), 224.0)
	if band_rects.size() != 6:
		fail = "records band has %d cards, expected 6" % band_rects.size()
	else:
		var band_y := (band_rects[0] as Rect2).position.y
		for i in band_rects.size():
			var br: Rect2 = band_rects[i]
			if not is_equal_approx(br.position.y, band_y):
				fail = "records band card %d is off its row (y=%.0f vs %.0f)" % [i, br.position.y, band_y]
			if i > 0 and br.position.x < (band_rects[i - 1] as Rect2).end.x - 0.01:
				fail = "records band card %d overlaps card %d" % [i, i - 1]
			if br.end.x > float(menu._content_x) + float(menu._content_w) + 0.5:
				fail = "records band card %d overflows the content column" % i
	# A save round-trip must keep the history and the access settings.
	SaveManager.save_game()
	var reloaded := SaveManager._load_or_default()
	if (reloaded.get("run_history", []) as Array).size() != 5:
		fail = "history lost across save round-trip"
	if not bool(reloaded.get("settings", {}).get("signal_mode", false)):
		fail = "signal_mode lost across save round-trip"
	# Bigger v1.7 surface: the two new switches, the contrast multiplier, and the
	# lifetime records, all of which are written on run end.
	menu.call("_set_page", 3, false)
	await _frames(2)
	var signal_on := bool(GameState.get_setting("signal_mode", false))
	if not signal_on:
		fail = "signal_mode toggle did not stick"
	SaveManager.save_game()
	var contrast_before := UiKit.contrast
	var border_before: int = menu.theme.get_stylebox("normal", "Button").get_border_width(SIDE_LEFT)
	menu.call("_toggle", "high_contrast")
	await _frames(2)
	if UiKit.contrast <= contrast_before:
		fail = "high contrast did not thicken the draw helpers"
	if menu.theme.get_stylebox("normal", "Button").get_border_width(SIDE_LEFT) <= border_before:
		fail = "high contrast did not rebuild the shared theme"
	menu.call("_toggle", "high_contrast")
	await _frames(2)
	if not is_equal_approx(UiKit.contrast, contrast_before):
		fail = "high contrast did not restore the base contrast"
	var sounds_before := GameState.ui_sounds()
	menu.call("_toggle", "ui_sounds")
	await _frames(1)
	if GameState.ui_sounds() == sounds_before:
		fail = "ui_sounds toggle did not stick"
	# The switch has to silence every menu in the game, not just the lobby, so
	# the gate lives in AudioManager and this checks the choke point itself.
	GameState.set_access("ui_sounds", false)
	var muted_calls := AudioManager.played_count
	AudioManager.play("ui")
	if AudioManager.played_count != muted_calls:
		fail = "UI sounds off still reaches the mixer"
	GameState.set_access("ui_sounds", true)
	await _frames(1)
	var live_calls := AudioManager.played_count
	AudioManager.play("ui")
	if AudioManager.played_count == live_calls:
		fail = "UI sounds on does not reach the mixer"
	# Lifetime records: time and biome bests accumulate across runs.
	GameState.record_run_history({"wave": 31, "total": 100, "biome": "frostline", "elapsed": 120.0})
	if GameState.biome_best("frostline") < 31:
		fail = "biome best not recorded"
	if GameState.playtime_string().is_empty():
		fail = "playtime string empty"
	if GameState.day_streak() < 1:
		fail = "day streak did not start"
	var bests_after := GameState.biome_bests()
	SaveManager.save_game()
	var reloaded_bests := SaveManager._load_or_default()
	if typeof(reloaded_bests.get("biome_bests", {})) != TYPE_DICTIONARY:
		fail = "biome bests did not survive the save"
	if int(reloaded_bests.get("total_play_seconds", 0)) < 120:
		fail = "lifetime play time did not survive the save"
	if bests_after.is_empty():
		fail = "biome bests empty after a run"
	# The access pass is cosmetic by contract: flipping every switch must not
	# move a single gameplay number, or the lobby would be a difficulty slider.
	var base_stats := GameState.compute_stats()
	GameState.set_access("reduced_motion", true)
	GameState.set_access("signal_mode", true)
	GameState.set_access("ui_scale", 1.3)
	GameState.apply_audio_preset("quiet")
	var access_stats := GameState.compute_stats()
	for key in base_stats:
		if str(base_stats[key]) != str(access_stats.get(key)):
			fail = "access setting changed stat %s" % str(key)
	# Lobby readouts must not error on an empty or full save.
	var briefing := GameState.next_run_briefing()
	if briefing.is_empty() or not briefing.has("goal"):
		fail = "briefing is empty"
	# v2.5: the briefing spells out the selected pact's bonus and cost.
	var saved_pact := GameState.selected_pact()
	var saved_rebirth_count := int(SaveManager.data.get("rebirth_count", 0))
	SaveManager.data["rebirth_count"] = maxi(1, saved_rebirth_count)
	GameState.set_pact("pact_reckless")
	var pact_brief := GameState.next_run_briefing()
	if String(pact_brief.get("pact_name", "")) != "RECKLESS" \
			or String(pact_brief.get("pact_bonus", "")) != "+60% damage, +20% fire rate" \
			or String(pact_brief.get("pact_cost", "")) != "-40% max HP, -30% healing":
		fail = "briefing pact bonus/cost"
	GameState.set_pact(saved_pact)
	SaveManager.data["rebirth_count"] = saved_rebirth_count
	GameState.stats = GameState.compute_stats()
	# The lobby's START line and the run must agree on the starting wave. This
	# covers Fast Forward (skill tree) and Fast Start (rebirth): the run used to
	# begin on wave 1 here while the lobby promised a deeper wave.
	var briefing_wave := int(briefing.get("start_wave", 1))
	var saved_ranks: Dictionary = SaveManager.data.skill_ranks.duplicate(true)
	var saved_rebirth: Dictionary = SaveManager.data.rebirth_upgrades.duplicate(true)
	var saved_run: Dictionary = GameState.run.duplicate(true)
	for combo in [{}, {"u23": 1}, {"u23": 2, "rb_start_wave": 1}]:
		SaveManager.data["skill_ranks"] = combo.duplicate(true)
		SaveManager.data["rebirth_upgrades"] = combo.duplicate(true)
		GameState.run.clear()
		GameState.stats = GameState.compute_stats()
		var promised := int(GameState.next_run_briefing().get("start_wave", 1))
		GameState.start_run("frostline", "")
		var actual := int(GameState.run.get("wave", 1))
		print("META_START_WAVE combo=%s promised=%d actual=%d quota=%d" % [str(combo), promised, actual, int(GameState.run.get("wave_quota", 0))])
		if promised != actual or actual != 1 + int(combo.get("u23", 0)) + int(combo.get("rb_start_wave", 0)):
			fail = "start wave promised %d actual %d for %s" % [promised, actual, str(combo)]
		if int(GameState.run.get("wave_kills", 0)) != 0:
			fail = "run started with kills for %s" % str(combo)
	SaveManager.data["skill_ranks"] = saved_ranks
	SaveManager.data["rebirth_upgrades"] = saved_rebirth
	GameState.run = saved_run
	GameState.stats = GameState.compute_stats()
	if briefing_wave < 1:
		fail = "briefing start wave %d" % briefing_wave
	if typeof(GameState.closest_goal()) != TYPE_DICTIONARY:
		fail = "closest_goal returned a non-dictionary"
	# The in-run settings screen must still build with the comfort section, and
	# it has to expose the same access switches as the lobby.
	GameState.apply_audio_preset("standard")
	GameState.set_access("ui_scale", 1.0)
	var settings_scene := load("res://scenes/settings_menu.tscn")
	if settings_scene != null:
		var panel = settings_scene.instantiate()
		menu.add_child(panel)
		panel.setup(true)
		await _frames(1)
		if panel.first_focus == null:
			fail = "settings screen built without a focus target"
		if not _find_check(panel.content, "High contrast"):
			fail = "settings screen is missing the comfort section"
		# The switch in the pause settings has to reach the same shared state the
		# lobby switch does, not just its own checkbox.
		var hc_node := _find_check_node(panel.content, "High contrast")
		if hc_node != null:
			var contrast_now := UiKit.contrast
			hc_node.button_pressed = not hc_node.button_pressed
			await _frames(1)
			if UiKit.contrast == contrast_now:
				fail = "settings contrast switch does not reach the draw helpers"
			hc_node.button_pressed = not hc_node.button_pressed
			GameState.set_access("high_contrast", false)
		# The two cycling rows are the only code in the settings screen that is
		# not a plain toggle, so press them for real instead of trusting them.
		var size_btn := _find_button(panel.content, "100%")
		if size_btn == null:
			fail = "menu text size row is missing"
		else:
			size_btn.pressed.emit()
			await _frames(1)
			if int(round(GameState.ui_text_scale() * 100.0)) != 115:
				fail = "menu text size did not cycle to 115%"
			if size_btn.text != "115%":
				fail = "menu text size button label is '%s', expected 115%%" % size_btn.text
		var mix_btn := _find_button(panel.content, "STANDARD")
		if mix_btn == null:
			fail = "audio mix row is missing"
		else:
			mix_btn.pressed.emit()
			await _frames(1)
			if GameState.audio_preset() == "standard":
				fail = "audio mix did not cycle"
			if mix_btn.text == "STANDARD":
				fail = "audio mix button label did not update"
		GameState.set_access("ui_scale", 1.0)
		GameState.apply_audio_preset("standard")
		panel.queue_free()
	# Restore a clean state for the next harness run.
	GameState.set_access("reduced_motion", false)
	GameState.set_access("signal_mode", false)
	GameState.set_access("ui_scale", 1.0)
	GameState.set_access("high_contrast", false)
	GameState.apply_audio_preset("standard")
	SaveManager.data["run_history"] = []
	SaveManager.data["biome_bests"] = {}
	SaveManager.data["total_play_seconds"] = 0
	SaveManager.data["day_streak"] = 0
	SaveManager.data["last_play_day"] = ""
	SaveManager.save_game()
	menu.call("_set_page", 0, false)
	await _frames(2)
	if fail.is_empty() and not stale_toggles.is_empty():
		fail = "toggle subtitle left stale: " + ", ".join(stale_toggles)
	if fail.is_empty():
		print("LOBBY_OK pages=%d cards=%d tab=%d signal=%s history=%d" % [
			4, menu.cards.size(), tab_page, str(signal_ok), 5])
		get_tree().quit(0)
	else:
		print("LOBBY_FAIL %s" % fail)
		get_tree().quit(1)

func _smoke() -> void:
	SaveManager.data.settings["screen_shake"] = 0.0
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _frames(60)
	var game := get_tree().current_scene
	if game == null or not game.has_method("debug_spawn_enemy"):
		print("SMOKE_FAIL scene did not load with game script")
		get_tree().quit(1)
		return
	print("SMOKE_OK wave=%d biome=%s zombies=%d" % [
		int(GameState.run.get("wave", 1)), String(GameState.run.get("biome", "")), game.zombies.size()])
	get_tree().quit(0)

## v1.8 S4: a solo run must end exactly as it did in v1.7.
##
## The wipe rule has to cover one player without a branch that tests for one
## player, so this is the regression that proves it: no teammate, lethal hit,
## downed, bled out, run over - in that order and with nothing left standing.
## v1.9 deterministic seed check: same seed must produce the same draft offers
## and the same simulation stream, without touching the global RNG.
func _seedcheck() -> void:
	var fail: Array = []
	GameState.forced_daily_date = ""
	var first := _seed_sample(424242)
	var second := _seed_sample(424242)
	var third := _seed_sample(777777)
	if first.seed != second.seed:
		fail.append("seed_changed")
	if first.cards != second.cards:
		fail.append("draft_stream_differs")
	if first.sim != second.sim:
		fail.append("sim_stream_differs")
	if first.cards == third.cards and first.sim == third.sim:
		fail.append("different_seed_same_stream")
	# Damage decisions must live on the sim stream. Both harvesters are pointed
	# at the same seeded generator, so the story has to match footstep for
	# footstep; if a crit ever falls back to the global RNG this diverges.
	var bullet_script = load("res://scripts/game/bullet.gd")
	var gun_stats := {"damage": 10.0, "crit_chance": 0.5, "crit_mult": 2.0, "bullet_speed": 900.0,
		"pierce": 1, "ricochet": 0, "explosive": 0.0, "burn": 0.0, "slow": 0.0}
	GameState.run_seed = 31337
	GameState.seed_locked = true
	GameState.start_run("frostline", "")
	var story_a: Array = []
	for i in 24:
		var b: Node2D = bullet_script.new()
		b.setup_friendly(Vector2.ZERO, Vector2.RIGHT, gun_stats, self, i + 1, 0)
		story_a.append(int(b.damage))
		b.free()
	GameState.run_seed = 31337
	GameState.start_run("frostline", "")
	var story_b: Array = []
	for i in 24:
		var b: Node2D = bullet_script.new()
		b.setup_friendly(Vector2.ZERO, Vector2.RIGHT, gun_stats, self, i + 1, 0)
		story_b.append(int(b.damage))
		b.free()
	if story_a != story_b:
		fail.append("crit_stream_differs")
	if not (20 in story_a) or not (10 in story_a):
		fail.append("crit_stream_flat_%s" % str(story_a))
	# A normal run must roll its own seed; only Daily or --seed stays fixed.
	GameState.seed_locked = false
	GameState.run_seed = 0
	GameState.start_run("frostline", "")
	var normal_a := int(GameState.run.get("seed", 0))
	GameState.start_run("frostline", "")
	var normal_b := int(GameState.run.get("seed", 0))
	if normal_a == normal_b:
		fail.append("normal_runs_share_seed")
	var daily_a: Array = DailyRun.route_for("2026-10-31")
	var daily_b: Array = DailyRun.route_for("2026-10-31")
	if str(daily_a) != str(daily_b):
		fail.append("daily_route_differs")
	if DailyRun.seed_for("2026-10-31") != DailyRun.seed_for("2026-10-31"):
		fail.append("daily_seed_differs")
	if DailyRun.route_for("2026-10-31").size() != 3:
		fail.append("daily_route_length")
	print("SEEDCHECK seed=%d cards=%s crit=%s daily=%s" % [
		int(first.seed), str(first.cards), str(story_a.slice(0, 8)), DailyRun.route_summary("2026-10-31")])
	print("SEEDCHECK_RESULT fail=%s" % str(fail))
	print("SEEDCHECK_OK" if fail.is_empty() else "SEEDCHECK_FAIL")
	get_tree().quit(0 if fail.is_empty() else 1)

func _seed_sample(p_seed: int) -> Dictionary:
	GameState.run_seed = p_seed
	GameState.seed_locked = true
	GameState.selected_threat = 0
	GameState.start_run("frostline", "")
	var cards: Array = []
	for i in 10:
		var card := GameState.roll_random_card()
		cards.append("%s:%d" % [String(card.get("id", "")), int(card.get("rarity", -1))])
	var sim: Array = []
	for i in 12:
		sim.append(GameState.sim_rng.randi())
	return {"seed": int(GameState.run.get("seed", 0)), "cards": cards, "sim": sim}

## v1.9 solo Last Stand: a lethal hit puts the survivor down with an 8-second
## prompt, standing up costs the one charge, and the next down ends the run.
## v2.0 LIVING GAME (offline): save transfer round-trips in both forms and
## rejects tampering and garbage; challenge codes round-trip and reject bad
## input; the Daily archive is record-only and never lists a future date.
func _living() -> void:
	var fail: Array = []
	var LG = load("res://data/living_game.gd")
	# --- save transfer -----------------------------------------------------
	SaveManager.data["souls"] = 1234.0
	SaveManager.data["highest_wave"] = 7
	var text := SaveManager.export_text(false)
	var back := SaveManager.preview_import(text)
	if not bool(back.get("ok", false)):
		fail.append("export did not preview: %s" % str(back.get("reason")))
	var b64 := SaveManager.export_text(true)
	if not bool(SaveManager.preview_import(b64).get("ok", false)):
		fail.append("base64 export did not preview")
	# Tamper with the payload: the checksum must notice.
	var tampered := text.replace('"souls": 1234', '"souls": 999999')
	if tampered == text:
		fail.append("tamper did not change the text")
	if bool(SaveManager.preview_import(tampered).get("ok", true)):
		fail.append("tampered save was accepted")
	if bool(SaveManager.preview_import("not a save at all").get("ok", true)):
		fail.append("garbage was accepted")
	var applied := SaveManager.apply_import(text)
	if not bool(applied.get("ok", false)):
		fail.append("apply failed: %s" % str(applied.get("reason")))
	if int(SaveManager.data.get("highest_wave", 0)) != 7:
		fail.append("import did not carry highest_wave")
	# --- challenge codes ---------------------------------------------------
	var code = LG.encode_code({"seed": 424242, "threat": 3, "pact": "", "biome": "frostline"})
	var dec = LG.decode_code(code)
	if not bool(dec.get("ok", false)):
		fail.append("code did not decode: %s" % str(dec.get("reason")))
	else:
		var c: Dictionary = dec.get("config", {})
		if int(c.get("seed", 0)) != 424242 or int(c.get("threat", 0)) != 3:
			fail.append("code did not round-trip")
	if bool(LG.decode_code(code.substr(0, code.length() - 2) + "xx").get("ok", true)):
		fail.append("tampered code was accepted")
	if bool(LG.decode_code("hello world").get("ok", true)):
		fail.append("garbage code was accepted")
	if bool(LG.decode_code("RZS1-AAAA-000000").get("ok", true)):
		fail.append("old code was accepted")
	# --- daily archive -----------------------------------------------------
	var archive: Dictionary = {}
	archive = LG.record_into(archive, "2026-12-01", 5, 1, 100, false)
	archive = LG.record_into(archive, "2026-12-01", 3, 1, 50, false)
	var rec: Dictionary = archive.get("2026-12-01", {})
	if int(rec.get("best_wave", 0)) != 5 or int(rec.get("best_souls", 0)) != 100:
		fail.append("archive bests not monotonic")
	var dates: Array = LG.past_dates(90)
	if dates.is_empty() or String(dates[0]) != DailyRun.today():
		fail.append("archive does not lead with today")
	for d in dates:
		if DailyRun.is_future(String(d)):
			fail.append("archive listed a future date")
			break
	print("LIVING_RESULT fail=%s" % str(fail))
	print("LIVING_OK" if fail.is_empty() else "LIVING_FAIL")
	get_tree().quit(0 if fail.is_empty() else 1)

## v2.2 ONLINE - live Supabase gate. Exercises the real project with the
## publishable key: identity persistence, name sanitising, descriptor scoring,
## submit / best-only / rank, past-Daily rejection, cloud backup + restore, and
## the lobby overlay rendering live data. Uses a fixed test device so repeated
## runs do not create new rows.
func _wait_online(cond: Callable, timeout_s: float = 20.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(timeout_s * 1000.0):
		if cond.call():
			return true
		await get_tree().create_timer(0.05).timeout
	return bool(cond.call())

func _online() -> void:
	var fail: Array = []
	var gate_key := "rng_online_gate_test_key_0123456789"
	SaveManager.data["online"] = {"device_key": gate_key, "name": "TestPilot", "last_backup": 0, "last_submit": 0}
	SaveManager.save_game()

	# --- config + identity ------------------------------------------------
	if not Online.SUPABASE_URL.begins_with("https://") or not Online.SUPABASE_KEY.begins_with("sb_publishable_"):
		fail.append("supabase config missing")
	var id1: Dictionary = Online.ensure_identity()
	var id2: Dictionary = Online.ensure_identity()
	if String(id1.get("device_key", "")) != gate_key:
		fail.append("identity did not keep the stored key")
	if String(id2.get("device_key", "")) != gate_key:
		fail.append("identity key changed between calls")
	if String(id1.get("name", "")) != "TestPilot":
		fail.append("stored name not loaded: %s" % String(id1.get("name", "")))
	if Online.clean_name("  Ri   ley  ") != "Ri ley":
		fail.append("clean_name did not collapse spaces: '%s'" % Online.clean_name("  Ri   ley  "))
	if Online.clean_name("abcdefghijklmnopqrstuvwxyz").length() != 20:
		fail.append("clean_name did not clamp to 20")
	if Online.clean_name("  ") != "":
		fail.append("clean_name kept whitespace")

	# --- live stats -------------------------------------------------------
	var stats: Dictionary = await Online.rpc_await("rng_stats", {})
	if not bool(stats.get("ok", false)):
		fail.append("rng_stats failed: %s" % str(stats))

	# --- bad key rejected -------------------------------------------------
	if bool((await Online.rpc_await("rng_player", {"p_device_key": "bad", "p_name": "X"})).get("ok", true)):
		fail.append("short device key accepted")

	# --- submit descent (autoload path) ----------------------------------
	var desc_events: Array = []
	var desc_cb := func(b: String, d: Dictionary): desc_events.append({"board": b, "data": d})
	Online.submit_finished.connect(desc_cb)
	Online.submit_run({
		"daily": false, "cleared": true, "act": 4, "deepest_act": 4, "wave": 40,
		"threat": 3, "kills": 1500, "total": 2500, "elapsed": 900.0,
	}, true)
	var got_desc: bool = await _wait_online(func(): return desc_events.size() > 0, 20.0)
	Online.submit_finished.disconnect(desc_cb)
	if not got_desc:
		fail.append("descent submit got no response")
	else:
		var dd: Dictionary = desc_events[0].data
		if not bool(dd.get("ok", false)):
			fail.append("descent submit rejected: %s" % str(dd))
		if int(dd.get("attempt_score", 0)) != 1600000:
			fail.append("descent score expected 1600000 got %d" % int(dd.get("attempt_score", 0)))
		# Repeat runs hit the same fixed test device: the first run improves,
		# later runs with the identical score keep the old best (not improved).
		if int(dd.get("score", 0)) < 1600000:
			fail.append("descent best score below expected: %d" % int(dd.get("score", 0)))

	# best-only: a weaker run must not replace the best.
	var weak_events: Array = []
	var weak_cb := func(b: String, d: Dictionary): weak_events.append(d)
	Online.submit_finished.connect(weak_cb)
	Online.submit_run({
		"daily": false, "cleared": false, "act": 2, "deepest_act": 2, "wave": 20,
		"threat": 1, "kills": 100, "total": 500, "elapsed": 300.0,
	}, true)
	var got_weak: bool = await _wait_online(func(): return weak_events.size() > 0, 20.0)
	Online.submit_finished.disconnect(weak_cb)
	if not got_weak:
		fail.append("weak descent submit got no response")
	else:
		var wd: Dictionary = weak_events[0]
		if not bool(wd.get("ok", false)):
			fail.append("weak descent submit rejected")
		elif bool(wd.get("improved", true)):
			fail.append("weaker run replaced the best score")
		elif int(wd.get("score", 0)) != 1600000:
			fail.append("best score changed after weaker run: %d" % int(wd.get("score", 0)))

	# --- submit daily (autoload path, uses unbanked_souls) ---------------
	var daily_events: Array = []
	var daily_cb := func(b: String, d: Dictionary): daily_events.append({"board": b, "data": d})
	Online.submit_finished.connect(daily_cb)
	Online.submit_run({
		"daily": true, "daily_practice": false, "daily_date": DailyRun.today(),
		"cleared": false, "act": 2, "deepest_act": 2, "wave": 17, "threat": 2,
		"kills": 321, "total": 0, "unbanked_souls": 456, "elapsed": 123.4,
	}, true)
	var got_daily: bool = await _wait_online(func(): return daily_events.size() > 0, 20.0)
	Online.submit_finished.disconnect(daily_cb)
	if not got_daily:
		fail.append("daily submit got no response")
	else:
		var dy: Dictionary = daily_events[0].data
		if not bool(dy.get("ok", false)):
			fail.append("daily submit rejected: %s" % str(dy))
		if int(dy.get("attempt_score", 0)) != 319061:
			fail.append("daily score expected 319061 got %d" % int(dy.get("attempt_score", 0)))

	# past-date Daily practice must never be submitted.
	var past_events: Array = []
	var past_cb := func(b: String, d: Dictionary): past_events.append(d)
	Online.submit_finished.connect(past_cb)
	Online.submit_run({
		"daily": true, "daily_practice": false, "daily_date": "2020-01-01",
		"cleared": true, "act": 4, "wave": 40, "threat": 2, "kills": 1, "total": 1, "elapsed": 1.0,
	}, true)
	await get_tree().create_timer(0.4).timeout
	Online.submit_finished.disconnect(past_cb)
	if not past_events.is_empty():
		fail.append("past-date Daily was submitted")

	# day guard on the server itself
	var old_day: Dictionary = await Online.rpc_await("rng_submit_score", {
		"p_device_key": gate_key, "p_name": "TestPilot", "p_board": "daily", "p_day": "2020-01-01",
		"p_cleared": true, "p_act": 4, "p_wave": 40, "p_threat": 2, "p_kills": 1, "p_souls": 1,
		"p_duration_s": 1, "p_build": "gate",
	})
	if bool(old_day.get("ok", true)) or String(old_day.get("error", "")) != "daily_closed":
		fail.append("server accepted a past-date daily: %s" % str(old_day))

	# --- leaderboards + ranks --------------------------------------------
	var board_seen: Array = []
	var board_cb := func(b: String, d: String, data: Dictionary): board_seen.append({"b": b, "d": d, "data": data})
	Online.leaderboard_updated.connect(board_cb)
	Online.fetch_leaderboard(Online.BOARD_DESCENT)
	var got_board: bool = await _wait_online(func(): return board_seen.size() > 0, 20.0)
	Online.leaderboard_updated.disconnect(board_cb)
	if not got_board:
		fail.append("descent leaderboard got no response")
	else:
		var entries: Array = board_seen[0].data.get("entries", [])
		var found := false
		for e in entries:
			if typeof(e) == TYPE_DICTIONARY and String(e.get("name", "")) == "TestPilot" and int(e.get("score", 0)) == 1600000:
				found = true
		if not found:
			fail.append("descent leaderboard missing TestPilot at 1600000")

	board_seen.clear()
	Online.leaderboard_updated.connect(board_cb)
	Online.fetch_leaderboard(Online.BOARD_DAILY)
	got_board = await _wait_online(func(): return board_seen.size() > 0, 20.0)
	Online.leaderboard_updated.disconnect(board_cb)
	if not got_board:
		fail.append("daily leaderboard got no response")
	else:
		var dentries: Array = board_seen[0].data.get("entries", [])
		var dfound := false
		for e in dentries:
			if typeof(e) == TYPE_DICTIONARY and String(e.get("name", "")) == "TestPilot" and int(e.get("score", 0)) == 319061:
				dfound = true
		if not dfound:
			fail.append("daily leaderboard missing TestPilot at 319061")

	var rank_seen: Array = []
	var rank_cb := func(b: String, d: String, data: Dictionary): rank_seen.append(data)
	Online.my_rank_updated.connect(rank_cb)
	Online.fetch_my_rank(Online.BOARD_DESCENT)
	var got_rank: bool = await _wait_online(func(): return rank_seen.size() > 0, 20.0)
	Online.my_rank_updated.disconnect(rank_cb)
	if not got_rank:
		fail.append("my rank got no response")
	else:
		var mr: Dictionary = rank_seen[0]
		if int(mr.get("rank", 0)) < 1 or typeof(mr.get("entry", null)) != TYPE_DICTIONARY:
			fail.append("my rank missing: %s" % str(mr))
		elif int(mr.entry.get("score", 0)) != 1600000:
			fail.append("my rank score mismatch: %s" % str(mr.entry))

	# --- cloud save round-trip -------------------------------------------
	SaveManager.data["souls"] = 4321.0
	SaveManager.data["highest_wave"] = 9
	SaveManager.data["online"]["name"] = "TestPilot"
	SaveManager.save_game()
	var cloud_seen: Array = []
	var cloud_cb := func(kind: String, result: Dictionary): cloud_seen.append({"kind": kind, "result": result})
	Online.cloud_updated.connect(cloud_cb)
	Online.cloud_backup()
	var got_backup: bool = await _wait_online(func(): return cloud_seen.size() > 0, 20.0)
	if not got_backup:
		fail.append("cloud backup got no response")
	else:
		var bres: Dictionary = cloud_seen[0].result
		if not bool(bres.get("ok", false)):
			fail.append("cloud backup failed: %s" % str(bres))
		elif int(bres.get("size_bytes", 0)) < 100:
			fail.append("cloud backup size suspicious: %s" % str(bres))
	SaveManager.data["souls"] = 1.0
	SaveManager.data["highest_wave"] = 1
	SaveManager.save_game()
	cloud_seen.clear()
	Online.cloud_restore()
	var got_restore: bool = await _wait_online(func(): return cloud_seen.size() > 0, 20.0)
	if not got_restore:
		fail.append("cloud restore got no response")
	else:
		var rres: Dictionary = cloud_seen[0].result
		if not bool(rres.get("ok", false)):
			fail.append("cloud restore failed: %s" % str(rres))
		elif int(SaveManager.data.get("souls", 0.0)) != 4321 or int(SaveManager.data.get("highest_wave", 0)) != 9:
			fail.append("cloud restore did not restore fields: souls=%s wave=%s" % [str(SaveManager.data.get("souls", 0.0)), str(SaveManager.data.get("highest_wave", 0))])
	Online.cloud_updated.disconnect(cloud_cb)

	# --- overlay: open from lobby, live render, switch tab, rename, backup,
	#     confirm-restore, close -------------------------------------------
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
	await _frames(10)
	var menu := get_tree().current_scene
	if menu == null or not menu.has_method("_open_online"):
		fail.append("lobby has no online entry")
	else:
		var online_card = menu.cards.get("online", null)
		if online_card == null:
			fail.append("lobby missing online card")
		else:
			online_card.pressed.emit()
		await _frames(4)
		var overlay = menu.online_overlay
		if overlay == null:
			fail.append("online overlay did not open")
		else:
			var rendered: bool = await _wait_online(func():
				return overlay.rows_box != null and overlay.rows_box.get_child_count() > 0 and overlay.info_label.text.find("TODAY'S DAILY") >= 0 and not Online.cached_my_rank("daily").is_empty(), 20.0)
			if not rendered:
				fail.append("daily ladder did not render live data")
			overlay.descent_tab.pressed.emit()
			await _frames(3)
			var sw: bool = await _wait_online(func():
				return overlay.info_label.text.find("ALL-TIME DESCENT") >= 0 and Online.cached_leaderboard("descent").get("entries", []).size() > 0 and overlay.board == "descent", 20.0)
			if not sw:
				fail.append("descent tab did not render")
			overlay.name_field.text = "TestPilot"
			overlay.name_button.pressed.emit()
			var renamed: bool = await _wait_online(func(): return not bool(overlay._saving_name) and Online.current_name() == "TestPilot", 20.0)
			if not renamed:
				fail.append("overlay rename did not complete")
			overlay.backup_button.pressed.emit()
			var backed: bool = await _wait_online(func(): return not bool(overlay._cloud_busy) and overlay.status_label.text.find("Cloud backup saved") >= 0, 20.0)
			if not backed:
				fail.append("overlay backup failed: %s" % overlay.status_label.text)
			SaveManager.data["souls"] = 7.0
			SaveManager.save_game()
			overlay.restore_button.pressed.emit()
			if overlay.restore_button.text != "CONFIRM RESTORE":
				fail.append("restore did not arm confirmation")
			overlay.restore_button.pressed.emit()
			var restored: bool = await _wait_online(func(): return not bool(overlay._cloud_busy) and overlay.status_label.text.find("restored") >= 0, 20.0)
			if not restored or int(SaveManager.data.get("souls", 0.0)) != 4321:
				fail.append("overlay restore failed: %s (souls=%s)" % [overlay.status_label.text, str(SaveManager.data.get("souls", 0.0))])
			overlay._close()
			await _frames(3)
			if menu.online_overlay != null:
				fail.append("overlay close did not clear lobby reference")

	print("ONLINE_RESULT fail=%s" % str(fail))
	print("ONLINE_OK" if fail.is_empty() else "ONLINE_FAIL")
	get_tree().quit(0 if fail.is_empty() else 1)

func _downed() -> void:
	var fail: Array = []
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _frames(35)
	if not GameState.is_run_active():
		print("DOWNED_FAIL no_run")
		get_tree().quit(1)
		return
	var me = GameState.local_player()
	# A Gate revive Boon is a real extra down, separate from Last Stand.
	GameState.apply_boon({"id": "test_revive", "kind": "revive", "value": 1})
	GameState.stats = GameState.compute_stats()
	if int(GameState.run.get("revives", 0)) < 1:
		fail.append("revive_boon_not_granted")
	GameState.damage_player(float(me.run.max_hp) * 10.0)
	if me.is_downed():
		fail.append("revive_boon_did_not_fire")
	if absf(float(me.run.get("hp", 0.0)) / maxf(1.0, float(me.run.get("max_hp", 1.0))) - 0.5) > 0.04:
		fail.append("revive_boon_wrong_hp")
	GameState.damage_player(float(me.run.max_hp) * 10.0)
	if not me.is_downed():
		fail.append("not_downed")
	if not bool(me.run.get("last_stand", false)):
		fail.append("no_last_stand")
	if absf(float(me.run.get("downed_left", 0.0)) - Balance.LAST_STAND_SECONDS) > 0.6:
		fail.append("wrong_stand_window")
	if GameState.party_wiped():
		fail.append("instant_wipe")
	var stood: bool = GameState.activate_last_stand()
	if not stood:
		fail.append("stand_failed")
	if me.is_downed():
		fail.append("still_downed")
	var frac := float(me.run.get("hp", 0.0)) / maxf(1.0, float(me.run.get("max_hp", 1.0)))
	if absf(frac - Balance.LAST_STAND_HP_FRACTION) > 0.03:
		fail.append("wrong_revive_hp")
	if float(me.run.get("max_hp", 0.0)) <= 0.0:
		fail.append("no_max_hp")
	# v1.9.2: standing up has to put the BODY back on its feet, not just the run
	# dictionary. The body carries its own `downed` flag and clears it only on
	# player_revived. While that flag is set the survivor cannot move, cannot
	# fire, and - because the invincibility timer is only ticked while upright -
	# never loses the Last Stand invulnerability. A frozen timer makes
	# try_take_damage() bail out forever, so nothing can ever kill the survivor
	# again and the run cannot end: no results screen, no lobby. This is the
	# check that catches it.
	var game := get_tree().current_scene
	if game == null:
		fail.append("no_game_scene")
	else:
		if bool(game.player.downed):
			fail.append("body_still_downed")
		# The upright branch of _physics_process is the only place that ticks the
		# invincibility timer, so a timer that does not fall is proof the body is
		# still stuck in the downed branch.
		var t0 := float(game.player.invincible_timer)
		await _frames(10)
		var t1 := float(game.player.invincible_timer)
		if not t1 < t0:
			fail.append("invincible_timer_frozen")
		# Past that window the survivor must be hittable again. Without the fix
		# the timer never reaches zero, so this is the check that would have
		# caught a run that could never end.
		game.player.invincible_timer = 0.0
		if not game.player.try_take_damage(1.0):
			fail.append("body_cannot_be_hit")
	GameState.damage_player(float(me.run.max_hp) * 10.0)
	if not me.is_downed():
		fail.append("second_hit_not_downed")
	if bool(me.run.get("last_stand", false)):
		fail.append("last_stand_reused")
	if float(me.run.get("downed_left", 0.0)) > Balance.SOLO_FAILED_STAND_SECONDS + 0.2:
		fail.append("failed_stand_window")
	me.run["downed_left"] = 0.25
	var t0 := Time.get_ticks_msec()
	while GameState.is_run_active() and Time.get_ticks_msec() - t0 < 4000:
		await _frames(1)
	if GameState.is_run_active():
		fail.append("run_did_not_end")
	print("DOWNED downed=true revive_hp=%.2f ended=%s" % [frac, str(not GameState.is_run_active())])
	print("DOWNED_RESULT fail=%s" % str(fail))
	print("DOWNED_OK" if fail.is_empty() else "DOWNED_FAIL")
	get_tree().quit(0 if fail.is_empty() else 1)

## v1.9 Gate contract: three distinct routes, a safe road, risk bands, and the
## state transition into Act II. Then a second Gate carries a Contract.
## v2.5 The Arsenal: deterministic mechanics checks for the three evolutions
## and the two pacts, independent of DPS sampling.
func _arsenal() -> void:
	var fail: Array = []
	var saved: Dictionary = SaveManager.data.duplicate(true)
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _frames(35)
	var game := get_tree().current_scene
	GameState.auto_gate = false
	SaveManager.data.unlocked["auto_pick"] = true
	SaveManager.data.settings["auto_pick"] = true
	await _frames(20)
	while game.menu_open:
		await get_tree().process_frame
	game.player.invincible_timer = 1.0e9
	game.player.external_move_enabled = true
	game.player.external_move = Vector2.ZERO
	GameState.run["xp"] = 0.0
	GameState.run["xp_to_next"] = 1.0e12
	game.offer_queue.clear()
	for z in game.zombies.duplicate():
		if z != null and is_instance_valid(z):
			z.alive = false
			z.visible = false
			z.set_physics_process(false)
	game.zombies.clear()
	game.pending_spawns = 0
	game.spawn_timer = 9999.0
	await _frames(2)
	var base_pos: Vector2 = game.player.global_position
	# --- Absolute Zero: chill -> freeze -> vuln -> shatter ----------------
	var z_a: Node2D = game._create_zombie("walker", false, base_pos + Vector2(140, 0))
	var z_b: Node2D = game._create_zombie("walker", false, base_pos + Vector2(200, 0))
	for z in [z_a, z_b]:
		z.max_hp = 100000.0
		z.hp = 100000.0
		z.contact_damage = 0.0
		z.speed = 0.0
	var z_w: Node2D = game._create_zombie("walker", false, base_pos + Vector2(0, -140))
	z_w.max_hp = 100000.0
	z_w.hp = 100000.0
	z_w.contact_damage = 0.0
	z_w.speed = 0.0
	var boss: Node2D = game._create_zombie("boss", false, base_pos + Vector2(-400, 0))
	boss.max_hp = 1000000.0
	boss.hp = 1000000.0
	boss.contact_damage = 0.0
	boss.set_physics_process(false)
	await _frames(10)
	# Three cold hits do not freeze; the fourth does.
	for i in 3:
		z_a.apply_cold(0.3, 3.0, true)
	if z_a.frozen_timer > 0.0:
		fail.append("froze_before_4_stacks")
	z_a.apply_cold(0.3, 3.0, true)
	if z_a.frozen_timer <= 0.0:
		fail.append("not_frozen_at_4_stacks")
	if not is_equal_approx(z_a.effective_speed(), 0.0):
		fail.append("frozen_still_moves_%.1f" % z_a.effective_speed())
	# Frozen takes +25% damage.
	var hp_before: float = float(z_a.hp)
	z_a.take_damage(100.0, false, Vector2.RIGHT, 0.0, "bullet", 1)
	var dealt_frozen: float = hp_before - float(z_a.hp)
	if not is_equal_approx(dealt_frozen, 125.0):
		fail.append("frozen_vuln_%.1f" % dealt_frozen)
	# The chill window resets: 3 stacks, let it lapse, one more hit is only 1.
	for i in 3:
		z_w.apply_cold(0.3, 3.0, true)
	z_w.chill_timer = 0.02
	await get_tree().create_timer(0.2, true).timeout
	z_w.apply_cold(0.3, 3.0, true)
	if z_w.frozen_timer > 0.0:
		fail.append("chill_window_not_reset")
	# Bosses never freeze; they take the deep chill slow instead.
	# Three hits, let the chill window lapse, then one more: boss stacks must
	# expire like a normal zombie's, so the fourth hit is only stack 1 and the
	# deep chill slow does not trigger.
	for i in 3:
		boss.apply_cold(0.3, 3.0, true)
	var boss_lapse := 0.0
	while boss_lapse < Balance.ABSOLUTE_ZERO_CHILL_WINDOW + 0.1:
		boss._tick_status(0.1)
		boss_lapse += 0.1
	boss.apply_cold(0.3, 3.0, true)
	if boss.slow_amount >= Balance.ABSOLUTE_ZERO_BOSS_SLOW - 0.001:
		fail.append("boss_chill_window_not_reset_%.2f" % boss.slow_amount)
	# Four hits inside the window still trigger the deep chill slow.
	boss.chill_stacks = 0
	boss.slow_amount = 0.0
	boss.slow_timer = 0.0
	for i in 4:
		boss.apply_cold(0.3, 3.0, true)
	if boss.frozen_timer > 0.0:
		fail.append("boss_froze")
	if boss.slow_timer <= 0.0 or boss.slow_amount < Balance.ABSOLUTE_ZERO_BOSS_SLOW - 0.001:
		fail.append("boss_deep_chill_%.2f_%.2f" % [boss.slow_amount, boss.slow_timer])
	# Frozen death shatters: 75% of the killing hit to nearby bodies.
	z_a.max_hp = 50.0
	z_a.hp = 50.0
	z_a.frozen_timer = 1.0
	game.grid.rebuild(game.zombies)
	GameState.flush_damage()
	var shatter_before := float((GameState.run.get("damage_by", {}) as Dictionary).get("shatter", 0.0))
	z_a.take_damage(50.0, false, Vector2.RIGHT, 0.0, "bullet", 1)
	GameState.flush_damage()
	var shatter_dealt := float((GameState.run.get("damage_by", {}) as Dictionary).get("shatter", 0.0)) - shatter_before
	# z_b is 60px away inside the 120 radius: 75% of the 50-damage killing hit.
	var expected_shatter := 50.0 * Balance.ABSOLUTE_ZERO_SHATTER_FRACTION
	if absf(shatter_dealt - expected_shatter) > 1.0:
		fail.append("shatter_amount_%.1f_want_%.1f" % [shatter_dealt, expected_shatter])
	# Shatter target cap: 8 bodies in radius, only 6 take damage.
	var cap_targets: Array = []
	for i in 8:
		var zc: Node2D = game._create_zombie("walker", false,
			base_pos + Vector2(0, 300) + Vector2.from_angle(TAU * float(i) / 8.0) * 30.0)
		zc.max_hp = 100000.0
		zc.hp = 100000.0
		zc.contact_damage = 0.0
		zc.speed = 0.0
		cap_targets.append(zc)
	await _frames(10)
	# The grid refreshes on a 0.11 s timer; rebuild it now so the cap test does
	# not depend on where that timer happens to be.
	game.grid.rebuild(game.zombies)
	GameState.flush_damage()
	var cap_before := float((GameState.run.get("damage_by", {}) as Dictionary).get("shatter", 0.0))
	game._on_frozen_shatter(base_pos + Vector2(0, 300), 100.0, 1)
	GameState.flush_damage()
	var cap_dealt := float((GameState.run.get("damage_by", {}) as Dictionary).get("shatter", 0.0)) - cap_before
	var hit_count := 0
	for zc in cap_targets:
		if zc.hp < 100000.0:
			hit_count += 1
	if hit_count != Balance.ABSOLUTE_ZERO_SHATTER_MAX_TARGETS:
		fail.append("shatter_targets_%d" % hit_count)
	if cap_dealt <= 0.0:
		fail.append("shatter_cap_no_damage")
	# --- Carpet Bomb: delayed bomblets, cap, no recursion ----------------
	game._carpet_queue.clear()
	var cpos := base_pos + Vector2(0, 420)
	for i in 4:
		var zc2: Node2D = game._create_zombie("walker", false, cpos + Vector2.from_angle(TAU * float(i) / 4.0) * 40.0)
		zc2.max_hp = 100000.0
		zc2.hp = 100000.0
		zc2.contact_damage = 0.0
		zc2.speed = 0.0
	await _frames(10)
	game.grid.rebuild(game.zombies)
	GameState.flush_damage()
	var exp_before := float((GameState.run.get("damage_by", {}) as Dictionary).get("explosive", 0.0))
	game.explode_at(cpos, 100.0, 200.0, null, 0, true)
	if game._carpet_queue.size() != Balance.CARPET_BOMBLETS:
		fail.append("carpet_queue_%d" % game._carpet_queue.size())
	else:
		var q0: Dictionary = game._carpet_queue[0]
		if not is_equal_approx(float(q0.get("radius", 0.0)), 100.0 * Balance.CARPET_RADIUS_FRACTION):
			fail.append("carpet_radius_%.1f" % float(q0.get("radius", 0.0)))
		if not is_equal_approx(float(q0.get("damage", 0.0)), 200.0 * Balance.CARPET_DAMAGE_FRACTION):
			fail.append("carpet_damage_%.1f" % float(q0.get("damage", 0.0)))
		if not is_equal_approx(float(q0.get("delay", 0.0)), Balance.CARPET_DELAY_STEP):
			fail.append("carpet_delay_%.2f" % float(q0.get("delay", 0.0)))
	# Depth-1 blasts never queue more bomblets.
	game.explode_at(cpos, 50.0, 50.0, null, 1, true)
	if game._carpet_queue.size() != Balance.CARPET_BOMBLETS:
		fail.append("carpet_depth1_queued_%d" % game._carpet_queue.size())
	# Queue cap: 10 active carpets.
	for i in 5:
		game.explode_at(cpos, 100.0, 200.0, null, 0, true)
	if game._carpet_queue.size() != Balance.CARPET_MAX_ACTIVE:
		fail.append("carpet_cap_%d" % game._carpet_queue.size())
	await get_tree().create_timer(1.0, true).timeout
	if not game._carpet_queue.is_empty():
		fail.append("carpet_queue_stuck_%d" % game._carpet_queue.size())
	GameState.flush_damage()
	var exp_dealt := float((GameState.run.get("damage_by", {}) as Dictionary).get("explosive", 0.0)) - exp_before
	if exp_dealt <= 0.0:
		fail.append("carpet_no_damage")
	# --- Breach Volley: 3 bolts, modifiers, shield break, mark ------------
	var st: Dictionary = GameState.stats
	for key in ["evolve_railgun", "evolve_inferno", "evolve_absolute_zero", "evolve_carpet_bomb"]:
		st[key] = false
	st["evolve_breach_volley"] = true
	st["damage"] = 100.0
	st["fire_rate"] = 1.0
	st["projectiles"] = 1
	st["pierce"] = 2
	st["range"] = 500.0
	st["bullet_speed"] = 800.0
	st["crit_chance"] = 0.0
	st["explosive"] = 0.0
	st["burn"] = 0.0
	st["slow"] = 0.0
	st["chain"] = 0.0
	st["ricochet"] = 0
	st["cryo"] = 0
	st["sunder"] = 0.0
	for b in game.bullets.duplicate():
		if b != null and is_instance_valid(b):
			b._retire()
	await _frames(2)
	game._on_player_fire(base_pos, [Vector2.RIGHT], st, 1)
	await _frames(1)
	var breach_bullets: Array = []
	for b in game.bullets:
		if b != null and is_instance_valid(b) and bool(b.alive) and bool(b.breach):
			breach_bullets.append(b)
	if breach_bullets.size() != Balance.BREACH_VOLLEY_BOLTS:
		fail.append("breach_bolts_%d" % breach_bullets.size())
	else:
		var angles: Array = []
		for b in breach_bullets:
			angles.append(rad_to_deg((b.velocity as Vector2).angle()))
			if not is_equal_approx(float(b.damage), 100.0 * Balance.BREACH_DAMAGE_MULT):
				fail.append("breach_damage_%.1f" % float(b.damage))
			if int(b.pierce_left) != 2 + Balance.BREACH_PIERCE_BONUS:
				fail.append("breach_pierce_%d" % int(b.pierce_left))
			if not is_equal_approx(float(b.speed), 800.0 * Balance.BREACH_SPEED_MULT):
				fail.append("breach_speed_%.1f" % float(b.speed))
			var expected_range := (500.0 * 1.15 + 40.0) * Balance.BREACH_RANGE_MULT
			if absf(float(b.range_left) - expected_range) > float(b.speed) * 0.05 + 0.5:
				fail.append("breach_range_%.1f" % float(b.range_left))
		angles.sort()
		if absf(float(angles[0]) + Balance.BREACH_SPREAD_DEGREES) > 0.01 or absf(float(angles[1])) > 0.01 or absf(float(angles[2]) - Balance.BREACH_SPREAD_DEGREES) > 0.01:
			fail.append("breach_spread_%s" % str(angles))
	for b in breach_bullets:
		b._retire()
	# Shield break + mark: a shielded stalker blocks a normal bullet head-on,
	# but a breach bolt hits, breaks the shield arc and marks the target.
	var z_s: Node2D = game._create_zombie("stalker", false, base_pos + Vector2(0, -260))
	z_s.max_hp = 100000.0
	z_s.hp = 100000.0
	z_s.contact_damage = 0.0
	z_s.speed = 0.0
	z_s.shield_arc = 2.4
	z_s.facing = Vector2.DOWN
	await _frames(10)
	var hp0: float = float(z_s.hp)
	z_s.take_damage(100.0, false, Vector2.UP, 0.0, "bullet", 1)
	if float(z_s.hp) < hp0 - 0.01 or not bool(z_s.blocked_this_hit):
		fail.append("shield_did_not_block")
	z_s.apply_breach(Balance.BREACH_VULN, Balance.BREACH_VULN_TIME, Balance.BREACH_SHIELD_BREAK_TIME)
	if float(z_s.shield_break_timer) <= 0.0:
		fail.append("breach_no_shield_break")
	var hp1: float = float(z_s.hp)
	z_s.take_damage(100.0, false, Vector2.UP, 0.0, "bullet", 1)
	var dealt_breach: float = hp1 - float(z_s.hp)
	if bool(z_s.blocked_this_hit):
		fail.append("breach_shield_still_blocked")
	if not is_equal_approx(dealt_breach, 100.0 * Balance.BREACH_VULN):
		fail.append("breach_vuln_%.1f" % dealt_breach)
	# --- Pacts: RECKLESS healing and HARVESTER drops ----------------------
	var saved_stats: Dictionary = GameState.stats.duplicate(true)
	var saved_run: Dictionary = GameState.run.duplicate(true)
	GameState.run["hp"] = 50.0
	GameState.run["max_hp"] = 200.0
	GameState.stats["healing_mult"] = 0.70
	GameState.heal_player(100.0)
	if not is_equal_approx(float(GameState.run.get("hp", 0.0)), 120.0):
		fail.append("reckless_heal_%.1f" % float(GameState.run.get("hp", 0.0)))
	var regen_base := GameState.compute_stats_for({}, {}, "")
	var regen_reckless := GameState.compute_stats_for({}, {}, "pact_reckless")
	if not is_equal_approx(float(regen_reckless.hp_regen), float(regen_base.hp_regen) * 0.70):
		fail.append("reckless_regen_%.2f" % float(regen_reckless.hp_regen))
	GameState.run["hp"] = 50.0
	GameState.stats["healing_mult"] = 1.0
	GameState.heal_player(100.0)
	if not is_equal_approx(float(GameState.run.get("hp", 0.0)), 150.0):
		fail.append("base_heal_%.1f" % float(GameState.run.get("hp", 0.0)))
	# HARVESTER: drop chance/value are additive on the drop roll and do not
	# touch soul_gain (no double-dip with Soulbound / TYCOON / MIDAS TOUCH).
	var harv := GameState.compute_stats_for({}, {}, "pact_harvester")
	if not is_equal_approx(float(harv.soul_gain), float(regen_base.soul_gain)):
		fail.append("harvester_soul_gain_changed")
	if not is_equal_approx(Balance.soul_pickup_chance(0.0, float(harv.soul_drop_chance_add)), Balance.SOUL_PICKUP_CHANCE + 0.06):
		fail.append("harvester_chance")
	if Balance.soul_pickup_value(20, float(harv.soul_drop_value_add)) != Balance.soul_pickup_value(20) + 1:
		fail.append("harvester_value")
	# The kill path uses the killer's stats: give the local survivor a huge
	# drop chance/value, kill 40 zombies, and expect a soul worth base+5.
	for s in game.souls.duplicate():
		if s != null and is_instance_valid(s):
			s.active = false
			s.visible = false
	game.souls.clear()
	GameState.stats["soul_drop_chance_add"] = 0.60
	GameState.stats["soul_drop_value_add"] = 5.0
	GameState.stats["luck"] = 0.0
	var wave_now := int(GameState.run.get("wave", 1))
	for i in 40:
		var zk: Node2D = game._create_zombie("walker", false, base_pos + Vector2(0, 520) + Vector2(float(i) * 4.0, 0))
		zk.max_hp = 1.0
		zk.hp = 1.0
		zk.contact_damage = 0.0
		zk.speed = 0.0
		zk.take_damage(10.0, false, Vector2.RIGHT, 0.0, "bullet", 1)
	var want_value := float(Balance.soul_pickup_value(wave_now, 5.0))
	var saw_bonus := false
	for s in game.souls:
		if s != null and is_instance_valid(s) and float(s.value) >= want_value - 0.01:
			saw_bonus = true
			break
	if not saw_bonus:
		fail.append("harvester_drop_value_missing_%d" % game.souls.size())
	GameState.stats = saved_stats
	GameState.run = saved_run
	SaveManager.data = saved
	SaveManager.save_game()
	print("ARSENAL_RESULT fail=%s" % str(fail))
	print("ARSENAL_OK" if fail.is_empty() else "ARSENAL_FAIL")
	get_tree().quit(0 if fail.is_empty() else 1)

## v2.5 The Arsenal: Endless Cursed Contracts end to end. Covers wave gating
## (50/60/70, never 40/41-49), depth scaling and cap, opt-in preview and
## decline/accept, replacement, save/records, the wave-50 boss opening a Gate
## instead of a second clear, and the co-op guest event handlers.
func _endless() -> void:
	var fail: Array = []
	var saved: Dictionary = SaveManager.data.duplicate(true)
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _frames(35)
	var game := get_tree().current_scene
	GameState.auto_gate = false
	game.player.invincible_timer = 1.0e9
	SaveManager.data["cursed_depth"] = 0
	SaveManager.data["descent"]["cursed_seen"] = []
	# --- Pure data checks ------------------------------------------------
	if DescentDatabase.is_cursed_gate_wave(40) or DescentDatabase.is_cursed_gate_wave(45) or DescentDatabase.is_cursed_gate_wave(49):
		fail.append("cursed_offered_before_50")
	for w in [50, 60, 70, 80, 90]:
		if not DescentDatabase.is_cursed_gate_wave(w):
			fail.append("cursed_missing_wave_%d" % w)
	if DescentDatabase.cursed_depth_for_wave(50) != 1 or DescentDatabase.cursed_depth_for_wave(60) != 2 \
			or DescentDatabase.cursed_depth_for_wave(70) != 3 or DescentDatabase.cursed_depth_for_wave(80) != 3 \
			or DescentDatabase.cursed_depth_for_wave(49) != 0:
		fail.append("cursed_depth_curve")
	if DescentDatabase.CURSED_CONTRACTS.size() != 5:
		fail.append("cursed_count_%d" % DescentDatabase.CURSED_CONTRACTS.size())
	for cid in DescentDatabase.CURSED_CONTRACTS:
		var cdef: Dictionary = DescentDatabase.CURSED_CONTRACTS[cid]
		if (cdef.get("effects", []) as Array).size() != 3 or (cdef.get("souls", []) as Array).size() != 3 or (cdef.get("rules", []) as Array).size() != 3:
			fail.append("cursed_rows_%s" % cid)
		var d1 := DescentDatabase.cursed_contract(String(cid), 1)
		var d3 := DescentDatabase.cursed_contract(String(cid), 3)
		var d9 := DescentDatabase.cursed_contract(String(cid), 9)
		if d1.is_empty() or d3.is_empty() or d9.is_empty():
			fail.append("cursed_contract_empty_%s" % cid)
		elif int(d9.get("depth", 0)) != 3 or str(d9.get("effects", {})) != str(d3.get("effects", {})):
			fail.append("cursed_depth_not_capped_%s" % cid)
		if float(d3.get("souls", 0.0)) <= float(d1.get("souls", 0.0)):
			fail.append("cursed_souls_not_scaling_%s" % cid)
	# --- Wave 50 Gate: preview, toggle, decline --------------------------
	game.wave = 50
	GameState.run["wave"] = 50
	GameState.run["act"] = 5
	GameState.run["cleared"] = true
	GameState.run["gate_index"] = 3
	GameState.run["contracts"] = []
	GameState.run["cursed_contract"] = {}
	GameState.run["cursed_depth"] = 0
	GameState.run["gate_pending"] = false
	GameState.mark_gate_pending()
	game._open_gate()
	await _frames(3)
	if game.gate_overlay == null:
		fail.append("wave50_gate_missing")
	else:
		var offer: Dictionary = game._cursed_offer
		if offer.is_empty() or int(offer.get("wave", 0)) != 50 or int(offer.get("depth", 0)) != 1:
			fail.append("wave50_offer_%s" % str(offer))
		if game.gate_overlay._cursed_panel == null or game.gate_overlay._cursed_name_label == null:
			fail.append("cursed_panel_missing")
		elif String(game.gate_overlay._cursed_name_label.text) != String(offer.get("name", "")).to_upper():
			fail.append("cursed_preview_name")
		if bool(game.gate_overlay.cursed_accepted):
			fail.append("cursed_default_accepted")
		if game.gate_overlay._cursed_toggle == null:
			fail.append("cursed_toggle_missing")
		game.gate_overlay._toggle_cursed()
		if not bool(game.gate_overlay.cursed_accepted):
			fail.append("cursed_toggle_on")
		game.gate_overlay._toggle_cursed()
		if bool(game.gate_overlay.cursed_accepted):
			fail.append("cursed_toggle_off")
		game._on_gate_chosen(0)
		await _frames(4)
		if not (GameState.run.get("cursed_contract", {}) as Dictionary).is_empty():
			fail.append("declined_curse_applied")
		if int(GameState.run.get("cursed_depth", -1)) != 0 or int(SaveManager.data.get("cursed_depth", -1)) != 0:
			fail.append("declined_curse_depth")
		if int(game.wave) != 51:
			fail.append("wave_after_50_gate_%d" % int(game.wave))
	# --- Wave 60 Gate: accept at depth 2, stacks with a route Contract ---
	game.wave = 60
	GameState.run["wave"] = 60
	GameState.run["act"] = 6
	GameState.run["gate_index"] = 4
	GameState.run["gate_pending"] = false
	GameState.mark_gate_pending()
	game._open_gate()
	await _frames(3)
	var offer60: Dictionary = game._cursed_offer.duplicate(true)
	if game.gate_overlay == null or offer60.is_empty():
		fail.append("wave60_gate_missing")
	else:
		if int(offer60.get("depth", 0)) != 2 or int(offer60.get("wave", 0)) != 60:
			fail.append("wave60_offer_depth_%s" % str(offer60))
		game.gate_overlay._toggle_cursed()
		game._on_gate_chosen(1)
		await _frames(4)
		var active: Dictionary = GameState.run.get("cursed_contract", {})
		if active.is_empty() or String(active.get("id", "")) != String(offer60.get("id", "")):
			fail.append("accepted_curse_missing")
		if int(active.get("depth", 0)) != 2:
			fail.append("accepted_curse_depth_%d" % int(active.get("depth", 0)))
		if int(GameState.run.get("cursed_depth", 0)) != 60 or int(SaveManager.data.get("cursed_depth", 0)) != 60:
			fail.append("cursed_depth_not_saved")
		if GameState.run.get("contracts", []).is_empty():
			fail.append("route_contract_missing")
		# The curse must reach the modifier vocabulary exactly once.
		var expected_effects: Dictionary = DescentDatabase.cursed_contract(String(offer60.id), 2).get("effects", {})
		for key in expected_effects:
			var expected := 1.0
			for src in [GameState.threat_effects(), GameState.contract_effects(), GameState.cursed_effects()]:
				if (src as Dictionary).has(key):
					expected *= float(src[key])
			if not is_equal_approx(GameState.mod(String(key)), clampf(expected, 0.10, 8.0)):
				fail.append("cursed_mod_%s" % key)
		var curse_souls := 1.0 + float(DescentDatabase.cursed_contract(String(offer60.id), 2).get("souls", 0.0))
		var with_curse := GameState.souls_multiplier()
		var held: Dictionary = GameState.run["cursed_contract"]
		GameState.run["cursed_contract"] = {}
		var without_curse := GameState.souls_multiplier()
		GameState.run["cursed_contract"] = held
		if not is_equal_approx(with_curse / maxf(0.001, without_curse), curse_souls):
			fail.append("cursed_soul_mult_ratio_%.3f" % (with_curse / maxf(0.001, without_curse)))
		if not (String(offer60.id) in (SaveManager.data.descent.get("cursed_seen", []) as Array)):
			fail.append("cursed_seen_not_recorded")
	# --- Wave 70 Gate: depth 3, replacement keeps one active curse --------
	game.wave = 70
	GameState.run["wave"] = 70
	GameState.run["act"] = 7
	GameState.run["gate_index"] = 5
	GameState.run["gate_pending"] = false
	GameState.mark_gate_pending()
	game._open_gate()
	await _frames(3)
	var offer70: Dictionary = game._cursed_offer.duplicate(true)
	if game.gate_overlay == null or offer70.is_empty():
		fail.append("wave70_gate_missing")
	else:
		if int(offer70.get("depth", 0)) != 3:
			fail.append("wave70_depth_%d" % int(offer70.get("depth", 0)))
		if String(offer70.get("id", "")) == String(offer60.get("id", "")):
			fail.append("cursed_reoffered_active")
		if String(offer70.get("replaces", "")) != String(offer60.get("id", "")):
			fail.append("cursed_replaces_%s" % String(offer70.get("replaces", "")))
		game.gate_overlay._toggle_cursed()
		game._on_gate_chosen(0)
		await _frames(4)
		var active70: Dictionary = GameState.run.get("cursed_contract", {})
		if String(active70.get("id", "")) != String(offer70.get("id", "")) or int(active70.get("depth", 0)) != 3:
			fail.append("replacement_failed")
		if int(GameState.run.get("cursed_depth", 0)) != 70 or int(SaveManager.data.get("cursed_depth", 0)) != 70:
			fail.append("cursed_depth_70")
		# The old curse's effect must be gone: only the new curse's keys apply.
		var old_effects: Dictionary = DescentDatabase.cursed_contract(String(offer60.id), 2).get("effects", {})
		var new_effects: Dictionary = DescentDatabase.cursed_contract(String(offer70.id), 3).get("effects", {})
		for key in old_effects:
			if key in new_effects:
				continue
			if key in ["enemy_damage", "enemy_hp", "spawn_count", "hazard_interval", "hazard_damage", "healing"]:
				if not is_equal_approx(GameState.mod(String(key)), 1.0):
					fail.append("old_curse_still_active_%s" % key)
	# --- Wave 80 Gate: depth stays capped at 3 ----------------------------
	game.wave = 80
	GameState.run["wave"] = 80
	GameState.run["act"] = 8
	GameState.run["gate_index"] = 6
	GameState.run["gate_pending"] = false
	GameState.mark_gate_pending()
	game._open_gate()
	await _frames(3)
	var offer80: Dictionary = game._cursed_offer.duplicate(true)
	if game.gate_overlay == null or offer80.is_empty():
		fail.append("wave80_gate_missing")
	else:
		if int(offer80.get("depth", 0)) != 3:
			fail.append("wave80_depth_%d" % int(offer80.get("depth", 0)))
		game.gate_overlay._toggle_cursed()
		game._on_gate_chosen(0)
		await _frames(4)
		if int(GameState.run.get("cursed_depth", 0)) != 80 or int(SaveManager.data.get("cursed_depth", 0)) != 80:
			fail.append("cursed_depth_80")
		if int((GameState.run.get("cursed_contract", {}) as Dictionary).get("depth", 0)) != 3:
			fail.append("wave80_curse_depth_not_capped")
	# --- Save round-trip + records ---------------------------------------
	SaveManager.save_game()
	var reloaded: Dictionary = SaveManager._load_or_default()
	if int(reloaded.get("cursed_depth", 0)) != 80:
		fail.append("cursed_depth_not_persisted")
	if not (String(offer70.get("id", "")) in (reloaded.get("descent", {}).get("cursed_seen", []) as Array)):
		fail.append("cursed_seen_not_persisted")
	var results: Dictionary = GameState.end_run()
	if int(results.get("cursed_depth", 0)) != 80 or String((results.get("cursed_contract", {}) as Dictionary).get("id", "")) != String(offer80.get("id", "")):
		fail.append("results_cursed_missing")
	var hist: Array = GameState.run_history()
	if hist.is_empty() or int(hist[0].get("cursed_depth", 0)) != 80 or String(hist[0].get("cursed_id", "")) != String(offer80.get("id", "")):
		fail.append("history_cursed_marker")
	var ds = load("res://scripts/ui/death_screen.gd").new()
	ds.results = results
	var ctx: String = ds._context_line()
	ds.free()
	if not ("CURSED:" in ctx):
		fail.append("death_context_%s" % ctx)
	# --- Wave 50 boss opens a Gate, never a second clear -----------------
	GameState.start_run("frostline")
	game.player.invincible_timer = 1.0e9
	game.wave = 50
	GameState.run["wave"] = 50
	GameState.run["act"] = 5
	GameState.run["cleared"] = true
	GameState.run["gate_index"] = 3
	GameState.run["gate_pending"] = false
	game._setup_wave(50, true)
	await get_tree().create_timer(1.3, true).timeout
	await _frames(2)
	var boss = game.boss_ref
	if boss == null:
		fail.append("wave50_boss_missing")
	else:
		GameState.run["wave_kills"] = int(GameState.run.get("wave_quota", 1))
		boss._die()
		await get_tree().create_timer(2.4, true).timeout
		await _frames(4)
		if game.victory_overlay != null:
			fail.append("wave50_boss_reopened_clear")
		if not bool(GameState.run.get("gate_pending", false)) and game.gate_overlay == null:
			fail.append("wave50_boss_no_gate")
		if game.gate_overlay != null:
			if game._cursed_offer.is_empty() or int(game._cursed_offer.get("wave", 0)) != 50:
				fail.append("wave50_boss_gate_no_curse")
			game._on_gate_chosen(0)
			await _frames(4)
	# --- Co-op guest handlers (in-process) --------------------------------
	GameState.start_run("frostline")
	game.player.invincible_timer = 1.0e9
	game.wave = 50
	GameState.run["wave"] = 50
	GameState.run["act"] = 5
	GameState.run["cleared"] = true
	GameState.run["gate_index"] = 3
	game._coop_guest = true
	var guest_offer := DescentDatabase.cursed_contract("ember_storm", 1)
	guest_offer["wave"] = 50
	guest_offer["replaces"] = ""
	game._on_net_event("cursed_offer", {"offer": guest_offer, "wave": 50})
	await _frames(3)
	if game.gate_overlay == null or not bool(game.gate_overlay._guest_preview):
		fail.append("guest_preview_missing")
	elif game.gate_overlay._cursed_name_label == null or String(game.gate_overlay._cursed_name_label.text) != "EMBER STORM":
		fail.append("guest_preview_name")
	if not game.menu_open:
		fail.append("guest_preview_not_blocking")
	game._on_net_event("cursed_choice", {"accepted": true, "offer": guest_offer, "wave": 50})
	await _frames(3)
	if game.gate_overlay != null:
		fail.append("guest_preview_not_closed")
	if game.menu_open:
		fail.append("guest_menu_stuck")
	var guest_active: Dictionary = GameState.run.get("cursed_contract", {})
	if String(guest_active.get("id", "")) != "ember_storm" or int(GameState.run.get("cursed_depth", 0)) != 50:
		fail.append("guest_choice_not_applied")
	game._on_net_event("cursed_offer", {"offer": DescentDatabase.cursed_contract("hunger", 1), "wave": 60})
	await _frames(3)
	game._on_net_event("cursed_choice", {"accepted": false, "offer": DescentDatabase.cursed_contract("hunger", 1), "wave": 60})
	await _frames(3)
	if game.gate_overlay != null or game.menu_open:
		fail.append("guest_decline_not_closed")
	if String((GameState.run.get("cursed_contract", {}) as Dictionary).get("id", "")) != "ember_storm":
		fail.append("guest_decline_changed_curse")
	game._coop_guest = false
	# Restore the save snapshot so the suite's shared test save is untouched.
	SaveManager.data = saved
	SaveManager.save_game()
	print("ENDLESS_RESULT fail=%s cursed=%s depth=%d" % [str(fail), str(GameState.run.get("cursed_contract", {})), int(SaveManager.data.get("cursed_depth", 0))])
	print("ENDLESS_OK" if fail.is_empty() else "ENDLESS_FAIL")
	get_tree().quit(0 if fail.is_empty() else 1)

func _gates() -> void:
	var fail: Array = []
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _frames(35)
	var game := get_tree().current_scene
	GameState.auto_gate = false
	game.wave = 10
	GameState.run["wave"] = 10
	GameState.run["act"] = 1
	GameState.run["gate_index"] = 0
	GameState.run["gate_pending"] = false
	var options: Array = game._build_gate_options()
	if options.size() != 3:
		fail.append("route_count_%d" % options.size())
	var biomes: Array = []
	var contracts: Array = []
	var risks: Array = []
	for opt in options:
		biomes.append(String(opt.get("biome", "")))
		contracts.append(String(opt.get("contract", "")))
		risks.append(int(opt.get("risk", -1)))
	if biomes.size() != 3 or biomes[0] == biomes[1] or biomes[1] == biomes[2] or biomes[0] == biomes[2]:
		fail.append("biomes_not_distinct")
	if String(GameState.run.get("biome", "")) in biomes:
		fail.append("current_biome_offered")
	if risks[0] != 0:
		fail.append("no_safe_route")
	if not (String(contracts[1]) != String(contracts[2])):
		fail.append("duplicate_contract_offer")
	if risks[1] < 1 or risks[1] > 2 or risks[2] < 2 or risks[2] > 3:
		fail.append("risk_bands_%s" % str(risks))
	if not (String(biomes[0]) in DescentDatabase.GATE_BIOMES):
		fail.append("gate_one_not_new_biome")
	# Once the pool is exhausted the Gate still offers three roads, all safe.
	var held_contracts: Array = GameState.run.get("contracts", []).duplicate()
	GameState.run["contracts"] = DescentDatabase.CONTRACTS.keys()
	var exhausted: Array = game._build_gate_options()
	if exhausted.size() != 3:
		fail.append("exhausted_gate_count_%d" % exhausted.size())
	for opt in exhausted:
		if not String(opt.get("contract", "")).is_empty():
			fail.append("exhausted_gate_contract")
			break
	GameState.run["contracts"] = held_contracts
	# Famine's next-Gate promise: a real Rare-card Boon, consumed once.
	GameState.run["rare_gate_pending"] = true
	var rare_options: Array = game._build_gate_options()
	var rare_boon := false
	for opt in rare_options:
		var boon: Dictionary = opt.get("boon", {})
		if String(boon.get("id", "")) == "card_rare":
			rare_boon = true
	if not rare_boon:
		fail.append("famine_rare_not_offered")
	# v1.9.1: merely building the offer must not spend the promise; it is paid
	# when the Gate carrying it is actually taken.
	if not bool(GameState.run.get("rare_gate_pending", false)):
		fail.append("famine_flag_spent_on_build")
	GameState.mark_gate_pending()
	game._open_gate()
	await _frames(2)
	if game.gate_overlay == null:
		fail.append("gate_ui_missing")
	else:
		var old_vp: Vector2i = get_viewport().size
		for dim in [Vector2i(1024, 768), Vector2i(390, 844)]:
			get_viewport().size = dim
			await _frames(3)
			var grid: GridContainer = game.gate_overlay._grid
			if grid == null:
				fail.append("gate_grid_missing")
				break
			if dim.x < 760 and grid.columns != 1:
				fail.append("portrait_not_stacked")
			if dim.x >= 760 and grid.columns != 3:
				fail.append("wide_not_three_columns")
			for card in grid.get_children():
				if card.size.x > game.gate_overlay.size.x + 1.0:
					fail.append("gate_card_overflow_%d" % dim.x)
					break
		get_viewport().size = old_vp
		await _frames(3)
		# Option 0 is the safe route. It carries no card Boon, so Famine's
		# promise must survive the choice and stay armed for the next Gate.
		game._on_gate_chosen(0)
		await _frames(4)
		if not bool(GameState.run.get("rare_gate_pending", false)):
			fail.append("famine_promise_lost_on_safe_route")
		if not game._pending_card_boons.is_empty():
			fail.append("safe_route_owed_a_card")
		if bool(GameState.run.get("gate_pending", false)):
			fail.append("gate_pending_stuck")
		if int(GameState.run.get("act", 0)) != 2:
			fail.append("act_not_two")
		if int(GameState.run.get("gate_index", 0)) != 1:
			fail.append("gate_index_not_one")
		if String(GameState.run.get("biome", "")) != String(biomes[0]):
			fail.append("biome_not_applied")
		if not (String(GameState.run.get("biome", "")) in DescentDatabase.GATE_BIOMES):
			fail.append("safe_gate_not_gate_biome")
	# Gate two: choose the risk route, which must carry a Contract and Boon.
	game.wave = 20
	GameState.run["wave"] = 20
	GameState.run["act"] = 2
	GameState.mark_gate_pending()
	game._open_gate()
	await _frames(2)
	if game.gate_overlay == null:
		fail.append("gate_two_ui_missing")
	else:
		game._on_gate_chosen(1)
		await _frames(4)
		if GameState.run.get("contracts", []).is_empty():
			fail.append("contract_not_applied")
		if GameState.run.get("boons", []).is_empty():
			fail.append("boon_not_applied")
		if GameState.souls_multiplier() <= 1.0:
			fail.append("contract_no_soul_mult")
		if int(GameState.run.get("act", 0)) != 3:
			fail.append("act_three_from_wave_21")
	# v2.1 Descent branch: a Gate route reroll spends one reroll, rebuilds the
	# three offers from a fresh draw, and reopens the overlay. (Daily gates hide
	# the button entirely; this run is not a daily.)
	GameState.run["route_rerolls"] = 2
	game._open_gate()
	await _frames(3)
	if game.gate_overlay == null:
		fail.append("reroll_gate_ui_missing")
	else:
		var rr_before := int(GameState.run.get("route_rerolls", 0))
		game._on_gate_reroll()
		await _frames(4)
		if int(GameState.run.get("route_rerolls", 0)) != rr_before - 1:
			fail.append("reroll_not_spent")
		if game.gate_overlay == null:
			fail.append("reroll_overlay_not_reopened")
		elif game._gate_options.size() != 3:
			fail.append("reroll_options_%d" % game._gate_options.size())
		# Close the gate cleanly so the harness ends in a settled state.
		if game.gate_overlay != null:
			game._on_gate_chosen(0)
			await _frames(3)
	print("GATES options=%s risks=%s contracts=%s act=%d biome=%s" % [
		str(biomes), str(risks), str(GameState.run.get("contracts", [])),
		int(GameState.run.get("act", 0)), String(GameState.run.get("biome", ""))])
	print("GATES_RESULT fail=%s" % str(fail))
	print("GATES_OK" if fail.is_empty() else "GATES_FAIL")
	get_tree().quit(0 if fail.is_empty() else 1)

## v1.9 Descent: a living boss holds wave clear, the Act boss opens a Gate, and
## the Hollow Sun at wave 40 opens the clear panel and Endless continuation.
func _descent() -> void:
	var fail: Array = []
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _frames(35)
	var game := get_tree().current_scene
	GameState.auto_gate = false
	game.wave = 10
	GameState.run["wave"] = 10
	GameState.run["act"] = 1
	game._setup_wave(10, true)
	await get_tree().create_timer(1.3, true).timeout
	await _frames(2)
	var boss = game.boss_ref
	if boss == null:
		fail.append("boss_not_spawned")
	else:
		GameState.run["wave_kills"] = int(GameState.run.get("wave_quota", 1)) + 5
		game.wave_advance_pending = false
		await _frames(75)
		if boss == null or not is_instance_valid(boss) or not boss.alive:
			fail.append("boss_died_early")
		if int(game.wave) != 10:
			fail.append("wave_advanced_with_living_boss")
		boss._die()
		await get_tree().create_timer(1.5, true).timeout
		await _frames(3)
		if not bool(GameState.run.get("gate_pending", false)):
			fail.append("boss_gate_not_pending")
		if game.gate_overlay == null:
			fail.append("boss_gate_not_open")
		else:
			game._on_gate_chosen(0)
			await _frames(5)
			if int(game.wave) != 11:
				fail.append("wave_after_gate_%d" % int(game.wave))
	# Final Act: kill the Hollow Sun and verify clear + Endless.
	game.wave = 40
	GameState.run["wave"] = 40
	GameState.run["act"] = 4
	game._setup_wave(40, true)
	await get_tree().create_timer(1.3, true).timeout
	await _frames(2)
	if game.boss_ref == null or String(game.boss_ref.type_key) != "hollow_sun":
		fail.append("wave_40_boss_%s" % (String(game.boss_ref.type_key) if game.boss_ref != null else "none"))
	else:
		game.boss_ref._die()
		await get_tree().create_timer(1.5, true).timeout
		await _frames(3)
		if not bool(GameState.run.get("cleared", false)):
			fail.append("not_cleared")
		if game.victory_overlay == null:
			fail.append("victory_ui_missing")
		else:
			var buttons: Array = game.victory_overlay.find_children("*", "Button", true, false)
			if buttons.size() != 3:
				fail.append("victory_buttons_%d" % buttons.size())
			if not game.victory_overlay.menu_requested.is_connected(game._bank_and_menu):
				fail.append("victory_menu_unwired")
		if not bool(SaveManager.data.get("descent", {}).get("cleared", false)):
			fail.append("descent_save_not_cleared")
		game._continue_endless()
		await _frames(3)
		if int(game.wave) != 41:
			fail.append("endless_wave_%d" % int(game.wave))
		if int(GameState.run.get("act", 0)) != 5:
			fail.append("endless_act_%d" % int(GameState.run.get("act", 0)))
	print("DESCENT cleared=%s act=%d wave=%d gate=%s" % [
		str(GameState.run.get("cleared", false)), int(GameState.run.get("act", 0)),
		int(game.wave), str(GameState.run.get("contracts", []))])
	print("DESCENT_RESULT fail=%s" % str(fail))
	print("DESCENT_OK" if fail.is_empty() else "DESCENT_FAIL")
	get_tree().quit(0 if fail.is_empty() else 1)

func _threat() -> void:
	var fail: Array = []
	var descent: Dictionary = SaveManager.data.get("descent", {})
	# Save-edited selection cannot skip the unlock ladder.
	descent["threat_unlocked"] = 2
	SaveManager.data["descent"] = descent
	GameState.selected_threat = 9
	GameState.start_run("frostline", "")
	if int(GameState.run.get("threat", 0)) != 2:
		fail.append("locked_threat_not_clamped")
	descent = SaveManager.data.get("descent", {})
	descent["threat_unlocked"] = 10
	descent["threat_selected"] = 6
	SaveManager.data["descent"] = descent
	GameState.selected_threat = 6
	GameState.run_seed = 9911
	GameState.start_run("frostline", "")
	if GameState.run.get("threat", 0) != 6:
		fail.append("threat_not_6")
	if GameState.mod("hazard_interval") >= 1.0:
		fail.append("threat_hazard_interval")
	if GameState.souls_multiplier() <= 1.0:
		fail.append("threat_souls")
	GameState.run["cleared"] = true
	GameState.run["act"] = 4
	GameState.mark_cleared({})
	var after: Dictionary = SaveManager.data.get("descent", {})
	if int(after.get("threat_unlocked", 0)) < 7:
		fail.append("threat_not_unlocked_7")
	if not ("bell_march" in after.get("titles", [])):
		fail.append("missing_bell_march_title")
	if "nightfall" in after.get("titles", []):
		fail.append("nightfall_too_early")
	print("THREAT tier=6 unlocked=%d titles=%s souls_mult=%.2f" % [
		int(after.get("threat_unlocked", 0)), str(after.get("titles", [])), GameState.souls_multiplier()])
	print("THREAT_RESULT fail=%s" % str(fail))
	print("THREAT_OK" if fail.is_empty() else "THREAT_FAIL")
	get_tree().quit(0 if fail.is_empty() else 1)

## v2.1 --tree: the Deep Constellation gate. Proves the 140-node / 1,006-rank
## budget, that the legacy 72 nodes keep their ranks AND their costs, parent
## integrity and reachability, fog-of-war, bulk-buy exactness (5x on a 3-rank
## node buys 3; Max with too few Souls buys what fits), old-rank preservation,
## and that every new effect key is actually read by a run. Non-destructive:
## the save is snapshotted and restored around the probes.
## Co-op lobby gate for one process: the role comes from --coop-host or
## --coop-join. Proves the Realtime channel reaches the host, the guest is
## seen by the host, and both agree on the roster.
func _coop_lobby_gate() -> void:
	var is_host_role := "--coop-host" in OS.get_cmdline_user_args()
	var code := ""
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if String(args[i]) == "--coop-code" and i + 1 < args.size():
			code = String(args[i + 1])
	var display := "HostPilot" if is_host_role else "GuestPilot"
	if is_host_role:
		Net.host_room(code, display, GameState.meta_effects(), GameState.selected_pact())
	else:
		Net.join_room(code, display, GameState.meta_effects(), GameState.selected_pact())
	var got_two := await _wait_online(func(): return Net.connected and Net.lobby_members.size() >= 2, 20.0)
	if is_host_role:
		if not got_two:
			print("COOP_LOBBY_HOST no guest status=%s err=%s members=%s" % [Net.status_text, Net.last_error, str(Net.lobby_members.keys())])
		else:
			var started := false
			var t_wait := Time.get_ticks_msec()
			while Time.get_ticks_msec() - t_wait < 15000 and not started:
				Net.set_ready(true)
				if Net.host_start():
					started = true
					break
				await get_tree().create_timer(0.05).timeout
			print("COOP_LOBBY_HOST started=%s members=%d guest_ready=%s status=%s" % [str(started), Net.lobby_members.size(), str(bool(Net.lobby_members.get(Net.guest_id, {}).get("ready", false))), Net.status_text])
			if started:
				print("COOP_LOBBY_HOST_OK")
		await _frames(30)
	else:
		if not got_two:
			print("COOP_LOBBY_GUEST no join status=%s err=%s members=%s" % [Net.status_text, Net.last_error, str(Net.lobby_members.keys())])
		else:
			# Ready is idempotent; re-send until the host consumes it.
			var ready_until := Time.get_ticks_msec() + 12000
			while Time.get_ticks_msec() < ready_until and Net._last_start.is_empty():
				if not Net.in_run:
					Net.set_ready(true)
				await get_tree().create_timer(0.1).timeout
			var got_start := Net._last_start.size() > 0
			print("COOP_LOBBY_GUEST started=%s in_run=%s snap=%d start_keys=%s status=%s" % [str(got_start), str(Net.in_run), Net.snapshot_count, str(Net._last_start.size()), Net.status_text])
			if got_start and Net._last_start.has("players") and (Net._last_start["players"] as Dictionary).size() == 2:
				print("COOP_LOBBY_GUEST_OK")
			var t_hold := Time.get_ticks_msec()
			while Time.get_ticks_msec() - t_hold < 1500:
				await get_tree().process_frame
	Net.leave()
	await _frames(4)
	get_tree().quit(0)
## Full co-op gate for one process: host/join by --coop-host/--coop-join and
## --coop-code, both enter the arena scene after start, the host plays the run
## and the guest mirrors it. Prints COOP_GATE_* results after ~9 seconds.
func _coop_gate() -> void:
	var args := OS.get_cmdline_user_args()
	var is_host_role := "--coop-host" in args
	var code := ""
	for i in args.size():
		if String(args[i]) == "--coop-code" and i + 1 < args.size():
			code = String(args[i + 1])
	var display := "HostPilot" if is_host_role else "GuestPilot"
	if is_host_role:
		Net.host_room(code, display, GameState.meta_effects(), GameState.selected_pact())
	else:
		Net.join_room(code, display, GameState.meta_effects(), GameState.selected_pact())
	var got_two := await _wait_online(func(): return Net.connected and Net.lobby_members.size() >= 2, 20.0)
	if not got_two:
		print("COOP_GATE_%s no_lobby" % ("HOST" if is_host_role else "GUEST"))
		Net.leave()
		get_tree().quit(0)
		return
	if is_host_role:
		var started := false
		var t_wait := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t_wait < 15000 and not started:
			if Net.host_start():
				started = true
				break
			await get_tree().create_timer(0.05).timeout
		if not started:
			print("COOP_GATE_HOST no_start")
			Net.leave()
			get_tree().quit(0)
			return
		var data: Dictionary = Net._last_start
		GameState.coop_start = {"host": true, "guest_id": int(Net.guest_id), "seed": int(data.get("seed", 0)),
			"biome": String(data.get("biome", "")), "players": data.get("players", {})}
		get_tree().change_scene_to_file("res://scenes/game.tscn")
	else:
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 12000 and Net._last_start.is_empty():
			if not Net.in_run:
				Net.set_ready(true)
			await get_tree().create_timer(0.1).timeout
		if Net._last_start.is_empty():
			print("COOP_GATE_GUEST no_start")
			Net.leave()
			get_tree().quit(0)
			return
		var data2: Dictionary = Net._last_start
		GameState.coop_start = {"host": false, "guest_id": Net.my_id, "seed": int(data2.get("seed", 0)),
			"biome": String(data2.get("biome", "")), "players": data2.get("players", {})}
		get_tree().change_scene_to_file("res://scenes/game.tscn")
	if "--coop-quit" in args:
		# Host quit: a few seconds into the run, walk out to the menu the way
		# the pause menu does. The guest must be told the run is over.
		await get_tree().create_timer(6.0, true, false, true).timeout
		var gsq := get_tree().current_scene
		if is_host_role:
			if gsq != null and gsq.has_method("quit_to_menu"):
				gsq.quit_to_menu()
			print("COOP_QUIT_HOST_OK")
		else:
			var deadline := Time.get_ticks_msec() + 6000
			while Time.get_ticks_msec() < deadline and gsq != null and gsq.has_method("coop_build_snapshot") and not gsq.death_open:
				await get_tree().process_frame
			if gsq != null and gsq.has_method("coop_build_snapshot") and gsq.death_open:
				print("COOP_QUIT_GUEST_OK")
			else:
				print("COOP_QUIT_GUEST_FAIL")
		await get_tree().create_timer(0.8, true, false, true).timeout
		Net.leave()
		get_tree().quit(0)
		return
	await get_tree().create_timer(1.5, true, false, true).timeout
	var scene := get_tree().current_scene
	var game = scene
	if game == null or not game.has_method("coop_build_snapshot"):
		print("COOP_GATE_%s no_game_scene" % ("HOST" if is_host_role else "GUEST"))
		Net.leave()
		get_tree().quit(0)
		return
	if "--coop-endless" in args:
		await _coop_endless_phase(game, is_host_role)
		Net.leave()
		await _frames(4)
		get_tree().quit(0)
		return
	# Movement for a while; host plays normally, guest walks in a circle.
	var bot_script: Script = load("res://scripts/debug/playtest_bot.gd")
	var t_end := Time.get_ticks_msec() + 12000
	var max_z := 0
	var max_bullets := 0
	var max_mirror := 0
	var xp_given := false
	var host_picks := 0
	var guest_drafts := 0
	var guest_picks := 0
	var guest_cards := 0
	var host_cycled := false
	var host_saw_3 := false
	var guest_cycled := false
	var guest_saw_2 := false
	var guest_saw_3 := false
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() < t_end:
		if is_instance_valid(game.player):
			game.player.external_move_enabled = true
			game.player.external_move = Vector2.from_angle(float(Time.get_ticks_msec()) * 0.0012)
		if is_host_role:
			max_z = maxi(max_z, game.zombies.size())
			max_bullets = maxi(max_bullets, game.bullets.size())
			# Mid-run: hand the party a level so both draft screens are exercised.
			if not xp_given and Time.get_ticks_msec() - t0 > 3000:
				xp_given = true
				GameState.add_party_xp(40.0)
			# Auto-pick the host's own draft menu so the queue keeps flowing.
			for c in game.overlays.get_children():
				if c is Control and c.has_method("is_level_up_menu") and not c.done:
					c._auto_choose()
					host_picks += 1
					break
			# Game speed is host-authoritative: cycle to 2x, expect the guest
			# to ask for 3x, and confirm the host ends on 3x too.
			if not host_cycled and Time.get_ticks_msec() - t0 > 4500:
				host_cycled = true
				game.cycle_speed()
			if host_cycled and not host_saw_3 and Time.get_ticks_msec() - t0 > 9500:
				host_saw_3 = is_equal_approx(float(game.current_speed), 3.0)
		else:
			max_mirror = maxi(max_mirror, game._coop_entities.size())
			if not guest_cycled and Time.get_ticks_msec() - t0 > 6500:
				guest_cycled = true
				guest_saw_2 = is_equal_approx(float(game.current_speed), 2.0)
				game.cycle_speed()
			if guest_cycled and not guest_saw_3 and Time.get_ticks_msec() - t0 > 11000:
				guest_saw_3 = is_equal_approx(float(game.current_speed), 3.0)
			for c in game.overlays.get_children():
				if c is Control and c.has_method("is_level_up_menu") and not c.done:
					guest_cards = maxi(guest_cards, c.cards.size())
					guest_drafts += 1
					c._auto_choose()
					guest_picks += 1
					break
		await get_tree().process_frame
	if is_host_role:
		print("COOP_GATE_HOST wave=%d kills=%d zmax=%d bmax=%d players=%d guest_hp=%s guest_lvl=%d snaps_sent=%d guest_remote_d=%s host_picks=%d guest_upgrades=%d ping=%s speed=%.1f" % [
			game.wave, int(GameState.run.get("kills", 0)), max_z, max_bullets, GameState.player_ids().size(),
			str(GameState.player(2).run.get("hp", -1.0)) if GameState.player(2) != null else "none",
			int(GameState.player(2).run.get("level", 0)) if GameState.player(2) != null else 0,
			Net.snapshot_count, str(game.remote_bodies.size()), host_picks,
			GameState.player(2).upgrades.size() if GameState.player(2) != null else 0,
			str(int(GameState.player(2).ping_ms)) if GameState.player(2) != null else "none",
			float(game.current_speed)])
		if host_saw_3:
			print("COOP_GATE_HOST_OK")
		else:
			print("COOP_GATE_HOST_SPEED_FAIL cycled=%s saw3=%s speed=%.1f" % [str(host_cycled), str(host_saw_3), float(game.current_speed)])
	else:
		print("COOP_GATE_GUEST snaps=%d wave=%d kills=%d mirror_max=%d party=%d local_lvl=%d local_hp=%s drafts=%d picks=%d cards=%d upgrades=%d ping=%s speed=%.1f in_run=%s death=%s link_lost=%s" % [
			Net.snapshot_count, game.wave, int(GameState.run.get("kills", 0)), max_mirror, GameState.player_ids().size(),
			int(GameState.run.get("level", 1)), str(GameState.run.get("hp", -1.0)), guest_drafts, guest_picks, guest_cards,
			GameState.run_upgrades.size(),
			str(int(GameState.run.get("ping_ms", GameState.player(1).ping_ms if GameState.player(1) != null else -1.0))),
			float(game.current_speed), str(Net.in_run), str(game.death_open), str(Net._run_link_lost)])
		if Net.snapshot_count > 10 and guest_saw_2 and guest_saw_3:
			print("COOP_GATE_GUEST_OK")
		else:
			print("COOP_GATE_GUEST_SPEED_FAIL saw2=%s saw3=%s speed=%.1f" % [str(guest_saw_2), str(guest_saw_3), float(game.current_speed)])
	Net.leave()
	await _frames(4)
	get_tree().quit(0)

## v2.5: two-process Endless Cursed Contract sync. The host opens a wave-50
## Gate with a curse on offer; the guest must see the read-only preview, then
## mirror the host's accepted choice locally.
func _coop_endless_phase(game: Node, is_host_role: bool) -> void:
	var fail: Array = []
	if is_host_role:
		game.player.invincible_timer = 1.0e9
		GameState.auto_gate = false
		# Let the guest's arena finish loading and connect its event listener
		# before the offer is sent; a missed offer would leave the guest
		# without the read-only preview.
		await get_tree().create_timer(1.5, true, false, true).timeout
		game.wave = 50
		GameState.run["wave"] = 50
		GameState.run["act"] = 5
		GameState.run["cleared"] = true
		GameState.run["gate_index"] = 3
		GameState.run["contracts"] = []
		GameState.run["cursed_contract"] = {}
		GameState.run["cursed_depth"] = 0
		GameState.run["gate_pending"] = false
		GameState.mark_gate_pending()
		game._open_gate()
		await _frames(3)
		var offer: Dictionary = game._cursed_offer.duplicate(true)
		if game.gate_overlay == null or offer.is_empty():
			fail.append("host_gate_or_offer_missing")
		else:
			# Give the guest a beat to receive the offer and show the preview.
			await get_tree().create_timer(1.2, true, false, true).timeout
			game.gate_overlay._toggle_cursed()
			game._on_gate_chosen(1)
			await _frames(6)
			var active: Dictionary = GameState.run.get("cursed_contract", {})
			if active.is_empty() or int(GameState.run.get("cursed_depth", 0)) != 50:
				fail.append("host_curse_not_applied")
			# Hold the run open long enough for the guest's snapshot to arrive.
			await get_tree().create_timer(2.0, true).timeout
		print("COOP_ENDLESS_HOST offer=%s active=%s fail=%s" % [
			str(offer), str(GameState.run.get("cursed_contract", {})), str(fail)])
		if fail.is_empty():
			print("COOP_ENDLESS_HOST_OK")
		else:
			print("COOP_ENDLESS_HOST_FAIL")
	else:
		var deadline := Time.get_ticks_msec() + 12000
		var saw_preview := false
		var preview_name := ""
		while Time.get_ticks_msec() < deadline:
			if game.gate_overlay != null and is_instance_valid(game.gate_overlay) and bool(game.gate_overlay._guest_preview):
				saw_preview = true
				if game.gate_overlay._cursed_name_label != null:
					preview_name = String(game.gate_overlay._cursed_name_label.text)
				break
			await get_tree().process_frame
		if not saw_preview:
			fail.append("guest_preview_never_shown")
		var wait_until := Time.get_ticks_msec() + 10000
		while Time.get_ticks_msec() < wait_until:
			if (GameState.run.get("cursed_contract", {}) as Dictionary).size() > 0 and game.gate_overlay == null:
				break
			await get_tree().process_frame
		var active2: Dictionary = GameState.run.get("cursed_contract", {})
		if active2.is_empty():
			fail.append("guest_curse_not_mirrored")
		if int(GameState.run.get("cursed_depth", 0)) != 50:
			fail.append("guest_cursed_depth_%d" % int(GameState.run.get("cursed_depth", 0)))
		if game.gate_overlay != null:
			fail.append("guest_preview_stuck")
		if game.menu_open:
			fail.append("guest_menu_stuck")
		print("COOP_ENDLESS_GUEST preview=%s name=%s active=%s depth=%d fail=%s" % [
			str(saw_preview), preview_name, str(active2), int(GameState.run.get("cursed_depth", 0)), str(fail)])
		if fail.is_empty():
			print("COOP_ENDLESS_GUEST_OK")
		else:
			print("COOP_ENDLESS_GUEST_FAIL")

## Frame-time probe for the skill tree screen. Runs headless or windowed;
## sweeps a synthetic mouse across the canvas so hover and popup code churn,
## and reports the frame-time distribution plus a breakdown of draw state.
func _treeperf() -> void:
	var saved := SaveManager.data.duplicate(true)
	get_tree().change_scene_to_file("res://scenes/skill_tree.tscn")
	await _frames(20)
	var tree := get_tree().current_scene
	if tree == null or not tree.has_method("_visible_ids"):
		print("TREEPERF fail=no_tree")
		get_tree().quit(1)
		return
	SaveManager.data["souls"] = 500000.0
	SaveManager.data["skill_ranks"] = {"o1": 1, "o2": 1, "o3": 1, "d1": 1, "d2": 1, "u1": 1, "c1": 1}
	GameState.meta_changed.emit()
	await _frames(4)
	if "--treeperf-prof" in OS.get_cmdline_user_args():
		tree._prof_us = {}
		tree._prof_on = true
	# Also switch branches mid-run so every branch is measured.
	var samples: Array = []
	var cpu: Array = []
	var draw_us := 0.0
	var last := Time.get_ticks_usec()
	for i in 360:
		if i == 120:
			tree._select_branch("defense")
		elif i == 240:
			tree._select_branch("descent")
		var t := float(i) / 360.0
		var ev := InputEventMouseMotion.new()
		ev.position = Vector2(260.0 + 740.0 * absf(sin(t * TAU * 3.0)), 190.0 + 360.0 * absf(cos(t * TAU * 2.0)))
		Input.parse_input_event(ev)
		# Time the script side of this frame (process + input + redraw request)
		# separately from the GPU/vsync wait that follows process_frame.
		var c0 := Time.get_ticks_usec()
		var before_draw: int = int(tree._draw_us)
		await get_tree().process_frame
		var c1 := Time.get_ticks_usec()
		if i > 40:
			cpu.append(float(c1 - c0) / 1000.0)
		if i > 40:
			draw_us += float(int(tree._draw_us) - before_draw)
		var now := Time.get_ticks_usec()
		if i > 40:
			samples.append(float(now - last) / 1000.0)
		last = now
	var sorted := samples.duplicate()
	sorted.sort()
	var total := 0.0
	for s in samples:
		total += float(s)
	var cs := cpu.duplicate()
	cs.sort()
	var ctotal := 0.0
	for s in cs:
		ctotal += float(s)
	var p50 := float(sorted[sorted.size() / 2])
	var p95 := float(sorted[int(round(float(sorted.size() - 1) * 0.95))])
	var mx := float(sorted[sorted.size() - 1])
	print("TREEPERF display=%s fps=%d avg_ms=%.2f p50_ms=%.2f p95_ms=%.2f max_ms=%.2f cpu_avg_ms=%.2f cpu_p95_ms=%.2f cpu_max_ms=%.2f draw_avg_ms=%.2f nodes=%d draw_calls=%d" % [
		DisplayServer.get_name(), Engine.get_frames_per_second(), total / float(samples.size()), p50, p95, mx,
		ctotal / float(cs.size()), float(cs[int(round(float(cs.size() - 1) * 0.95))]), float(cs[cs.size() - 1]),
		draw_us / float(maxi(1, samples.size())) / 1000.0,
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))])
	if "--treeperf-prof" in OS.get_cmdline_user_args():
		var n := float(maxi(1, samples.size()))
		var parts: Array = []
		for k in ["bg", "canvas", "chrome", "details", "c_frame", "c_dots", "c_grid", "c_links", "c_nodes", "c_misc"]:
			parts.append("%s=%d" % [k, int(float(tree._prof_us.get(k, 0)) / n)])
		print("TREEPERF_CPU per_frame_us " + " ".join(parts))
	SaveManager.data = saved
	SaveManager.save_game()
	get_tree().quit(0)

func _tree() -> void:
	var fail: Array = []
	var snap: Dictionary = SaveManager.data.duplicate(true)
	var nodes: Dictionary = SkillTreeDatabase.NODES

	# --- A. budget and branch metadata -----------------------------------
	if nodes.size() != 140:
		fail.append("node_count_%d" % nodes.size())
	var counts := {}
	var ranks := {}
	var souls_by := {}
	for b in SkillTreeDatabase.BRANCH_ORDER:
		counts[b] = 0
		ranks[b] = 0
		souls_by[b] = 0
		if not SkillTreeDatabase.BRANCH_COLORS.has(b) or not SkillTreeDatabase.BRANCH_NAMES.has(b) or not SkillTreeDatabase.BRANCH_IDENTITY.has(b):
			fail.append("meta_missing_%s" % b)
	if SkillTreeDatabase.BRANCH_ORDER.size() != 5:
		fail.append("branch_order_%d" % SkillTreeDatabase.BRANCH_ORDER.size())
	for id in nodes:
		var def: Dictionary = nodes[id]
		var br := String(def.get("branch", ""))
		if not counts.has(br):
			fail.append("unknown_branch_%s" % id)
			continue
		counts[br] += 1
		ranks[br] += int(def.max_rank)
		var sc := 0
		for r in int(def.max_rank):
			sc += SkillTreeDatabase.rank_cost(String(id), r)
		souls_by[br] += sc
	for pair in [["offense", 24], ["defense", 24], ["utility", 24], ["chaos", 34], ["descent", 34]]:
		if int(counts.get(pair[0], -1)) != int(pair[1]):
			fail.append("count_%s_%d" % [pair[0], int(counts.get(pair[0], -1))])
	var total_ranks := 0
	for b in ranks:
		total_ranks += int(ranks[b])
	if total_ranks < 1000:
		fail.append("ranks_%d" % total_ranks)
	if int(ranks.get("chaos", 0)) < 350 or int(ranks.get("descent", 0)) < 350:
		fail.append("new_branch_ranks_thin")
	# The legacy 72 keep their exact costs - the promise, to the Soul.
	if int(souls_by.get("offense", 0)) != 17086 or int(souls_by.get("defense", 0)) != 18087 or int(souls_by.get("utility", 0)) != 19747:
		fail.append("legacy_costs_changed_%d_%d_%d" % [int(souls_by.get("offense", 0)), int(souls_by.get("defense", 0)), int(souls_by.get("utility", 0))])
	if int(ranks.get("offense", 0)) != 107 or int(ranks.get("defense", 0)) != 89 or int(ranks.get("utility", 0)) != 98:
		fail.append("legacy_ranks_changed")

	# --- parent integrity, reachability, roots ----------------------------
	var children := {}
	var roots: Array = []
	for id in nodes:
		var def: Dictionary = nodes[id]
		var br := String(def.get("branch", ""))
		var parents: Array = def.get("parents", [])
		for p in parents:
			var pid := String(p)
			if not nodes.has(pid):
				fail.append("missing_parent_%s_%s" % [id, pid])
			elif String(nodes[pid].get("branch", "")) != br:
				fail.append("cross_branch_parent_%s_%s" % [id, pid])
			else:
				if not children.has(pid):
					children[pid] = []
				(children[pid] as Array).append(String(id))
		if parents.is_empty():
			roots.append(String(id))
	roots.sort()
	if roots != ["c1", "d1", "o1", "s1", "u1"]:
		fail.append("roots_%s" % str(roots))
	var seen := {}
	var queue: Array = roots.duplicate()
	while not queue.is_empty():
		var cur := String(queue.pop_front())
		if seen.has(cur):
			continue
		seen[cur] = true
		for c in children.get(cur, []):
			queue.append(String(c))
	if seen.size() != nodes.size():
		fail.append("unreachable_%d" % (nodes.size() - seen.size()))

	# --- keystones and build order ----------------------------------------
	var keys: Array = SkillTreeDatabase.keystone_ids()
	if keys.size() != 12:
		fail.append("keystone_count_%d" % keys.size())
	for k in ["c12", "c23", "s12", "s23"]:
		if not (k in keys):
			fail.append("missing_keystone_%s" % k)
		if String(SkillTreeDatabase.identity_text(k)).is_empty():
			fail.append("no_keystone_identity_%s" % k)
	var order: Array = SkillTreeDatabase.build_order()
	if order.size() != nodes.size():
		fail.append("build_order_%d" % order.size())
	if not ("c1" in order) or not ("s34" in order):
		fail.append("build_order_missing_branch")

	# --- B. fog-of-war -----------------------------------------------------
	SaveManager.data["skill_ranks"] = {}
	for root_id in ["o1", "d1", "u1", "c1", "s1"]:
		if not SkillTreeDatabase.is_available(root_id, {}):
			fail.append("root_locked_%s" % root_id)
	for child_id in ["c2", "s2", "c12", "s23"]:
		if SkillTreeDatabase.is_available(child_id, {}):
			fail.append("child_open_%s" % child_id)
	SaveManager.data["skill_ranks"] = {"c1": 1}
	if not SkillTreeDatabase.is_available("c2", SaveManager.data.skill_ranks):
		fail.append("chaos_child_still_locked")

	# --- C. bulk-buy exactness (real buy_skill_nodes) ----------------------
	var mult := GameState.skill_cost_multiplier()
	SaveManager.data["skill_ranks"] = {}
	SaveManager.data["souls"] = 1000000.0
	# 5x on a 12-rank root buys 5 and spends exactly the sum of ranks 0..4.
	var rb: Dictionary = GameState.buy_skill_nodes("c1", 5)
	var expect5 := 0
	for i in 5:
		expect5 += SkillTreeDatabase.rank_cost("c1", i, mult)
	if not bool(rb.get("ok", false)) or int(rb.get("bought", 0)) != 5 or int(rb.get("cost", 0)) != expect5:
		fail.append("bulk5_shape_%s" % str(rb))
	if int(GameState.skill_rank("c1")) != 5:
		fail.append("bulk5_rank")
	if absf(float(SaveManager.data["souls"]) - (1000000.0 - float(expect5))) > 0.5:
		fail.append("bulk5_souls")
	# 5x on a 3-rank node buys 3, never 5.
	SaveManager.data["skill_ranks"] = {"c14": 1}
	SaveManager.data["souls"] = 1000000.0
	rb = GameState.buy_skill_nodes("c15", 5)
	var expect3 := 0
	for i in 3:
		expect3 += SkillTreeDatabase.rank_cost("c15", i, mult)
	if int(rb.get("bought", 0)) != 3 or int(rb.get("rank", 0)) != 3 or int(rb.get("cost", 0)) != expect3:
		fail.append("bulk5_clamp3_%s" % str(rb))
	# Max with Souls for exactly 2 ranks buys 2 and lands on ~0.
	SaveManager.data["skill_ranks"] = {}
	var c0 := SkillTreeDatabase.rank_cost("c1", 0, mult)
	var c1cost := SkillTreeDatabase.rank_cost("c1", 1, mult)
	SaveManager.data["souls"] = float(c0 + c1cost)
	rb = GameState.buy_skill_nodes("c1", -1)
	if int(rb.get("bought", 0)) != 2 or absf(float(SaveManager.data["souls"])) > 0.5:
		fail.append("max_partial_%s_left%.1f" % [str(rb), float(SaveManager.data["souls"])])
	# Broke: a clean refusal, nothing spent, Souls never negative.
	SaveManager.data["souls"] = 0.0
	rb = GameState.buy_skill_nodes("c1", 1)
	if bool(rb.get("ok", false)) or String(rb.get("reason", "")).find("Need") < 0:
		fail.append("broke_refusal_%s" % str(rb))
	if float(SaveManager.data["souls"]) < 0.0:
		fail.append("overspend")
	# The legacy single-buy entry point still works.
	SaveManager.data["skill_ranks"] = {"c1": 1}
	SaveManager.data["souls"] = 100000.0
	rb = GameState.buy_skill_node("c2")
	if not bool(rb.get("ok", false)) or int(rb.get("rank", 0)) != 1 or int(rb.get("cost", 0)) != SkillTreeDatabase.rank_cost("c2", 0, mult):
		fail.append("single_buy_%s" % str(rb))

	# --- D. old ranks are preserved by a new-branch buy --------------------
	SaveManager.data["skill_ranks"] = {"o1": 5, "d2": 3, "u14": 1, "c1": 1}
	SaveManager.data["souls"] = 100000.0
	GameState.buy_skill_nodes("c2", 2)
	var kept: Dictionary = SaveManager.data.skill_ranks
	if int(kept.get("o1", 0)) != 5 or int(kept.get("d2", 0)) != 3 or int(kept.get("u14", 0)) != 1:
		fail.append("legacy_ranks_not_preserved")

	# --- E. new effect keys are read by compute_stats ----------------------
	# Each probe isolates one key with the minimal rank set that grants it, so
	# a composite node cannot mask a missing hook.
	SaveManager.data["skill_ranks"] = {"c3": 12}
	if absf(float(GameState.compute_stats().get("chest_chance_pct", 0.0)) - 0.96) > 0.001:
		fail.append("chest_pct_%s" % str(GameState.compute_stats().get("chest_chance_pct")))
	SaveManager.data["skill_ranks"] = {"c4": 12}
	if absf(float(GameState.compute_stats().get("golden_chance_pct", 0.0)) - 1.2) > 0.001:
		fail.append("golden_pct_%s" % str(GameState.compute_stats().get("golden_chance_pct")))
	SaveManager.data["skill_ranks"] = {"s13": 12}
	if absf(float(GameState.compute_stats().get("boon_pct", 0.0)) - 0.072) > 0.001:
		fail.append("boon_pct_%s" % str(GameState.compute_stats().get("boon_pct")))
	SaveManager.data["skill_ranks"] = {"s14": 2, "s18": 2, "s23": 1}
	if int(GameState.compute_stats().get("route_rerolls", -1)) != 5:
		fail.append("route_rerolls_%d" % int(GameState.compute_stats().get("route_rerolls", -1)))

	# --- F/G/H. a real run pays out through the new hooks ------------------
	GameState.selected_threat = 0
	GameState.start_run("frostline", "")
	# F: souls_multiplier - the Descent tree strictly adds payout.
	GameState.run["threat"] = 3
	GameState.run["contracts"] = ["bloodrush"]
	GameState.run["gate_index"] = 2
	GameState.run["cleared"] = false
	SaveManager.data["skill_ranks"] = {}
	var base_mult := GameState.souls_multiplier()
	SaveManager.data["skill_ranks"] = {"s2": 12, "s24": 13, "s25": 13}
	var tree_mult := GameState.souls_multiplier()
	if not (tree_mult > base_mult + 0.01):
		fail.append("descent_souls_no_pay_%.3f_%.3f" % [base_mult, tree_mult])
	# G: apply_boon scales the payout Boons, and only those.
	SaveManager.data["skill_ranks"] = {}
	GameState.stats = GameState.compute_stats()
	GameState.run["souls_live"] = 0.0
	GameState.apply_boon({"id": "souls_25", "name": "+25 Souls", "kind": "souls", "value": 50.0})
	var boon_base := float(GameState.run.get("souls_live", 0.0))
	if absf(boon_base - 50.0) > 0.01:
		fail.append("boon_base_%s" % str(boon_base))
	SaveManager.data["skill_ranks"] = {"s13": 12}
	GameState.stats = GameState.compute_stats()
	GameState.run["souls_live"] = 0.0
	GameState.apply_boon({"id": "souls_25", "name": "+25 Souls", "kind": "souls", "value": 50.0})
	if not (float(GameState.run.get("souls_live", 0.0)) > 50.0):
		fail.append("boon_not_scaled_%s" % str(GameState.run.get("souls_live", 0.0)))
	# H: DEEP DELVER pays at a Gate; without the keystone it pays nothing.
	SaveManager.data["skill_ranks"] = {"s12": 1}
	GameState.stats = GameState.compute_stats()
	GameState.run["souls_live"] = 0.0
	GameState.apply_gate_choice("ash_yard", "", {})
	if not (float(GameState.run.get("souls_live", 0.0)) > 0.0):
		fail.append("deep_delver_no_pay")
	SaveManager.data["skill_ranks"] = {}
	GameState.stats = GameState.compute_stats()
	GameState.run["souls_live"] = 0.0
	GameState.apply_gate_choice("ash_yard", "", {})
	if absf(float(GameState.run.get("souls_live", 0.0))) > 0.01:
		fail.append("deep_delver_control_%s" % str(GameState.run.get("souls_live", 0.0)))
	# The other three v2.1 keystones, each on the same live run.
	# WILD CARD: offering cards advances the run's wild counter.
	SaveManager.data["skill_ranks"] = {"c12": 1}
	GameState.stats = GameState.compute_stats()
	GameState.run["wild_counter"] = 0
	var wc_offer: Array = GameState.make_offer()
	if wc_offer.is_empty() or int(GameState.run.get("wild_counter", 0)) < 1:
		fail.append("wild_card_counter")
	# CROOKED CROWN: opening a chest pays bonus Souls on the active run.
	SaveManager.data["skill_ranks"] = {"c23": 1}
	GameState.stats = GameState.compute_stats()
	GameState.run["souls_live"] = 0.0
	GameState.register_chest_opened()
	if not (float(GameState.run.get("souls_live", 0.0)) > 0.0):
		fail.append("crooked_crown_no_pay")
	# GATE MASTER: the keystone grants at least one Gate route reroll.
	SaveManager.data["skill_ranks"] = {"s23": 1}
	GameState.stats = GameState.compute_stats()
	if int(GameState.stats.get("route_rerolls", 0)) < 1:
		fail.append("gate_master_no_rerolls")

	# --- I. the tree screen itself builds with five branches ---------------
	SaveManager.data["skill_ranks"] = {}
	var tree_scene: PackedScene = load("res://scenes/skill_tree.tscn")
	if tree_scene == null:
		fail.append("tree_scene_missing")
	else:
		var tree_ui = tree_scene.instantiate()
		add_child(tree_ui)
		await _frames(3)
		var bids = tree_ui.get("branch_ids")
		if not (bids is Dictionary):
			fail.append("tree_branch_ids_missing")
			bids = {}
		if bids.size() != 5:
			fail.append("tree_branches_%d" % bids.size())
		if (bids.get("chaos", []) as Array).size() != 34:
			fail.append("tree_chaos_nodes_%d" % (bids.get("chaos", []) as Array).size())
		if (bids.get("descent", []) as Array).size() != 34:
			fail.append("tree_descent_nodes_%d" % (bids.get("descent", []) as Array).size())
		# Switching tabs must rebuild the visibility cache: a stale cache
		# filtered the new branch against the old branch's ids (blank tab).
		for b in SkillTreeDatabase.BRANCH_ORDER:
			tree_ui._select_branch(String(b))
			if (tree_ui._visible_ids() as Array).is_empty():
				fail.append("tree_tab_blank_%s" % String(b))
		tree_ui._select_branch("offense")
		var bm := int(tree_ui.get("bulk_mode"))
		if bm < 0 or bm > 2:
			fail.append("tree_bulk_mode_%d" % bm)
		tree_ui.queue_free()
		await _frames(2)

	# --- restore ----------------------------------------------------------
	SaveManager.data = snap
	SaveManager.save_game()
	print("TREE nodes=%d ranks=%d chaos=%d/%d descent=%d/%d souls_chaos=%d souls_descent=%d legacy_souls=%d" % [
		nodes.size(), total_ranks, int(counts.get("chaos", 0)), int(ranks.get("chaos", 0)),
		int(counts.get("descent", 0)), int(ranks.get("descent", 0)),
		int(souls_by.get("chaos", 0)), int(souls_by.get("descent", 0)),
		int(souls_by.get("offense", 0)) + int(souls_by.get("defense", 0)) + int(souls_by.get("utility", 0))])
	print("TREE_RESULT fail=%s" % str(fail))
	print("TREE_OK" if fail.is_empty() else "TREE_FAIL")
	get_tree().quit(0 if fail.is_empty() else 1)

func _contract() -> void:
	var fail: Array = []
	GameState.selected_threat = 0
	var args := OS.get_cmdline_user_args()
	var only := ""
	var ci := args.find("--contract")
	if ci >= 0 and ci + 1 < args.size() and not String(args[ci + 1]).begins_with("--"):
		only = String(args[ci + 1])
	var expected := {
		"bloodrush": {"enemy_speed": 1.18, "enemy_damage": 1.10},
		"iron_horde": {"enemy_hp": 1.30, "spawn_interval": 1.12},
		"open_season": {"elite_chance_bonus": 0.08, "elite_hp": 1.25, "elite_souls_add": 1.0},
		"thin_rations": {"healing": 0.60},
		"emberfall": {"hazard_interval": 0.80, "hazard_damage": 1.30},
		"boss_due": {"boss_hp": 1.35, "boss_cooldown": 0.80, "boss_souls": 1.40},
		"swarm": {"spawn_count": 1.20, "enemy_cap_add": -10.0, "xp_gain": 1.15},
		"famine": {"xp_gain": 0.75, "chest_chance": 0.50},
		"golden_hunt": {"golden_chance": 4.0, "golden_escape": 0.60, "golden_souls_add": 100.0},
		"blood_debt": {"max_hp": 0.75, "damage": 1.15},
	}
	var checked := 0
	var last_contract := ""
	var last_souls := 1.0
	var last_hp := 0.0
	for id in DescentDatabase.CONTRACTS:
		var cid := String(id)
		if not only.is_empty() and cid != only:
			continue
		checked += 1
		GameState.run_seed = 31337
		GameState.start_run("frostline", "")
		var before_hp := float(GameState.stats.get("max_hp", 0.0))
		var before_rr := int(GameState.run.get("rerolls", 0))
		var before_rev := int(GameState.run.get("revives", 0))
		GameState.apply_gate_choice("bone_orchard", cid, {})
		if not cid in GameState.run.get("contracts", []):
			fail.append("%s_missing" % cid)
		var applied: Dictionary = GameState.contract_effects()
		for key in expected.get(cid, {}):
			var want := float(expected[cid][key])
			if not applied.has(key) or absf(float(applied[key]) - want) > 0.001:
				fail.append("%s_%s" % [cid, key])
		if cid == "blood_debt":
			var stats_after := GameState.compute_stats()
			if float(stats_after.get("max_hp", 0.0)) >= before_hp:
				fail.append("blood_debt_max_hp_not_reduced")
			if int(GameState.run.get("revives", 0)) <= before_rev:
				fail.append("blood_debt_no_revive")
		if cid == "thin_rations" and int(GameState.run.get("rerolls", 0)) <= before_rr:
			fail.append("thin_rations_no_reroll")
		if cid == "famine" and not bool(GameState.run.get("rare_gate_pending", false)):
			fail.append("famine_no_rare_flag")
		last_contract = cid
		last_souls = GameState.souls_multiplier()
		last_hp = float(GameState.run.get("max_hp", 0.0))
		if GameState.souls_multiplier() <= 1.0:
			fail.append("%s_soul_mult" % cid)
	if checked == 0:
		fail.append("no_contract_selected")
	GameState.start_run("frostline", "")
	var rv := int(GameState.run.get("revives", 0))
	GameState.apply_boon({"id": "revive_1", "kind": "revive", "value": 1})
	GameState.stats = GameState.compute_stats()
	if int(GameState.run.get("revives", 0)) != rv + 1:
		fail.append("revive_boon_lost_on_compute")
	print("CONTRACT checked=%d only=%s last=%s souls_mult=%.2f max_hp=%.1f" % [
		checked, only, last_contract, last_souls, last_hp])
	print("CONTRACT_RESULT fail=%s" % str(fail))
	print("CONTRACT_OK" if fail.is_empty() else "CONTRACT_FAIL")
	get_tree().quit(0 if fail.is_empty() else 1)

## v1.9 local Daily: fixed seed/threat/route, first completed attempt banks,
## later attempts bank nothing, and a past date is practice.
func _daily() -> void:
	var fail: Array = []
	# Test save can outlive a prior run of this harness; clear only the Daily
	# record so "first completed attempt" is deterministic.
	var descent: Dictionary = SaveManager.data.get("descent", {})
	descent["daily"] = {}
	SaveManager.data["descent"] = descent
	SaveManager.save_game()
	var today := DailyRun.today()
	var yesterday := "2000-01-01"
	GameState.run_seed = 0
	GameState.start_run("frostline", today)
	if not bool(GameState.run.get("daily", false)):
		fail.append("not_daily")
	if int(GameState.run.get("threat", 0)) != DailyRun.DAILY_THREAT:
		fail.append("wrong_daily_threat")
	if int(GameState.run.get("seed", 0)) != DailyRun.seed_for(today):
		fail.append("wrong_daily_seed")
	if GameState.run.get("daily_route", []).size() != 3:
		fail.append("wrong_route_length")
	GameState.run["cleared"] = true
	GameState.run["act"] = 4
	GameState.run["wave"] = 40
	var first: Dictionary = GameState.end_run()
	if int(first.get("total", 0)) <= 0:
		fail.append("first_daily_did_not_bank")
	if not bool(first.get("daily_paid", false)):
		fail.append("first_not_paid")
	var rec := GameState.daily_record()
	if not bool(rec.get("banked", false)):
		fail.append("daily_not_marked_banked")
	# Second attempt the same day must still record but not pay again.
	GameState.run_seed = 0
	GameState.start_run("frostline", today)
	GameState.run["wave"] = 12
	var second: Dictionary = GameState.end_run()
	if int(second.get("total", 0)) != 0:
		fail.append("second_daily_paid")
	if bool(second.get("daily_paid", true)):
		fail.append("second_paid_flag")
	# A past date is practice: no record, no Souls.
	GameState.run_seed = 0
	GameState.start_run("frostline", yesterday)
	if not GameState.is_daily_practice():
		fail.append("past_not_practice")
	var practice_mode := GameState.is_daily_practice()
	var practice: Dictionary = GameState.end_run()
	if int(practice.get("total", 0)) != 0:
		fail.append("practice_banked")
	# The real scene must also enforce the Daily's 1x lock and show its one
	# fixed route, not the usual three-card Gate.
	GameState.run_seed = 0
	GameState.start_run("frostline", today)
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _frames(35)
	var game := get_tree().current_scene
	if game != null:
		game.cycle_speed()
		if not is_equal_approx(float(game.current_speed), 1.0) or not is_equal_approx(Engine.time_scale, 1.0):
			fail.append("daily_speed_not_locked")
		game.wave = 10
		GameState.run["wave"] = 10
		GameState.run["act"] = 1
		GameState.mark_gate_pending()
		game._open_gate()
		await _frames(2)
		if game.gate_overlay == null:
			fail.append("daily_gate_missing")
		else:
			if not bool(game.gate_overlay._daily):
				fail.append("daily_gate_not_daily")
			if game.gate_overlay._options.size() != 1:
				fail.append("daily_gate_route_count_%d" % game.gate_overlay._options.size())
	else:
		fail.append("daily_scene_missing")
	print("DAILY date=%s seed=%d first=%d second=%d practice=%s" % [
		today, DailyRun.seed_for(today), int(first.get("total", 0)),
		int(second.get("total", 0)), str(practice_mode)])
	print("DAILY_RESULT fail=%s" % str(fail))
	print("DAILY_OK" if fail.is_empty() else "DAILY_FAIL")
	get_tree().quit(0 if fail.is_empty() else 1)

## v1.9.1 save audit: a finished run is counted once, the UTC day owns the
## streak, and a future-dated Daily is not a Daily.
func _saveaudit() -> void:
	await _frames(2)
	var fail: Array = []
	# 1) Lifetime play time: one finished run of N seconds must add N, not 2N.
	SaveManager.data["total_play_seconds"] = 0
	SaveManager.data["souls"] = 0.0
	GameState.start_run("frostline", "")
	var spent := 137.4
	GameState.run["elapsed"] = spent
	GameState.run["wave"] = 4
	GameState.end_run()
	var total := GameState.total_play_time()
	if absi(total - int(round(spent))) > 1:
		fail.append("play_time_%d_for_%d" % [total, int(round(spent))])
	# 2) The day streak is the UTC day the Daily rolls over on.
	GameState.set_access("day_streak", 3)
	GameState.set_access("last_play_day", "2000-01-08")
	GameState._touch_day()
	if GameState.day_streak() != 1:
		fail.append("stale_streak_not_reset_%d" % GameState.day_streak())
	GameState.set_access("last_play_day", DailyRun.today())
	GameState._touch_day()
	if GameState.day_streak() != 1:
		fail.append("same_day_double_count")
	var utc_today := Time.get_date_string_from_system(true)
	if DailyRun.today() != utc_today:
		fail.append("daily_not_utc_%s" % DailyRun.today())
	var yesterday := Time.get_date_string_from_unix_time(
		int(Time.get_unix_time_from_datetime_string(utc_today + "T00:00:00")) - 86400)
	if not DailyRun.is_past(yesterday):
		fail.append("yesterday_not_practice")
	if DailyRun.is_past(utc_today) or DailyRun.is_past("2999-01-01"):
		fail.append("future_counts_past")
	if not DailyRun.is_future("2999-01-01") or DailyRun.is_future(utc_today):
		fail.append("is_future_broken")
	# 3) A future date is refused rather than writing a record nobody can play.
	GameState.forced_daily_date = ""
	GameState.start_run("frostline", "2999-01-01")
	if bool(GameState.run.get("daily", false)):
		fail.append("future_daily_accepted")
	GameState.start_run("frostline", utc_today)
	if not bool(GameState.run.get("daily", false)) or GameState.is_daily_practice():
		fail.append("today_daily_refused")
	GameState.start_run("frostline", yesterday)
	if not GameState.is_daily_practice():
		fail.append("yesterday_not_practice_run")
	# 4) A Daily that crosses the UTC rollover still banks under its own date —
	#    the record's date is what decides, not the clock at the moment it ends.
	#    A record stamped for another day must refuse to pay.
	var descent: Dictionary = SaveManager.data.get("descent", {})
	descent["daily"] = {}
	SaveManager.data["descent"] = descent
	GameState.start_run("frostline", utc_today)
	GameState.run["cleared"] = true
	GameState.run["act"] = 4
	var first: Dictionary = GameState.end_run()
	if not bool(first.get("daily_paid", false)):
		fail.append("daily_first_not_paid")
	# Synthetic record from a day that is not the run's: no payment.
	descent = SaveManager.data.get("descent", {})
	descent["daily"]["date"] = "2999-01-01"
	descent["daily"]["banked"] = false
	SaveManager.data["descent"] = descent
	GameState.start_run("frostline", utc_today)
	descent = SaveManager.data.get("descent", {})
	descent["daily"]["date"] = "2999-01-01"
	descent["daily"]["banked"] = false
	SaveManager.data["descent"] = descent
	var crossed: Dictionary = GameState.end_run()
	if bool(crossed.get("daily_paid", false)):
		fail.append("crossed_daily_paid")
	# A second attempt on the same date still refuses to pay twice.
	descent = SaveManager.data.get("descent", {})
	descent["daily"]["date"] = utc_today
	descent["daily"]["banked"] = true
	SaveManager.data["descent"] = descent
	GameState.start_run("frostline", utc_today)
	var twice: Dictionary = GameState.end_run()
	if bool(twice.get("daily_paid", false)):
		fail.append("daily_paid_twice")
	# Undo the synthetic record so later tests see a clean Daily.
	descent = SaveManager.data.get("descent", {})
	descent["daily"] = {}
	SaveManager.data["descent"] = descent
	SaveManager.data["total_play_seconds"] = 0
	SaveManager.data["day_streak"] = 0
	SaveManager.data["last_play_day"] = ""
	SaveManager.save_game()
	print("SAVEAUDIT play_seconds=%d streak=%d utc=%s yesterday=%s" % [
		total, GameState.day_streak(), utc_today, yesterday])
	print("SAVEAUDIT_RESULT fail=%s" % str(fail))
	print("SAVEAUDIT_OK" if fail.is_empty() else "SAVEAUDIT_FAIL")
	get_tree().quit(0 if fail.is_empty() else 1)

## v1.9.1 day streak + day clock: a streak continues across consecutive UTC
## days, restarts after a real missed day, and a clock set backwards never
## wipes it.
func _dayclock() -> void:
	await _frames(2)
	var fail: Array = []
	var today := DailyRun.today()
	var day_ms := 86400
	var base := int(Time.get_unix_time_from_datetime_string(today + "T00:00:00"))
	var day := func(offset: int) -> String:
		return Time.get_date_string_from_unix_time(base + offset * day_ms)
	# Consecutive: yesterday -> today continues.
	GameState.set_access("day_streak", 4)
	GameState.set_access("last_play_day", day.call(-1))
	GameState._touch_day()
	if GameState.day_streak() != 5:
		fail.append("no_continue_%d" % GameState.day_streak())
	if String(GameState.get_setting("last_play_day", "")) != today:
		fail.append("last_day_not_written")
	# Same day twice: no double count.
	GameState._touch_day()
	if GameState.day_streak() != 5:
		fail.append("same_day_double_count")
	# A missed day restarts the streak.
	GameState.set_access("last_play_day", day.call(-2))
	GameState._touch_day()
	if GameState.day_streak() != 1:
		fail.append("missed_day_not_reset_%d" % GameState.day_streak())
	# A clock set backwards must not wipe it.
	GameState.set_access("day_streak", 9)
	GameState.set_access("last_play_day", day.call(1))
	GameState._touch_day()
	if GameState.day_streak() != 10:
		fail.append("backwards_clock_wiped_%d" % GameState.day_streak())
	GameState.set_access("day_streak", 0)
	GameState.set_access("last_play_day", "")
	SaveManager.save_game()
	print("DAYCLOCK streak=%d today=%s" % [GameState.day_streak(), today])
	print("DAYCLOCK_RESULT fail=%s" % str(fail))
	print("DAYCLOCK_OK" if fail.is_empty() else "DAYCLOCK_FAIL")
	get_tree().quit(0 if fail.is_empty() else 1)

## v1.9.1 Boons: every card Boon is a real draft at the right rarity (a Rare
## Boon pays a Rare card, once), and Famine's Rare survives being passed over.
func _boons() -> void:
	var fail: Array = []
	var rare := 2
	var common := 0
	var rare_boon := {}
	for b in DescentDatabase.BOONS.get(3, []):
		if String(b.get("id", "")) == "card_rare":
			rare_boon = b
	# 1) The data itself: the Rare Boon names the Rare rarity.
	if rare_boon.is_empty():
		fail.append("no_rare_boon")
	elif int(rare_boon.get("value", -1)) != rare:
		fail.append("rare_boon_rarity_%d" % int(rare_boon.get("value", -1)))
	if DescentDatabase.rarity_for_boon(rare_boon) != rare:
		fail.append("rarity_for_boon_broken")
	if DescentDatabase.boon_name_for_rarity(rare) != "Free Rare Card":
		fail.append("rare_boon_name_%s" % DescentDatabase.boon_name_for_rarity(rare))
	# 2) A card Boon taken at a Gate owes exactly one draft, at its rarity, and
	#    does not roll the card behind the player's back.
	GameState.run_seed = 24680
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _frames(40)
	var game := get_tree().current_scene
	if game == null or not game.has_method("_claim_boon_card"):
		fail.append("no_scene")
		print("BOONS_RESULT fail=%s" % str(fail))
		print("BOONS_FAIL")
		get_tree().quit(1)
		return
	GameState.auto_gate = false
	game.wave = 10
	GameState.run["wave"] = 10
	GameState.run["act"] = 1
	GameState.run["gate_index"] = 0
	var cards_before: int = GameState.run_upgrades.size()
	GameState.apply_gate_choice("bone_orchard", "", rare_boon)
	game._claim_boon_card(rare_boon)
	var pending: Array = game._pending_card_boons.duplicate()
	if pending.size() != 1 or int(pending[0]) != rare:
		fail.append("boon_draft_pending_%s" % str(pending))
	if GameState.run_upgrades.size() != cards_before:
		fail.append("boon_card_applied_immediately")
	game._queue_free_cards()
	if not game._pending_card_boons.is_empty():
		fail.append("boon_draft_not_drained")
	var offer: Dictionary = {}
	for o in game.offer_queue:
		if int(o.get("forced", -1)) == rare:
			offer = o
	if offer.is_empty():
		fail.append("boon_offer_missing")
	elif not String(offer.get("title", "")).contains("RARE"):
		fail.append("boon_title_%s" % String(offer.get("title", "")))
	# Every card make_offer() builds for that offer is Rare, never Epic.
	var cards: Array = GameState.make_offer(false, rare)
	if cards.is_empty():
		fail.append("boon_offer_empty")
	for card in cards:
		if int(card.get("rarity", -1)) != rare:
			fail.append("boon_card_rarity_%d" % int(card.get("rarity", -1)))
			break
	# v2.4.2: a forced-rarity draft only pays cards that can appear at that
	# rarity. Event cards carry a min_rarity (Holiday Spirit and Blood Moon
	# Blessing are Epic-only), so a forced-Rare draft used to roll an Epic card
	# during a live season and fail this harness at random.
	for season_id in Seasonal.season_ids():
		var sid := String(season_id)
		Seasonal.set_test_date("2026-12-15" if sid == Seasonal.WINTERFEST else "2026-10-15")
		for forced in [common, 1, rare]:
			var leak_id := ""
			for id in UpgradeDatabase.event_ids(sid):
				if int(UpgradeDatabase.get_upgrade(String(id)).get("min_rarity", 0)) > forced:
					leak_id = String(id)
					break
			if leak_id.is_empty():
				fail.append("forced_leak_candidate_missing_%s_%d" % [sid, forced])
				continue
			for leak in _forced_offer_leaks(forced, leak_id):
				fail.append("forced_%d_%s_%s" % [forced, sid, String(leak)])
	Seasonal.clear_test_overrides()
	# 3) Famine's promise is not spent on a route the player walked past.
	GameState.start_run("frostline", "")
	GameState.apply_gate_choice("frostline", "famine", {})
	if not bool(GameState.run.get("rare_gate_pending", false)):
		fail.append("famine_no_promise")
	var options: Array = game._build_gate_options()
	# v1.9.1: building the offer must NOT spend the promise. It is paid when the
	# player actually takes the Gate that carries it.
	if not bool(GameState.run.get("rare_gate_pending", false)):
		fail.append("famine_flag_spent_on_build")
	var safe: Dictionary = {}
	var risky: Dictionary = {}
	for o in options:
		if int(o.get("risk", 0)) == 0 and safe.is_empty():
			safe = o
		elif int(o.get("risk", 0)) > 0 and risky.is_empty():
			risky = o
	if risky.is_empty() or String(risky.get("boon", {}).get("id", "")) != "card_rare":
		fail.append("famine_rare_not_on_risky")
	# Take the SAFE route: the promise must come back for the next Gate.
	game._gate_options = options
	game._on_gate_chosen(options.find(safe))
	await _frames(2)
	if not bool(GameState.run.get("rare_gate_pending", false)):
		fail.append("famine_promise_lost_on_safe_route")
	if not game._pending_card_boons.is_empty():
		fail.append("safe_route_owed_a_card")
	# The next Gate pays it again on its first risky route (Famine is still held,
	# so the remaining contract pool cannot offer it again by itself).
	GameState.run["gate_pending"] = false
	var next_options: Array = game._build_gate_options()
	var target: Dictionary = {}
	for o in next_options:
		if String(o.get("boon", {}).get("id", "")) == "card_rare":
			target = o
			break
	if target.is_empty():
		fail.append("famine_promise_not_repaid")
	else:
		game._gate_options = next_options
		game._on_gate_chosen(next_options.find(target))
		# Taking the risky route pays exactly one Rare draft, once. The draft is
		# already queued for the next quiet beat, so check both sides of it.
		var queued := false
		for o in game.offer_queue:
			if int(o.get("forced", -1)) == rare:
				queued = true
		if game._pending_card_boons != [rare] and not queued:
			fail.append("famine_draft_%s queue=%d" % [str(game._pending_card_boons), game.offer_queue.size()])
		await _frames(3)
		if bool(GameState.run.get("rare_gate_pending", false)):
			fail.append("famine_promise_double_paid")
	# 4) The Common Boon is Common, not a random rarity.
	var common_boon := {"id": "card_common", "name": "Free Common Card", "kind": "card", "value": common}
	if DescentDatabase.rarity_for_boon(common_boon) != common:
		fail.append("common_boon_rarity")
	print("BOONS rare=%d common=%d pending=%s" % [rare, common, _pending_boon_report()])
	print("BOONS_RESULT fail=%s" % str(fail))
	print("BOONS_OK" if fail.is_empty() else "BOONS_FAIL")
	get_tree().quit(0 if fail.is_empty() else 1)

func _pending_boon_report() -> String:
	var game := get_tree().current_scene
	if game == null or not game.has_method("_queue_free_cards"):
		return "-"
	return str(game._pending_card_boons)

## v2.4.2: ask make_offer() for a forced-rarity draft with every card except
## `only_id` banished. Returns the ways the offer leaked a card above the
## forced rarity (empty when the pool correctly skips it).
func _forced_offer_leaks(forced: int, only_id: String) -> Array:
	var leaks: Array = []
	var saved_banished: Array = GameState.banished.duplicate()
	GameState.banished = []
	for id in UpgradeDatabase.UPGRADES:
		if String(id) != only_id:
			GameState.banished.append(String(id))
	for c in GameState.make_offer(false, forced):
		if String(c.get("id", "")) == only_id:
			leaks.append("leaked_%s" % only_id)
		elif not bool(c.get("special", false)) and int(c.get("rarity", -1)) != forced:
			leaks.append("rarity_%s_%d" % [String(c.get("id", "")), int(c.get("rarity", -1))])
	GameState.banished = saved_banished
	return leaks

## v2.4.3: true when segments a-b and c-d properly cross (shared endpoints do
## not count; the caller skips adjacent polygon edges).
func _segments_cross(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> bool:
	var d1 := (d - c).cross(a - c)
	var d2 := (d - c).cross(b - c)
	var d3 := (b - a).cross(c - a)
	var d4 := (b - a).cross(d - a)
	return ((d1 > 0.0 and d2 < 0.0) or (d1 < 0.0 and d2 > 0.0)) and ((d3 > 0.0 and d4 < 0.0) or (d3 < 0.0 and d4 > 0.0))

## v2.4.3: every pair of non-adjacent polygon edges that crosses, as [i, j].
## A non-empty result means Godot's triangulator can reject the polygon.
func _polygon_self_intersections(pts: PackedVector2Array) -> Array:
	var out: Array = []
	var n := pts.size()
	for i in n:
		for j in range(i + 1, n):
			if (j + 1) % n == i or (i + 1) % n == j:
				continue
			if _segments_cross(pts[i], pts[(i + 1) % n], pts[j], pts[(j + 1) % n]):
				out.append([i, j])
	return out

## v1.9 performance probe: saturate the wave-40 body cap and report frame cost.
func _bench40() -> void:
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _frames(30)
	var game := get_tree().current_scene
	if game == null:
		print("BENCH40_FAIL no_game")
		get_tree().quit(1)
		return
	Engine.time_scale = 1.0
	game.wave = 40
	GameState.run["wave"] = 40
	GameState.run["act"] = 4
	game._setup_wave(40, false)
	await _frames(4)
	var target: int = game._alive_cap()
	var guard := 0
	while game.zombies.size() < target and guard < target * 3:
		guard += 1
		game._create_zombie("walker", false, game._spawn_ring_position())
	var samples: Array = []
	for i in 180:
		var t0 := Time.get_ticks_usec()
		await get_tree().process_frame
		samples.append(float(Time.get_ticks_usec() - t0) / 1000.0)
	samples.sort()
	var avg := 0.0
	for s in samples:
		avg += s
	avg /= maxf(1.0, float(samples.size()))
	var p95: float = samples[mini(samples.size() - 1, int(float(samples.size()) * 0.95))]
	var p99: float = samples[samples.size() - 1]
	var p50: float = samples[mini(samples.size() - 1, int(float(samples.size()) * 0.50))]
	print("BENCH40 zombies=%d cap=%d avg_ms=%.2f p50_ms=%.2f p95_ms=%.2f max_ms=%.2f" % [
		game.zombies.size(), target, avg, p50, p95, p99])
	# Headless is uncapped and shares the machine, so the only stable claim is
	# that the wave-40 body cap does not collapse below a playable frame rate.
	var budget := 33.34
	var ok := p95 <= budget and avg <= budget
	print("BENCH40_BUDGET p95_ms=%.2f budget_ms=%.2f ok=%s" % [p95, budget, str(ok)])
	print("BENCH40_OK" if ok else "BENCH40_FAIL")
	get_tree().quit(0 if ok else 1)


func _smokedeath() -> void:
	var fail: Array = []
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _frames(40)
	if not GameState.is_run_active():
		print("SMOKEDEATH_FAIL no_run")
		get_tree().quit(1)
		return
	var me: Variant = GameState.local_player()
	var survivors := GameState.player_ids().size()
	if survivors != 1:
		fail.append("party_%d_not_solo" % survivors)
	# v1.9: the first lethal hit starts the one Last Stand, not the death clock.
	GameState.damage_player(float(me.run.max_hp) * 10.0)
	if not me.is_downed():
		fail.append("solo_did_not_go_down")
	if not bool(me.run.get("last_stand", false)):
		fail.append("no_last_stand")
	if not GameState.is_run_active():
		fail.append("run_ended_on_down_solo")
	if not GameState.activate_last_stand():
		fail.append("stand_failed")
	if me.is_downed():
		fail.append("still_downed_after_stand")
	if float(me.run.get("hp", 0.0)) <= 0.0:
		fail.append("no_revive_hp")
	# The charge is spent. The next lethal hit is the ordinary solo bleed-out.
	GameState.damage_player(float(me.run.max_hp) * 10.0)
	if not me.is_downed():
		fail.append("second_hit_not_downed")
	if bool(me.run.get("last_stand", false)):
		fail.append("last_stand_reused")
	# Nobody to revive them, so the clock is the only way out. Shorten it
	# rather than waiting 45 s in a test.
	me.run["downed_left"] = 0.4
	var t0 := Time.get_ticks_msec()
	while not me.is_out() and Time.get_ticks_msec() - t0 < 5000:
		await _frames(1)
	var took := Time.get_ticks_msec() - t0
	if not me.is_out():
		fail.append("solo_did_not_bleed_out")
	if not GameState.party_wiped():
		fail.append("solo_not_wiped")
	# The wipe is what ends the run - and end_run() must still have run.
	await _frames(30)
	var ended: bool = not GameState.is_run_active()
	if not ended:
		fail.append("solo_run_did_not_end")
	var has_results: bool = not (GameState.run.get("results", {}) as Dictionary).is_empty()
	if not has_results:
		fail.append("no_results")
	print("SMOKEDEATH downed=%s took_ms=%d out=%s wiped=%s ended=%s results=%s" % [
		"true", took, str(me.is_out()), str(GameState.party_wiped()), str(ended), str(has_results)])
	print("SMOKEDEATH_RESULT fail=%s" % str(fail))
	print("SMOKEDEATH_OK" if fail.is_empty() else "SMOKEDEATH_FAIL")
	get_tree().quit(0 if fail.is_empty() else 1)


## Entity handles, exercised the way a real run uses the pool: waves of
## spawn-then-kill, so recycled nodes are the ones under test. Every zombie
## needs a fresh id and a node must actually be reused, or effects and hit
## attribution would follow a body that already died.
func _entityids() -> void:
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _frames(40)
	var game := get_tree().current_scene
	if game == null or not game.has_method("_create_zombie"):
		print("ENTITYIDS_FAIL no_game")
		get_tree().quit(1)
		return
	var seen := {}
	var dupes: Array = []
	var low: Array = []
	var spawned := 0
	var reused_nodes := 0
	var used_nodes := {}
	for round in 40:
		var batch: Array = []
		for i in 50:
			var z: Node2D = game._create_zombie("walker", false, game.player.global_position + Vector2(300 + i, 0))
			batch.append(z)
			spawned += 1
			var id := int(z.net_id)
			if id < 1000:
				low.append(id)
			if seen.has(id):
				dupes.append(id)
			seen[id] = true
			var node_id := z.get_instance_id()
			if used_nodes.has(node_id):
				reused_nodes += 1
			used_nodes[node_id] = true
		for z in batch:
			game._on_zombie_died(z)
		await _frames(2)
	var live: Array = []
	for z in game.zombies:
		live.append(int(z.net_id))
	# Every type in the balance table must have a baked atlas variant, or its
	# body (and HP bar) silently vanish in gameplay.
	var variant_types := {}
	for v in Art.ZOMBIE_VARIANTS:
		variant_types[String(v.type)] = true
	var missing_variants: Array = []
	for key in Balance.ZOMBIE_TYPES:
		if not variant_types.has(String(key)) or Art.zombie_region(String(key), false).size.x <= 0.0:
			missing_variants.append(String(key))
	var pass_ok: bool = dupes.is_empty() and low.is_empty() and spawned == 2000 and reused_nodes > 0 and missing_variants.is_empty()
	print("ENTITYIDS_VARIANTS types=%d variants=%d missing=%s" % [
		Balance.ZOMBIE_TYPES.size(), Art.ZOMBIE_VARIANTS.size(), str(missing_variants)])
	print("ENTITYIDS_RESULT spawned=%d unique=%d reused_nodes=%d dupes=%d low=%d live_now=%d" % [
		spawned, seen.size(), reused_nodes, dupes.size(), low.size(), live.size()])
	print("ENTITYIDS_OK" if pass_ok else "ENTITYIDS_FAIL")
	get_tree().quit(0 if pass_ok else 1)


func _boss() -> void:
	var fail: Array = []
	SaveManager.data.settings["auto_pick"] = false
	SaveManager.data.settings["screen_shake"] = 0.0
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _frames(35)
	var game := get_tree().current_scene
	if game == null:
		print("BOSS_FAIL no game")
		get_tree().quit(1)
		return
	game.player.invincible_timer = 999999.0
	var w = game._create_zombie("warden", false, game.player.global_position + Vector2(150, -60))
	if w != null:
		w.set_physics_process(false)
	game.hazards.add_lane_cross(game.player.global_position + Vector2(0, 90), 1.2, 3.0, 0.0, 120.0)
	for l in game.hazards.lanes:
		l["telegraph_left"] = 0.05
	await _frames(20)
	await _shot("11_boss_warden")
	print("BOSS_RESULT name=%s hp=%.0f lanes=%d" % [String(w.display_name), float(w.hp), game.hazards.lanes.size()])
	if w != null and is_instance_valid(w):
		w.queue_free()
	await _frames(6)
	var k = game._create_zombie("krampus", false, game.player.global_position + Vector2(180, -40))
	if k != null:
		k.set_physics_process(false)
	await _frames(20)
	await _shot("12_boss_krampus")
	print("KRAMPUS_RESULT name=%s hp=%.0f behavior=%s" % [String(k.display_name), float(k.hp), String(k.behavior)])
	if k != null and is_instance_valid(k):
		k.queue_free()
	await _frames(6)
	var f = game._create_zombie("frost_king", false, game.player.global_position + Vector2(-180, -40))
	if f != null:
		f.set_physics_process(false)
	await _frames(20)
	await _shot("13_boss_frost")
	print("FROST_RESULT name=%s hp=%.0f behavior=%s" % [String(f.display_name), float(f.hp), String(f.behavior)])
	if f != null and is_instance_valid(f):
		f.queue_free()
	await _frames(6)
	var bell = game._create_zombie("bellkeeper", false, game.player.global_position + Vector2(0, -180))
	if bell != null:
		bell.set_physics_process(false)
	await _frames(20)
	await _shot("14_boss_bellkeeper")
	var bell_rings := 0
	var bell_censers := 0
	var bell_phase := 1
	if bell != null:
		var rings_before: int = game.hazards.rings.size()
		var crowd_before: int = game.zombies.size()
		bell.toll_cooldown = 0.0
		bell.summon_cooldown = 0.0
		bell._process_bellkeeper(999.0, Vector2.ZERO, 0.016)
		bell_rings = game.hazards.rings.size() - rings_before
		for z in game.zombies:
			if z != null and is_instance_valid(z) and String(z.type_key) == "censer":
				bell_censers += 1
		if bell_rings < 1:
			fail.append("bellkeeper_no_toll_ring")
		if game.zombies.size() <= crowd_before or bell_censers < 1:
			fail.append("bellkeeper_no_censer_summon")
		bell.hp = bell.max_hp * 0.45
		bell._process_bellkeeper(999.0, Vector2.ZERO, 0.016)
		bell_phase = int(bell.phase)
		if bell_phase != 2:
			fail.append("bellkeeper_no_enrage")
		# v2.4.2: a Shrieker's pack call spawns its own runners/walkers, never
		# the live boss's summon_type (the Bellkeeper's censers).
		var shrieker = game._create_zombie("shrieker", false, game.player.global_position + Vector2(140, 140))
		if shrieker != null:
			shrieker.set_physics_process(false)
			var censers_before := 0
			for z in game.zombies:
				if z != null and is_instance_valid(z) and String(z.type_key) == "censer":
					censers_before += 1
			var crowd_before_pack: int = game.zombies.size()
			shrieker.scream_cooldown = 0.0
			shrieker._process_support(400.0, Vector2.ZERO, 0.016)
			var censers_after := 0
			for z in game.zombies:
				if z != null and is_instance_valid(z) and String(z.type_key) == "censer":
					censers_after += 1
			var pack_added: int = game.zombies.size() - crowd_before_pack
			print("SHRIEKER_PACK censers_before=%d censers_after=%d added=%d" % [censers_before, censers_after, pack_added])
			if censers_after > censers_before:
				fail.append("shrieker_pack_called_censers")
			if pack_added < 1:
				fail.append("shrieker_pack_empty")
			shrieker.queue_free()
	print("BELLKEEPER_RESULT name=%s hp=%.0f behavior=%s rings=%d censers=%d phase=%d" % [
		String(bell.display_name), float(bell.hp), String(bell.behavior),
		bell_rings, bell_censers, bell_phase])
	if bell != null and is_instance_valid(bell):
		bell.queue_free()
	await _frames(6)
	var sun = game._create_zombie("hollow_sun", false, game.player.global_position + Vector2(0, 180))
	if sun != null:
		sun.set_physics_process(false)
	await _frames(20)
	await _shot("15_boss_hollow_sun")
	var sun_phases: Array = []
	var sun_rings := 0
	var sun_bullets := 0
	if sun != null:
		sun.hp = sun.max_hp * 0.90
		sun._process_hollow_sun(999.0, Vector2.ZERO, 0.016)
		sun_phases.append(int(sun.phase))
		sun.hp = sun.max_hp * 0.50
		sun._process_hollow_sun(999.0, Vector2.ZERO, 0.016)
		sun_phases.append(int(sun.phase))
		sun.hp = sun.max_hp * 0.20
		sun._process_hollow_sun(999.0, Vector2.ZERO, 0.016)
		sun_phases.append(int(sun.phase))
		var rings_before: int = game.hazards.rings.size()
		var bullets_before: int = game.bullets.size()
		sun.lane_volley_cooldown = 0.0
		sun.volley_cooldown = 0.0
		sun._process_hollow_sun(999.0, Vector2.ZERO, 0.016)
		sun_rings = game.hazards.rings.size() - rings_before
		sun_bullets = game.bullets.size() - bullets_before
		if sun_phases != [1, 2, 3]:
			fail.append("hollow_sun_phases_%s" % str(sun_phases))
		if sun_rings < 3:
			fail.append("hollow_sun_no_rings")
		if sun_bullets < 8:
			fail.append("hollow_sun_no_volley")
	print("HOLLOW_SUN_RESULT name=%s hp=%.0f behavior=%s phases=%s rings=%d bullets=%d" % [
		String(sun.display_name), float(sun.hp), String(sun.behavior),
		str(sun_phases), sun_rings, sun_bullets])
	if sun != null and is_instance_valid(sun):
		sun.queue_free()
	await _frames(6)
	var stag = game._create_zombie("sanguine_stag", false, game.player.global_position + Vector2(180, 60))
	if stag != null:
		stag.set_physics_process(false)
	await _frames(20)
	await _shot("17_boss_sanguine_stag")
	var stag_lanes := 0
	var stag_runners := 0
	if stag != null:
		var lanes_before: int = game.hazards.lanes.size()
		var crowd_before: int = game.zombies.size()
		stag.lane_cooldown = 0.0
		stag.summon_cooldown = 0.0
		stag._process_stag(500.0, Vector2.ZERO, 0.016)
		stag_lanes = game.hazards.lanes.size() - lanes_before
		for z in game.zombies:
			if z != null and is_instance_valid(z) and String(z.type_key) == "runner":
				stag_runners += 1
		if stag_lanes < 2:
			fail.append("stag_no_lane")
		if game.zombies.size() <= crowd_before or stag_runners < 1:
			fail.append("stag_no_pack")
	print("STAG_RESULT name=%s hp=%.0f behavior=%s lanes=%d runners=%d" % [
		String(stag.display_name), float(stag.hp), String(stag.behavior), stag_lanes, stag_runners])
	if stag != null and is_instance_valid(stag):
		stag.queue_free()
	await _frames(6)
	var sov = game._create_zombie("mire_sovereign", false, game.player.global_position + Vector2(-180, 60))
	if sov != null:
		sov.set_physics_process(false)
	await _frames(20)
	await _shot("18_boss_mire_sovereign")
	var sov_rings := 0
	var sov_bullets := 0
	var sov_stalkers := 0
	var sov_phase := 1
	if sov != null:
		var rings_before: int = game.hazards.rings.size()
		var bullets_before: int = game.bullets.size()
		var crowd_before: int = game.zombies.size()
		sov.ring_cooldown = 0.0
		sov.volley_cooldown = 0.0
		sov.summon_cooldown = 0.0
		sov._process_sovereign(500.0, Vector2.ZERO, 0.016)
		sov_rings = game.hazards.rings.size() - rings_before
		sov_bullets = game.bullets.size() - bullets_before
		for z in game.zombies:
			if z != null and is_instance_valid(z) and String(z.type_key) == "stalker":
				sov_stalkers += 1
		if sov_rings < 1:
			fail.append("sovereign_no_ring")
		if sov_bullets < 5:
			fail.append("sovereign_no_volley")
		if game.zombies.size() <= crowd_before or sov_stalkers < 1:
			fail.append("sovereign_no_summon")
		sov.hp = sov.max_hp * 0.45
		sov._process_sovereign(500.0, Vector2.ZERO, 0.016)
		sov_phase = int(sov.phase)
		if sov_phase != 2:
			fail.append("sovereign_no_phase2")
	print("SOVEREIGN_RESULT name=%s hp=%.0f behavior=%s rings=%d bullets=%d stalkers=%d phase=%d" % [
		String(sov.display_name), float(sov.hp), String(sov.behavior),
		sov_rings, sov_bullets, sov_stalkers, sov_phase])
	print("BOSS_RESULT fail=%s" % str(fail))
	print("BOSS_OK" if fail.is_empty() else "BOSS_FAIL")
	get_tree().quit(0 if fail.is_empty() else 1)

func _combat() -> void:
	SaveManager.data.unlocked["auto_pick"] = true
	SaveManager.data.settings["auto_pick"] = true
	SaveManager.data.settings["screen_shake"] = 0.0
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _frames(30)
	var game := get_tree().current_scene
	if game == null or not game.has_method("debug_spawn_enemy"):
		print("COMBAT_FAIL no game")
		get_tree().quit(1)
		return
	game.player.invincible_timer = 999999.0
	game.player.external_move_enabled = true
	game._setup_wave(20, false)
	for id in Balance.ZOMBIE_TYPES:
		game.debug_spawn_enemy(String(id), false)
	var mods: Array = Balance.ELITE_MODIFIERS.keys()
	for mod in mods:
		game.debug_spawn_enemy("walker", true, String(mod))
	var seen := {}
	var errors := 0
	for i in 540:
		game.player.external_move = Vector2.from_angle(float(i) * 0.021)
		if game.menu_open:
			game._on_offer_finished({"type": "skip_heal"})
		for z in game.zombies:
			if z != null and is_instance_valid(z) and z.alive:
				seen[String(z.type_key)] = true
		await get_tree().process_frame
	print("COMBAT_RESULT wave=%d zombies=%d bullets=%d kills=%d seen=%s" % [
		int(GameState.run.get("wave", 1)), game.zombies.size(), game.bullets.size(),
		int(GameState.run.get("kills", 0)), str(seen.keys())])
	get_tree().quit(0)

func _sim() -> void:
	SaveManager.data.unlocked["auto_pick"] = true
	SaveManager.data.settings["auto_pick"] = true
	SaveManager.data.settings["screen_shake"] = 0.0
	Engine.time_scale = 5.0
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _frames(20)
	var game := get_tree().current_scene
	if game == null:
		print("SIM_FAIL no game")
		get_tree().quit(1)
		return
	var player = game.player
	player.external_move_enabled = true
	for i in 2600:
		player.external_move = Vector2.from_angle(float(i) * 0.017)
		if game.menu_open:
			game._on_offer_finished({"type": "skip_heal"})
		if GameState.is_run_active() and not game.menu_open and i % 18 == 0 and i > 30:
			GameState.add_xp(maxf(1.0, float(GameState.run.get("xp_to_next", 10.0)) * 0.9))
		if GameState.is_run_active() and not game.menu_open and i % 150 == 0 and i > 0:
			game.debug_skip_wave()

		await get_tree().process_frame
	print("SIM_RESULT wave=%d level=%d kills=%d rerolls=%d banishes=%d evolutions=%s" % [
		int(GameState.run.get("wave", 1)), int(GameState.run.get("level", 1)),
		int(GameState.run.get("kills", 0)), int(GameState.run.get("rerolls", 0)),
		int(GameState.run.get("banishes", 0)), str(GameState.discovered_evolutions())])
	get_tree().quit(0)

func _simlong() -> void:
	SaveManager.data.unlocked["auto_pick"] = true
	SaveManager.data.settings["auto_pick"] = true
	SaveManager.data.settings["screen_shake"] = 0.0
	Engine.time_scale = 5.0
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _frames(20)
	var game := get_tree().current_scene
	if game == null:
		print("SIMLONG_FAIL no game")
		get_tree().quit(1)
		return
	game.player.external_move_enabled = true
	for i in 7200:
		game.player.external_move = Vector2.from_angle(float(i) * 0.011)
		if game.menu_open:
			game._on_offer_finished({"type": "skip_heal"})
		if GameState.is_run_active() and not game.menu_open and i % 16 == 0 and i > 30:
			GameState.add_xp(maxf(1.0, float(GameState.run.get("xp_to_next", 10.0)) * 0.9))
		if GameState.is_run_active() and not game.menu_open and i % 180 == 0 and i > 0:
			game.debug_skip_wave()
		await get_tree().process_frame
	print("SIMLONG_RESULT wave=%d level=%d kills=%d rerolls=%d banishes=%d evolutions=%s" % [
		int(GameState.run.get("wave", 1)), int(GameState.run.get("level", 1)),
		int(GameState.run.get("kills", 0)), int(GameState.run.get("rerolls", 0)),
		int(GameState.run.get("banishes", 0)), str(GameState.discovered_evolutions())])
	get_tree().quit(0)

func _perf() -> void:
	SaveManager.data.unlocked["auto_pick"] = true
	SaveManager.data.settings["auto_pick"] = true
	SaveManager.data.settings["screen_shake"] = 0.0
	Engine.time_scale = 4.0
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _frames(30)
	var game := get_tree().current_scene
	if game == null:
		get_tree().quit(1)
		return
	game.player.external_move_enabled = true
	game.player.invincible_timer = 999999.0
	var samples: Array = []
	var last := Time.get_ticks_usec()
	for i in 1200:
		game.player.external_move = Vector2.from_angle(float(i) * 0.02)
		if i % 40 == 0 and GameState.is_run_active() and not game.menu_open:
			game.debug_skip_wave()
		if i > 600 and i % 7 == 0:
			game.debug_spawn_boss()
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		if i > 600:
			samples.append(float(now - last) / 1000.0)
		last = now
	var metrics := _metrics(samples)
	print("PERF_SAMPLE fps=%d wave=%d zombies=%d bullets=%d draw_calls=%d" % [
		Engine.get_frames_per_second(), int(GameState.run.get("wave", 1)),
		game.zombies.size(), game.bullets.size(), int(metrics.draw_calls)])
	print("PERF_RESULT seed=%d fps=%d avg_ms=%.2f p95_ms=%.2f max_ms=%.2f wave=%d zombies=%d bullets=%d nodes=%d draw_calls=%d" % [
		game.run_seed, Engine.get_frames_per_second(), metrics.avg, metrics.p95, metrics.max,
		int(GameState.run.get("wave", 1)), game.zombies.size(), game.bullets.size(),
		int(metrics.nodes), int(metrics.draw_calls)])
	get_tree().quit(0)

func _metrics(samples: Array) -> Dictionary:
	if samples.is_empty():
		return {"avg": 0.0, "p95": 0.0, "max": 0.0, "nodes": 0, "draw_calls": 0}
	var sorted := samples.duplicate()
	sorted.sort()
	var total := 0.0
	for s in samples:
		total += float(s)
	var idx := clampi(int(round(float(sorted.size() - 1) * 0.95)), 0, sorted.size() - 1)
	var draws := 0
	if RenderingServer.has_method("get_rendering_info"):
		draws = int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	return {
		"avg": total / float(samples.size()),
		"p95": float(sorted[idx]),
		"max": float(sorted[sorted.size() - 1]),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"draw_calls": draws,
	}

func _gallery() -> void:
	SaveManager.data.settings["auto_pick"] = false
	SaveManager.data.settings["screen_shake"] = 0.0
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _frames(40)
	var game := get_tree().current_scene
	if game == null:
		print("GALLERY_FAIL no game")
		get_tree().quit(1)
		return
	game.player.invincible_timer = 999999.0
	game.hud.visible = false
	game.arena.apply_biome("ash_yard")
	game.hazards.start_biome("ash_yard")
	# One live vent in frame so the ash-yard hazard reads in the gallery.
	game.hazards.hazards = [{
		"kind": "vent", "pos": game.player.global_position + Vector2(0, -200),
		"radius": 62.0, "interval": 6.0, "telegraph": 1.0, "active_time": 9.0,
		"damage": 0.0, "state": "active", "timer": 9.0, "tick": 0.0,
	}]
	var ids: Array = Balance.ZOMBIE_TYPES.keys()
	var cols := 4
	for i in ids.size():
		var pos: Vector2 = game.player.global_position + Vector2(
			-390.0 + float(i % cols) * 260.0,
			-270.0 + float(int(i / cols)) * 180.0)
		var z = game._create_zombie(String(ids[i]), false, pos)
		if z != null:
			z.set_physics_process(false)
			z.contact_damage = 0.0
	# One of each elite modifier in the last row.
	var mods := ["volatile", "hive", "plated", "frenzied"]
	for j in mods.size():
		var mod_pos: Vector2 = game.player.global_position + Vector2(-390.0 + float(j) * 260.0, 270.0)
		var mz = game._create_zombie("walker", true, mod_pos, String(mods[j]))
		if mz != null:
			mz.set_physics_process(false)
			mz.contact_damage = 0.0
	await _frames(14)
	await _shot("09_enemy_gallery_ash_yard")
	var codex = load("res://scripts/ui/codex_overlay.gd").new()
	game.overlays.add_child(codex)
	codex.open()
	codex.call("_set_tab", 2)
	await _frames(10)
	await _shot("10_bestiary_ash_yard")
	codex.queue_free()
	print("GALLERY_RESULT enemies=%d modifiers=%d biome=ash_yard" % [ids.size(), mods.size()])
	get_tree().quit(0)

func _stress() -> void:
	SaveManager.data.unlocked["auto_pick"] = true
	SaveManager.data.settings["auto_pick"] = true
	SaveManager.data.settings["screen_shake"] = 0.0
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _frames(30)
	var game := get_tree().current_scene
	if game == null:
		print("STRESS_FAIL no game")
		get_tree().quit(1)
		return
	game.player.invincible_timer = 999999.0
	game.player.external_move_enabled = true
	var samples: Array = []
	var last := Time.get_ticks_usec()
	var spawned := 0
	for i in 1500:
		game.player.external_move = Vector2.from_angle(float(i) * 0.013)
		# Fill to the normal alive cap, then let normal spawning keep it topped up.
		if spawned < Balance.alive_cap(30) and i % 2 == 0:
			var z = game._create_zombie("walker", false, game._spawn_ring_position())
			if z != null:
				z.max_hp = 1.0e6
				z.hp = z.max_hp
				z.contact_damage = 0.0
				spawned += 1
		if i % 250 == 0 and i > 0:
			game.debug_skip_wave()
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		if i > 500:
			samples.append(float(now - last) / 1000.0)
		last = now
	var metrics := _metrics(samples)
	print("STRESS_RESULT seed=%d fps=%d avg_ms=%.2f p95_ms=%.2f max_ms=%.2f wave=%d zombies=%d bullets=%d nodes=%d draw_calls=%d" % [
		game.run_seed, Engine.get_frames_per_second(), metrics.avg, metrics.p95, metrics.max,
		int(GameState.run.get("wave", 1)), game.zombies.size(), game.bullets.size(),
		int(metrics.nodes), int(metrics.draw_calls)])
	get_tree().quit(0)

## Phone pass: 914x411 window (landscape phone), touch UI forced by --touch,
## synthetic InputEventScreenTouch drags for the on-screen stick and taps for
## the HUD. Screenshots land in tests/m*.png.
func _mobile() -> void:
	var win := get_window()
	win.size = Vector2i(914, 411)
	await _frames(40)
	print("MOBILE vp=%s win=%s scale=%.3f touch=%s design=%s inset=%s" % [
		get_viewport().get_visible_rect().size, win.size, Mobile.ui_scale,
		Mobile.touch_enabled(), Mobile.design_size(), Mobile.safe_insets()])
	await _shot("m01_menu")
	var menu := get_tree().current_scene
	if menu != null:
		win.size = Vector2i(411, 914)
		await _frames(30)
		await _shot("m01f_portrait_menu")
		win.size = Vector2i(914, 411)
		await _frames(30)
	if menu != null:
		var tutorial = load("res://scripts/ui/tutorial_overlay.gd").new()
		menu.add_child(tutorial)
		tutorial.open(false)
		await _frames(14)
		await _shot("m01b_tutorial")
		tutorial.queue_free()
		await _frames(4)
		var settings = load("res://scenes/settings_menu.tscn").instantiate()
		menu.add_child(settings)
		settings.setup(false)
		await _frames(12)
		await _shot("m02_settings")
		if settings.scroll != null:
			settings.scroll.scroll_vertical = 100000
			await _frames(10)
			await _shot("m02b_settings_bottom")
			settings.scroll.scroll_vertical = 0
			await _frames(4)
		settings.queue_free()
		await _frames(4)
		var codex = load("res://scripts/ui/codex_overlay.gd").new()
		menu.add_child(codex)
		codex.open()
		await _frames(12)
		await _shot("m01c_codex")
		codex._set_tab(1)
		await _frames(10)
		await _shot("m01d_codex_evolutions")
		codex._set_tab(2)
		await _frames(10)
		await _shot("m01e_codex_bestiary")
		codex.queue_free()
		await _frames(4)
	SaveManager.data.settings["auto_pick"] = false
	SaveManager.data.settings["screen_shake"] = 0.0
	var play: Button = menu.buttons[0] if menu != null and menu.buttons.size() > 0 else null
	if play != null:
		var c := play.get_global_rect().get_center()
		print("MOBILE play_rect=%s tap_at=%s" % [play.get_global_rect(), _to_window(c)])
		await _tap(c)
		await _frames(30)
		print("MOBILE scene_after_play_tap=%s" % get_tree().current_scene.name)
	if get_tree().current_scene.name != "Game":
		get_tree().change_scene_to_file("res://scenes/game.tscn")
		await _frames(30)
	var game := get_tree().current_scene
	game.cycle_speed()
	game.cycle_speed()
	await _frames(240)
	await _shot("m03_game")
	var start: Vector2 = game.player.global_position
	await _touch_drag(Vector2(310, 360), Vector2(452, 356), 30)
	print("MOBILE stick=%s moved=%.2f" % [game.player.touch_move, game.player.global_position.distance_to(start)])
	await _shot("m03b_stick")
	start = game.player.global_position
	await _touch_drag(Vector2(300, 340), Vector2(246, 300), 24)
	print("MOBILE stick2=%s moved2=%.2f" % [game.player.touch_move, game.player.global_position.distance_to(start)])
	await _frames(10)
	var pc: Vector2 = game.hud._pause_btn.get_global_rect().get_center()
	await _tap(pc)
	await _frames(16)
	print("MOBILE pause_open=%s" % game.pause_open)
	await _shot("m05_pause")
	if game.pause_open:
		game._close_pause()
	await _frames(8)
	GameState.debug_grant_levels(1)
	await _frames(30)
	await _shot("m04_levelup")
	game._on_offer_finished({"type": "skip_heal"})
	await _frames(10)
	var fake := {
		"wave": 27, "kills": 1483, "bosses": 2, "golden": 1, "golden_escaped": 1,
		"level": 31, "elapsed": 1284.0, "start_wave": 1,
		"wave_souls": 270.0, "kill_souls": 370.75, "boss_souls": 120.0,
		"golden_souls": 150.0, "drop_souls": 88.0, "soul_mult": 1.35,
		"subtotal": 910.75, "total": 1317.0,
		"damage_dealt": 1284500.0,
		"damage_by": {"bullet": 612300.0, "explosive": 288400.0, "burn": 164200.0,
			"chain": 98500.0, "orbit": 76300.0, "shockwave": 44800.0},
	}
	var death = load("res://scenes/death_screen.tscn").instantiate()
	game.overlays.add_child(death)
	death.setup(fake, game)
	await _frames(60)
	await _shot("m06_death")
	await _frames(3)
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file("res://scenes/skill_tree.tscn")
	await _frames(40)
	await _shot("m07_skilltree")
	var tree := get_tree().current_scene
	var z0: float = tree.zoom
	await _pinch(Vector2(430, 260), Vector2(560, 260), Vector2(360, 260), Vector2(640, 260))
	await _frames(20)
	print("MOBILE skilltree zoom=%.3f -> %.3f" % [z0, tree.zoom])
	await _shot("m07b_skilltree_zoom")
	tree._select_branch("defense")
	await _frames(24)
	await _shot("m07c_skilltree_defense")
	get_tree().change_scene_to_file("res://scenes/rebirth_menu.tscn")
	await _frames(40)
	await _shot("m08_rebirth")
	await _frames(3)
	# Portrait must still be readable: the rotation hint should cover the screen.
	win.size = Vector2i(411, 914)
	await _frames(40)
	await _shot("m09_portrait")
	get_tree().quit()

func _to_window(p: Vector2) -> Vector2:
	var vp := get_viewport().get_visible_rect().size
	return p * (Vector2(get_window().size) / vp)

func _tap(point: Vector2) -> void:
	var pos := _to_window(point)
	var down := InputEventScreenTouch.new()
	down.index = 7
	down.position = pos
	down.pressed = true
	Input.parse_input_event(down)
	await _frames(3)
	var up := InputEventScreenTouch.new()
	up.index = 7
	up.position = pos
	up.pressed = false
	Input.parse_input_event(up)
	await _frames(6)

func _pinch(from_a: Vector2, from_b: Vector2, to_a: Vector2, to_b: Vector2) -> void:
	var pa := _to_window(from_a)
	var pb := _to_window(from_b)
	var qa := _to_window(to_a)
	var qb := _to_window(to_b)
	for pair in [[1, pa], [2, pb]]:
		var down := InputEventScreenTouch.new()
		down.index = int(pair[0])
		down.position = pair[1]
		down.pressed = true
		Input.parse_input_event(down)
	await _frames(3)
	var steps := 14
	for i in range(1, steps + 1):
		var f := float(i) / float(steps)
		for pair in [[1, pa.lerp(qa, f)], [2, pb.lerp(qb, f)]]:
			var drag := InputEventScreenDrag.new()
			drag.index = int(pair[0])
			drag.position = pair[1]
			drag.relative = Vector2.ZERO
			Input.parse_input_event(drag)
		await _frames(1)
	for idx in [1, 2]:
		var up := InputEventScreenTouch.new()
		up.index = idx
		up.position = qa if idx == 1 else qb
		up.pressed = false
		Input.parse_input_event(up)
	await _frames(4)

func _touch_drag(from: Vector2, to: Vector2, frames: int) -> void:
	var a := _to_window(from)
	var b := _to_window(to)
	var down := InputEventScreenTouch.new()
	down.index = 3
	down.position = a
	down.pressed = true
	Input.parse_input_event(down)
	await _frames(2)
	for i in frames:
		var drag := InputEventScreenDrag.new()
		drag.index = 3
		drag.position = a.lerp(b, float(i + 1) / float(frames))
		drag.relative = (b - a) / float(frames)
		Input.parse_input_event(drag)
		await _frames(1)
	await _frames(6)
	var up := InputEventScreenTouch.new()
	up.index = 3
	up.position = b
	up.pressed = false
	Input.parse_input_event(up)
	await _frames(3)


# ---------------------------------------------------------------------------
# TEMP: weapon damage audit. Run with `-- --weapons`.
# Prints, per phase, how much damage each source actually delivered.
# ---------------------------------------------------------------------------
func _weapons() -> void:
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _frames(45)
	var game := get_tree().current_scene
	if game == null:
		print("WPN_FAIL no game")
		get_tree().quit(1)
		return
	SaveManager.data.unlocked["auto_pick"] = true
	SaveManager.data.settings["auto_pick"] = true
	var guard := Time.get_ticks_msec()
	while int(GameState.run.get("wave", 1)) < 30 and Time.get_ticks_msec() - guard < 20000:
		game.debug_skip_wave()
		await get_tree().process_frame
	await _frames(40)
	while game.menu_open:
		await get_tree().process_frame
	if game.player.dead or not GameState.is_run_active():
		GameState.run["active"] = true
		GameState.run["hp"] = float(GameState.run.get("max_hp", 100.0))
		game.player.dead = false
		game.player.set_physics_process(true)
	game.player.invincible_timer = 1.0e9
	game.player.external_move_enabled = true
	# Dummies sit inside every weapon's reach. Spawning them on the 790px ring
	# made melee-profile weapons (orbit, shockwave) look dead when they were
	# simply out of range, which poisoned the whole comparison.
	# 16 dummies at 92px: spacing (36px) clears the 32px separation distance,
	# so the ring stays put instead of pushing itself outward mid-phase, and
	# speed 0 keeps them from walking in and changing the geometry.
	for i in 16:
		var ang := TAU * float(i) / 16.0
		var spot: Vector2 = game.player.global_position + Vector2.from_angle(ang) * 92.0
		var z: Node2D = game._create_zombie("walker", false, spot)
		if z != null:
			# Effectively unkillable: a dead dummy would shrink the ring for
			# every later phase and make the comparison drift.
			z.max_hp = 1.0e9
			z.hp = 1.0e9
			z.contact_damage = 0.0
			z.speed = 0.0
			z.set_meta("wpn_home", spot)
	# No chest drops during the audit: a chest picked up next to the player
	# opens a draft, and the auto-picked card replaces the synthetic stats.
	game.chest_count = Balance.CHEST_CAP
	# Wave 30 spawns its boss a beat after the skip, and the skipped boss waves
	# can leave deferred timers in flight. Kill every boss and spawned body
	# that lands for a beat, so only the dummy ring is left in range.
	var settle := Time.get_ticks_msec()
	while Time.get_ticks_msec() - settle < 1300:
		if game.boss_ref != null and is_instance_valid(game.boss_ref) and game.boss_ref.alive:
			game.boss_ref._die()
		for z in game.zombies.duplicate():
			if z != null and is_instance_valid(z) and not z.has_meta("wpn_home"):
				z._die()
		await get_tree().process_frame
	GameState.run["gate_pending"] = false
	game._boss_gate_queued = false
	GameState.run["wave_quota"] = 999999
	game.wave_quota = 999999
	game.spawn_timer = 1.0e9
	game.pending_spawns = 0
	while game.menu_open:
		await get_tree().process_frame
	var st: Dictionary = GameState.stats
	# A maxed out, everything-at-once build.
	_apply_build(st, {"damage": 34.0, "fire_rate": 20.0, "projectiles": 12, "pierce": 8,
		"crit_chance": 0.4, "crit_mult": 2.5, "explosive": 2.0, "cluster": 3, "burn": 40.0,
		"chain": 0.9, "ricochet": 2, "slow": 1.0, "orbit": 5, "shockwave": 1.0, "range": 700.0})
	await _wpn_phase("FULL_BUILD", 12.0)
	# A realistic mid-game build with one point of everything.
	_apply_build(st, {"damage": 26.0, "fire_rate": 7.5, "projectiles": 3, "pierce": 2,
		"crit_chance": 0.15, "crit_mult": 1.8, "explosive": 0.8, "cluster": 1, "burn": 6.0,
		"chain": 0.2, "ricochet": 1, "slow": 0.2, "orbit": 1, "shockwave": 0.0, "range": 520.0})
	await _wpn_phase("TYPICAL_BUILD", 10.0)
	# Fire focused: maxed Incendiary + Inferno Engine.
	_apply_build(st, {"damage": 24.0, "fire_rate": 9.0, "projectiles": 5, "pierce": 3,
		"crit_chance": 0.2, "crit_mult": 1.9, "explosive": 0.8, "cluster": 0, "burn": 30.0,
		"chain": 0.0, "ricochet": 0, "slow": 0.2, "orbit": 0, "shockwave": 0.0, "range": 520.0})
	st["evolve_inferno"] = true
	await _wpn_phase("FIRE_BUILD", 10.0)
	# Blades only, to see what the orbit lives on.
	st["evolve_inferno"] = false
	_apply_build(st, {"damage": 24.0, "fire_rate": 9.0, "projectiles": 5, "pierce": 3,
		"crit_chance": 0.2, "crit_mult": 1.9, "explosive": 0.0, "cluster": 0, "burn": 0.0,
		"chain": 0.0, "ricochet": 0, "slow": 0.0, "orbit": 8, "shockwave": 0.0, "range": 520.0})
	await _wpn_phase("BLADE_BUILD", 10.0)
	# Covers the whole Sawblade path: the card has to be draftable, apply its
	# effect, and reach the player's blade maths.
	var card: Dictionary = UpgradeDatabase.make_card("sawblade", 2)
	if card.is_empty():
		print("WPN_FAIL sawblade card missing")
	else:
		GameState.grant_upgrade(card)
		# grant_upgrade() replaces the stats dict; re-apply the blade build so
		# the SAWBLADE phase is the same build plus the evolution.
		st = GameState.stats
		_apply_build(st, {"damage": 24.0, "fire_rate": 9.0, "projectiles": 5, "pierce": 3,
			"crit_chance": 0.2, "crit_mult": 1.9, "explosive": 0.0, "cluster": 0, "burn": 0.0,
			"chain": 0.0, "ricochet": 0, "slow": 0.0, "orbit": 8, "shockwave": 0.0, "range": 520.0})
		print("WPN_CARD sawblade stats=%s orbit=%d" % [
			str(bool(GameState.stats.get("evolve_sawblade", false))),
			int(GameState.stats.get("orbit", 0))])
		await _wpn_phase("SAWBLADE", 10.0)
	# v1.9 evolutions and synergies: the definitions must exist, the cards must
	# apply through the same path as a draft, and the pair must light up.
	var new_cards := {
		"grave_ward": 4, "carrion_feast": 6, "pale_lantern": 5, "bellows": 6,
		"nightglass": 5, "quickstep": 6, "ossuary_plate": 5, "sporeheart": 4,
	}
	var cards_ok := 0
	for id in new_cards:
		var def: Dictionary = UpgradeDatabase.get_upgrade(String(id))
		if def.is_empty() or int(def.get("max_stacks", 0)) != int(new_cards[id]):
			print("WPN_FAIL card_%s" % id)
		else:
			cards_ok += 1
	var new_evo: Array = []
	for id in ["ossuary_colossus", "requiem_engine"]:
		var def: Dictionary = UpgradeDatabase.get_upgrade(String(id))
		if def.is_empty() or not bool(def.get("evolution", false)):
			print("WPN_FAIL missing_evolution_%s" % id)
		else:
			new_evo.append(String(id))
			GameState.grant_upgrade(UpgradeDatabase.make_card(String(id), 3))
	for id in ["carrion_feast", "grave_ward", "pale_lantern", "nightglass"]:
		var c: Dictionary = UpgradeDatabase.make_card(String(id), 2)
		if c.is_empty():
			print("WPN_FAIL missing_card_%s" % id)
		else:
			GameState.grant_upgrade(c)
	var new_syn: Array = []
	for id in ["grave_choir", "last_light"]:
		if id in GameState.active_synergies:
			new_syn.append(String(id))
	print("WPN_V19 cards=%d evolutions=%s synergies=%s armor=%.0f shockwave=%.1f" % [
		cards_ok, str(new_evo), str(new_syn), float(GameState.stats.get("armor", 0.0)),
		float(GameState.stats.get("shockwave", 0.0))])
	if cards_ok != 8 or new_evo.size() != 2 or new_syn.size() != 2:
		print("WPN_FAIL v19_content")
		get_tree().quit(1)
		return
	# v2.5 The Arsenal: three new evolutions. Each must exist, be draftable,
	# apply its flag through the real card path, and be measurable on the
	# dummy ring against its base line.
	var v25_ids := ["absolute_zero", "carpet_bomb", "breach_volley"]
	var v25_ok := 0
	for id in v25_ids:
		var def: Dictionary = UpgradeDatabase.get_upgrade(String(id))
		if def.is_empty() or not bool(def.get("evolution", false)) or int(def.get("max_stacks", 0)) != 1:
			print("WPN_FAIL v25_def_%s" % id)
			continue
		var reqs: Dictionary = def.get("requires", {})
		if reqs.size() != 2:
			print("WPN_FAIL v25_requires_%s" % id)
			continue
		var card25: Dictionary = UpgradeDatabase.make_card(String(id), 2)
		if card25.is_empty() or String(card25.get("rarity_name", "")) != "EVOLUTION":
			print("WPN_FAIL v25_card_%s" % id)
			continue
		var solo := GameState.compute_stats_for({}, {String(id): [card25]}, "")
		if not bool(solo.get("evolve_" + String(id), false)):
			print("WPN_FAIL v25_flag_%s" % id)
			continue
		v25_ok += 1
	print("WPN_V25 evolutions=%d/%d" % [v25_ok, v25_ids.size()])
	if v25_ok != v25_ids.size():
		print("WPN_FAIL v25_content")
		get_tree().quit(1)
		return
	# Freeze the XP bar and let any draft already on screen finish, so
	# auto-picked level-ups cannot replace the synthetic stats mid-phase.
	GameState.run["xp"] = 0.0
	GameState.run["xp_to_next"] = 1.0e12
	game.offer_queue.clear()
	while game.menu_open:
		await get_tree().process_frame
	game.offer_queue.clear()
	# Re-fetch the live stats dict: grant_upgrade() replaces it.
	st = GameState.stats
	for key in ["evolve_inferno", "evolve_railgun", "evolve_storm", "evolve_sawblade",
			"evolve_absolute_zero", "evolve_carpet_bomb", "evolve_breach_volley"]:
		st[key] = false
	# Frost line: base cold build vs Absolute Zero.
	_apply_build(st, {"damage": 24.0, "fire_rate": 9.0, "projectiles": 3, "pierce": 2,
		"crit_chance": 0.15, "crit_mult": 1.8, "explosive": 0.0, "cluster": 0, "burn": 0.0,
		"chain": 0.0, "ricochet": 0, "slow": 0.32, "orbit": 0, "shockwave": 0.0, "range": 520.0})
	st["cryo"] = 2
	st["evolve_absolute_zero"] = false
	await _wpn_phase("FROST_BASE", 6.0)
	st["evolve_absolute_zero"] = true
	await _wpn_phase("ABSOLUTE_ZERO", 6.0)
	st["evolve_absolute_zero"] = false
	st["cryo"] = 0
	# Explosive line: base blast build vs Carpet Bomb.
	_apply_build(st, {"damage": 24.0, "fire_rate": 9.0, "projectiles": 3, "pierce": 2,
		"crit_chance": 0.15, "crit_mult": 1.8, "explosive": 1.6, "cluster": 2, "burn": 0.0,
		"chain": 0.0, "ricochet": 0, "slow": 0.0, "orbit": 0, "shockwave": 0.0, "range": 520.0})
	st["evolve_carpet_bomb"] = false
	await _wpn_phase("EXPLOSIVE_BASE", 6.0)
	st["evolve_carpet_bomb"] = true
	await _wpn_phase("CARPET_BOMB", 6.0)
	st["evolve_carpet_bomb"] = false
	# AP line: base pierce/sunder build vs Breach Volley vs Railgun.
	_apply_build(st, {"damage": 24.0, "fire_rate": 9.0, "projectiles": 3, "pierce": 3,
		"crit_chance": 0.15, "crit_mult": 1.8, "explosive": 0.0, "cluster": 0, "burn": 0.0,
		"chain": 0.0, "ricochet": 0, "slow": 0.0, "orbit": 0, "shockwave": 0.0, "range": 520.0})
	st["sunder"] = 2.0
	st["evolve_breach_volley"] = false
	await _wpn_phase("AP_BASE", 6.0)
	st["evolve_breach_volley"] = true
	await _wpn_phase("BREACH_VOLLEY", 6.0)
	st["evolve_breach_volley"] = false
	st["sunder"] = 0.0
	st["pierce"] = 8.0
	# Hot Load x3 (+30% bullet speed) on top of the Railgun's own +18%.
	st["bullet_speed"] = 910.0
	st["evolve_railgun"] = true
	await _wpn_phase("RAILGUN", 6.0)
	st["evolve_railgun"] = false
	# Pacts: both new pacts must be valid and change the pure stat sheet once.
	# (Binding is covered by --meta outside a run; set_pact refuses mid-run.)
	for pid in ["pact_reckless", "pact_harvester"]:
		var pdef: Dictionary = PactDatabase.get_pact(String(pid))
		var pstats := GameState.compute_stats_for({}, {}, String(pid))
		if pdef.is_empty() or not PactDatabase.is_valid(String(pid)) or pstats.is_empty():
			print("WPN_FAIL pact_%s" % pid)
		elif String(pid) == "pact_reckless" and not is_equal_approx(float(pstats.get("healing_mult", 1.0)), 0.70):
			print("WPN_FAIL pact_healing_%s" % pid)
		elif String(pid) == "pact_harvester" and not is_equal_approx(float(pstats.get("soul_drop_value_add", 0.0)), 1.0):
			print("WPN_FAIL pact_drop_%s" % pid)
	print("WPN_V25_PACTS ok")
	get_tree().quit(0)

func _apply_build(st: Dictionary, values: Dictionary) -> void:
	for key in ["damage", "fire_rate", "projectiles", "pierce", "crit_chance", "crit_mult",
			"explosive", "cluster", "burn", "chain", "ricochet", "slow", "orbit", "shockwave", "range"]:
		st[key] = float(values.get(key, 0.0))
	st["bullet_speed"] = float(values.get("bullet_speed", 700.0))

func _wpn_phase(label: String, seconds: float) -> void:
	# Fire state carries over between phases otherwise, which hides which build
	# actually earned the damage.
	var scene := get_tree().current_scene
	if scene != null and "zombies" in scene:
		for z in scene.zombies:
			if z != null and is_instance_valid(z):
				z.burn_timer = 0.0
				z.burn_dps = 0.0
				z.chill_stacks = 0
				z.chill_timer = 0.0
				z.frozen_timer = 0.0
				z.breach_timer = 0.0
				z.breach_vuln = 1.0
				z.shield_break_timer = 0.0
	GameState.flush_damage()
	# Same RNG stream and a fresh cooldown for every phase, so crits and
	# Carpet Bomb scatter are identical across the builds being compared.
	if GameState.sim_rng != null:
		GameState.sim_rng.seed = 424242
	if scene != null and "player" in scene and scene.player != null:
		scene.player.fire_cooldown = 0.0
	var before: Dictionary = (GameState.run.get("damage_by", {}) as Dictionary).duplicate()
	var hits0 := int(GameState.run.get("kills", 0))
	await _frames(6)
	var start := Time.get_ticks_usec()
	while float(Time.get_ticks_usec() - start) < seconds * 1000000.0:
		# Hold the dummy ring at its home spots: bullet knockback and the
		# separation pass would otherwise drift the targets mid-phase.
		if scene != null and "zombies" in scene:
			for z in scene.zombies:
				if z != null and is_instance_valid(z) and z.has_meta("wpn_home"):
					z.global_position = z.get_meta("wpn_home")
					z.knockback = Vector2.ZERO
		await get_tree().process_frame
	var elapsed := float(Time.get_ticks_usec() - start) / 1000000.0
	GameState.flush_damage()
	var after: Dictionary = GameState.run.get("damage_by", {})
	var total := 0.0
	var parts: Array = []
	for key in after:
		var dealt := float(after[key]) - float(before.get(key, 0.0))
		if dealt <= 0.0:
			continue
		total += dealt
		parts.append([key, dealt])
	parts.sort_custom(func(a, b): return float(a[1]) > float(b[1]))
	var line := ""
	for p in parts:
		line += "%s=%.0f/s(%.0f%%) " % [String(p[0]), float(p[1]) / elapsed, 100.0 * float(p[1]) / maxf(1.0, total)]
	print("WPN %s dps=%.0f kills=%d %s" % [label, total / elapsed, int(GameState.run.get("kills", 0)) - hits0, line])
# ---------------------------------------------------------------------------
# TEMP: browser benchmark for a saturated wave-30 run. Press F9 in game.
# ---------------------------------------------------------------------------
var _web_bench_running := false

func web_bench(game: Node) -> void:
	if _web_bench_running:
		return
	_web_bench_running = true
	SaveManager.data.unlocked["auto_pick"] = true
	SaveManager.data.settings["auto_pick"] = true
	SaveManager.data.settings["screen_shake"] = 0.0
	if _web_bench_force_low():
		SaveManager.data.settings["low_end_mode"] = true
		GameState.set_setting("low_end_mode", true)
	print("WEBBENCH setup start low=%s" % str(bool(GameState.get_setting("low_end_mode", false))))
	var guard := Time.get_ticks_msec()
	while int(GameState.run.get("wave", 1)) < 30 and Time.get_ticks_msec() - guard < 20000:
		game.debug_skip_wave()
		await get_tree().process_frame
	await _frames(40)
	while game.menu_open:
		await get_tree().process_frame
	if game.player.dead or not GameState.is_run_active():
		GameState.run["active"] = true
		GameState.run["hp"] = float(GameState.run.get("max_hp", 100.0))
		game.player.dead = false
		game.player.visible = true
		game.player.set_physics_process(true)
	game.player.invincible_timer = 1.0e9
	game.player.external_move_enabled = true
	var st: Dictionary = GameState.stats
	st["damage"] = 34.0
	st["fire_rate"] = 20.0
	st["projectiles"] = 12
	st["pierce"] = 8
	st["crit_chance"] = 0.4
	st["crit_mult"] = 2.5
	st["explosive"] = 2.0
	st["cluster"] = 3
	st["burn"] = 40.0
	st["chain"] = 0.9
	st["ricochet"] = 2
	st["slow"] = 1.0
	st["orbit"] = 5
	st["shockwave"] = 1.0
	st["range"] = 700.0
	st["pickup_radius"] = 260.0
	st["evolve_inferno"] = true
	# Clear whatever the live spawner already produced so the stage always runs
	# the same roster size instead of piling a second wave on top of the first.
	for old in game.zombies:
		if old != null and is_instance_valid(old):
			old.alive = false
			old.visible = false
			old.set_physics_process(false)
	game.zombies.clear()
	for i in Balance.alive_cap(30):
		var zz: Node2D = game._create_zombie("walker", i % 8 == 0, game._spawn_ring_position())
		if zz != null:
			zz.max_hp = 20000.0
			zz.hp = 20000.0
			zz.contact_damage = 0.0
	if not is_equal_approx(float(game.current_speed), 2.0):
		game.cycle_speed()
	await _frames(90)
	print("WEBBENCH_START wave=%d zombies=%d speed=%.1f canvas=%s" % [
		int(GameState.run.get("wave", 1)), game.zombies.size(), float(game.current_speed),
		str(get_viewport().get_visible_rect().size)])
	await _web_stage(game, "baseline_2x", 5.0)
	game._body_batch.visible = false
	game._body_batch.set_process(false)
	await _web_stage(game, "body_batch_off", 5.0)
	game._body_batch.visible = bool(game.batch_render)
	game._body_batch.set_process(true)
	game.hud.visible = false
	await _web_stage(game, "hud_hidden", 5.0)
	GameState.set_setting("damage_numbers", false)
	await _web_stage(game, "no_damage_numbers", 5.0)
	game.fx.visible = false
	game.fx.set_process(false)
	await _web_stage(game, "fx_hidden", 5.0)
	AudioServer.set_bus_mute(0, true)
	await _web_stage(game, "audio_muted", 5.0)
	game.entities.visible = false
	await _web_stage(game, "entities_hidden", 5.0)
	game.entities.visible = true
	GameState.stats["fire_rate"] = 0.0
	for i in range(game.bullets.size() - 1, -1, -1):
		if is_instance_valid(game.bullets[i]):
			game.bullets[i]._retire()
	await _web_stage(game, "bullets_off", 5.0)
	for z in game.zombies:
		if z != null and is_instance_valid(z):
			z.set_physics_process(false)
	await _web_stage(game, "zombie_logic_off", 5.0)
	for z in game.zombies:
		if z != null and is_instance_valid(z):
			z.set_physics_process(true)
	GameState.stats["fire_rate"] = 20.0
	game.hud.visible = true
	game.fx.visible = true
	game.fx.set_process(true)
	GameState.set_setting("damage_numbers", true)
	AudioServer.set_bus_mute(0, false)
	await _web_stage(game, "restored", 5.0)
	_web_bench_running = false

func _web_stage(game: Node, label: String, seconds: float) -> void:
	var start := Time.get_ticks_usec()
	var last := start
	var samples: Array = []
	var proc := 0.0
	var phys := 0.0
	var frames := 0
	while true:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		samples.append(float(now - last) / 1000.0)
		last = now
		proc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
		frames += 1
		if float(now - start) >= seconds * 1000000.0 and frames >= 10:
			break
	var m := _metrics(samples)
	var batched := 0
	for z in game.zombies:
		if z != null and is_instance_valid(z) and bool(z.render_batched):
			batched += 1
	print("WEBBENCH %s fps=%d avg_ms=%.1f p95_ms=%.1f proc_ms=%.1f phys_ms=%.1f q=%d batch=%s batched=%d zombs=%d bullets=%d dmg=%d nodes=%d draw=%d" % [
		label, Engine.get_frames_per_second(), m.avg, m.p95,
		proc / float(frames), phys / float(frames), int(game.quality_level),
		str(bool(game.batch_render)), batched,
		game.zombies.size(), game.bullets.size(), game.damage_numbers.size(),
		int(m.nodes), int(m.draw_calls)])
func _web_audio_requested() -> bool:
	if not OS.has_feature("web"):
		return false
	var query := String(JavaScriptBridge.eval("window.location.search", true))
	return "audiotest" in query

func _web_audio_watch_requested() -> bool:
	if not OS.has_feature("web"):
		return false
	var query := String(JavaScriptBridge.eval("window.location.search", true))
	return "audiowatch" in query

## Logs the soundtrack position every second so a browser run can prove the
## stream wraps instead of stopping when the file ends.
func _audio_watch() -> void:
	await _frames(12)
	var mp: AudioStreamPlayer = AudioManager.music_player
	var watch_until := Time.get_ticks_msec() + 45000
	while Time.get_ticks_msec() < watch_until:
		await get_tree().create_timer(1.0).timeout
		if mp == null:
			print("AUDIO_WATCH missing")
			return
		var len := mp.stream.get_length() if mp.stream != null else -1.0
		print("AUDIO_WATCH playing=%s pos=%.2f len=%.2f" % [str(mp.playing), mp.get_playback_position(), len])

func _web_bench_requested() -> bool:
	var query := String(JavaScriptBridge.eval("window.location.search", true))
	return "bench30" in query

## "?bench30=1+low" forces the performance tier so the batched path can be
## measured in the browser on the same machine.
func _web_bench_force_low() -> bool:
	if not OS.has_feature("web"):
		return false
	var query := String(JavaScriptBridge.eval("window.location.search", true))
	return "low" in query


func _web_bench_force_high() -> bool:
	if not OS.has_feature("web"):
		return false
	var query := String(JavaScriptBridge.eval("window.location.search", true))
	return "high" in query

## F9 from anywhere (menu or run) starts the saturated late-wave benchmark.
## Used from the browser build to measure the real Web export.
func start_web_bench() -> void:
	if _web_bench_running:
		return
	if GameState.is_run_active():
		# Already in a run: measure this one instead of reloading the scene.
		web_bench(get_tree().current_scene)
		return
	_bench30()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F9:
		get_viewport().set_input_as_handled()
		start_web_bench()

func _bench30() -> void:
	if "--low" in OS.get_cmdline_user_args() or _web_bench_force_low():
		GameState.set_setting("low_end_mode", true)
	elif "--high" in OS.get_cmdline_user_args() or _web_bench_force_high():
		GameState.set_setting("low_end_mode", false)
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _frames(45)
	var game := get_tree().current_scene
	if game == null:
		print("BENCH_FAIL no game")
		get_tree().quit(1)
		return
	await web_bench(game)
	get_tree().quit(0)
