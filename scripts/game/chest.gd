extends Node2D
## TREASURE CHEST - dropped by bosses and rare RNG. Walk over it to open a
## free card choice with boosted rarity odds.

signal opened

var game: Node = null
var t := 0.0
var picked := false
var redraw_clock := 0.0
var gift_skin := false

func _ready() -> void:
	z_index = 6
	set_physics_process(true)

func _physics_process(delta: float) -> void:
	if picked or not GameState.is_run_active():
		return
	t += delta
	if game == null or not is_instance_valid(game):
		return
	var player: Node2D = game.player
	if player == null or not is_instance_valid(player):
		return
	if global_position.distance_to(player.global_position) < 42.0:
		picked = true
		opened.emit()
		queue_free()
		return
	redraw_clock += delta / maxf(0.01, Engine.time_scale)
	if redraw_clock >= Balance.CHEST_REDRAW_INTERVAL:
		redraw_clock = 0.0
		queue_redraw()

func _draw() -> void:
	var bob := sin(t * 3.0) * 3.0
	var c := Vector2(0, bob)
	draw_circle(c + Vector2(0, 14), 22.0, Color(0, 0, 0, 0.30))
	if gift_skin:
		_draw_gift(c)
		return
	draw_circle(c, 30.0, Color(1.0, 0.78, 0.2, 0.08 + 0.04 * sin(t * 5.0)))
	# Chest body.
	draw_rect(Rect2(c + Vector2(-20, -8), Vector2(40, 26)), Color("#8a5a1f"))
	draw_rect(Rect2(c + Vector2(-20, -8), Vector2(40, 8)), Color("#b98232"))
	# Lid.
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-22, -8), c + Vector2(-16, -24), c + Vector2(16, -24),
		c + Vector2(22, -8),
	]), Color("#d4a017"))
	draw_line(c + Vector2(-22, -8), c + Vector2(22, -8), Color("#ffe066"), 2.0)
	# Lock + bands.
	draw_rect(Rect2(c + Vector2(-5, -4), Vector2(10, 12)), Color("#ffe066"))
	draw_rect(Rect2(c + Vector2(-3, 1), Vector2(6, 4)), Color("#5c3d0a"))
	draw_line(c + Vector2(-12, -8), c + Vector2(-12, 18), Color("#5c3d0a"), 2.0)
	draw_line(c + Vector2(12, -8), c + Vector2(12, 18), Color("#5c3d0a"), 2.0)
	# Sparkles.
	for i in 3:
		var a := t * 4.0 + TAU * float(i) / 3.0
		draw_circle(c + Vector2(cos(a), sin(a)) * 34.0, 2.0, Color(1.0, 0.95, 0.6, 0.7))

func _draw_gift(c: Vector2) -> void:
	var pulse := 0.5 + 0.5 * sin(t * 5.0)
	draw_circle(c, 34.0, Color(0.65, 0.92, 1.0, 0.06 + 0.04 * pulse))
	# Red parcel, green ribbon, gold bow.
	draw_rect(Rect2(c + Vector2(-21, -14), Vector2(42, 31)), Color("#c92a42"))
	draw_rect(Rect2(c + Vector2(-22, -10), Vector2(44, 7)), Color("#e63956"))
	draw_rect(Rect2(c + Vector2(-22, -14), Vector2(44, 3)), Color("#8f1d30"))
	draw_rect(Rect2(c + Vector2(-4, -14), Vector2(8, 31)), Color("#2f9e44"))
	draw_rect(Rect2(c + Vector2(-21, 1), Vector2(42, 7)), Color("#37b24d"))
	draw_rect(Rect2(c + Vector2(-2, -16), Vector2(4, 34)), Color("#ffd166"))
	# Bow loops.
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-1, -16), c + Vector2(-17, -27), c + Vector2(-14, -11),
	]), Color("#ffd166"))
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(1, -16), c + Vector2(17, -27), c + Vector2(14, -11),
	]), Color("#ffd166"))
	draw_circle(c + Vector2(0, -16), 3.6, Color("#fff3bf"))
	# Snow dust.
	for i in 4:
		var a := t * 1.8 + TAU * float(i) / 4.0
		draw_circle(c + Vector2(cos(a), sin(a) * 0.55) * 38.0, 1.8, Color(0.90, 0.98, 1.0, 0.65))
