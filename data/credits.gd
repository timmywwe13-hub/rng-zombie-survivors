extends Node
## CREDITS & LINKS - public game links and the bundled soundtrack credit.
##
## The soundtrack ships with the game in `audio/conner_game.mp3`; no streaming,
## embedded player or third-party music link is used.

const GAME_URL := "https://rng-zombie-survivors.surge.sh/"
const MIRROR_URL := "https://littleguy22.surge.sh/"

const MUSIC_TITLE := "\"Dark Ice Interstellar\"  /  \"Dead Weight\""
const MUSIC_ARTIST := "Bundled original score"

func game_url() -> String:
	return GAME_URL if valid_url(GAME_URL) else ""

func mirror_url() -> String:
	return MIRROR_URL if valid_url(MIRROR_URL) else ""

func has_game_link() -> bool:
	return not game_url().is_empty()

func valid_url(url: String) -> bool:
	var u := url.strip_edges()
	return u.begins_with("https://") or u.begins_with("http://")

## Desktop opens the system browser. Web exports cannot use OS.shell_open
## from inside the canvas, so they pop a real browser tab instead.
func open_url(url: String) -> bool:
	if not valid_url(url):
		return false
	if OS.has_feature("web"):
		if JavaScriptBridge != null:
			JavaScriptBridge.eval("window.open(%s, '_blank');" % JSON.stringify(url), true)
		return true
	var err := OS.shell_open(url)
	return err == OK
