extends RefCounted





const CAPACITY : int = 6
const VEHICLE_SOLID_MARGIN : float = 5.0
const VEHICLE_GRID_PADDING : float = 4.2
const VEHICLE_GRID_PADDING_SQ : float = 17.64
const Buildings = preload("res://scripts/environment_buildings_3d.gd")
const BUCKET_SIZE : float = 80.0
const COLUMNS : int = 30
const ROWS : int = 20
var blocks : Array[Dictionary] = []
var _buckets : Dictionary = {}
var _seen : PackedInt32Array = PackedInt32Array()
var _query_id : int = 0
var _occluders : Array[Dictionary] = []
var _solid_buckets : Dictionary = {}
var _height_sampler : Callable
var _vehicle_solids : Array[Dictionary] = []
var _vehicle_buckets : Dictionary = {}
var _building_to_block : Dictionary = {}


func configure(buildings : Array, cities : Array = [], height_sampler : Callable = Callable(), district_barrier : Callable = Callable()) -> void:
	blocks.clear()
	_buckets.clear()
	_occluders.clear()
	_solid_buckets.clear()
	_vehicle_solids.clear()
	_vehicle_buckets.clear()
	_building_to_block.clear()
	_height_sampler = height_sampler

	var house_records : Array[Dictionary] = []
	for index in range(buildings.size()):
		var building : Dictionary = buildings[index]
		var polygon : PackedVector2Array = building.get("polygon", PackedVector2Array())
		if polygon.size() < 3:
			var center : Vector2 = building.pos
			polygon = _rectangle(Rect2(center - Vector2(10, 8), Vector2(20, 16)))
		var b_bounds := _polygon_bounds(polygon)
		var base_h : float = float(height_sampler.call(Vector2(building.pos))) if height_sampler.is_valid() else 0.0
		var roof_height : float = base_h + Buildings.roof_height_for_plot(b_bounds.size * 0.1, int(building.get("layout_seed", index)))
		house_records.append({
			"id" : index,
			"pos" : Vector2(building.pos),
			"polygon" : polygon,
			"bounds" : b_bounds,
			"roof_height" : roof_height,
			"district" : str(building.get("district", "")),
			"zone_id" : str(building.get("zone_id", ""))
		})
	if buildings.is_empty():
		var auto_idx : int = 0
		for city_index in range(cities.size()):
			var rectangle : Rect2 = cities[city_index]
			var d_cols : int = maxi(1, ceili(rectangle.size.x / 92.0))
			var d_rows : int = maxi(1, ceili(rectangle.size.y / 84.0))
			var d_size : Vector2 = rectangle.size / Vector2(d_cols, d_rows)
			for dr in range(d_rows):
				for dc in range(d_cols):
					var district_rect := Rect2(rectangle.position + Vector2(dc, dr) * d_size, d_size)
					var d_name : String = "city_%d_%d_%d" % [city_index, dr, dc]
					for sr in range(2):
						for sc in range(2):
							var house_center : Vector2 = district_rect.position + Vector2((sc + 0.5) * 0.5, (sr + 0.5) * 0.5) * district_rect.size
							var house_rect := Rect2(house_center - Vector2(9.0, 8.0), Vector2(18.0, 16.0))
							var poly : PackedVector2Array = _rectangle(house_rect)
							var base_h : float = float(height_sampler.call(house_center)) if height_sampler.is_valid() else 0.0
							house_records.append({
								"id" : auto_idx,
								"pos" : house_center,
								"polygon" : poly,
								"bounds" : house_rect,
								"roof_height" : base_h + 1.8,
								"district" : d_name,
								"zone_id" : d_name
							})
							auto_idx += 1

	var groups : Array[Array] = _group_into_districts(house_records, district_barrier)
	for group in groups:
		var district_id : int = blocks.size()
		var member_ids : Array[int] = []
		var member_centers : Array[Vector2] = []
		var member_polygons : Array[PackedVector2Array] = []
		var center_sum : Vector2 = Vector2.ZERO
		var max_roof : float = 1.6
		for house in group:
			var bid : int = int(house.id)
			member_ids.append(bid)
			member_centers.append(Vector2(house.pos))
			member_polygons.append(house.polygon)
			_building_to_block[bid] = district_id
			center_sum += Vector2(house.pos)
			max_roof = maxf(max_roof, float(house.roof_height))
			_append_occluder(house.polygon, district_id, float(house.roof_height))
			var enlarged : Array[PackedVector2Array] = Geometry2D.offset_polygon(house.polygon, VEHICLE_SOLID_MARGIN, Geometry2D.JOIN_ROUND)
			for solid_poly in enlarged:
				if solid_poly.size() < 3 : continue
				var s_bounds : Rect2 = _polygon_bounds(solid_poly)
				_index_bounds(s_bounds, _vehicle_solids.size(), _vehicle_buckets)
				_vehicle_solids.append({"polygon" : solid_poly, "bounds" : s_bounds})
		var district_poly : PackedVector2Array = _build_district_polygon(group)
		var district_bounds : Rect2 = _polygon_bounds(district_poly)
		var centroid : Vector2 = center_sum / maxf(1.0, float(group.size()))
		var cap : int = clampi(maxi(4, group.size() + 1), 4, CAPACITY)
		_index_bounds(district_bounds, district_id, _buckets)
		blocks.append({
			"id" : district_id,
			"canonical_id" : district_id,
			"pos" : centroid,
			"polygon" : district_poly,
			"bounds" : district_bounds,
			"roof_height" : max_roof,
			"capacity" : cap,
			"member_buildings" : member_ids,
			"member_centers" : member_centers,
			"member_polygons" : member_polygons,
			"building_count" : member_ids.size()
		})
	_seen.resize(_occluders.size())
	_seen.fill(0)


