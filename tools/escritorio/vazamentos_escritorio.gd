extends SceneTree
## Procura malhas de decoração invadindo a pista: vértices e centros de triângulos dentro da
## faixa dirigível (entre as muretas) e entre 0,15 m e `clear` m acima do piso.
var frame := 0
var track
var clear := 7.0
const SKIP := ["Papel", "Zebras", "Mureta", "Terreno", "Largada", "Turbo", "CaixasDeItem", "MoedasAtivos", "Obstaculos", "Rampa", "Sombra"]


func _process(_d: float) -> bool:
	frame += 1
	if frame == 2:
		track = load("res://scenes/tracks/escritorio_ativos.tscn").instantiate()
		root.add_child(track)
	elif frame == 8:
		_scan()
		quit()
	return false


func _skipped(n: Node) -> bool:
	var p := n
	while p != null and p != track:
		for s in SKIP:
			if String(p.name).begins_with(s):
				return true
		p = p.get_parent()
	return false


func _scan() -> void:
	var t = track
	var half: float = t.road_width * 0.5 + t.shoulder_width - 0.5
	var cell := 10.0
	var grid := {}
	for i in t.samples.size():
		var s: Vector3 = t.samples[i]
		var key := Vector2i(floori(s.x / cell), floori(s.z / cell))
		if not grid.has(key):
			grid[key] = []
		grid[key].append(i)
	var hits := {}
	var all: Array = t.find_children("*", "MeshInstance3D", true, false)
	print("meshes ", all.size())
	for mi in all:
		if _skipped(mi) or mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var xf: Transform3D = t.global_transform.affine_inverse() * mi.global_transform
		for si in mi.mesh.get_surface_count():
			var arr: Array = mi.mesh.surface_get_arrays(si)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx = arr[Mesh.ARRAY_INDEX]
			var cols = arr[Mesh.ARRAY_COLOR]
			var pts := []
			var pc := []
			for vi in v.size():
				pts.append(xf * v[vi])
				pc.append(cols[vi] if cols != null and cols.size() > 0 else Color.WHITE)
			if idx != null and idx.size() > 0:
				for k in range(0, idx.size(), 3):
					pts.append(xf * ((v[idx[k]] + v[idx[k + 1]] + v[idx[k + 2]]) / 3.0))
					pc.append(pc[idx[k]])
			for pi in pts.size():
				var p: Vector3 = pts[pi]
				var key := Vector2i(floori(p.x / cell), floori(p.z / cell))
				for dx in range(-3, 4):
					for dz in range(-3, 4):
						for i in grid.get(key + Vector2i(dx, dz), []):
							if t.is_gap(i):
								continue
							var s: Vector3 = t.samples[i]
							var r: Vector3 = t.rights[i]
							var d: Vector3 = p - s
							var lat: float = absf(d.dot(r))
							var tg: Vector3 = t.samples[(i + 1) % t.samples.size()] - s
							var along: float = absf(d.dot(tg.normalized()))
							if along > tg.length() * 0.6 or lat > half:
								continue
							var dy: float = p.y - s.y
							if dy < 0.15 or dy > clear:
								continue
							var c: Color = pc[pi]
							var hk := "%s @ f=%.3f c=%s" % [_path(mi), float(i) / t.samples.size(), "%.2f,%.2f,%.2f" % [c.r, c.g, c.b]]
							if not hits.has(hk):
								hits[hk] = [0, p, lat, dy]
							hits[hk][0] += 1
	var keys := hits.keys()
	keys.sort()
	for k in keys:
		pass
	var by := {}
	for k in keys:
		var name: String = k.get_slice(" @", 0) + " c=" + k.get_slice("c=", 1)
		var f := float(k.get_slice("f=", 1).get_slice(" ", 0))
		if not by.has(name):
			by[name] = []
		by[name].append(f)
	for name in by:
		var mi = track.get_node(name.get_slice(" c=", 0))
		var mat = mi.material_override if mi.material_override else mi.mesh.surface_get_material(0)
		var fs: Array = by[name]
		var runs := []
		var lo: float = fs[0]
		var prev: float = fs[0]
		for f in fs.slice(1):
			if f - prev > 0.01:
				runs.append("%.3f-%.3f" % [lo, prev])
				lo = f
			prev = f
		runs.append("%.3f-%.3f" % [lo, prev])
		print("MESH ", name, " ", runs)
	for k in keys:
		var h = hits[k]
		print("LEAK ", k, " n=", h[0], " p=", h[1].snapped(Vector3.ONE * 0.1), " lat=%.1f dy=%.1f" % [h[2], h[3]])
	print("TOTAL ", keys.size())


func _path(n: Node) -> String:
	var s := String(n.name)
	var p := n.get_parent()
	while p != null and p != track:
		s = String(p.name) + "/" + s
		p = p.get_parent()
	return s
