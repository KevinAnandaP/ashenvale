class_name WorldRoadNetwork
extends RefCounted
## Organic, randomized medieval road graph + 768x768 GPU/CPU distance field for Ashenvale ARPG.
## Connects 28 asymmetric settlements, keeps, ruins, shrines & boss arenas via a Prim MST +
## organic cross-route loops + wilderness hunter spurs with multi-harmonic spline meandering.
## Guarantees 100% 1:1 synchronization across terrain height, terrain shader, WorldMapCanvas,
## stepping stones, and TravelingNPC routes!

const FIELD_RES := 768
const MAX_DIST := 14.0

var world_size: float = 2560.0
var nodes: Array[Dictionary] = []
var edges: Array[Dictionary] = []
var adjacency: Dictionary = {} # node_idx -> Array of {to: int, edge_idx: int, reversed: bool}

var _node_by_id: Dictionary = {}
var _settlement_pads: Array[Vector3] = [] # Vector3(x, z, flat_radius)
var _safe_zones: Array[Vector3] = []      # Vector3(x, z, safe_radius)
var _field_bytes: PackedByteArray = PackedByteArray()
var road_texture: ImageTexture = null


func generate(p_world_size: float = 2560.0, seed_val: int = 84729) -> void:
	world_size = p_world_size
	nodes.clear()
	edges.clear()
	adjacency.clear()
	_node_by_id.clear()
	_settlement_pads.clear()
	_safe_zones.clear()

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	_define_kingdom_nodes()
	_build_organic_road_graph(rng)
	_build_wilderness_spurs(rng)
	_bake_distance_field()