static func _polygon_bounds(polygon : PackedVector2Array) -> Rect2:
	if polygon.is_empty() : return Rect2()
	var bounds := Rect2(polygon[0], Vector2.ZERO)
	for point in polygon : bounds = bounds.expand(point)
	return bounds


static func append_zone_buildings(point : Vector2, polygon : PackedVector2Array, angle : float, source_name : String, buildings_out : Array, cities_out : Array, urban_polygons_out : Array) -> void:
	var bounds : Rect2 = _polygon_bounds(polygon) if polygon.size() >= 3 else Rect2(point - Vector2(10, 8), Vector2(20, 16))
	urban_polygons_out.append(polygon)
	if polygon.size() < 3:
		buildings_out.append({"pos" : point, "angle" : angle, "polygon" : polygon, "source_name" : source_name, "zone_id" : source_name})
		cities_out.append(bounds)
		return
	var along : Vector2 = Vector2.from_angle(angle)
	var across : Vector2 = along.orthogonal()
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	var centroid := Vector2.ZERO
	for v in polygon : centroid += v
	centroid /= float(polygon.size())
	for v in polygon:
		var rel : Vector2 = v - centroid
		var local := Vector2(rel.dot(along), rel.dot(across))
		low = low.min(local)
		high = high.max(local)
	var span : Vector2 = high - low
	var nx : int = clampi(floori(span.x / 19.0), 1, 3)
	var ny : int = clampi(floori(span.y / 17.0), 1, 2)
	if nx * ny <= 1:
		buildings_out.append({"pos" : point, "angle" : angle, "polygon" : polygon, "source_name" : source_name, "zone_id" : source_name})
		cities_out.append(bounds)
		return
	var cell_size := Vector2(span.x / float(nx), span.y / float(ny))
	var half_size := Vector2(minf(cell_size.x * 0.42, 10.0), minf(cell_size.y * 0.42, 9.0))
	var placed : int = 0
	for ix in range(nx):
		for iy in range(ny):
			var local_center := Vector2(low.x + (ix + 0.5) * cell_size.x, low.y + (iy + 0.5) * cell_size.y)
			var sub_pos : Vector2 = centroid + along * local_center.x + across * local_center.y
			if not Geometry2D.is_point_in_polygon(sub_pos, polygon) : continue
			var sub_poly := PackedVector2Array([
				sub_pos - along * half_size.x - across * half_size.y,
				sub_pos + along * half_size.x - across * half_size.y,
				sub_pos + along * half_size.x + across * half_size.y,
				sub_pos - along * half_size.x + across * half_size.y
			])
			buildings_out.append({"pos" : sub_pos, "angle" : angle, "polygon" : sub_poly, "source_name" : "%s_%d_%d" % [source_name, ix, iy], "zone_id" : source_name})
			cities_out.append(_polygon_bounds(sub_poly))
			placed += 1
	if placed == 0:
		buildings_out.append({"pos" : point, "angle" : angle, "polygon" : polygon, "source_name" : source_name, "zone_id" : source_name})
		cities_out.append(bounds)


