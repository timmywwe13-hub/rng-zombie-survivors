extends Node2D
## DAMAGE NUMBER - pooled floating combat text. Crits are bigger and yellow.

signal expired(number)

var active := false
var text := ""
var color := Color.WHITE
var size := 18
var life := 0.0
var max_life := 0.8
var velocity := Vector2.ZERO
var crit := false
var redraw_clock := 0.0
var _width := 40.0

func _ready() -> void:
	z_index = 40
	set_process(false)

func setup(amount: float, pos: Vector2, is_crit: bool, tint: Color = Color.WHITE) -> void:
	active = true
	crit = is_crit
	var shown := int(round(amount)) if amount >= 10.0 else snappedf(amount, 0.1)
	text = str(shown)
	if is_crit:
		# v1.7 signal mode: a crit is bigger, gold AND worded, so the size and
		# the colour are never the only things telling the player it happened.
		text += "!" if not GameState.signal_mode() else " CRIT"
	color = Color("#ffd43b") if is_crit else tint
	size = 27 if is_crit else 18
	life = max_life
	global_position = pos + Vector2(randf_range(-8, 8), -8)
	velocity = Vector2(randf_range(-28, 28), -78.0 if is_crit else -58.0)
	_measure()
	visible = true
	redraw_clock = 0.0
	set_process(true)
	queue_redraw()

## Text width never changes for a pooled number, so measure it once here rather
## than asking the font for a string size on every redraw.
func _measure() -> void:
	var font := ThemeDB.fallback_font
	_width = maxf(40.0, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + 12.0)

func setup_text(p_text: String, pos: Vector2, tint: Color, font_size: int = 18) -> void:
	active = true
	text = p_text
	color = tint
	size = font_size
	life = max_life
	global_position = pos
	velocity = Vector2(randf_range(-14, 14), -48.0)
	_measure()
	visible = true
	redraw_clock = 0.0
	set_process(true)
	queue_redraw()

func _process(delta: float) -> void:
	if not active:
		return
	life -= delta
	global_position += velocity * delta
	velocity *= 0.96
	if life <= 0.0:
		active = false
		visible = false
		set_process(false)
		expired.emit(self)
		return
	redraw_clock += delta / maxf(0.01, Engine.time_scale)
	if redraw_clock >= Balance.DAMAGE_REDRAW_INTERVAL:
		redraw_clock = 0.0
		queue_redraw()

func _draw() -> void:
	var alpha := clampf(life / max_life, 0.0, 1.0)
	var col := Color(color.r, color.g, color.b, alpha)
	var outline := Color(0, 0, 0, alpha * 0.7)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(-_width * 0.5 + 1, 1), text, HORIZONTAL_ALIGNMENT_CENTER, _width, size, outline)
	draw_string(font, Vector2(-_width * 0.5, 0), text, HORIZONTAL_ALIGNMENT_CENTER, _width, size, col)