func _define_kingdom_nodes() -> void:
	# 28 organic, non-symmetric hubs spanning ALL 4 biomes & ALL 8 compass sectors (zero empty land!)
	var raw_nodes: Array[Dictionary] = [
		# 0: Capital Safe Haven
		{"id": "outpost", "name": "Ashenvale Outpost", "subtitle": "Capital Haven — Tavern, Blacksmith, Herbalist & Scouts", "kind": "outpost", "pos": Vector2(0.0, 0.0), "pad": 28.0, "safe": 62.0, "plaza": 15.0},

		# 1-7: Seven Enterable Frontier Villages & Settlements (each with swinging-door cottages & Sanctuary Fires!)
		{"id": "willowbrook", "name": "Willowbrook Farmstead", "subtitle": "Emerald Meadows Hamlet — Enterable Cottages & Hearth", "kind": "village", "pos": Vector2(-46.0, 268.0), "pad": 23.0, "safe": 56.0, "plaza": 11.0},
		{"id": "goldleaf", "name": "Goldleaf Hamlet", "subtitle": "Amber Ridge Trade Village — Forge, Alchemy & Hearth", "kind": "village", "pos": Vector2(418.0, 74.0), "pad": 23.0, "safe": 58.0, "plaza": 11.0},
		{"id": "sunscar", "name": "Sunscar Oasis Post", "subtitle": "Badlands Caravan Waystation — Enterable Inn & Hearth", "kind": "village", "pos": Vector2(-436.0, -56.0), "pad": 22.0, "safe": 56.0, "plaza": 10.5},
		{"id": "harvest_mill", "name": "Harvest Valley Mill", "subtitle": "SE Terraced Farmland — Millhouse & Sanctuary Fire", "kind": "village", "pos": Vector2(446.0, 462.0), "pad": 22.0, "safe": 54.0, "plaza": 10.0},
		{"id": "briarhollow", "name": "Briarhollow Logging Camp", "subtitle": "NW Timber Village — Enterable Cabins, Herbalist & Fire", "kind": "village", "pos": Vector2(-268.0, -242.0), "pad": 22.0, "safe": 54.0, "plaza": 10.0},
		{"id": "cinderwatch", "name": "Cinderwatch Bastion", "subtitle": "NE Highland Watchpost — Enterable Guardhouse & Forge", "kind": "village", "pos": Vector2(336.0, -326.0), "pad": 22.0, "safe": 54.0, "plaza": 10.0},
		{"id": "redmesa", "name": "Redmesa Crossing", "subtitle": "SW Canyon Outpost — Enterable Tavern Cabin & Hearth", "kind": "village", "pos": Vector2(-368.0, 348.0), "pad": 22.0, "safe": 54.0, "plaza": 10.0},

		# 8-11: Inner Belt Landmarks (150m-280m, rich discoveries just minutes from Outpost!)
		{"id": "mossbrook_tower", "name": "Mossbrook Watchtower", "subtitle": "Autumn Pass Lookout & Supply Cache", "kind": "tower", "pos": Vector2(198.0, -142.0), "pad": 13.0, "safe": 0.0, "plaza": 5.5},
		{"id": "old_millstone", "name": "Old Millstone Crossing", "subtitle": "Weathered Stone Archway & Merchant Wreck", "kind": "ruin", "pos": Vector2(184.0, 226.0), "pad": 12.0, "safe": 0.0, "plaza": 5.0},
		{"id": "shattered_cairn", "name": "Shattered Cairn Shrine", "subtitle": "Wildwood Standing Stones & Wayfarer Reliquary", "kind": "ruin", "pos": Vector2(-216.0, 132.0), "pad": 12.0, "safe": 0.0, "plaza": 5.0},
		{"id": "grovewarden_gate", "name": "Grovewarden Gatehouse", "subtitle": "Northern Stone Arch Guarding the Twisted Grove", "kind": "tower", "pos": Vector2(48.0, -236.0), "pad": 13.0, "safe": 0.0, "plaza": 6.0},

		# 12-20: Mid-Frontier Keeps, Ruins, Abandoned Hamlets & Shrines (400m-700m)
		{"id": "whispering_monoliths", "name": "Whispering Monoliths", "subtitle": "NW Ancient Standing Stones & Arcane Reliquary", "kind": "ruin", "pos": Vector2(-516.0, -464.0), "pad": 14.0, "safe": 0.0, "plaza": 5.0},
		{"id": "suncrest_keep", "name": "Suncrest Autumn Keep", "subtitle": "NE Ridge Ruin Fortress & Heavy Armory Vault", "kind": "tower", "pos": Vector2(542.0, -448.0), "pad": 20.0, "safe": 0.0, "plaza": 7.0},
		{"id": "redrock_stronghold", "name": "Redrock Canyon Stronghold", "subtitle": "SW Badlands Raider Camp & Canyon Vault", "kind": "ruin", "pos": Vector2(-548.0, 512.0), "pad": 15.0, "safe": 0.0, "plaza": 6.0},
		{"id": "greenhollow_ruins", "name": "Greenhollow Abandoned Hamlet", "subtitle": "Overgrown Enterable Homestead & Hidden Cache", "kind": "ruin", "pos": Vector2(146.0, 538.0), "pad": 18.0, "safe": 0.0, "plaza": 6.5},
		{"id": "amberfell_winery", "name": "Amberfell Winery Ruins", "subtitle": "Eastern Golden Vineyard Arches & Cellar Cache", "kind": "tower", "pos": Vector2(648.0, -132.0), "pad": 16.0, "safe": 0.0, "plaza": 6.0},
		{"id": "dustwind_wreck", "name": "Dustwind Caravan Wreck", "subtitle": "Shattered Badlands Convoy & Raider Strongbox", "kind": "ruin", "pos": Vector2(-636.0, 194.0), "pad": 14.0, "safe": 0.0, "plaza": 5.5},
		{"id": "shadowfen_hollow", "name": "Shadowfen Witch Cabin", "subtitle": "Deep Grove Enterable Hut & Corrupted Reliquary", "kind": "ruin", "pos": Vector2(-214.0, -562.0), "pad": 18.0, "safe": 0.0, "plaza": 5.5},
		{"id": "starfall_shrine", "name": "Starfall Meadow Shrine", "subtitle": "SSW Ancient Stone Circle — Sanctuary Fire & Cache", "kind": "ruin", "pos": Vector2(-192.0, 566.0), "pad": 15.0, "safe": 36.0, "plaza": 6.0},
		{"id": "ironridge_quarry", "name": "Ironridge Quarry Camp", "subtitle": "ESE Cliffside Quarry — Sanctuary Fire & Vault", "kind": "tower", "pos": Vector2(672.0, 294.0), "pad": 16.0, "safe": 36.0, "plaza": 6.5},

		# 21-24: Outer Frontier Sanctuaries, Lookouts & Temples (720m-920m)
		{"id": "elder_grove", "name": "Deep Southern Elder Shrine", "subtitle": "Outer Pine Sanctuary — Rest Fire & Wildwood Chest", "kind": "ruin", "pos": Vector2(36.0, 772.0), "pad": 15.0, "safe": 36.0, "plaza": 6.0},
		{"id": "highland_sovereign", "name": "Highland Sovereign Arch", "subtitle": "Far Eastern Autumn Citadel & Legendary Vault", "kind": "tower", "pos": Vector2(848.0, 44.0), "pad": 16.0, "safe": 0.0, "plaza": 6.5},
		{"id": "sunken_dune_temple", "name": "Sunken Dune Temple", "subtitle": "Far WNW Sandstone Temple — Sanctuary Fire & Reliquary", "kind": "ruin", "pos": Vector2(-782.0, -342.0), "pad": 16.0, "safe": 36.0, "plaza": 6.5},
		{"id": "frostpine_lookout", "name": "Frostpine Ridge Lookout", "subtitle": "Far NNE High-Ridge Watchtower & Sanctuary Fire", "kind": "tower", "pos": Vector2(258.0, -722.0), "pad": 16.0, "safe": 36.0, "plaza": 6.5},

		# 25-27: Three Epic Biome Boss Arenas
		{"id": "boss_thornhide", "name": "Overgrown Arch Ruins (Thornhide)", "subtitle": "Boss Arena: Thornhide, Puglin Warlord & Reliquary Chest", "kind": "boss", "pos": Vector2(-46.0, -408.0), "pad": 18.0, "safe": 0.0, "plaza": 7.0},
		{"id": "boss_skarok", "name": "Badlands Mesa Arena (Skarok)", "subtitle": "Boss Arena: Skarok, Badlands Ironcrusher", "kind": "boss", "pos": Vector2(-776.0, 36.0), "pad": 20.0, "safe": 0.0, "plaza": 8.0},
		{"id": "boss_malakor", "name": "Cinderlord Sanctuary (Malakor)", "subtitle": "Final Boss Arena: Malakor, Cinderlord of the Grove", "kind": "boss", "pos": Vector2(42.0, -842.0), "pad": 20.0, "safe": 0.0, "plaza": 8.0},
	]

	for i in raw_nodes.size():
		var nd: Dictionary = raw_nodes[i]
		nd["index"] = i
		nodes.append(nd)
		_node_by_id[str(nd["id"])] = nd
		adjacency[i] = []
		var p: Vector2 = nd["pos"] as Vector2
		var pad_r: float = float(nd.get("pad", 0.0))
		if pad_r > 0.1:
			_settlement_pads.append(Vector3(p.x, p.y, pad_r))
		var safe_r: float = float(nd.get("safe", 0.0))
		if safe_r > 0.1:
			_safe_zones.append(Vector3(p.x, p.y, safe_r))


