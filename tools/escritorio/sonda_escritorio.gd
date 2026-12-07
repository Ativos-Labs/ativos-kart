extends SceneTree
## Sonda do Escritório (janela de verdade): J1 no piloto automático. Fotos da câmera de
## corrida nas frações pedidas, registro de entradas/saídas da água, pulos (tempo no ar,
## distância) e voltas; no fim, vistas paradas. Args: out=<pasta> track=<índice>
## shots=0|1 laps=<n> cls=<0..2> fracs=a,b,c views=1 ink=1 (tinta do Juridiquês nos rivais)
var frame := 0
var race: Node
var ai
var out := "/tmp"
var track_index := 7
var shots := true
var laps := 2
var cls := 1
var views := true
var ink := false
var inked := false
var fracs := [0.01, 0.05, 0.075, 0.09, 0.16, 0.205, 0.22, 0.3, 0.38, 0.42, 0.46, 0.5, 0.56, 0.6, 0.62, 0.66, 0.72, 0.745, 0.8, 0.88, 0.95]
var next_i := 0
var lap_seen := 0
var was_under := false
var air_t := 0.0
var air_from := Vector3.ZERO
var air_frac := 0.0
var done_static := false
var max_air_y := -INF
var last_pos := {}
var respawns := 0


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() != 2:
			continue
		match kv[0]:
			"out": out = kv[1]
			"track": track_index = int(kv[1])
			"shots": shots = kv[1] == "1"
			"laps": laps = int(kv[1])
			"cls": cls = int(kv[1])
			"views": views = kv[1] == "1"
			"ink": ink = kv[1] == "1"
			"fracs":
				fracs = []
				for f in kv[1].split(","):
					fracs.append(float(f))


