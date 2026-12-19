extends RefCounted
## v2.0 LIVING GAME (offline) - local tooling layered over the v1.9 loop.
##
## Three things live here, none of which touches the network:
##   * save transfer  - export the save as a checksummed JSON document (plain or
##     base64-wrapped) and import one back without ever destroying the current
##     save on a bad read;
##   * challenge codes - a versioned, checksummed text code carrying the
##     deterministic seed, Threat, Pact and opening biome of a run;
##   * daily archive  - the local list of past UTC dates and their bests.
##
## Every decoder here treats its input as untrusted: shape, version and checksum
## are validated before anything is returned, and a rejection is a readable
## reason rather than an exception. Nothing is ever executed or eval'd.

const TRANSFER_FORMAT := "rz-save"
const TRANSFER_VERSION := 2
const CODE_FORMAT := "RZS2"
const CODE_VERSION := 2
## FNV-1a 32-bit, the same family DailyRun.seed_for uses: stable across
## processes and platforms, which is all a local integrity check needs. It is
## tamper detection, not cryptography - nobody is defending a save from an
## attacker, only from a paste that got mangled.
const FNV_OFFSET := 2166136261
const FNV_PRIME := 16777619

# ---------------------------------------------------------------------------
# integrity
# ---------------------------------------------------------------------------
static func fnv(text: String) -> int:
	var h := FNV_OFFSET
	for i in text.length():
		h = (h ^ text.unicode_at(i)) & 0xffffffff
		h = (h * FNV_PRIME) & 0xffffffff
	return h

static func checksum(text: String) -> String:
	return "%08x" % fnv(text)

## Canonical form used for checksums. Every number - int or float - is rendered
## at one fixed precision, because Godot's JSON parser hands an integer literal
## back as a float: checksumming raw JSON would call an untouched save "edited".
## Keys are sorted so re-serialisation order cannot matter either.
static func canonical(value) -> String:
	if typeof(value) == TYPE_DICTIONARY:
		var keys: Array = value.keys()
		keys.sort()
		var parts: Array = []
		for k in keys:
			parts.append("%s:%s" % [String(k), canonical(value[k])])
		return "{" + ",".join(parts) + "}"
	if typeof(value) == TYPE_ARRAY:
		var items: Array = []
		for item in value:
			items.append(canonical(item))
		return "[" + ",".join(items) + "]"
	if typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT:
		return "%.6f" % value
	if typeof(value) == TYPE_NIL:
		return "null"
	if typeof(value) == TYPE_BOOL:
		return "true" if value else "false"
	return String(value)

# ---------------------------------------------------------------------------
# save transfer
# ---------------------------------------------------------------------------
## The export document. `save` is the live save dictionary; the checksum covers
## the compact JSON of that payload alone. Compact stringify of a parsed
## document reproduces the document it was parsed from (same key order, same
## number formatting), so a document can be re-serialised with different
## indentation without invalidating it.
static func export_document(save: Dictionary) -> Dictionary:
	var payload: Dictionary = save.duplicate(true)
	return {
		"format": TRANSFER_FORMAT,
		"version": TRANSFER_VERSION,
		"saved_at": int(Time.get_unix_time_from_system()),
		"checksum": checksum(canonical(payload)),
		"save": payload,
	}

static func export_text(save: Dictionary, use_base64: bool = false) -> String:
	var doc := export_document(save)
	var json := JSON.stringify(doc, "\t")
	return Marshalls.utf8_to_base64(json) if use_base64 else json

## Decode either form (plain JSON or base64-wrapped JSON) into the document.
## Returns {} when the text is not a transfer document at all.
static func decode_document(text: String) -> Dictionary:
	var trimmed := text.strip_edges()
	if trimmed.is_empty():
		return {}
	var doc := _parse_json(trimmed)
	if doc.is_empty():
		# Not JSON: try the base64 wrapper, but only on text that could be
		# base64. Feeding garbage to the decoder logs a CryptoCore error for a
		# rejection the caller already handles.
		if not _looks_base64(trimmed):
			return {}
		var decoded := Marshalls.base64_to_utf8(trimmed)
		if decoded.is_empty():
			return {}
		doc = _parse_json(decoded)
	return doc