func _build_organic_road_graph(rng: RandomNumberGenerator) -> void:
	var n: int = nodes.size()
	var in_tree: Array[bool] = []
	for _i in n:
		in_tree.append(false)
	in_tree[0] = true

	var used_pairs: Dictionary = {}

	# 1. Randomized Prim's Minimum Spanning Tree (subtle ±14% edge weight jitter creates organic routing!)
	for _step in range(n - 1):
		var best_u: int = -1
		var best_v: int = -1
		var best_cost: float = 1e12
		for u in n:
			if not in_tree[u]:
				continue
			var pu: Vector2 = nodes[u]["pos"] as Vector2
			for v in n:
				if in_tree[v]:
					continue
				var pv: Vector2 = nodes[v]["pos"] as Vector2
				var d: float = pu.distance_to(pv)
				var jitter: float = 0.88 + float(((u * 73 + v * 151) % 29)) * 0.009
				var cost: float = d * jitter
				if cost < best_cost:
					best_cost = cost
					best_u = u
					best_v = v
		if best_u >= 0 and best_v >= 0:
			in_tree[best_v] = true
			_add_curved_edge(best_u, best_v, rng, used_pairs)

	# 2. Organic Regional Trade Loops (+16 cross-connections creating authentic medieval forks & loops!)
	var candidates: Array[Dictionary] = []
	for u in n:
		var pu: Vector2 = nodes[u]["pos"] as Vector2
		for v in range(u + 1, n):
			var key: String = "%d_%d" % [u, v]
			if used_pairs.has(key):
				continue
			var pv: Vector2 = nodes[v]["pos"] as Vector2
			var d: float = pu.distance_to(pv)
			if d < 170.0 or d > 510.0:
				continue
			candidates.append({"u": u, "v": v, "score": d * rng.randf_range(0.76, 1.26)})

	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["score"]) < float(b["score"])
	)

	var added_loops: int = 0
	for cand in candidates:
		if added_loops >= 16:
			break
		var u: int = int(cand["u"])
		var v: int = int(cand["v"])
		if _can_add_organic_loop(u, v):
			_add_curved_edge(u, v, rng, used_pairs)
			added_loops += 1


