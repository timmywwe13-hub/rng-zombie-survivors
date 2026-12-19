extends Node
## AUDIO MANAGER - procedural SFX plus the bundled Conner Game soundtrack. Music
## and SFX have independent volume settings, exposed by the Settings screen.

const MUSIC_BUS := "Music"
const SFX_BUS := "SFX"
const SFX_VOICES := 12

## Late waves fire thousands of hits per second; without a floor on how often
## the same one-shot can restart, the mixer does more work than the game.
const PLAY_MIN_INTERVAL := {
	"hit": 0.03, "shoot": 0.045, "death": 0.04, "explosion": 0.07,
	"pickup": 0.035, "soul": 0.06, "shield": 0.06, "boss_warning": 0.12,
}
const PLAY_FRAME_BUDGET := 5
const MUSIC_PATHS := [
	"res://audio/conner_game.mp3",
	"res://audio/test.mp3",
]
const MUSIC_NAMES := [
	"Dark Ice Interstellar",
	"Dead Weight",
]

var streams: Dictionary = {}
var music_player: AudioStreamPlayer
var _music_tracks: Array[AudioStream] = []
var _music_index := 0
var _sfx_players: Array = []
var _sfx_index := 0
var _last_played: Dictionary = {}
var _play_frame := -1
var _play_count := 0
## Sounds that actually reached a player, after the UI-sounds switch and the
## per-frame budget. Read by the test harness; cheap and otherwise unused.
var played_count := 0
var _music_ready := false
var _music_confirmed := false
var _music_confirm_until := 0.0
var _music_retry_at := 0.0
## Position last seen while the current stream was playing. MP3 streams in
## Godot do not emit `finished` when they reach the end; the player simply
## stops and resets its position to 0. Watching the position pass the end lets
## `_process` notice that and either loop or move on to the next track.
var _music_last_pos := 0.0
## Songs can end faster than a position update arrives (a short track, or a
## throttled background tab). Remember the end point so it is picked up once.
var _music_end_pending := -1.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process_input(true)
	_setup_buses()
	_build_sounds()
	for i in SFX_VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = SFX_BUS
		add_child(p)
		_sfx_players.append(p)
	music_player = AudioStreamPlayer.new()
	music_player.bus = MUSIC_BUS
	_build_music_playlist()
	music_player.stream = _music_tracks[_music_index]
	add_child(music_player)
	_music_ready = true
	music_player.finished.connect(_loop_music)
	music_player.play()
	apply_settings()
	SaveManager.progress_reset.connect(apply_settings)

## Called when the current song runs out. A pinned track restarts itself;
## otherwise the next track in the playlist takes over and cycles back around.
## The MP3 loop flag is never used, so both paths finish the same way.
func _loop_music() -> void:
	if not _music_ready or music_player.playing:
		return
	var selected := get_selected_music_track()
	if selected >= 0 and selected < _music_tracks.size():
		_music_index = selected
		music_player.stream = _music_tracks[_music_index]
	elif _music_tracks.size() > 1:
		_music_index = (_music_index + 1) % _music_tracks.size()
		music_player.stream = _music_tracks[_music_index]
	_music_last_pos = 0.0
	_music_end_pending = -1.0
	music_player.play()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and _music_ready and not music_player.playing:
		_music_last_pos = 0.0
		music_player.play()

func _input(event: InputEvent) -> void:
	if not _music_ready or _music_confirmed:
		return
	var press: bool = (event is InputEventMouseButton and event.pressed) \
		or (event is InputEventKey and event.pressed and not event.echo) \
		or (event is InputEventScreenTouch and event.pressed) \
		or (event is InputEventJoypadButton and event.pressed)
	if not press:
		return
	if not OS.has_feature("web"):
		_music_confirmed = true
		return
	JavaScriptBridge.eval("window.__godotAudioResume && window.__godotAudioResume();")
	_restart_music()
	# Confirm on later frames, then keep retrying briefly if the device is slow.
	_music_confirm_until = Time.get_ticks_msec() + 6000.0