func _process(d: float) -> bool:
	frame += 1
	if frame == 2:
		var gs = root.get_node("GameState")
		gs.selected_track_index = track_index
		gs.mode = 1
		gs.laps = 99
		gs.speed_class = cls
		var devs: Array[int] = []
		gs.set_players(devs)
		race = load("res://scenes/race.tscn").instantiate()
		root.add_child(race)
		current_scene = race
	elif frame >= 4 and ai == null:
		if race.get("kart") == null:
			return false
		ai = load("res://scripts/kart_ai.gd").new()
		var line = load("res://scripts/racing_line.gd").build(race.track)
		ai.setup(race.kart, race.track, line, race._karts, 0.8)
		ai.pace = 1.0
		ai.rubber_band = 0.0
		race.kart.autopilot = func(k): return ai.drive(k)
		Engine.time_scale = 1.0 if shots else 3.0
		print("INFO track=", race.track.track_id, " length=", race.track.length)
		for kk in race._karts:
			kk.obstacle_hit.connect(func(_l, _s): print("HIT ", kk.name, " f=%.3f" % (fposmod(race.track.get_closest_index(race.track.to_local(kk.global_position)) * 1.0, race.track.samples.size()) / race.track.samples.size())))
	elif ai != null and race.state == 1:
		var tr = race.track
		var k = race.kart
		if ink and not inked:
			inked = true
			for kk in race._karts:
				if kk != k:
					race.items.effects.ink_mark(kk, 25.0)
		var f: float = fposmod(race.player.along, tr.length) / tr.length
		var lap := int(race.player.progress / tr.length)
		if frame % 90 == 0:
			print("FPS f=%.3f fps=%d draws=%d" % [f, Engine.get_frames_per_second(),
					RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
		if lap != lap_seen:
			lap_seen = lap
			print("LAP ", lap, " t=%.1f respawns=%d" % [race.race_time, respawns])
			next_i = 0
			if lap >= laps:
				if views and not done_static:
					done_static = true
					_static_views()
				elif not views:
					quit()
				return false
		for kk in race._karts:
			var pos: Vector3 = kk.global_position
			if last_pos.has(kk) and pos.distance_to(last_pos[kk]) > 25.0:
				respawns += 1
				var li = tr.get_closest_index(tr.to_local(last_pos[kk]))
				print("RESPAWN ", kk.name, " from f=%.3f y=%.1f" % [float(li) / tr.samples.size(), last_pos[kk].y])
			last_pos[kk] = pos
		if k.underwater != was_under:
			was_under = k.underwater
			print("WATER ", "in" if was_under else "out", " f=%.3f y=%.1f t=%.1f" % [f, k.global_position.y, race.race_time])
		if not k.is_on_floor():
			if air_t == 0.0:
				air_from = k.global_position
				air_frac = f
			air_t += d * Engine.time_scale
			max_air_y = maxf(max_air_y, k.global_position.y - air_from.y)
		else:
			if air_t > 0.45:
				print("AIR f=%.3f t=%.2fs dist=%.0fm peak=%.1fm under=%s v=%.1f land=%.3f y=%.1f" % [air_frac, air_t,
						Vector2(k.global_position.x - air_from.x, k.global_position.z - air_from.z).length(), max_air_y, k.underwater, k.speed, f, k.global_position.y])
			air_t = 0.0
			max_air_y = -INF
		if shots and lap_seen == 0 and next_i < fracs.size() and f >= fracs[next_i] and f < fracs[next_i] + 0.03:
			_save("corrida_%.3f" % fracs[next_i])
			next_i += 1
	return false


func _save(name: String) -> void:
	var img: Image = root.get_viewport().get_texture().get_image()
	img.save_png("%s/%s.png" % [out, name])
	print("SHOT ", name)


func _static_views() -> void:
	var tr = race.track
	var cam: Camera3D = race.camera
	cam.set_physics_process(false)
	cam.set_process(false)
	race.hud.visible = false
	var g: Transform3D = tr.global_transform
	var list := []
	var box: AABB = AABB(tr.samples[0], Vector3.ZERO)
	for p in tr.samples:
		box = box.expand(p)
	var c: Vector3 = g * box.get_center()
	list.append(["aerea", c + Vector3(0, 520, 420), c])
	var s0: Vector3 = g * tr.get_point_at(0.0)
	list.append(["largada", s0 + Vector3(-60, 30, 60), s0 + Vector3(0, 8, 0)])
	var cross: Vector3 = g * tr.get_point_at(0.071 * tr.length)
	list.append(["bancada_cruzamento", cross + Vector3(80, 25, 50), cross + Vector3(0, 10, 0)])
	var ramp: Vector3 = g * tr.get_point_at(0.44 * tr.length)
	list.append(["rampa_papelao", ramp + Vector3(0, 30, 90), ramp])
	var lip: Vector3 = g * tr.get_point_at(0.4746 * tr.length)
	list.append(["voo_mesa", lip + Vector3(10, 14, 70), lip + Vector3(-40, 6, 0)])
	list.append(["voo_mesa_atras", lip + Vector3(45, 10, 0), lip + Vector3(-40, 8, 0)])
	var edge: Vector3 = g * tr.get_point_at(0.619 * tr.length)
	list.append(["beirada_mesa", edge + Vector3(-60, 12, 70), edge + Vector3(-10, -6, 0)])
	var top: Vector3 = g * tr.get_point_at(0.55 * tr.length)
	list.append(["tampo_mesa", top + Vector3(40, 9, 0), top + Vector3(-30, 1, 0)])
	for zf: float in tr.obstacle_zones:
		var zp: Vector3 = g * tr.get_point_at(zf * tr.length)
		var zx: Transform3D = tr.get_transform_at(zf * tr.length)
		var rr: Vector3 = zx.basis.x
		list.append(["objetos_%.3f" % zf, zp + Vector3(0, 30, 0) - zx.basis.z * -70.0, zp + Vector3(0, 10, 0)])
		list.append(["objetos_lado_%.3f" % zf, zp + rr * 80.0 + Vector3(0, 30, 0), zp + Vector3(0, 12, 0)])
	list.append(["sala", c + Vector3(300, 60, 250), c])
	list.append(["chao", c + Vector3(-150, 6, 120), c + Vector3(0, 20, 0)])
	var forro = tr.find_child("Forro", true, false)
	for v in list:
		if forro:
			forro.visible = v[0] != "aerea"
		cam.global_transform = Transform3D(Basis.looking_at(v[2] - v[1], Vector3.UP), v[1])
		cam.reset_physics_interpolation()
		for i in 10:
			await process_frame
		_save("vista_" + v[0])
	# Sequência das coisas caindo da mesa (trecho 1), com o relógio parado em cada fase.
	var ob = tr.obstacles
	if ob:
		ob.external_clock = true
		race.set_physics_process(false)
		ob.set_physics_process(false)
		var zf: float = tr.obstacle_zones[0]
		var zx: Transform3D = tr.get_transform_at(zf * tr.length)
		var zp: Vector3 = g * zx.origin
		var eye: Vector3 = zp + zx.basis.z * 30.0 + zx.basis.x * 4.0 + Vector3(0, 6, 0)
		cam.global_transform = Transform3D(Basis.looking_at(zp + Vector3(0, 9, 0) - zx.basis.z * 9.0 - eye, Vector3.UP), eye)
		var m = ob._movers[0]
		for k in 16:
			var u := k * 0.63
			ob.clock = u - m.phase
			ob._update_movers(ob.clock)
			for i in 4:
				await process_frame
			_save("queda_%02d" % k)
	quit()
