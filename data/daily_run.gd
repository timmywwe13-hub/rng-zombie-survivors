extends Node
## v1.9 DAILY DESCENT - one deterministic route per UTC calendar date.
## The date is the seed and the local record is stored in the save; a past date
## is practice only. Since v2.2 today's Daily also syncs to the global ladder
## through the Online autoload (Supabase), while banking Souls stays local.

const DAILY_THREAT := 2

## v1.9.1: every date in the Descent is a UTC date. `Time.get_date_string_from_system()`
## defaults to local time, which made "today" depend on the player's clock: a
## Daily entered just before local midnight, or a practice date compared across a
## timezone change, could be judged past (or not past) by a day. The Daily, its
## practice check and the day streak all read this one function, so they agree.
func today() -> String:
	return Time.get_date_string_from_system(true)

func normalize_date(value: String) -> String:
	var s := value.strip_edges().replace("-", "")
	if s.length() != 8 or not s.is_valid_int():
		return ""
	return "%s-%s-%s" % [s.substr(0, 4), s.substr(4, 2), s.substr(6, 2)]

func date_from_arg(value: String) -> String:
	return normalize_date(value)

## FNV-1a 32-bit. Stable across processes and platforms, which is all a local
## daily needs; the exact width is not part of the save format.
func seed_for(date: String) -> int:
	var h := 2166136261
	var text := "RNG-DAILY-" + normalize_date(date)
	for i in text.length():
		h = (h ^ text.unicode_at(i)) & 0xffffffff
		h = (h * 16777619) & 0xffffffff
	# Keep it in the positive 31-bit range so GDScript RandomNumberGenerator and
	# the save's JSON integers agree.
	return h & 0x7fffffff

func is_past(date: String) -> bool:
	var d := normalize_date(date)
	return not d.is_empty() and d < today()

## A date later than today cannot own a banked attempt: nobody can have played
## tomorrow yet. `--daily <future>` would otherwise start a run whose record is
## rewritten by the first real Daily on that date.
func is_future(date: String) -> bool:
	var d := normalize_date(date)
	return not d.is_empty() and d > today()

func route_for(date: String) -> Array:
	var d := normalize_date(date)
	if d.is_empty():
		d = today()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_for(d)
	var out: Array = []
	var used_contracts: Array = []
	var used_biomes: Array = []
	var current := "frostline"
	for gate_index in 3:
		var biomes := DescentDatabase.gate_biomes(current, Seasonal.is_active())
		# Daily routes deliberately lead with the new biomes. They are fixed.
		var biome := ""
		if gate_index < 2:
			biome = String(DescentDatabase.GATE_BIOMES[gate_index])
		else:
			var candidates := biomes.filter(func(b): return not (b in used_biomes))
			if candidates.is_empty():
				candidates = biomes
			biome = String(candidates[rng.randi_range(0, candidates.size() - 1)])
		used_biomes.append(biome)
		var risk := 1 + rng.randi_range(0, 2)
		var ids := DescentDatabase.contract_ids_for_risk(risk, risk, used_contracts)
		if ids.is_empty():
			ids = DescentDatabase.contract_ids_for_risk(1, 3, used_contracts)
		var cid := String(ids[rng.randi_range(0, ids.size() - 1)]) if not ids.is_empty() else ""
		if not cid.is_empty():
			used_contracts.append(cid)
		var c := DescentDatabase.contract(cid)
		var boon_tier := int(c.get("boon_tier", 0))
		var boon := DescentDatabase.boon_for_tier(boon_tier, rng)
		out.append({
			"biome": biome,
			"contract": cid,
			"boon": boon,
			"risk": int(c.get("risk", 0)),
			"read_only": true,
		})
		current = biome
	return out

func route_summary(date: String = "") -> String:
	var d := normalize_date(date) if not date.is_empty() else today()
	var route := route_for(d)
	var names: Array = []
	for gate in route:
		var b: Dictionary = Balance.BIOMES.get(String(gate.biome), {})
		var c := DescentDatabase.contract(String(gate.get("contract", "")))
		names.append("%s / %s" % [String(b.get("name", gate.biome)), String(c.get("name", "Safe"))])
	return "  >  ".join(names)

func share_code(date: String = "") -> String:
	var d := normalize_date(date) if not date.is_empty() else today()
	return "DAILY-" + d.replace("-", "")
