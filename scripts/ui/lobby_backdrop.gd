extends Control
## LOBBY BACKDROP - the night outpost behind the v2.4 lobby poster.
##
## One cinematic procedurally-drawn scene: a three-stop sky gradient, a large
## frosted moon with a slow breathing halo, three parallax layers of spruce
## silhouettes, a broken arena gate (plus a watchtower) on the horizon, low
## drifting fog bands, a light dome over the central clearing and three depths
## of falling snow. In December one draped string-light garland runs along the
## top edge; the rest of the year the same composition is recoloured to a
## neutral "ember night" (warm charred sky, ruined skyline, drifting embers).
##
## Everything is cheap polygons and circles so it stays fast on school
## Chromebooks. With reduced motion on it paints one still frame and stops.

var t := 0.0
var _still := false
var _last_paint := -1.0
var _shown := false
var _vp := Vector2(1280, 720)
var _palette_cache: Dictionary = {}
var _compact := false

# Deterministic layout tables, generated once in _init().
var _snow: Array = []
var _embers: Array = []
var _stars: Array = []
var _trees: Array = []
var _fog: Array = []
var _bulbs: Array = []
var _gate_x := 0.66

## Test hooks: count draw() calls and the reduced-motion still-frame path.
var draw_calls := 0
var still_paints := 0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20241201
	# Three snow depths: far = tiny + slow, mid = medium, near = big + fast.
	for i in 42:
		var depth := i % 3
		var d: float = [0.18, 0.38, 0.70][depth]
		_snow.append({
			"x": rng.randf(), "y": rng.randf(), "depth": depth,
			"r": [0.9, 1.5, 2.6][depth] + rng.randf_range(-0.2, 0.3),
			"speed": d, "drift": rng.randf_range(-1.0, 1.0),
			"phase": rng.randf() * TAU, "alpha": [0.34, 0.50, 0.72][depth] * rng.randf_range(0.75, 1.0),
		})
	for i in 28:
		_embers.append({
			"x": rng.randf(), "y": rng.randf(), "r": rng.randf_range(0.8, 2.2),
			"speed": rng.randf_range(0.025, 0.075), "phase": rng.randf() * TAU,
			"drift": rng.randf_range(-1.0, 1.0), "alpha": rng.randf_range(0.28, 0.70),
		})
	for i in 30:
		_stars.append({
			"x": rng.randf(), "y": rng.randf_range(0.03, 0.46), "r": rng.randf_range(0.5, 1.3),
			"phase": rng.randf() * TAU, "alpha": rng.randf_range(0.22, 0.58),
		})
	# Spruce silhouettes: 3 depth layers, each a list of trees across the skyline.
	var specs := [
		{"step": 0.034, "h0": 0.10, "h1": 0.16, "w": 0.036, "base": 0.792, "sway": 1.0},
		{"step": 0.058, "h0": 0.17, "h1": 0.25, "w": 0.054, "base": 0.826, "sway": 2.2},
		{"step": 0.098, "h0": 0.26, "h1": 0.38, "w": 0.076, "base": 0.868, "sway": 3.6},
	]
	for li in 3:
		var sp: Dictionary = specs[li]
		var trees: Array = []
		var x := -0.02 + rng.randf() * 0.02
		var guard := 0
		while x < 1.03 and guard < 160:
			guard += 1
			if rng.randf() < 0.20:
				x += float(sp.step) * rng.randf_range(0.8, 1.6)
				continue
			var centre := clampf(absf(x - 0.48) / 0.5, 0.0, 1.0)
			var h := rng.randf_range(float(sp.h0), float(sp.h1)) * lerpf(0.72, 1.0, centre)
			trees.append({
				"x": x, "h": h, "w": float(sp.w) * rng.randf_range(0.85, 1.2),
				"tilt": rng.randf_range(-0.05, 0.05), "phase": rng.randf() * TAU,
			})
			x += float(sp.step) * rng.randf_range(0.6, 1.25)
		_trees.append({"base": float(sp.base), "sway": float(sp.sway), "trees": trees})
	for i in 5:
		_fog.append({
			"y": 0.705 + i * 0.044, "h": 0.034 + 0.007 * (i % 2),
			"phase": rng.randf() * TAU, "speed": 0.028 + i * 0.006, "alpha": 0.050 + 0.016 * (i % 3),
		})
	for i in 24:
		_bulbs.append({"x": (float(i) + 0.5) / 24.0, "phase": float(i) * 0.7, "tint": i % 3})

