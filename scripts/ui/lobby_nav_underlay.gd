extends Control
## Compact-mode underlay: a full-row Control behind the four tab Buttons that
## paints their pills. It lives in its own file so the lobby can attach it as
## a script (inner-class GDScript instances cannot be attached).
var owner_script: Node = null

func _draw() -> void:
	if owner_script != null:
		owner_script.call("_draw_compact_underlay", self)
