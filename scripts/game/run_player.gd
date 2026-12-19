extends RefCounted
## RUN PLAYER - one survivor's side of an active run: their body, their cards,
## their stats and their share of the counters. Meta, saving and the results
## screen stay in GameState; this object only exists between start_run() and
## the end of the run.
##
## v1.8 builds this so a run can hold several survivors. A solo run holds
## exactly one, which is why GameState can keep exposing `run` and `stats` as
## if they were still singletons.

var id := 1
var slot := 0
var display_name := "SURVIVOR"
var color := Color("#4ade80")
## True for the survivor this machine controls.
var is_local := false
## Cached meta aggregate for a remote survivor. Empty means "read the local save".
var meta: Dictionary = {}
var pact := ""

## v1.8 S5: the guest's link dropped but their survivor is still here, held
## for RECONNECT_WINDOW_S. A held survivor stands still and is not a wipe
## blocker, but they are not removed either - that is what makes coming back
## possible.
var disconnected := false
var reconnect_deadline_ms := 0
## Resume token this survivor answers to, and the peer that has claimed it.
## Bound once: a second peer presenting a live token is refused rather than
## allowed to fork the body.
var resume_token := ""
var resume_claimed_by := 0
## v1.8 S6: round trip to this survivor's machine, in ms. -1 = not measured.
var ping_ms := -1.0

var run: Dictionary = {}
var stats: Dictionary = {}
var upgrades: Dictionary = {}      # upgrade id -> Array of card dictionaries
var banished: Array = []
var synergies: Array = []

func clear_run() -> void:
	disconnected = false
	reconnect_deadline_ms = 0
	run.clear()
	stats.clear()
	upgrades.clear()
	banished.clear()
	synergies.clear()

func is_active() -> bool:
	return not run.is_empty() and bool(run.get("active", false))

## Downed survivors are still IN the run - that is the whole point of v1.8
## S4. They are alive at 0 hp, on a bleed-out clock, and revivable by a
## teammate standing next to them. A solo run has nobody to revive it, so the
## bleed-out is what ends it, exactly as dying did before.
func is_downed() -> bool:
	return bool(run.get("downed", false))

## Bleeding out is over: this survivor watches the rest of the run.
func is_out() -> bool:
	return bool(run.get("out", false))

## v1.9 solo Last Stand: downed, but with a live self-revive prompt.
func is_last_stand() -> bool:
	return bool(run.get("last_stand", false)) and not bool(run.get("last_stand_used", false))

## Alive, downed, or out - but still a member of the party.
func is_present() -> bool:
	return is_active()

## Can be shot at, aggroed, and revived. A held survivor cannot: nobody is
## playing them, so they are parked out of the fight until reclaimed.
func is_upright() -> bool:
	if disconnected:
		return false
	return is_active() and not is_downed() and not is_out()

## The flag byte this survivor sends. Never derived from a field the client
## cannot see: the wire and the rules agree or --netcoop fails.
func net_flags() -> int:
	var f := 0
	if is_downed():
		f |= 1
	if is_out():
		f |= 2
	return f

func stacks(upgrade_id: String) -> int:
	var cards = upgrades.get(upgrade_id, [])
	return cards.size() if cards is Array else 0

func hp() -> float:
	return float(run.get("hp", 0.0))

func level() -> int:
	return int(run.get("level", 1))