func _group_into_districts(houses : Array[Dictionary], barrier : Callable) -> Array[Array]:
	var result : Array[Array] = []
	var explicit_map : Dictionary = {}
	var ungrouped : Array[Dictionary] = []
	for house in houses:
		var d_key : String = str(house.get("district", ""))
		if not d_key.is_empty():
			if not explicit_map.has(d_key) : explicit_map[d_key] = []
			explicit_map[d_key].append(house)
		else :
			ungrouped.append(house)
	for key in explicit_map:
		var bucket : Array = explicit_map[key]
		if not bucket.is_empty() : result.append(bucket)
	if ungrouped.is_empty() : return result
	var count : int = ungrouped.size()
	var visited : Array[bool] = []
	visited.resize(count)
	visited.fill(false)
	for start in range(count):
		if visited[start] : continue
		visited[start] = true
		var cluster : Array = [ungrouped[start]]
		var origin_bounds : Rect2 = ungrouped[start].bounds
		var queue : Array[int] = [start]
		while not queue.is_empty() and cluster.size() < 6:
			var cur_idx : int = queue.pop_front()
			var cur : Dictionary = ungrouped[cur_idx]
			var cur_pos : Vector2 = Vector2(cur.pos)
			var cur_zone : String = str(cur.get("zone_id", ""))
			for other_idx in range(count):
				if visited[other_idx] or cluster.size() >= 6 : continue
				var other : Dictionary = ungrouped[other_idx]
				var same_zone : bool = not cur_zone.is_empty() and cur_zone == str(other.get("zone_id", ""))
				if not same_zone:
					if cur_pos.distance_squared_to(Vector2(other.pos)) > 4624.0 : continue
					var next_bounds : Rect2 = origin_bounds.merge(other.bounds)
					if maxf(next_bounds.size.x, next_bounds.size.y) > 108.0 : continue
					if barrier.is_valid() and bool(barrier.call(cur_pos, Vector2(other.pos))) : continue
				visited[other_idx] = true
				origin_bounds = origin_bounds.merge(other.bounds)
				cluster.append(other)
				queue.append(other_idx)
		result.append(cluster)
	return result


func _build_district_polygon(group : Array) -> PackedVector2Array:
	if group.size() == 1:
		var expanded : Array[PackedVector2Array] = Geometry2D.offset_polygon(group[0].polygon, 3.0, Geometry2D.JOIN_ROUND)
		return expanded[0] if not expanded.is_empty() else group[0].polygon
	var pieces : Array[PackedVector2Array] = []
	for house in group:
		var exp_list : Array[PackedVector2Array] = Geometry2D.offset_polygon(house.polygon, 3.5, Geometry2D.JOIN_ROUND)
		pieces.append(exp_list[0] if not exp_list.is_empty() else house.polygon)
	var connected : Array[bool] = []
	connected.resize(group.size())
	connected.fill(false)
	connected[0] = true
	for _step in range(group.size() - 1):
		var best_a : int = -1
		var best_b : int = -1
		var best_d : float = INF
		for a in range(group.size()):
			if not connected[a] : continue
			for b in range(group.size()):
				if connected[b] : continue
				var d : float = Vector2(group[a].pos).distance_squared_to(Vector2(group[b].pos))
				if d < best_d:
					best_d = d
					best_a = a
					best_b = b
		if best_b < 0 : break
		connected[best_b] = true
		var p_a : Vector2 = Vector2(group[best_a].pos)
		var p_b : Vector2 = Vector2(group[best_b].pos)
		var dir : Vector2 = (p_b - p_a).normalized()
		if dir.length_squared() > 0.1:
			var perp : Vector2 = dir.orthogonal() * 6.0
			pieces.append(PackedVector2Array([p_a - perp, p_b - perp, p_b + perp, p_a + perp]))
	var merged : PackedVector2Array = pieces[0]
	for idx in range(1, pieces.size()):
		var combined : Array[PackedVector2Array] = Geometry2D.merge_polygons(merged, pieces[idx])
		if combined.size() == 1:
			merged = combined[0]
		elif combined.size() > 1:
			var points : PackedVector2Array = PackedVector2Array()
			for poly in combined : points.append_array(poly)
			merged = Geometry2D.convex_hull(points)
	if merged.size() >= 3 : return merged
	var all_pts := PackedVector2Array()
	for house in group : all_pts.append_array(house.polygon)
	return Geometry2D.convex_hull(all_pts)


func _rectangle(bounds : Rect2) -> PackedVector2Array:
	return PackedVector2Array([bounds.position, bounds.position + Vector2(bounds.size.x, 0), bounds.end, bounds.position + Vector2(0, bounds.size.y)])


func _append_block(polygon : PackedVector2Array, center : Vector2, height_sampler : Callable) -> void:
	var bounds := Rect2(polygon[0], Vector2.ZERO)
	for point in polygon:
		bounds = bounds.expand(point)
	var base_height : float = float(height_sampler.call(center)) if height_sampler.is_valid() else 0.0
	var block : Dictionary = {"id" : blocks.size(), "canonical_id" : blocks.size(), "pos" : center, "source_pos" : center, "polygon" : polygon, "source_polygon" : polygon, "bounds" : bounds, "source_bounds" : bounds, "capacity" : CAPACITY, "roof_height" : base_height + 2.2}
	blocks.append(block)
	_index_bounds(bounds, int(block.id), _buckets)