static func _looks_base64(text: String) -> bool:
	if text.is_empty():
		return false
	for i in text.length():
		var c := text[i]
		var ok := (c >= "A" and c <= "Z") or (c >= "a" and c <= "z") or (c >= "0" and c <= "9") \
			or c == "+" or c == "/" or c == "-" or c == "_" or c == "="
		if not ok:
			return false
	return true

static func _parse_json(text: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK:
		return {}
	if typeof(json.data) != TYPE_DICTIONARY:
		return {}
	return json.data

## Validate a decoded document. Returns {ok, reason, save}. `save` is only
## present when ok is true; it is the raw payload, not yet merged with defaults.
static func validate_document(doc: Dictionary) -> Dictionary:
	if doc.is_empty():
		return {"ok": false, "reason": "That is not a save file or code."}
	if String(doc.get("format", "")) != TRANSFER_FORMAT:
		return {"ok": false, "reason": "Unknown file type. This is not a %s export." % TRANSFER_FORMAT}
	var version := int(doc.get("version", 0))
	if version < 1 or version > TRANSFER_VERSION:
		return {"ok": false, "reason": "Save version %d is not supported (this build reads up to %d)." % [version, TRANSFER_VERSION]}
	var payload = doc.get("save", null)
	if typeof(payload) != TYPE_DICTIONARY or (payload as Dictionary).is_empty():
		return {"ok": false, "reason": "The save payload is missing or empty."}
	var want := String(doc.get("checksum", ""))
	var got := checksum(canonical(payload))
	if want.is_empty() or want != got:
		return {"ok": false, "reason": "Checksum mismatch - the file was edited or truncated."}
	return {"ok": true, "reason": "", "save": payload}

## A short human preview of what an import would replace the current save with.
static func preview_of(save: Dictionary) -> Dictionary:
	return {
		"souls": int(save.get("souls", 0.0)),
		"highest_wave": int(save.get("highest_wave", 1)),
		"total_runs": int(save.get("total_runs", 0)),
		"version": int(save.get("version", 0)),
		"cleared": bool(save.get("descent", {}).get("cleared", false)),
		"threat_unlocked": int(save.get("descent", {}).get("threat_unlocked", 0)),
	}

# ---------------------------------------------------------------------------
# challenge codes
# ---------------------------------------------------------------------------
## A code is  RZS2-<base64url payload>-<checksum>  and carries everything needed
## to reproduce a run: seed, Threat, Pact and opening biome. The Daily's own
## share code (DAILY-YYYYMMDD) is a separate, older shape and is not a challenge
## code; the archive reads those directly.
static func encode_code(config: Dictionary) -> String:
	var payload := {
		"v": CODE_VERSION,
		"seed": maxi(1, int(config.get("seed", 1))),
		"threat": clampi(int(config.get("threat", 0)), 0, 10),
		"pact": String(config.get("pact", "")),
		"biome": String(config.get("biome", "")),
	}
	var body := _b64url(JSON.stringify(payload))
	return "%s-%s-%s" % [CODE_FORMAT, body, checksum(canonical(payload)).substr(0, 6)]

static func _b64url(text: String) -> String:
	return Marshalls.utf8_to_base64(text).replace("+", "-").replace("/", "_").replace("=", "")

static func _unb64url(text: String) -> String:
	var s := text.replace("-", "+").replace("_", "/")
	# GDScript's % keeps the dividend's sign, so (-n) % 4 is negative and the
	# padding loop below would never run.
	var pad := (4 - (s.length() % 4)) % 4
	for i in pad:
		s += "="
	return Marshalls.base64_to_utf8(s)

## Returns {ok, reason, config}. config only present when ok.
static func decode_code(text: String) -> Dictionary:
	# Base64 is case-sensitive: upper-casing the whole code would corrupt the
	# payload. Only the prefix is matched, and it is generated upper-case.
	var trimmed := text.strip_edges()
	if trimmed.is_empty():
		return {"ok": false, "reason": "Enter a challenge code."}
	var parts := trimmed.split("-")
	if parts.size() != 3 or String(parts[0]) != CODE_FORMAT:
		return {"ok": false, "reason": "That is not a %s challenge code." % CODE_FORMAT}
	var body := String(parts[1])
	var want := String(parts[2])
	var json_text := _unb64url(body)
	var json := JSON.new()
	if json_text.is_empty() or json.parse(json_text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {"ok": false, "reason": "The code could not be read."}
	var payload: Dictionary = json.data
	if int(payload.get("v", 0)) != CODE_VERSION:
		return {"ok": false, "reason": "Code version %d is not supported by this build." % int(payload.get("v", 0))}
	if checksum(canonical(payload)).substr(0, 6) != want:
		return {"ok": false, "reason": "Checksum mismatch - the code was edited or mistyped."}
	var threat := clampi(int(payload.get("threat", 0)), 0, 10)
	var pact := String(payload.get("pact", ""))
	var biome := String(payload.get("biome", ""))
	if not pact.is_empty() and not (pact in _pact_ids()):
		return {"ok": false, "reason": "The code names a pact this build does not know."}
	if not biome.is_empty() and not (biome in _biome_ids()):
		return {"ok": false, "reason": "The code names a biome this build does not know."}
	return {"ok": true, "reason": "", "config": {
		"seed": maxi(1, int(payload.get("seed", 1))),
		"threat": threat,
		"pact": pact,
		"biome": biome,
	}}

static func _pact_ids() -> Array:
	return PactDatabase.PACTS.keys() if PactDatabase != null else []

static func _biome_ids() -> Array:
	return Balance.BIOMES.keys() if Balance != null else []

# ---------------------------------------------------------------------------
# daily archive
# ---------------------------------------------------------------------------
## The archive key for a date, and the record stored under it. Records are small
## and local: a date, the local best, and whether it was cleared. Nothing here
## pays Souls; a replay is record-only by construction.
static func archive_key(date: String) -> String:
	return DailyRun.normalize_date(date)

static func empty_record() -> Dictionary:
	return {"best_wave": 0, "best_act": 0, "best_souls": 0, "cleared": false, "attempts": 0}

## Merge a finished (or replayed) run into an archive record. Only raises the
## local bests; it never lowers them and never pays anything.
static func record_into(archive: Dictionary, date: String, wave: int, act: int, souls: int, cleared: bool) -> Dictionary:
	var key := archive_key(date)
	if key.is_empty():
		return archive
	var rec: Dictionary = archive.get(key, empty_record())
	if typeof(rec) != TYPE_DICTIONARY:
		rec = empty_record()
	rec["best_wave"] = maxi(int(rec.get("best_wave", 0)), maxi(0, wave))
	rec["best_act"] = maxi(int(rec.get("best_act", 0)), maxi(0, act))
	rec["best_souls"] = maxi(int(rec.get("best_souls", 0)), maxi(0, souls))
	rec["cleared"] = bool(rec.get("cleared", false)) or cleared
	rec["attempts"] = maxi(0, int(rec.get("attempts", 0))) + 1
	archive[key] = rec
	return archive

## Past UTC dates, newest first, capped at `limit`. Future dates are never
## listed: nobody can have played tomorrow yet.
static func past_dates(limit: int = 90) -> Array:
	var out: Array = []
	var today := DailyRun.today()
	for i in limit:
		var d := _shift_day(today, -i)
		if d.is_empty():
			break
		out.append(d)
	return out

static func _shift_day(date: String, offset: int) -> String:
	var norm := DailyRun.normalize_date(date)
	if norm.is_empty():
		return ""
	var y := int(norm.substr(0, 4))
	var m := int(norm.substr(5, 2))
	var d := int(norm.substr(8, 2))
	# Noon, not midnight: adding whole days across a DST boundary from midnight
	# can land on the previous evening and shift the date by one.
	var dict := {"year": y, "month": m, "day": d, "hour": 12, "minute": 0, "second": 0}
	var ms := Time.get_unix_time_from_datetime_dict(dict)
	ms += offset * 86400
	var back := Time.get_datetime_dict_from_unix_time(int(ms))
	return "%04d-%02d-%02d" % [int(back.year), int(back.month), int(back.day)]