## ---------------------------------------------------------------------------
## FRAME LOOP
## ---------------------------------------------------------------------------
func _process(delta: float) -> void:
	if not _shown:
		return
	var motion := not GameState.reduced_motion() and not UiKit.low_fx
	if not motion:
		# Reduced motion: paint exactly one still frame, then idle.
		if not _still:
			_still = true
			_last_paint = -1.0
			queue_redraw()
		return
	if _still:
		_still = false
	t = fmod(t + delta, 3600.0)
	# ~30 fps idle cap: the scene only needs a new frame twice a house beat.
	if _last_paint < 0.0 or t - _last_paint >= 1.0 / 30.0 - 0.0005:
		_last_paint = t
		queue_redraw()

## Repaint immediately (resize, palette change, capture).
func refresh() -> void:
	_last_paint = -1.0
	if _shown:
		queue_redraw()

## The lobby hands over the design-space viewport each layout pass; the
## backdrop paints in those units (its own size may still be settling).
func set_viewport_size(v: Vector2) -> void:
	if v.x > 1.0 and v.y > 1.0 and v != _vp:
		_vp = v
		refresh()

## Small glassy screens drop the watchtower and thin the snow bands.
func set_compact(compact_now: bool) -> void:
	_compact = compact_now
	if _shown:
		refresh()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		var s := size
		if s.x > 1.0 and s.y > 1.0 and s != _vp:
			_vp = s
			refresh()
	elif what == NOTIFICATION_VISIBILITY_CHANGED:
		_shown = is_visible_in_tree()
		if _shown:
			refresh()
		else:
			# Hidden backdrop: go quiet; the still flag resets on show so the
			# reduced-motion path paints exactly one frame.
			_still = false

## ---------------------------------------------------------------------------
## PALETTE - Winterfest in season, neutral "ember night" the rest of the year.
## ---------------------------------------------------------------------------
func _palette(seasonal: bool) -> Dictionary:
	if _palette_cache.has(seasonal):
		return _palette_cache[seasonal]
	var p: Dictionary
	if seasonal:
		p = {
			"sky_top": Color("#040b12"), "sky_mid": Color("#07161c"), "sky_bot": Color("#0e2821"),
			"moon": Color("#eef8ff"), "moon_halo": Color("#9fd8ff"),
			"star": Color("#d8eeff"),
			"hill": Color("#06131a"),
			"layer_cols": [Color("#0b2422"), Color("#071917"), Color("#05110f")],
			"gate": Color("#020807"), "gate_rim": Color("#3b6f7c"), "gate_light": Color("#ffd88a"),
			"fog": Color("#9fd2c8"),
			"hearth": Color("#f0a246"),
			"particle": Color("#f3f9ff"), "particle_hi": Color("#ffffff"),
			"snow_cap": Color("#d7ebf7"),
			"garland": true,
		}
	else:
		p = {
			"sky_top": Color("#120b0b"), "sky_mid": Color("#1f1210"), "sky_bot": Color("#341c14"),
			"moon": Color("#ffd9ad"), "moon_halo": Color("#ff914d"),
			"star": Color("#ffd5b0"),
			"hill": Color("#1a0f0d"),
			"layer_cols": [Color("#2a1611"), Color("#1c0e0c"), Color("#110808")],
			"gate": Color("#070404"), "gate_rim": Color("#c26a3a"), "gate_light": Color("#ffae55"),
			"fog": Color("#d9956a"),
			"hearth": Color("#ff7a3a"),
			"particle": Color("#ffb36b"), "particle_hi": Color("#fff0c8"),
			"snow_cap": Color("#ffb36b"),
			"garland": false,
		}
	_palette_cache[seasonal] = p
	return p