func _index_bounds(bounds : Rect2, id : int, buckets : Dictionary) -> void:
	var first : Vector2i = _cell(bounds.position)
	var last : Vector2i = _cell(bounds.end)
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			var key : int = y * COLUMNS + x
			if not buckets.has(key):
				buckets[key] = []
			if not id in buckets[key]:
				buckets[key].append(id)


func _configure_compounds(buildings : Array, height_sampler : Callable) -> void:
	var placements : Array = []
	for index in range(buildings.size()):
		var building : Dictionary = buildings[index]
		var angle : float = float(building.get("angle", 0.0))
		var along : Vector2 = Vector2.from_angle(angle)
		var across : Vector2 = along.orthogonal()
		var low := Vector2(INF, INF)
		var high := Vector2(-INF, -INF)
		for point in blocks[index].source_polygon:
			var local := Vector2(Vector2(point).dot(across), Vector2(point).dot(along))
			low = low.min(local)
			high = high.max(local)
		var dimensions : Vector2 = (high - low) * 0.1
		if building.get("polygon", PackedVector2Array()).size() < 3:
			dimensions = Vector2(1.1, 2.0)
		var position : Vector2 = building.pos
		var placement : Dictionary = {"id" : index, "seed" : index, "position" : Vector3(position.x * 0.1, 0.0, position.y * 0.1), "dimensions" : dimensions, "rotation" : -angle - PI * 0.5}
		placement["seed"] = int(building.get("layout_seed", index))
		for key in ["building_kind", "style", "density", "storeys"]:
			if building.has(key) : placement[key] = building[key]
		placements.append(placement)
	_height_sampler = height_sampler
	var plan : Dictionary = Buildings.plan_placements(placements, _planning_height if height_sampler.is_valid() else Callable())
	_height_sampler = Callable()
	for id in plan.aliases:
		blocks[id]["canonical_id"] = int(plan.aliases[id])
	for house in plan.houses:
		var id : int = int(house.id)
		var outline := PackedVector2Array()
		for source_id in house.alias_ids:
			outline.append_array(blocks[source_id].source_polygon)
		var polygon : PackedVector2Array = Geometry2D.convex_hull(outline)
		var bounds := Rect2(polygon[0], Vector2.ZERO)
		for point in polygon:
			bounds = bounds.expand(point)
		blocks[id]["polygon"] = polygon
		blocks[id]["bounds"] = bounds
		blocks[id]["pos"] = Vector2(house.position.x, house.position.z) / 0.1
		blocks[id]["roof_height"] = float(house.bounds.end.y)
		blocks[id]["alias_ids"] = house.alias_ids.duplicate()
		_index_bounds(bounds, id, _buckets)
		for module in house.modules:
			var footprint := PackedVector2Array()
			for point in module.footprint:
				footprint.append(Vector2(point) / 0.1)
			if module == house.modules[0]:
				blocks[id]["garrison_polygon"] = footprint
			_append_occluder(footprint, id, float(module.position.y) + float(module.roof_height))


func _planning_height(world_point : Vector2) -> float:
	return float(_height_sampler.call(world_point / 0.1))


func _append_occluder(polygon : PackedVector2Array, owner : int, height : float) -> void:
	var bounds := Rect2(polygon[0], Vector2.ZERO)
	for point in polygon:
		bounds = bounds.expand(point)
	_index_bounds(bounds, _occluders.size(), _solid_buckets)
	_occluders.append({"polygon" : polygon, "bounds" : bounds, "owner" : owner, "roof_height" : height})


func canonical_id(id : int) -> int:
	return int(blocks[id].canonical_id) if id >= 0 and id < blocks.size() else -1


func block_for_building(building_id : int) -> int:
	return int(_building_to_block.get(building_id, -1))


func vehicle_blocked(point : Vector2, clearance : float = VEHICLE_SOLID_MARGIN) -> bool:
	var padding : float = maxf(0.0, clearance - VEHICLE_SOLID_MARGIN)
	var first : Vector2i = _cell(point - Vector2.ONE * padding)
	var last : Vector2i = _cell(point + Vector2.ONE * padding)
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			for id in _vehicle_buckets.get(y * COLUMNS + x, []):
				var solid : Dictionary = _vehicle_solids[id]
				if contains(solid, point) : return true
				if padding <= 0.0 or not Rect2(solid.bounds).grow(padding).has_point(point) : continue
				var polygon : PackedVector2Array = solid.polygon
				for edge in range(polygon.size()):
					if point.distance_squared_to(Geometry2D.get_closest_point_to_segment(point, polygon[edge], polygon[(edge + 1) % polygon.size()])) < padding * padding:
						return true
	return false


func vehicle_grid_blocked(point : Vector2, clearance : float = VEHICLE_SOLID_MARGIN) -> bool:
	return vehicle_blocked(point, clearance + VEHICLE_GRID_PADDING)