func _process(_delta: float) -> void:
	if not _music_ready:
		return
	# The first frame after a start/resume/cycle change can still report the
	# previous stream's or the wrapped stream's position. Sync on it instead
	# of mistaking the reset for an end.
	if _music_end_pending < 0.0 and not music_player.playing and music_player.get_playback_position() == 0.0:
		_music_last_pos = 0.0
	var now := Time.get_ticks_msec()
	var pos := music_player.get_playback_position()
	var stream_len := music_player.stream.get_length() if music_player.stream != null else 0.0
	var reached_end := false
	if not music_player.playing:
		# An MP3 that finishes stops the player instead of raising `finished`.
		# Either we watched the position climb into the last stretch, or the
		# end landed between two updates.
		if stream_len > 0.0 and (_music_end_pending >= 0.0 or _music_last_pos >= stream_len - 0.75):
			reached_end = true
	elif pos + 0.05 < _music_last_pos:
		# Wrapped back to the start without stopping: a looping stream ended.
		reached_end = true
	if not reached_end:
		if music_player.playing:
			_music_last_pos = pos
			if stream_len > 0.0 and pos >= stream_len - 0.75:
				_music_end_pending = pos
		else:
			_music_last_pos = 0.0
	if reached_end:
		_music_last_pos = 0.0
		_music_end_pending = -1.0
		_music_retry_at = 0.0
		_loop_music()
		return
	if not _music_confirmed and _music_confirm_until > 0.0:
		if now >= _music_confirm_until:
			_music_confirm_until = 0.0
		elif music_player.playing and pos > 0.12:
			_music_confirmed = true
			_music_confirm_until = 0.0
		elif now >= _music_retry_at:
			if OS.has_feature("web"):
				JavaScriptBridge.eval("window.__godotAudioResume && window.__godotAudioResume();")
			_restart_music()
			return
	# Safety net: if the player stops for any other reason (a browser ending the
	# stream early, say), restart it so the soundtrack never falls silent.
	if not music_player.playing and now >= _music_retry_at:
		_restart_music()

func _restart_music() -> void:
	music_player.stop()
	_music_last_pos = 0.0
	_music_end_pending = -1.0
	music_player.play()
	apply_settings()
	_music_retry_at = Time.get_ticks_msec() + 1200.0

func get_music_names() -> Array:
	return MUSIC_NAMES.slice(0, _music_tracks.size())

func get_selected_music_track() -> int:
	if SaveManager.data.has("settings"):
		var idx := int(SaveManager.setting("music_track", -1))
		if idx >= 0 and idx < _music_tracks.size():
			return idx
	return -1

func set_music_track(index: int) -> void:
	var clamped := index if (index >= 0 and index < _music_tracks.size()) else -1
	SaveManager.set_setting("music_track", clamped)
	_sync_music_selection(true)

func _sync_music_selection(restart_if_changed: bool = false) -> void:
	if not _music_ready or _music_tracks.is_empty():
		return
	var selected := get_selected_music_track()
	# No track ever loops through the stream itself. A pinned track restarts
	# from `_loop_music` when it runs out, the same way cycling hands over to
	# the next one, so both paths behave identically.
	for song in _music_tracks:
		_set_stream_loop(song, false)
	if selected >= 0 and selected < _music_tracks.size():
		if _music_index != selected or music_player.stream != _music_tracks[selected]:
			_music_index = selected
			music_player.stream = _music_tracks[selected]
			_music_last_pos = 0.0
			_music_end_pending = -1.0
			if restart_if_changed:
				music_player.stop()
				music_player.play()

func _set_stream_loop(song: AudioStream, should_loop: bool) -> void:
	if song is AudioStreamMP3:
		(song as AudioStreamMP3).loop = should_loop
	elif song is AudioStreamOggVorbis:
		(song as AudioStreamOggVorbis).loop = should_loop

func _setup_buses() -> void:
	for bus_name in [MUSIC_BUS, SFX_BUS]:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")
	apply_settings()

func apply_settings() -> void:
	var muted := false
	var music_vol := Balance.MUSIC_VOLUME_DEFAULT
	var sfx_vol := Balance.SFX_VOLUME_DEFAULT
	if SaveManager.data.has("settings"):
		muted = bool(SaveManager.setting("muted", false))
		music_vol = float(SaveManager.setting("music_volume", Balance.MUSIC_VOLUME_DEFAULT))
		sfx_vol = float(SaveManager.setting("sfx_volume", Balance.SFX_VOLUME_DEFAULT))
	var mi := AudioServer.get_bus_index(MUSIC_BUS)
	var si := AudioServer.get_bus_index(SFX_BUS)
	if mi != -1:
		AudioServer.set_bus_mute(mi, muted)
		AudioServer.set_bus_volume_db(mi, linear_to_db(maxf(0.0001, music_vol)))
	if si != -1:
		AudioServer.set_bus_mute(si, muted)
		AudioServer.set_bus_volume_db(si, linear_to_db(maxf(0.0001, sfx_vol)))
	_sync_music_selection(false)