## ---------------------------------------------------------------------------
## DRAW
## ---------------------------------------------------------------------------
func _draw() -> void:
	draw_calls += 1
	var vp := _vp if _vp != Vector2.ZERO else size
	if vp.x < 2.0 or vp.y < 2.0:
		return
	var seasonal: bool = Seasonal.is_active()
	var pal := _palette(seasonal)
	var motion := (not GameState.reduced_motion()) and (not UiKit.low_fx)
	if not motion:
		if _still:
			still_paints += 1
		# The still frame sits at a fixed, pleasant moment of the loop.
		t = 0.0
	_last_paint = t
	var tt := t if motion else 4.2
	var moon_pos := Vector2(vp.x * 0.67, vp.y * 0.25)
	var moon_r := clampf(vp.y * 0.085, 42.0, 100.0)
	_gate_x = 0.70

	# 1. Sky: three-stop vertical gradient.
	var sky_rect := Rect2(0, 0, vp.x, vp.y * 0.82)
	UiKit.draw_grad(self, sky_rect, pal.sky_top, pal.sky_bot, Color.TRANSPARENT, 0, 0, 0.0)
	draw_rect(Rect2(0, vp.y * 0.30, vp.x, vp.y * 0.18), UiKit.fade(pal.sky_mid, 0.42))
	# 2. Stars.
	for s in _stars:
		var tw: float = 0.72 + 0.28 * sin(tt * 0.9 + float(s.phase))
		draw_circle(Vector2(float(s.x) * vp.x, float(s.y) * vp.y), float(s.r), UiKit.fade(pal.star, float(s.alpha) * tw))
	# 3. Moon: breathing halo, frosted disc, craters, icy terminator.
	var breath: float = 0.5 + 0.5 * sin(tt * 0.62)
	for i in 4:
		draw_circle(moon_pos, moon_r * (2.10 - i * 0.24), UiKit.fade(pal.moon_halo, (0.026 + 0.022 * breath) * (1.0 + i * 0.35)))
	draw_circle(moon_pos, moon_r, UiKit.fade(pal.moon, 0.56 + 0.14 * breath))
	draw_circle(moon_pos + Vector2(-moon_r * 0.16, -moon_r * 0.12), moon_r * 0.82, pal.moon)
	draw_circle(moon_pos + Vector2(moon_r * 0.28, moon_r * 0.22), moon_r * 0.19, UiKit.fade(pal.moon_halo, 0.35))
	draw_circle(moon_pos + Vector2(-moon_r * 0.34, moon_r * 0.26), moon_r * 0.12, UiKit.fade(pal.moon_halo, 0.30))
	draw_circle(moon_pos + Vector2(moon_r * 0.05, -moon_r * 0.36), moon_r * 0.09, UiKit.fade(pal.moon_halo, 0.28))
	draw_arc(moon_pos + Vector2(moon_r * 0.42, -moon_r * 0.10), moon_r * 0.72, 0.5, 2.35, 20, UiKit.fade(pal.moon_halo, 0.36), maxf(1.5, moon_r * 0.035), true)

	# 4. Horizon hills.
	var hill_y := vp.y * 0.792
	draw_colored_polygon(PackedVector2Array([Vector2(0, hill_y + 14), Vector2(vp.x * 0.18, hill_y - 8),
		Vector2(vp.x * 0.42, hill_y + 6), Vector2(vp.x * 0.66, hill_y - 12),
		Vector2(vp.x * 0.86, hill_y + 4), Vector2(vp.x, hill_y - 6), Vector2(vp.x, vp.y), Vector2(0, vp.y)]), pal.hill)

	# 5. Horizon landmark: the broken arena gate (+ watchtower), or the ruined
	#    city out of season.
	var gate_base := vp.y * 0.80
	if seasonal:
		_draw_arena_gate(Vector2(vp.x * _gate_x, gate_base), pal, tt, motion)
		_draw_watchtower(Vector2(vp.x * 0.845, gate_base), pal)
	else:
		_draw_ruined_city(Vector2(vp.x * _gate_x, gate_base), pal)
		_draw_arena_gate(Vector2(vp.x * 0.875, gate_base + 2.0), pal, tt, motion)

	# 6. Three parallax layers of spruce, each swaying a little more than the last.
	for li in _trees.size():
		var layer: Dictionary = _trees[li]
		var col: Color = pal.layer_cols[li]
		var sway_amt: float = float(layer.sway)
		for tr in layer.trees:
			var tx: float = float(tr.x) * vp.x + sin(tt * 0.7 + float(tr.phase)) * sway_amt
			var h: float = float(tr.h) * vp.y
			var w: float = float(tr.w) * vp.x * 0.5 + 10.0
			var base := float(layer.base) * vp.y + li * 9.0
			_draw_spruce(Vector2(tx, base), h, w, float(tr.tilt), col)
			if li == 0 and seasonal:
				draw_line(Vector2(tx, base - h * 0.92), Vector2(tx + h * 0.045, base - h * 0.70), UiKit.fade(pal.snow_cap, 0.42), 1.5)

	# 7. Low drifting fog bands.
	for f in _fog:
		var fy: float = float(f.y) * vp.y
		var fh: float = float(f.h) * vp.y
		var shift: float = sin(tt * float(f.speed) + float(f.phase)) * 0.06 * vp.x
		var a: float = float(f.alpha) * (1.0 + 0.35 * sin(tt * 0.4 + float(f.phase)))
		var cx0 := _wrap(shift + float(f.y) * 1.9 * vp.x, vp.x)
		draw_circle(Vector2(cx0, fy), fh, UiKit.fade(pal.fog, a * 0.55))
		draw_circle(Vector2(_wrap(cx0 + vp.x * 0.28, vp.x), fy + 4.0), fh * 0.8, UiKit.fade(pal.fog, a * 0.40))
		draw_circle(Vector2(_wrap(cx0 + vp.x * 0.55, vp.x), fy - 2.0), fh * 0.9, UiKit.fade(pal.fog, a * 0.36))

	# 8. Light dome over the central clearing + warm hearth wash at the bottom.
	var dome := Vector2(vp.x * 0.50, vp.y * 0.88)
	for i in 4:
		draw_circle(dome, vp.x * (0.16 + i * 0.07), UiKit.fade(pal.moon_halo, 0.012 + i * 0.004))
	UiKit.draw_grad(self, Rect2(0, vp.y * 0.82, vp.x, vp.y * 0.18), Color(0, 0, 0, 0.0), Color(0, 0, 0, 0.42), Color.TRANSPARENT, 0, 0, 0.0)
	for i in 4:
		draw_rect(Rect2(0, vp.y - 72.0 + i * 18.0, vp.x, 18.0), UiKit.fade(pal.hearth, 0.014 + i * 0.007))

	# 9. Particles: three-depth snow or rising embers.
	if seasonal:
		_draw_snow(vp, pal, tt)
	else:
		_draw_embers(vp, pal, tt)

	# 10. One draped string-light garland along the top edge (December only).
	if bool(pal.garland):
		_draw_garland(vp, tt, motion)

	# 11. Vignette and the bars under the top bar / footer so chrome reads.
	UiKit.draw_vignette(self, vp, 1.25)
	draw_rect(Rect2(0, 0, vp.x, 58), Color(0, 0, 0, 0.12))

