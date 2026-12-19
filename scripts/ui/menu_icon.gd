extends Control
## Small procedural icon used inside the main-menu action cards. Kept as a child
## Control so it draws above the Button's stylebox.

var icon_name := "star"
var icon_color := Color.WHITE
var icon_radius := 8.0
var show_disc := true

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var c := size * 0.5
	if show_disc:
		draw_circle(c, minf(size.x, size.y) * 0.5, Color(icon_color.r, icon_color.g, icon_color.b, 0.11))
		draw_arc(c, minf(size.x, size.y) * 0.47, 0.0, TAU, 28,
			Color(icon_color.r, icon_color.g, icon_color.b, 0.30), 1.0)
	UiKit.draw_icon(self, c, icon_radius, icon_color, icon_name)