func play(sound: String, pitch: float = 1.0, volume_db: float = 0.0) -> void:
	# One switch for every menu blip in the game. The lobby, the pause menu, the
	# skill tree and the death screen all route through here, so gating the
	# choke point means no screen can forget to respect the setting.
	if sound == "ui" and not GameState.ui_sounds():
		return
	played_count += 1
	if not streams.has(sound) or _sfx_players.is_empty():
		return
	var frame := Engine.get_process_frames()
	if frame != _play_frame:
		_play_frame = frame
		_play_count = 0
	if _play_count >= PLAY_FRAME_BUDGET:
		return
	var gap: float = PLAY_MIN_INTERVAL.get(sound, 0.0)
	if gap > 0.0:
		var now := Time.get_ticks_msec() * 0.001
		if now - float(_last_played.get(sound, -1000.0)) < gap:
			return
		_last_played[sound] = now
	_play_count += 1
	var p: AudioStreamPlayer = _sfx_players[_sfx_index % _sfx_players.size()]
	_sfx_index += 1
	var stream: AudioStream = streams[sound]
	if p.stream != stream:
		p.stream = stream
	p.pitch_scale = clampf(pitch, 0.25, 4.0)
	p.volume_db = volume_db
	p.play()

# ---------------------------------------------------------------------------
# SYNTHESIS
# ---------------------------------------------------------------------------
func _build_sounds() -> void:
	streams["shoot"] = _synth(0.09, 900.0, 220.0, "square", 0.32, 0.55, 2.2)
	streams["hit"] = _synth(0.06, 260.0, 120.0, "noise", 0.28, 1.0, 2.0)
	streams["death"] = _synth(0.22, 220.0, 55.0, "saw", 0.33, 0.35, 1.5)
	streams["explosion"] = _synth(0.34, 140.0, 35.0, "noise", 0.45, 1.0, 1.7)
	streams["pickup"] = _synth(0.075, 900.0, 1500.0, "sine", 0.22, 0.0, 2.0)
	streams["soul"] = _synth(0.16, 660.0, 990.0, "triangle", 0.18, 0.0, 1.4)
	streams["levelup"] = _arpeggio([523.25, 659.25, 783.99, 1046.5], 0.075, 0.24)
	streams["legendary"] = _arpeggio([523.25, 659.25, 783.99, 1046.5, 1318.5, 1567.98], 0.09, 0.3)
	streams["boss_warning"] = _synth(0.75, 90.0, 55.0, "saw", 0.34, 0.2, 0.7)
	streams["boss_slam"] = _synth(0.55, 90.0, 30.0, "noise", 0.55, 0.8, 1.2)
	streams["hurt"] = _synth(0.16, 340.0, 90.0, "saw", 0.32, 0.3, 1.4)
	streams["heal"] = _synth(0.24, 420.0, 760.0, "sine", 0.22, 0.0, 1.2)
	streams["shield"] = _synth(0.2, 700.0, 420.0, "triangle", 0.22, 0.0, 1.2)
	streams["buy"] = _synth(0.11, 880.0, 1320.0, "square", 0.18, 0.0, 2.0)
	streams["reroll"] = _synth(0.16, 300.0, 900.0, "triangle", 0.2, 0.15, 1.1)
	streams["banish"] = _synth(0.24, 520.0, 130.0, "saw", 0.24, 0.2, 1.3)
	streams["revive"] = _arpeggio([392.0, 523.25, 659.25, 1046.5], 0.1, 0.3)
	streams["chest"] = _arpeggio([659.25, 783.99, 1046.5], 0.08, 0.25)
	streams["wave"] = _synth(0.5, 180.0, 300.0, "triangle", 0.22, 0.1, 0.8)
	streams["golden"] = _arpeggio([1046.5, 1318.5, 1567.98, 2093.0], 0.05, 0.2)
	streams["ui"] = _synth(0.045, 640.0, 640.0, "sine", 0.12, 0.0, 2.0)

func _synth(duration: float, f_start: float, f_end: float, kind: String,
		volume: float, noise_mix: float, decay: float) -> AudioStreamWAV:
	var rate := Balance.AUDIO_MIX_RATE
	var count := maxi(1, int(duration * rate))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	for i in count:
		var t := float(i) / float(rate)
		var p := float(i) / float(count)
		var freq := lerpf(f_start, f_end, p)
		phase += TAU * freq / float(rate)
		var wave := 0.0
		match kind:
			"sine": wave = sin(phase)
			"square": wave = 1.0 if sin(phase) >= 0.0 else -1.0
			"saw": wave = 2.0 * (phase / TAU - floor(phase / TAU + 0.5))
			"triangle": wave = 2.0 * absf(2.0 * (phase / TAU - floor(phase / TAU + 0.5))) - 1.0
			"noise": wave = randf_range(-1.0, 1.0)
			_: wave = sin(phase)
		var n := randf_range(-1.0, 1.0)
		wave = lerpf(wave, n, noise_mix)
		var env := pow(maxf(0.0, 1.0 - p), decay)
		var attack := minf(1.0, float(i) / maxf(1.0, 0.005 * rate))
		samples[i] = clampf(wave * volume * env * attack, -1.0, 1.0)
	return _wav_from(samples, false)