func _containing_solid_ids(point : Vector2, clearance : float = VEHICLE_SOLID_MARGIN) -> Array[int]:
	var ids : Array[int] = []
	var padding : float = maxf(0.0, clearance - VEHICLE_SOLID_MARGIN)
	var first : Vector2i = _cell(point - Vector2.ONE * padding)
	var last : Vector2i = _cell(point + Vector2.ONE * padding)
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			for id in _vehicle_buckets.get(y * COLUMNS + x, []):
				if not ids.has(int(id)) and (contains(_vehicle_solids[id], point) or _solid_depth(point, int(id), padding) > 0.0):
					ids.append(int(id))
	return ids


func _solid_depth(point : Vector2, id : int, padding : float) -> float:
	var solid : Dictionary = _vehicle_solids[id]
	if not Rect2(solid.bounds).grow(padding + 0.01).has_point(point) : return 0.0
	var polygon : PackedVector2Array = solid.polygon
	var min_edge : float = INF
	for edge in range(polygon.size()):
		var closest : Vector2 = Geometry2D.get_closest_point_to_segment(point, polygon[edge], polygon[(edge + 1) % polygon.size()])
		min_edge = minf(min_edge, point.distance_to(closest))
	return min_edge + padding if contains(solid, point) else maxf(0.0, padding - min_edge)


func vehicle_escape_target(point : Vector2, is_water : Callable = Callable(), clearance : float = VEHICLE_SOLID_MARGIN) -> Vector2:
	var containing : Array[int] = _containing_solid_ids(point, clearance)
	var padding : float = maxf(0.0, clearance - VEHICLE_SOLID_MARGIN)
	if not containing.is_empty():
		var best_point : Vector2 = Vector2.INF
		var best_dist : float = INF
		for id in containing:
			var polygon : PackedVector2Array = _vehicle_solids[id].polygon
			for edge in range(polygon.size()):
				var a : Vector2 = polygon[edge]
				var b : Vector2 = polygon[(edge + 1) % polygon.size()]
				var closest : Vector2 = Geometry2D.get_closest_point_to_segment(point, a, b)
				var tangent : Vector2 = (b - a).normalized()
				for sign_v in [-1.0, 1.0]:
					var outward : Vector2 = tangent.orthogonal() * sign_v
					var candidate : Vector2 = closest + outward * (padding + VEHICLE_GRID_PADDING + 0.5)
					if candidate.x < 25.0 or candidate.y < 25.0 or candidate.x > 2375.0 or candidate.y > 1575.0 : continue
					if vehicle_grid_blocked(candidate, clearance) or vehicle_segment_blocked(point, candidate, clearance) : continue
					if is_water.is_valid() and bool(is_water.call(candidate)) : continue
					var d : float = point.distance_squared_to(candidate)
					if d < best_dist:
						best_dist = d
						best_point = candidate
		if best_point.is_finite() : return best_point
	return nearest_clear_vehicle_point(point, is_water, Vector2(2400, 1600), 160.0, clearance)


func nearest_clear_vehicle_point(point : Vector2, is_water : Callable = Callable(), world_size : Vector2 = Vector2(2400, 1600), max_radius : float = 160.0, clearance : float = VEHICLE_SOLID_MARGIN) -> Vector2:
	var margin := Vector2(30, 30)
	var clamped : Vector2 = point.clamp(margin, world_size - margin)
	var valid_water := func (p : Vector2) -> bool:
		return p.x >= 25.0 and p.y >= 25.0 and p.x <= world_size.x - 25.0 and p.y <= world_size.y - 25.0 and not (is_water.is_valid() and bool(is_water.call(p)))
	if valid_water.call(clamped) and not vehicle_grid_blocked(clamped, clearance) : return clamped
	var fallback : Vector2 = clamped if valid_water.call(clamped) and not vehicle_blocked(clamped, clearance) else Vector2.INF
	for radius in range(8, int(max_radius) + 1, 8):
		for angle_idx in range(16):
			var candidate : Vector2 = (clamped + Vector2.from_angle(angle_idx * TAU / 16.0) * float(radius)).clamp(margin, world_size - margin)
			if not valid_water.call(candidate) : continue
			if not vehicle_grid_blocked(candidate, clearance) : return candidate
			if not fallback.is_finite() and not vehicle_blocked(candidate, clearance) : fallback = candidate
	return fallback if fallback.is_finite() else clamped


