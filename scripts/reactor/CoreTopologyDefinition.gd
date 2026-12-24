class_name CoreTopologyDefinition
extends Resource
## Data-driven 2D core grid topology supporting non-square masked core boundaries.

enum CellType {
	INVALID = 0,
	VALID_SLOT = 1,
}

@export var topology_id: StringName = &"square_5x5_cruciform"
@export var geometry_kind: StringName = &"SQUARE_GRID" ## Extensible for future HEX_GRID
@export_range(1, 25, 1) var rows: int = 5
@export_range(1, 25, 1) var cols: int = 5
@export_range(0.2, 3.0, 0.01) var slot_pitch: float = 0.56
@export var cell_mask: PackedInt32Array = PackedInt32Array()

var _cached_valid_coords: Array[Vector2i] = []
var _cache_mask_hash: int = -1
var _cache_rows: int = -1
var _cache_cols: int = -1


func is_in_bounds(coord: Vector2i) -> bool:
	return coord.x >= 0 and coord.x < cols and coord.y >= 0 and coord.y < rows


func is_valid_slot(coord: Vector2i) -> bool:
	if not is_in_bounds(coord):
		return false
	var idx := coord.y * cols + coord.x
	if idx < 0 or idx >= cell_mask.size():
		return false
	return cell_mask[idx] == CellType.VALID_SLOT


func get_valid_coords() -> Array[Vector2i]:
	var cur_hash := hash(cell_mask)
	if _cache_mask_hash != cur_hash or _cache_rows != rows or _cache_cols != cols:
		_cached_valid_coords.clear()
		for r in range(rows):
			for c in range(cols):
				var coord := Vector2i(c, r)
				if is_valid_slot(coord):
					_cached_valid_coords.append(coord)
		_cache_mask_hash = cur_hash
		_cache_rows = rows
		_cache_cols = cols
	return _cached_valid_coords.duplicate()


func get_valid_slot_count() -> int:
	var cur_hash := hash(cell_mask)
	if _cache_mask_hash != cur_hash or _cache_rows != rows or _cache_cols != cols:
		get_valid_coords()
	return _cached_valid_coords.size()


func get_slot_label(coord: Vector2i) -> String:
	if not is_in_bounds(coord):
		return "INVALID"
	var row_char := String.chr("A".unicode_at(0) + coord.y)
	return "%s%d" % [row_char, coord.x + 1]


func coord_to_local_position(coord: Vector2i, y_offset: float = 0.0) -> Vector3:
	var half_x := (float(cols) - 1.0) * 0.5
	var half_z := (float(rows) - 1.0) * 0.5
	return Vector3(
		(float(coord.x) - half_x) * slot_pitch,
		y_offset,
		(float(coord.y) - half_z) * slot_pitch
	)


func get_orthogonal_neighbors(coord: Vector2i) -> Array[Vector2i]:
	var neighbors: Array[Vector2i] = []
	const DIRS: Array[Vector2i] = [
		Vector2i(1, 0),
		Vector2i(-1, 0),
		Vector2i(0, 1),
		Vector2i(0, -1),
	]
	for d in DIRS:
		var n := coord + d
		if is_valid_slot(n):
			neighbors.append(n)
	return neighbors