func _can_add_organic_loop(u: int, v: int) -> bool:
	var adj_u: Array = adjacency[u] as Array
	var adj_v: Array = adjacency[v] as Array
	var max_deg_u: int = 5 if u == 0 else 4
	var max_deg_v: int = 5 if v == 0 else 4
	if adj_u.size() >= max_deg_u or adj_v.size() >= max_deg_v:
		return false

	var pu: Vector2 = nodes[u]["pos"] as Vector2
	var pv: Vector2 = nodes[v]["pos"] as Vector2
	var dir_uv: Vector2 = (pv - pu).normalized()

	# Reject sharp acute forks (< 28 deg) so intersections look natural and readable
	for item in adj_u:
		var nb: int = int((item as Dictionary)["to"])
		var d_nb: Vector2 = ((nodes[nb]["pos"] as Vector2) - pu).normalized()
		if dir_uv.dot(d_nb) > 0.88:
			return false
	for item in adj_v:
		var nb: int = int((item as Dictionary)["to"])
		var d_nb: Vector2 = ((nodes[nb]["pos"] as Vector2) - pv).normalized()
		if (-dir_uv).dot(d_nb) > 0.88:
			return false

	# Ensure the chord does not awkwardly slice straight through a third hub
	var ab: Vector2 = pv - pu
	var ab_len2: float = maxf(0.001, ab.length_squared())
	for k in nodes.size():
		if k == u or k == v:
			continue
		var pk: Vector2 = nodes[k]["pos"] as Vector2
		var t: float = clampf((pk - pu).dot(ab) / ab_len2, 0.0, 1.0)
		var closest: Vector2 = pu + ab * t
		if pk.distance_to(closest) < 46.0:
			return false
	return true


func _add_curved_edge(u: int, v: int, rng: RandomNumberGenerator, used_pairs: Dictionary) -> void:
	var lo: int = mini(u, v)
	var hi: int = maxi(u, v)
	used_pairs["%d_%d" % [lo, hi]] = true

	var pu: Vector2 = nodes[u]["pos"] as Vector2
	var pv: Vector2 = nodes[v]["pos"] as Vector2
	var pts: PackedVector2Array = _sample_organic_spline(pu, pv, rng)
	var e_idx: int = edges.size()
	edges.append({"a": u, "b": v, "pts": pts, "is_spur": false})
	(adjacency[u] as Array).append({"to": v, "edge_idx": e_idx, "reversed": false})
	(adjacency[v] as Array).append({"to": u, "edge_idx": e_idx, "reversed": true})


func _sample_organic_spline(a: Vector2, b: Vector2, rng: RandomNumberGenerator) -> PackedVector2Array:
	var delta: Vector2 = b - a
	var dist: float = maxf(1.0, delta.length())
	var dir: Vector2 = delta / dist
	var perp := Vector2(-dir.y, dir.x)

	# 3-harmonic meandering curves (bell-enveloped by sin(PI*t) so endpoints connect seamlessly!)
	var amp1: float = clampf(dist * rng.randf_range(0.11, 0.22), 14.0, 56.0) * (1.0 if rng.randf() < 0.5 else -1.0)
	var freq1: float = rng.randf_range(0.65, 1.35)
	var ph1: float = rng.randf_range(-0.6, 0.6)

	var amp2: float = clampf(dist * rng.randf_range(0.04, 0.085), 5.0, 19.0) * (1.0 if rng.randf() < 0.5 else -1.0)
	var freq2: float = rng.randf_range(1.75, 2.95)
	var ph2: float = rng.randf_range(0.0, TAU)

	var amp3: float = rng.randf_range(2.2, 6.2)
	var freq3: float = rng.randf_range(3.6, 5.4)
	var ph3: float = rng.randf_range(0.0, TAU)

	var steps: int = maxi(10, int(ceil(dist / 7.5)))
	var pts := PackedVector2Array()
	pts.resize(steps + 1)
	for i in range(steps + 1):
		var t: float = float(i) / float(steps)
		var env: float = sin(PI * t)
		var lateral: float = env * (
			amp1 * sin(t * PI * freq1 + ph1)
			+ amp2 * sin(t * TAU * freq2 + ph2)
			+ amp3 * sin(t * TAU * freq3 + ph3)
		)
		pts[i] = a.lerp(b, t) + perp * lateral
	return pts


