class_name SpatialHash2D
extends RefCounted
## Lightweight 2D uniform spatial hash grid to avoid O(N^2) target scanning and
## unit separation loops on mobile CPUs.

var cell_size: float = 3.0
var _buckets: Dictionary = {}


func _init(p_cell_size: float = 3.0) -> void:
	cell_size = maxf(0.5, p_cell_size)


func clear() -> void:
	_buckets.clear()


func insert(entity_id: int, pos: Vector2) -> void:
	var key: Vector2i = _world_to_bucket(pos)
	if not _buckets.has(key):
		var arr: Array[int] = []
		_buckets[key] = arr
	var bucket: Array = _buckets[key]
	bucket.append(entity_id)


func query_radius(center: Vector2, radius: float, out_ids: Array[int]) -> int:
	out_ids.clear()
	var min_bx: int = int(floor((center.x - radius) / cell_size))
	var max_bx: int = int(floor((center.x + radius) / cell_size))
	var min_by: int = int(floor((center.y - radius) / cell_size))
	var max_by: int = int(floor((center.y + radius) / cell_size))
	var checks: int = 0
	for by in range(min_by, max_by + 1):
		for bx in range(min_bx, max_bx + 1):
			var key := Vector2i(bx, by)
			if not _buckets.has(key):
				continue
			var bucket: Array = _buckets[key]
			for id_val in bucket:
				out_ids.append(int(id_val))
				checks += 1
	return checks


func _world_to_bucket(pos: Vector2) -> Vector2i:
	return Vector2i(int(floor(pos.x / cell_size)), int(floor(pos.y / cell_size)))
