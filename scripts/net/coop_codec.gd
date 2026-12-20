extends RefCounted
## CO-OP CODEC - compact, human-free JSON for Supabase Realtime broadcasts.
##
## The transport is a Phoenix channel on Supabase's Realtime server: every
## message is a JSON object {topic, event, payload, ref}, so the payload has to
## be small to stay fast at 12 Hz. Nested arrays instead of dictionaries and
## one-letter keys keep a full snapshot around a kilobyte.
##
##   snapshot: {"t":tick,"w":wave,"wk":wave_kills,"q":quota,"e":elapsed_tenths,
##              "f":flags,"l":level,"x":xp,"x2":xp_to_next,
##              "k":kills,"b":bosses,"g":golden,"s":souls_live,
##              "bi":biome,"bh":boss_hp,"bm":boss_max,"bn":boss_name,"pg":ping_ms,
##              "p":[[id,flags,level,hp,max_hp,x,y,aim100,rev_ms,down_left10],...],
##              "z":[[id,type,flags,x,y,hp,max_hp,modifier],...]}
##   types come from a fixed table, flags are bitfields.

const ZOMBIE_TYPES := ["walker", "runner", "brute", "exploder", "stalker", "shrieker", "censer", "warden", "boss", "golden", "krampus", "hollow_sun", "winter_king", "ossuary_colossus", "requiem_engine", "sawblade", "hive_pod", "censer_priest", "bone_warden", "frost_king"]

const P_DOWN := 1
const P_OUT := 2
const P_LOST := 4

const W_FROZEN := 1
const W_BOSS := 2
const W_CLEARED := 4

const Z_ELITE := 1
const Z_BOSS := 2
const Z_GOLDEN := 4
const Z_TARGETABLE := 8
const Z_BURROWED := 16
const Z_HIDDEN := 32

static func type_to_index(key: String) -> int:
	var i := 0
	for t in ZOMBIE_TYPES:
		if t == key:
			return i
		i += 1
	return 0

static func index_to_type(i: int) -> String:
	if i >= 0 and i < ZOMBIE_TYPES.size():
		return String(ZOMBIE_TYPES[i])
	return "walker"

static func modifier_to_int(m: String) -> int:
	var i := 1
	for key in Balance.ELITE_MODIFIERS:
		if String(key) == m:
			return i
		i += 1
	return 0

static func int_to_modifier(i: int) -> String:
	if i <= 0:
		return ""
	var k := 1
	for key in Balance.ELITE_MODIFIERS:
		if k == i:
			return String(key)
		k += 1
	return ""

## Snapshot header + survivors + entities. Returns a JSON string.
static func encode_snapshot(snap: Dictionary) -> String:
	var p_arr: Array = []
	for p in snap.get("players", []):
		p_arr.append([int(p.get("id", 0)), int(p.get("flags", 0)), int(p.get("level", 1)),
			round(float(p.get("hp", 0.0))), round(float(p.get("max_hp", 1.0))),
			int(round(float(p.get("x", 0.0)))), int(round(float(p.get("y", 0.0)))),
			int(round(float(p.get("aim", 0.0)) * 100.0 / TAU)) % 100,
			int(p.get("revive_ms", 0)), int(round(float(p.get("downed_left", 0.0)) * 10.0))])
	var z_arr: Array = []
	for z in snap.get("entities", []):
		z_arr.append([int(z.get("id", 0)), int(z.get("type_index", 0)), int(z.get("flags", 0)),
			int(round(float(z.get("x", 0.0)))), int(round(float(z.get("y", 0.0)))),
			round(float(z.get("hp", 0.0))), round(float(z.get("max_hp", 1.0))),
			int(z.get("modifier_index", 0))])
	return JSON.stringify({
		"t": int(snap.get("tick", 0)), "w": int(snap.get("wave", 1)), "wk": int(snap.get("wave_kills", 0)),
		"q": int(snap.get("quota", 10)), "e": int(round(float(snap.get("elapsed", 0.0)) * 10.0)),
		"f": int(snap.get("flags", 0)), "l": int(snap.get("level", 1)),
		"x": round(float(snap.get("xp", 0.0))), "x2": round(float(snap.get("xp_to_next", 1.0))),
		"k": int(snap.get("kills", 0)), "b": int(snap.get("bosses", 0)), "g": int(snap.get("golden", 0)),
		"s": round(float(snap.get("souls_live", 0.0))),
		"bi": String(snap.get("biome", "")),
		"bh": round(float(snap.get("boss_hp", -1.0)) * 10.0), "bm": round(float(snap.get("boss_max", 1.0)) * 10.0),
		"bn": String(snap.get("boss_name", "")), "pg": int(round(float(snap.get("ping_ms", -1.0)))),
		"sp": int(round(float(snap.get("speed", 1.0)) * 10.0)),
		"p": p_arr, "z": z_arr,
	})

## Decodes the JSON string back into the same dictionary shape. Every number
## comes back as a float from JSON, so ints are restored explicitly.
static func decode_snapshot(text: String) -> Dictionary:
	var data = JSON.parse_string(text)
	if not (data is Dictionary):
		return {}
	var d: Dictionary = data
	var out := {
		"tick": int(d.get("t", 0)), "wave": int(d.get("w", 1)), "wave_kills": int(d.get("wk", 0)),
		"quota": int(d.get("q", 10)), "elapsed": float(d.get("e", 0.0)) * 0.1,
		"flags": int(d.get("f", 0)), "level": int(d.get("l", 1)),
		"xp": float(d.get("x", 0.0)), "xp_to_next": float(d.get("x2", 1.0)),
		"kills": int(d.get("k", 0)), "bosses": int(d.get("b", 0)), "golden": int(d.get("g", 0)),
		"souls_live": float(d.get("s", 0.0)), "biome": String(d.get("bi", "")),
		"boss_hp": float(d.get("bh", -10.0)) * 0.1, "boss_max": float(d.get("bm", 10.0)) * 0.1,
		"boss_name": String(d.get("bn", "")), "ping_ms": float(d.get("pg", -1)),
		"speed": float(d.get("sp", 10.0)) * 0.1,
		"players": [], "entities": [],
	}
	for p in d.get("p", []):
		if p is Array and p.size() >= 10:
			out.players.append({
				"id": int(p[0]), "flags": int(p[1]), "level": int(p[2]),
				"hp": float(p[3]), "max_hp": float(p[4]),
				"x": float(p[5]), "y": float(p[6]), "aim": float(p[7]) * 0.01 * TAU,
				"revive_ms": int(p[8]), "downed_left": float(p[9]) * 0.1,
			})
	for z in d.get("z", []):
		if z is Array and z.size() >= 8:
			out.entities.append({
				"id": int(z[0]), "type": int(z[1]), "flags": int(z[2]),
				"x": float(z[3]), "y": float(z[4]), "hp": float(z[5]), "max_hp": float(z[6]),
				"modifier": int(z[7]),
			})
	return out

static func snapshot_size(text: String) -> int:
	return text.to_utf8_buffer().size()