func _build_wilderness_spurs(rng: RandomNumberGenerator) -> void:
	# 14 organic off-road hunting/foraging footpaths branching into deep wilderness clearings!
	var base_count: int = edges.size()
	if base_count == 0:
		return
	var spur_added: int = 0
	for attempt in 42:
		if spur_added >= 14:
			break
		var e_idx: int = rng.randi_range(0, base_count - 1)
		var base_pts: PackedVector2Array = edges[e_idx]["pts"] as PackedVector2Array
		if base_pts.size() < 8:
			continue
		var mid_i: int = rng.randi_range(base_pts.size() / 3, (base_pts.size() * 2) / 3)
		var start_p: Vector2 = base_pts[mid_i]
		if start_p.length() < 95.0 or start_p.length() > 860.0:
			continue
		var seg_dir: Vector2 = (base_pts[mini(mid_i + 1, base_pts.size() - 1)] - base_pts[maxi(mid_i - 1, 0)]).normalized()
		var side: float = 1.0 if (attempt % 2 == 0) else -1.0
		var branch_ang: float = seg_dir.angle() + side * rng.randf_range(0.95, 2.05)
		var spur_len: float = rng.randf_range(95.0, 175.0)
		var end_p: Vector2 = start_p + Vector2(cos(branch_ang), sin(branch_ang)) * spur_len
		if end_p.length() > 935.0 or end_p.length() < 75.0:
			continue
		var too_close: bool = false
		for nd in nodes:
			if end_p.distance_to(nd["pos"] as Vector2) < 62.0:
				too_close = true
				break
		if too_close:
			continue
		var spur_pts: PackedVector2Array = _sample_organic_spline(start_p, end_p, rng)
		edges.append({"a": -1, "b": -1, "pts": spur_pts, "is_spur": true})
		spur_added += 1