func mark_vehicle_astar_grid(grid : AStarGrid2D, road_grid : AStarGrid2D = null) -> void:
	if grid == null : return
	var step : Vector2 = grid.cell_size
	var origin : Vector2 = grid.offset
	var r_pos : Vector2i = grid.region.position
	var r_end : Vector2i = grid.region.end
	for solid in _vehicle_solids:
		var padded : Rect2 = Rect2(solid.bounds).grow(VEHICLE_GRID_PADDING + 0.5)
		var x0 : int = clampi(floori((padded.position.x - origin.x) / maxf(1.0, step.x)), r_pos.x, r_end.x - 1)
		var x1 : int = clampi(ceili((padded.end.x - origin.x) / maxf(1.0, step.x)), r_pos.x, r_end.x - 1)
		var y0 : int = clampi(floori((padded.position.y - origin.y) / maxf(1.0, step.y)), r_pos.y, r_end.y - 1)
		var y1 : int = clampi(ceili((padded.end.y - origin.y) / maxf(1.0, step.y)), r_pos.y, r_end.y - 1)
		var polygon : PackedVector2Array = solid.polygon
		for gy in range(y0, y1 + 1):
			for gx in range(x0, x1 + 1):
				var cell := Vector2i(gx, gy)
				var world_pt : Vector2 = origin + Vector2(gx * step.x, gy * step.y)
				if not contains(solid, world_pt):
					var near : bool = false
					for edge in range(polygon.size()):
						if world_pt.distance_squared_to(Geometry2D.get_closest_point_to_segment(world_pt, polygon[edge], polygon[(edge + 1) % polygon.size()])) < VEHICLE_GRID_PADDING_SQ:
							near = true
							break
					if not near : continue
				grid.set_point_solid(cell, true)
				if road_grid != null and road_grid.is_in_boundsv(cell) : road_grid.set_point_solid(cell, true)


func clone_grid_with_buildings(source : AStarGrid2D) -> AStarGrid2D:
	var copy := AStarGrid2D.new()
	if source == null : return copy
	copy.region = source.region
	copy.cell_size = source.cell_size
	copy.offset = source.offset
	copy.diagonal_mode = source.diagonal_mode
	copy.default_compute_heuristic = source.default_compute_heuristic
	copy.default_estimate_heuristic = source.default_estimate_heuristic
	copy.update()
	for y in range(copy.region.position.y, copy.region.end.y):
		for x in range(copy.region.position.x, copy.region.end.x):
			var cell := Vector2i(x, y)
			if source.is_point_solid(cell) : copy.set_point_solid(cell, true)
			else:
				var w : float = source.get_point_weight_scale(cell)
				if not is_equal_approx(w, 1.0) : copy.set_point_weight_scale(cell, w)
	mark_vehicle_astar_grid(copy)
	return copy


func nearest_grid_cell(grid : AStarGrid2D, point : Vector2, segment_ok : Callable = Callable()) -> Vector2i:
	if grid == null : return Vector2i(-1, -1)
	var step : Vector2 = grid.cell_size
	var origin : Vector2 = grid.offset
	var base := Vector2i(
		clampi(roundi((point.x - origin.x) / maxf(1.0, step.x)), grid.region.position.x, grid.region.end.x - 1),
		clampi(roundi((point.y - origin.y) / maxf(1.0, step.y)), grid.region.position.y, grid.region.end.y - 1)
	)
	var best_visible := Vector2i(-1, -1)
	var best_visible_dist : float = INF
	for radius in range(0, 12):
		for dy in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				if radius > 0 and maxi(absi(dx), absi(dy)) != radius : continue
				var cell := base + Vector2i(dx, dy)
				if not grid.is_in_boundsv(cell) or grid.is_point_solid(cell) : continue
				var cpos : Vector2 = grid.get_point_position(cell)
				var d : float = point.distance_squared_to(cpos)
				if (not segment_ok.is_valid() or bool(segment_ok.call(point, cpos))) and d < best_visible_dist:
					best_visible_dist = d
					best_visible = cell
		if best_visible.x >= 0 : return best_visible
	return Vector2i(-1, -1)


func find_vehicle_grid_path(from : Vector2, to : Vector2, grid : AStarGrid2D, segment_ok : Callable, is_water : Callable, prefer_roads : bool = false) -> PackedVector2Array:
	var dest : Vector2 = nearest_clear_vehicle_point(to, is_water)
	return find_grid_path(from, dest, grid, segment_ok, prefer_roads)