func _wrap(x: float, w: float) -> float:
	return fposmod(x, w + 240.0) - 120.0

func _draw_spruce(base: Vector2, h: float, w: float, tilt: float, col: Color) -> void:
	var top := base + Vector2(tilt * h, -h)
	var trunk_w := maxf(2.0, w * 0.09)
	draw_rect(Rect2(base.x - trunk_w, base.y - h * 0.16, trunk_w * 2.0, h * 0.16), col)
	for tier in 3:
		var k := float(tier) / 3.0
		var yb := base.y - h * (0.14 + k * 0.62)
		var yt := base.y - h * (0.56 + k * 0.44)
		var hw := w * (1.0 - k * 0.30) * 0.5
		var tx := top.x + (base.x - top.x) * (0.2 + k * 0.55)
		draw_colored_polygon(PackedVector2Array([
			Vector2(tx, yt), Vector2(base.x + hw, yb), Vector2(base.x + hw * 0.35, yb - 2.0),
			Vector2(base.x, yb + 3.0), Vector2(base.x - hw * 0.35, yb - 2.0), Vector2(base.x - hw, yb),
		]), col)

func _draw_arena_gate(at: Vector2, pal: Dictionary, tt: float, motion: bool) -> void:
	# A broken stone arch: two pillars, snapped lintel pieces and a gate mouth
	# that glows ember / frost from inside.
	var col: Color = pal.gate
	var rim: Color = pal.gate_rim
	var light: Color = pal.gate_light
	var pillar_w := 18.0
	var pillar_h := 92.0
	var arch_h := 132.0
	var half := 44.0
	draw_rect(Rect2(at.x - half - pillar_w, at.y - pillar_h, pillar_w, pillar_h), col)
	draw_rect(Rect2(at.x + half, at.y - pillar_h * 0.72, pillar_w, pillar_h * 0.72), col)
	draw_colored_polygon(PackedVector2Array([
		Vector2(at.x - half - pillar_w - 4.0, at.y - pillar_h),
		Vector2(at.x - half + pillar_w * 0.4, at.y - arch_h + 10.0),
		Vector2(at.x - half + pillar_w * 0.8, at.y - pillar_h + 10.0),
		Vector2(at.x - half - pillar_w * 0.2, at.y - pillar_h + 18.0),
	]), col)
	draw_colored_polygon(PackedVector2Array([
		Vector2(at.x + half - pillar_w * 0.3, at.y - arch_h + 26.0),
		Vector2(at.x + half + pillar_w + 4.0, at.y - pillar_h * 0.72 - 12.0),
		Vector2(at.x + half + pillar_w - 2.0, at.y - pillar_h * 0.72 + 2.0),
		Vector2(at.x + half - pillar_w * 0.1, at.y - arch_h + 34.0),
	]), col)
	var mouth_c := Vector2(at.x, at.y - pillar_h * 0.55)
	draw_colored_polygon(PackedVector2Array([
		mouth_c + Vector2(-half + 2.0, pillar_h * 0.55), mouth_c + Vector2(-half + 8.0, -pillar_h * 0.30),
		mouth_c + Vector2(0, -pillar_h * 0.46), mouth_c + Vector2(half - 8.0, -pillar_h * 0.26),
		mouth_c + Vector2(half - 2.0, pillar_h * 0.55),
	]), col)
	var pulse: float = (0.70 + 0.30 * sin(tt * 1.3)) if motion else 0.85
	var glow_c := mouth_c + Vector2(0, pillar_h * 0.06)
	draw_circle(glow_c, 26.0, UiKit.fade(light, 0.16 * pulse))
	draw_circle(glow_c, 13.0, UiKit.fade(light, 0.34 * pulse))
	draw_circle(glow_c, 5.0, UiKit.fade(light, 0.70 * pulse))
	draw_line(Vector2(at.x - half - pillar_w, at.y - pillar_h), Vector2(at.x - half - pillar_w, at.y), rim, 1.2)
	draw_line(Vector2(at.x + half + pillar_w, at.y - pillar_h * 0.72), Vector2(at.x + half + pillar_w, at.y), UiKit.fade(rim, 0.6), 1.0)
	for k in 4:
		var rx := at.x - half + k * (half * 0.62) + 6.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(rx, at.y), Vector2(rx + 8.0, at.y - 9.0 - (k % 2) * 4.0), Vector2(rx + 17.0, at.y),
		]), col)