func _bake_distance_field() -> void:
	var total: int = FIELD_RES * FIELD_RES
	_field_bytes.resize(total)
	_field_bytes.fill(255)

	var half_w: float = world_size * 0.5
	var inv_cell: float = float(FIELD_RES) / world_size
	var cell_size: float = world_size / float(FIELD_RES)
	var max_d2: float = MAX_DIST * MAX_DIST
	var inv_max_d: float = 255.0 / MAX_DIST
	var pad_px: int = int(ceil(MAX_DIST * inv_cell)) + 1

	# 1. Stamp every curved road & wilderness spur segment into the unsigned distance field!
	for edge in edges:
		var pts: PackedVector2Array = edge["pts"] as PackedVector2Array
		var is_spur: bool = bool(edge.get("is_spur", false))
		var width_bias: float = 1.15 if is_spur else 0.0 # Spurs are slightly narrower cozy trails!
		for s in range(pts.size() - 1):
			var ax: float = pts[s].x
			var az: float = pts[s].y
			var bx: float = pts[s + 1].x
			var bz: float = pts[s + 1].y
			var abx: float = bx - ax
			var abz: float = bz - az
			var ab_len2: float = maxf(0.0001, abx * abx + abz * abz)

			var min_gx: int = maxi(0, int(floor((minf(ax, bx) + half_w) * inv_cell)) - pad_px)
			var max_gx: int = mini(FIELD_RES - 1, int(ceil((maxf(ax, bx) + half_w) * inv_cell)) + pad_px)
			var min_gz: int = maxi(0, int(floor((minf(az, bz) + half_w) * inv_cell)) - pad_px)
			var max_gz: int = mini(FIELD_RES - 1, int(ceil((maxf(az, bz) + half_w) * inv_cell)) + pad_px)

			for gz in range(min_gz, max_gz + 1):
				var wz: float = -half_w + (float(gz) + 0.5) * cell_size
				var row_off: int = gz * FIELD_RES
				var paz: float = wz - az
				for gx in range(min_gx, max_gx + 1):
					var wx: float = -half_w + (float(gx) + 0.5) * cell_size
					var pax: float = wx - ax
					var t: float = clampf((pax * abx + paz * abz) / ab_len2, 0.0, 1.0)
					var dx: float = pax - abx * t
					var dz: float = paz - abz * t
					var d2: float = dx * dx + dz * dz
					if d2 < max_d2:
						var d: float = sqrt(d2) + width_bias
						if d < MAX_DIST:
							var bval: int = int(clampf(d * inv_max_d, 0.0, 255.0))
							var idx: int = row_off + gx
							if bval < _field_bytes[idx]:
								_field_bytes[idx] = bval

	# 2. Stamp warm dirt courtyard plazas around Outpost & every village/landmark hub!
	for nd in nodes:
		var pr: float = float(nd.get("plaza", 0.0))
		if pr <= 0.1:
			continue
		var p: Vector2 = nd["pos"] as Vector2
		var outer_r: float = pr + MAX_DIST
		var outer_r2: float = outer_r * outer_r
		var r_px: int = int(ceil(outer_r * inv_cell)) + 1
		var cx: int = int(floor((p.x + half_w) * inv_cell))
		var cz: int = int(floor((p.y + half_w) * inv_cell))
		var min_gx: int = maxi(0, cx - r_px)
		var max_gx: int = mini(FIELD_RES - 1, cx + r_px)
		var min_gz: int = maxi(0, cz - r_px)
		var max_gz: int = mini(FIELD_RES - 1, cz + r_px)
		for gz in range(min_gz, max_gz + 1):
			var wz: float = -half_w + (float(gz) + 0.5) * cell_size
			var dz: float = wz - p.y
			var row_off: int = gz * FIELD_RES
			for gx in range(min_gx, max_gx + 1):
				var wx: float = -half_w + (float(gx) + 0.5) * cell_size
				var dx: float = wx - p.x
				var d2: float = dx * dx + dz * dz
				if d2 < outer_r2:
					var d_edge: float = maxf(0.0, sqrt(d2) - pr)
					if d_edge < MAX_DIST:
						var bval: int = int(clampf(d_edge * inv_max_d, 0.0, 255.0))
						var idx: int = row_off + gx
						if bval < _field_bytes[idx]:
							_field_bytes[idx] = bval

	var img: Image = Image.create_from_data(FIELD_RES, FIELD_RES, false, Image.FORMAT_R8, _field_bytes)
	road_texture = ImageTexture.create_from_image(img)


## Bilinearly samples the exact distance (in meters, 0..MAX_DIST) to the nearest organic road.
func sample_road_distance(x: float, z: float) -> float:
	if _field_bytes.is_empty():
		return MAX_DIST
	var half_w: float = world_size * 0.5
	var fx: float = ((x + half_w) / world_size) * float(FIELD_RES) - 0.5
	var fz: float = ((z + half_w) / world_size) * float(FIELD_RES) - 0.5
	var ix: int = clampi(int(floor(fx)), 0, FIELD_RES - 2)
	var iz: int = clampi(int(floor(fz)), 0, FIELD_RES - 2)
	var tx: float = clampf(fx - float(ix), 0.0, 1.0)
	var tz: float = clampf(fz - float(iz), 0.0, 1.0)

	var row0: int = iz * FIELD_RES
	var row1: int = (iz + 1) * FIELD_RES
	var v00: float = float(_field_bytes[row0 + ix])
	var v10: float = float(_field_bytes[row0 + ix + 1])
	var v01: float = float(_field_bytes[row1 + ix])
	var v11: float = float(_field_bytes[row1 + ix + 1])

	var top: float = lerpf(v00, v10, tx)
	var bot: float = lerpf(v01, v11, tx)
	return lerpf(top, bot, tz) * (MAX_DIST / 255.0)


## Returns 1.0 on road centerline, smoothly fading to 0.0 beyond half_width (matches GPU shader 1:1!).
func sample_road_mask(x: float, z: float, half_width: float = 4.0) -> float:
	var d: float = sample_road_distance(x, z)
	return clampf(1.0 - smoothstep(half_width * 0.45, half_width, d), 0.0, 1.0)