func find_grid_path(from : Vector2, dest : Vector2, grid : AStarGrid2D, segment_ok : Callable, force_grid : bool = false) -> PackedVector2Array:
	if not force_grid and segment_ok.is_valid() and bool(segment_ok.call(from, dest)):
		return PackedVector2Array([dest])
	if grid == null or grid.region.size.x <= 0 : return PackedVector2Array()
	var start_cell : Vector2i = nearest_grid_cell(grid, from, segment_ok)
	var end_cell : Vector2i = nearest_grid_cell(grid, dest, segment_ok)
	if start_cell.x < 0 or end_cell.x < 0 : return PackedVector2Array()
	var points : PackedVector2Array = grid.get_point_path(start_cell, end_cell)
	if points.is_empty() : return PackedVector2Array()
	var result := PackedVector2Array()
	var previous : Vector2 = from
	for point in points:
		if previous.distance_squared_to(point) < 0.01 : continue
		if segment_ok.is_valid() and not bool(segment_ok.call(previous, point)):
			var connected : bool = false
			for corner in [Vector2(previous.x, point.y), Vector2(point.x, previous.y)]:
				if bool(segment_ok.call(previous, corner)) and bool(segment_ok.call(corner, point)):
					result.append(corner)
					connected = true
					break
			if not connected : return PackedVector2Array()
		result.append(point)
		previous = point
	if segment_ok.is_valid() and not bool(segment_ok.call(previous, dest)) : return PackedVector2Array()
	if result.is_empty() or result[result.size() - 1].distance_to(dest) > 6.0:
		result.append(dest)
	return result


func vehicle_segment_blocked(from : Vector2, to : Vector2, clearance : float = VEHICLE_SOLID_MARGIN) -> bool:
	var padding : float = maxf(0.0, clearance - VEHICLE_SOLID_MARGIN)
	var from_solids : Array[int] = _containing_solid_ids(from, clearance)
	var to_blocked : bool = vehicle_blocked(to, clearance)
	if from_solids.is_empty():
		if to_blocked : return true
	else :
		if to_blocked:
			var to_solids : Array[int] = _containing_solid_ids(to, clearance)
			# A vehicle already inside a footprint needs room to steer toward an
			# exit. Distance to the nearest wall can increase during that turn.
			for id in to_solids:
				if not id in from_solids : return true
	var first : Vector2i = _cell(from.min(to) - Vector2.ONE * padding)
	var last : Vector2i = _cell(from.max(to) + Vector2.ONE * padding)
	var visited : Dictionary = {}
	for y in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			for id in _vehicle_buckets.get(y * COLUMNS + x, []):
				if visited.has(id) : continue
				visited[id] = true
				if id in from_solids : continue
				var solid : Dictionary = _vehicle_solids[id]
				if not _intersects_bounds(Rect2(solid.bounds).grow(padding), from, to) : continue
				var polygon : PackedVector2Array = solid.polygon
				for edge in range(polygon.size()):
					var a : Vector2 = polygon[edge]
					var b : Vector2 = polygon[(edge + 1) % polygon.size()]
					if Geometry2D.segment_intersects_segment(from, to, a, b) != null:
						return true
					if padding > 0.0:
						var closest : PackedVector2Array = Geometry2D.get_closest_points_between_segments(from, to, a, b)
						if closest[0].distance_squared_to(closest[1]) < padding * padding : return true
	return false


func _cell(point : Vector2) -> Vector2i:
	return Vector2i(clampi(floori(point.x / BUCKET_SIZE), 0, COLUMNS - 1), clampi(floori(point.y / BUCKET_SIZE), 0, ROWS - 1))


func block_at(point : Vector2) -> int:
	var cell : Vector2i = _cell(point)
	for id in _solid_buckets.get(cell.y * COLUMNS + cell.x, []):
		if contains(_occluders[id], point):
			return int(_occluders[id].owner)
	var closest : int = -1
	var distance : float = INF
	for id in _buckets.get(cell.y * COLUMNS + cell.x, []):
		var block : Dictionary = blocks[id]
		if canonical_id(id) == int(id) and contains(block, point):
			var candidate : float = point.distance_squared_to(block.pos)
			if candidate < distance:
				distance = candidate
				closest = int(id)
	return closest


func contains(block : Dictionary, point : Vector2) -> bool:
	return Rect2(block.bounds).grow(0.01).has_point(point) and Geometry2D.is_point_in_polygon(point, block.polygon)