func _draw_watchtower(at: Vector2, pal: Dictionary) -> void:
	var col: Color = pal.gate
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(-13, 0), at + Vector2(-8, -62), at + Vector2(8, -62), at + Vector2(13, 0),
	]), col)
	draw_rect(Rect2(at.x - 11, at.y - 78, 22, 16), col)
	draw_colored_polygon(PackedVector2Array([
		at + Vector2(-14, -78), at + Vector2(1, -93), at + Vector2(14, -78),
	]), col)
	draw_line(at + Vector2(2, -92), at + Vector2(7, -116), col, 2.0)
	draw_line(at + Vector2(4, -100), at + Vector2(-6, -106), col, 1.5)
	draw_line(at + Vector2(-8, -62), at + Vector2(-13, 0), pal.gate_rim, 1.0)
	draw_rect(Rect2(at.x - 2, at.y - 72, 4, 3), UiKit.fade(pal.gate_light, 0.75))

func _draw_ruined_city(at: Vector2, pal: Dictionary) -> void:
	var col: Color = pal.gate
	var rim: Color = pal.gate_rim
	var x := at.x - 110.0
	var heights := [26.0, 52.0, 34.0, 72.0, 44.0, 88.0, 58.0, 40.0, 66.0, 30.0, 48.0]
	for i in heights.size():
		var bh: float = float(heights[i])
		var bw := 18.0 + float((i * 7) % 9)
		var lean := float((i % 3) - 1) * 2.0
		var bx := x
		draw_colored_polygon(PackedVector2Array([
			Vector2(bx, at.y), Vector2(bx + lean, at.y - bh), Vector2(bx + bw * 0.45, at.y - bh + 6.0),
			Vector2(bx + bw * 0.7, at.y - bh + 2.0), Vector2(bx + bw, at.y - bh * 0.82), Vector2(bx + bw, at.y),
		]), col)
		for w in int(bh / 22.0):
			if (i + w) % 3 == 0:
				draw_rect(Rect2(bx + 5.0 + float(w % 2) * 7.0, at.y - bh + 12.0 + w * 14.0, 3.0, 4.0),
					UiKit.fade(pal.gate_light, 0.35 + 0.25 * sin(float(i + w))))
		draw_line(Vector2(bx, at.y - bh * 0.82), Vector2(bx, at.y), UiKit.fade(rim, 0.35), 1.0)
		x += bw + 4.0