## Computes local road tangent vector via distance-field gradient perpendicular for stepping stone orientation.
func get_road_tangent(x: float, z: float) -> Vector3:
	var eps: float = 2.6
	var gx: float = sample_road_distance(x + eps, z) - sample_road_distance(x - eps, z)
	var gz: float = sample_road_distance(x, z + eps) - sample_road_distance(x, z - eps)
	var tan2 := Vector2(-gz, gx)
	if tan2.length_squared() < 0.0001:
		return Vector3(0.0, 0.0, 1.0)
	tan2 = tan2.normalized()
	return Vector3(tan2.x, 0.0, tan2.y)


func get_node_by_id(node_id: String) -> Dictionary:
	if _node_by_id.has(node_id):
		return _node_by_id[node_id] as Dictionary
	return {}


func get_node_pos(node_id: String) -> Vector2:
	var nd: Dictionary = get_node_by_id(node_id)
	if nd.is_empty():
		return Vector2.ZERO
	return nd["pos"] as Vector2


func get_settlement_pads() -> Array[Vector3]:
	return _settlement_pads


func is_near_safe_zone(pos: Vector2, extra_pad: float = 0.0) -> bool:
	for sz in _safe_zones:
		if pos.distance_to(Vector2(sz.x, sz.y)) < (sz.z + extra_pad):
			return true
	return false


func is_near_any_hub(pos: Vector2, pad: float = 26.0) -> bool:
	for nd in nodes:
		var p: Vector2 = nd["pos"] as Vector2
		var r: float = maxf(pad, float(nd.get("pad", 16.0)) + 8.0)
		if pos.distance_to(p) < r:
			return true
	return false


## Builds an organic back-and-forth road route following actual curved road splines between safe towns & shrines!
func build_traveler_route(rng: RandomNumberGenerator, start_idx: int, hops: int = 3) -> Array[Vector2]:
	var visited_path: Array[int] = [start_idx]
	var cur: int = start_idx
	var prev: int = -1
	var raw_pts: Array[Vector2] = []

	for _h in hops:
		var adj: Array = adjacency.get(cur, []) as Array
		if adj.is_empty():
			break
		var choices: Array[Dictionary] = []
		for item in adj:
			var nb: int = int((item as Dictionary)["to"])
			if str(nodes[nb].get("kind", "")) == "boss":
				continue # Keep civilian travelers off Boss Arenas!
			if nb != prev or adj.size() == 1:
				choices.append(item as Dictionary)
		if choices.is_empty():
			break
		var pick: Dictionary = choices[rng.randi_range(0, choices.size() - 1)]
		var e_idx: int = int(pick["edge_idx"])
		var rev: bool = bool(pick["reversed"])
		var e_pts: PackedVector2Array = edges[e_idx]["pts"] as PackedVector2Array
		_append_sampled_polyline(raw_pts, e_pts, rev, 3)
		prev = cur
		cur = int(pick["to"])
		visited_path.append(cur)

	# Return smoothly back along the same scenic route so the NPC loops seamlessly forever!
	var out_pts: Array[Vector2] = []
	for p in raw_pts:
		out_pts.append(p)
	for i in range(raw_pts.size() - 2, 0, -1):
		out_pts.append(raw_pts[i])

	if out_pts.size() < 2:
		var sp: Vector2 = nodes[start_idx]["pos"] as Vector2
		return [sp + Vector2(-9.0, -7.0), sp + Vector2(9.0, -7.0), sp + Vector2(9.0, 9.0), sp + Vector2(-9.0, 9.0)]
	return out_pts


func _append_sampled_polyline(dst: Array[Vector2], src: PackedVector2Array, reversed: bool, stride: int) -> void:
	var n: int = src.size()
	if n == 0:
		return
	if not reversed:
		for i in range(0, n, stride):
			var pt: Vector2 = src[i]
			if dst.is_empty() or dst[dst.size() - 1].distance_to(pt) > 6.0:
				dst.append(pt)
		if dst.is_empty() or dst[dst.size() - 1].distance_to(src[n - 1]) > 4.0:
			dst.append(src[n - 1])
	else:
		for i in range(n - 1, -1, -stride):
			var pt: Vector2 = src[i]
			if dst.is_empty() or dst[dst.size() - 1].distance_to(pt) > 6.0:
				dst.append(pt)
		if dst.is_empty() or dst[dst.size() - 1].distance_to(src[0]) > 4.0:
			dst.append(src[0])
