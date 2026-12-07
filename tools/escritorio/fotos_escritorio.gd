extends SceneTree
## Fotos da tela de pistas do Escritório no desktop (mesmo enquadramento do
## tools/track_shots/zz_track_shots.gd, que usa a build web): vista aérea (fundo) e a
## largada (cartão). Args: out=<prefixo> yaw=<graus> pitch=<graus> fog=<fração>
const FOV := 40.0
const FILL := 0.9
var out := "/tmp/ak"
var yaw := 90.0
var pitch := 55.0
var fog := 0.12
var frame := 0
var track
var cam: Camera3D


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() != 2:
			continue
		match kv[0]:
			"out": out = kv[1]
			"yaw": yaw = float(kv[1])
			"pitch": pitch = float(kv[1])
			"fog": fog = float(kv[1])


func _process(_d: float) -> bool:
	frame += 1
	if frame == 3:
		_run()
	return false


func _run() -> void:
	var gs = root.get_node("GameState")
	var data = gs.tracks[7]
	track = data.scene.instantiate()
	root.add_child(track)
	await process_frame
	_full_detail(track)
	cam = Camera3D.new()
	root.add_child(cam)
	cam.current = true
	# Vista de cima sem o forro (o teto da sala).
	var forro = track.find_child("Forro", true, false)
	if forro:
		forro.visible = false
	_aerial()
	await _settle()
	_save(out + ".escritorio_ativos_fundo.png")
	if forro:
		forro.visible = true
	_start_line()
	await _settle()
	_save(out + ".escritorio_ativos_cartao.png")
	quit()


func _settle() -> void:
	for i in 40:
		await process_frame


func _save(path: String) -> void:
	root.get_viewport().get_texture().get_image().save_png(path)
	print("SHOT ", path)


func _full_detail(node: Node) -> void:
	for child in node.get_children(true):
		_full_detail(child)
	if node is WorldEnvironment and node.environment:
		var env: Environment = node.environment.duplicate()
		env.fog_density *= fog
		node.environment = env
	elif node is GPUParticles3D:
		node.visible = false
	elif node is GeometryInstance3D:
		node.visibility_range_begin = 0.0
		node.visibility_range_end = 0.0
	elif node is DirectionalLight3D:
		node.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		node.directional_shadow_max_distance = 700.0


func _aerial() -> void:
	cam.fov = FOV
	cam.near = 40.0
	cam.far = 2000.0
	var pts := PackedVector3Array()
	var center := Vector3.ZERO
	for i in track.samples.size():
		var s: Vector3 = track.samples[i]
		var r: Vector3 = track.rights[i] * 9.0
		pts.append(s + r)
		pts.append(s - r)
		center += s
	center /= maxf(track.samples.size(), 1)
	var mn := Vector3(INF, INF, INF)
	var mx := -mn
	for p in pts:
		mn = mn.min(p)
		mx = mx.max(p)
	var target := Vector3((mn.x + mx.x) * 0.5, center.y, (mn.z + mx.z) * 0.5)
	var basis := Basis.from_euler(Vector3(deg_to_rad(-pitch), deg_to_rad(yaw), 0.0))
	var size := root.get_visible_rect().size
	var tan_v := tan(deg_to_rad(FOV) * 0.5) * FILL
	var tan_h := tan_v * size.x / size.y
	var inv := basis.inverse()
	var d := 0.0
	for p in pts:
		var q := inv * (p - target)
		d = maxf(d, maxf(absf(q.x) / tan_h, absf(q.y) / tan_v) + q.z)
	cam.global_transform = Transform3D(basis, target + basis.z * d)


func _start_line() -> void:
	cam.fov = 52.0
	cam.near = 0.05
	cam.far = 1000.0
	cam.global_position = track.get_transform_at(-38.0, -4.5).origin + Vector3.UP * 3.4
	cam.look_at(track.get_point_at(6.0) + Vector3.UP * 3.6, Vector3.UP)