func blocks_line(from : Vector2, to : Vector2, from_height : float = -INF, to_height : float = -INF) -> bool:
	_query_id += 1
	var cell : Vector2i = _cell(from)
	var last : Vector2i = _cell(to)
	var direction : Vector2 = to - from
	var step_x : int = 1 if direction.x >= 0 else -1
	var step_y : int = 1 if direction.y >= 0 else -1
	var delta_x : float = absf(BUCKET_SIZE / direction.x) if absf(direction.x) > 1e-05 else INF
	var delta_y : float = absf(BUCKET_SIZE / direction.y) if absf(direction.y) > 1e-05 else INF
	var crossing_x : float = ((cell.x + (1 if step_x > 0 else 0)) * BUCKET_SIZE - from.x) / direction.x if is_finite(delta_x) else INF
	var crossing_y : float = ((cell.y + (1 if step_y > 0 else 0)) * BUCKET_SIZE - from.y) / direction.y if is_finite(delta_y) else INF
	var length_squared : float = from.distance_squared_to(to)
	var from_owner : int = block_at(from)
	var to_owner : int = block_at(to)
	while cell.x >= 0 and cell.y >= 0 and cell.x < COLUMNS and cell.y < ROWS:
		for id in _solid_buckets.get(cell.y * COLUMNS + cell.x, []):
			if _seen[id] == _query_id:
				continue
			_seen[id] = _query_id
			var block : Dictionary = _occluders[id]
			if int(block.owner) == from_owner or int(block.owner) == to_owner:
				continue
			if minf(from_height, to_height) > float(block.roof_height) or not _intersects_bounds(block.bounds, from, to):
				continue


			if contains(block, from) or contains(block, to):
				continue
			var polygon : PackedVector2Array = block.polygon
			for edge in range(polygon.size()):
				var intersection = Geometry2D.segment_intersects_segment(from, to, polygon[edge], polygon[(edge + 1) % polygon.size()])
				if intersection == null:
					continue
				if is_finite(from_height) and is_finite(to_height):
					var fraction : float = clampf((Vector2(intersection) - from).dot(to - from) / maxf(0.001, length_squared), 0.0, 1.0)
					if lerpf(from_height, to_height, fraction) > float(block.roof_height):
						continue
				return true
		if cell == last:
			break
		if crossing_x < crossing_y:
			cell.x += step_x
			crossing_x += delta_x
		else :
			cell.y += step_y
			crossing_y += delta_y
	return false


func _intersects_bounds(bounds : Rect2, from : Vector2, to : Vector2) -> bool:
	var entry : float = 0.0
	var exit : float = 1.0
	var direction : Vector2 = to - from
	for axis in range(2):
		if absf(direction[axis]) < 1e-05:
			if from[axis] < bounds.position[axis] or from[axis] > bounds.end[axis]:
				return false
			continue
		var first : float = (bounds.position[axis] - from[axis]) / direction[axis]
		var last : float = (bounds.end[axis] - from[axis]) / direction[axis]
		entry = maxf(entry, minf(first, last))
		exit = minf(exit, maxf(first, last))
		if entry > exit:
			return false
	return true


func slot_position(block_id : int, slot : int) -> Vector2:
	block_id = canonical_id(block_id)
	if block_id < 0 or block_id >= blocks.size() : return Vector2.ZERO
	var block : Dictionary = blocks[block_id]
	var centers : Array = block.get("member_centers", [])
	var member_polys : Array = block.get("member_polygons", [])
	var offsets : Array[Vector2] = [Vector2(-3.5, -3.0), Vector2(3.5, -3.0), Vector2(-3.5, 3.0), Vector2(3.5, 3.0), Vector2(0.0, -3.5), Vector2(0.0, 3.5)]
	if not centers.is_empty():
		var member_idx : int = posmod(slot, centers.size())
		var round_idx : int = floori(float(posmod(slot, maxi(CAPACITY, centers.size()))) / float(centers.size()))
		var center : Vector2 = Vector2(centers[member_idx])
		if round_idx > 0 and member_idx < member_polys.size():
			var candidate : Vector2 = center + offsets[posmod(slot, offsets.size())]
			if contains({"polygon" : member_polys[member_idx], "bounds" : block.bounds}, candidate) or contains(block, candidate):
				return candidate
		return center
	var half : Vector2 = Rect2(block.bounds).size * 0.17
	var fallback : Vector2 = Vector2(block.pos) + Vector2([-1, 1, -1, 1][posmod(slot, 4)], [-1, -1, 1, 1][posmod(slot, 4)]) * half
	return fallback if contains(block, fallback) else Vector2(block.pos)


func exit_position(block_id : int, origin : Vector2) -> Vector2:
	block_id = canonical_id(block_id)
	if block_id < 0 or block_id >= blocks.size() : return origin
	var block : Dictionary = blocks[block_id]
	var polygon : PackedVector2Array = block.polygon
	var closest : Vector2 = polygon[0]
	var distance : float = INF
	for index in range(polygon.size()):
		var point : Vector2 = Geometry2D.get_closest_point_to_segment(origin, polygon[index], polygon[(index + 1) % polygon.size()])
		if point.distance_squared_to(origin) < distance:
			distance = point.distance_squared_to(origin)
			closest = point
	var outward : Vector2 = (closest - Vector2(block.pos)).normalized()
	if outward.length_squared() < 0.01 : outward = Vector2.RIGHT
	for step in [10.0, 16.0, 22.0, 28.0]:
		var candidate : Vector2 = closest + outward * step
		if not vehicle_blocked(candidate) : return candidate
	return nearest_clear_vehicle_point(closest + outward * 16.0)