func _arpeggio(notes: Array, note_duration: float, volume: float) -> AudioStreamWAV:
	var rate := Balance.AUDIO_MIX_RATE
	var per := maxi(1, int(note_duration * rate))
	var count := per * notes.size()
	var samples := PackedFloat32Array()
	samples.resize(count)
	for n in notes.size():
		var freq: float = notes[n]
		for i in per:
			var global_i := n * per + i
			var p := float(i) / float(per)
			var phase := TAU * freq * float(i) / float(rate)
			var env := pow(1.0 - p, 1.4)
			var wave := sin(phase) * 0.7 + (1.0 if sin(phase * 2.0) >= 0.0 else -1.0) * 0.12
			samples[global_i] = clampf(wave * volume * env, -1.0, 1.0)
	return _wav_from(samples, false)

func _wav_from(samples: PackedFloat32Array, looping: bool) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = Balance.AUDIO_MIX_RATE
	wav.stereo = false
	wav.data = data
	if looping:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav

# A simple generated 8-bar loop: bass, arpeggio, kick and hat.
func _build_music() -> AudioStreamWAV:
	var rate := Balance.AUDIO_MIX_RATE
	var bpm := 112.0
	var beat := 60.0 / bpm
	var bars := 8
	var beats_per_bar := 4
	var total_beats := bars * beats_per_bar
	var count := int(total_beats * beat * rate)
	var samples := PackedFloat32Array()
	samples.resize(count)
	# A minor / F / C / G, one chord per bar.
	var bass_notes := [110.0, 87.31, 130.81, 98.0]
	var chord_notes := [
		[220.0, 261.63, 329.63], [174.61, 220.0, 261.63],
		[261.63, 329.63, 392.0], [196.0, 246.94, 293.66],
	]
	for i in count:
		var t := float(i) / float(rate)
		var beat_pos := t / beat
		var bar := int(beat_pos / beats_per_bar) % bars
		var chord: Array = chord_notes[bar % 4]
		var bass: float = float(bass_notes[bar % 4])
		var v := 0.0
		# Bass pulse on each beat.
		var beat_phase := fmod(beat_pos, 1.0)
		v += sin(TAU * bass * t) * 0.20 * exp(-beat_phase * 4.0)
		v += sin(TAU * bass * 2.0 * t) * 0.05 * exp(-beat_phase * 6.0)
		# Arpeggio on eighth notes.
		var eighth := int(beat_pos * 2.0)
		var arp_note: float = chord[eighth % chord.size()] * (2.0 if eighth % 8 >= 4 else 1.0)
		var arp_phase := fmod(beat_pos * 2.0, 1.0)
		v += sin(TAU * arp_note * t) * 0.075 * exp(-arp_phase * 3.0)
		# Kick.
		var kick_phase := fmod(beat_pos, 1.0)
		if kick_phase < 0.18:
			v += sin(TAU * (120.0 - kick_phase * 500.0) * t) * 0.22 * (1.0 - kick_phase / 0.18)
		# Hat on off-beats.
		var off := fmod(beat_pos, 0.5)
		var off_idx := int(beat_pos * 2.0)
		if off_idx % 2 == 1 and off < 0.06:
			v += randf_range(-0.03, 0.03) * (1.0 - off / 0.06)
		# Soft pad.
		for note in chord:
			v += sin(TAU * note * t) * 0.018
		samples[i] = clampf(v * 0.9, -1.0, 1.0)
		# Smooth the loop seam with a tiny fade at both ends.
		if i < 48:
			samples[i] *= float(i) / 48.0
		elif i > count - 49:
			samples[i] *= float(count - 1 - i) / 48.0
	return _wav_from(samples, true)

## Builds the music playlist from MUSIC_PATHS, falling back to the generated
## loop if no bundled tracks are found. Single tracks loop directly; multiple
## tracks disable per-track looping so `finished` cycles through the playlist.
func _build_music_playlist() -> void:
	_music_tracks.clear()
	for path in MUSIC_PATHS:
		if ResourceLoader.exists(path):
			var song: AudioStream = load(path)
			if song != null:
				_music_tracks.append(song)
	if _music_tracks.is_empty():
		_music_tracks.append(_build_music())
	var should_loop := _music_tracks.size() == 1
	for song in _music_tracks:
		if song is AudioStreamMP3:
			(song as AudioStreamMP3).loop = should_loop
		elif song is AudioStreamOggVorbis:
			(song as AudioStreamOggVorbis).loop = should_loop
