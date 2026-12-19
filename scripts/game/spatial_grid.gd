class_name SpatialGrid
extends RefCounted
## Lightweight uniform grid used for every "find nearby" query in the game.
## Game rebuilds it on a timer; bullets/zombies query it instead of scanning
## the full zombie list every frame.

var cell_size: float
var cells: Dictionary = {}
var _scratch: Array = []

func _init(size: float = 128.0) -> void:
	cell_size = size

func clear() -> void:
	cells.clear()

func add(obj, pos: Vector2) -> void:
	var key := Vector2i(floori(pos.x / cell_size), floori(pos.y / cell_size))
	if not cells.has(key):
		cells[key] = []
	cells[key].append(obj)

func rebuild(objects: Array) -> void:
	clear()
	for obj in objects:
		if obj == null:
			continue
		if not is_instance_valid(obj):
			continue
		if "alive" in obj and not obj.alive:
			continue
		if "hidden_entity" in obj and obj.hidden_entity:
			continue
		add(obj, obj.global_position)

## Fills `out` (cleared first) and returns it. Hot paths reuse one array so a
## burst of explosions does not allocate a new Array for every blast.
## Entries are NOT validity-checked: the grid is rebuilt often enough and every
## caller filters dead targets itself, which keeps this loop Variant-cheap.
func query_circle_into(center: Vector2, radius: float, out: Array) -> Array:
	out.clear()
	var r2 := radius * radius
	var cs := cell_size
	var min_x := floori((center.x - radius) / cs)
	var max_x := floori((center.x + radius) / cs)
	var min_y := floori((center.y - radius) / cs)
	var max_y := floori((center.y + radius) / cs)
	for cx in range(min_x, max_x + 1):
		for cy in range(min_y, max_y + 1):
			var bucket = cells.get(Vector2i(cx, cy))
			if bucket == null:
				continue
			for obj in bucket:
				if obj == null or not is_instance_valid(obj):
					continue
				if obj.global_position.distance_squared_to(center) <= r2:
					out.append(obj)
	return out

func query_circle(center: Vector2, radius: float) -> Array:
	var out: Array = []
	return query_circle_into(center, radius, out)

func nearest(center: Vector2, radius: float, exclude: Array = []) -> Node2D:
	var best: Node2D = null
	var best_d := radius * radius
	var candidates := query_circle_into(center, radius, _scratch)
	for obj in candidates:
		if obj in exclude:
			continue
		var d: float = obj.global_position.distance_squared_to(center)
		if d < best_d:
			best_d = d
			best = obj
	return best