func _draw_snow(vp: Vector2, pal: Dictionary, tt: float) -> void:
	for s in _snow:
		var speed: float = float(s.speed)
		var y: float = fposmod(float(s.y) + tt * 0.045 * speed, 1.0)
		var sway := sin(tt * (0.5 + speed) + float(s.phase)) * (14.0 + speed * 26.0)
		var x: float = fposmod(float(s.x) * (vp.x + 40.0) + sway + tt * 8.0 * speed, vp.x + 40.0) - 20.0
		var px := Vector2(x, y * vp.y)
		draw_circle(px, float(s.r), UiKit.fade(pal.particle, float(s.alpha) * (0.55 + speed * 0.55)))
		if int(s.depth) == 2:
			draw_circle(px + Vector2(-float(s.r) * 0.3, -float(s.r) * 0.3), float(s.r) * 0.45, UiKit.fade(pal.particle_hi, float(s.alpha)))
	draw_rect(Rect2(0, vp.y * 0.80, vp.x, 1.5), UiKit.fade(pal.snow_cap, 0.10))

func _draw_embers(vp: Vector2, pal: Dictionary, tt: float) -> void:
	for e in _embers:
		var speed: float = float(e.speed)
		var y: float = 1.0 - fposmod(float(e.y) + tt * speed, 1.0)
		var x: float = fposmod(float(e.x) * (vp.x + 40.0) + sin(tt * 0.9 + float(e.phase)) * 22.0 * float(e.drift), vp.x + 40.0) - 20.0
		var flick: float = 0.55 + 0.45 * sin(tt * 3.1 + float(e.phase))
		var px := Vector2(x, y * vp.y)
		draw_circle(px, float(e.r) * 2.2, UiKit.fade(pal.particle, float(e.alpha) * flick * 0.22))
		draw_circle(px, float(e.r), UiKit.fade(pal.particle_hi if int(e.r * 10.0) % 2 == 0 else pal.particle, float(e.alpha) * flick))

func _draw_garland(vp: Vector2, tt: float, motion: bool) -> void:
	# One draped catenary along the top edge: wire, three swags, bulbs.
	var segs := 48
	var prev := Vector2.ZERO
	for i in segs + 1:
		var p := _garland_point(float(i) / float(segs), vp.x)
		if i > 0:
			draw_line(prev, p, Color(0.03, 0.06, 0.09, 0.92), 2.0)
		prev = p
	var lights := [Color("#ff5a5f"), Color("#ffd166"), Color("#4ee0a2"), Color("#cfe9ff")]
	for b in _bulbs:
		var p := _garland_point(float(b.x), vp.x)
		var c: Color = lights[int(b.tint) % lights.size()]
		var sway := sin(tt * 1.3 + float(b.phase)) * 0.8 if motion else 0.0
		var pulse: float = (0.55 + 0.45 * sin(tt * 1.7 + float(b.phase))) if motion else 0.72
		draw_line(p, p + Vector2(sway, 5.0), Color(0.03, 0.05, 0.08, 0.95), 1.4)
		var bp := p + Vector2(sway, 7.0)
		draw_circle(bp, 6.5, UiKit.fade(c, 0.14 * pulse))
		draw_circle(bp, 3.0, UiKit.fade(c, 0.70 + 0.25 * pulse))
		draw_circle(bp + Vector2(-0.8, -0.8), 1.0, Color(1, 1, 1, 0.70))

func _garland_point(u: float, width: float) -> Vector2:
	var k := fposmod(u * 3.0, 1.0)
	return Vector2(u * width, 2.0 + sin(k * PI) * 22.0)
