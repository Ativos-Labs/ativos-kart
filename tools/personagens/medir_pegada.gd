extends SceneTree
## Mede a pegada das mãos de um piloto no volante (`grip_point` e `grip_axis` do
## CharacterSkeleton, e a da mão direita quando a pose é assimétrica).
##
## É a conta do documento "Encaixe Piloto × Kart": na `drive_kart` (a POSE_Kart do modelo,
## sem IK) as mãos fecham em volta de um aro de referência que é o mesmo para todos os
## pilotos (Ø 0,217 m na linha de pega, inclinado 59°, mãos a 70° do topo, pegas em
## (±0,102; 0,339; 0,215) no espaço do piloto). A pegada é o ponto da barra que passa por
## dentro da mão fechada e a direção dela rumo ao topo do volante (o lado do polegar), os
## dois levados para o espaço do osso da mão. O aro vem do Kart Padrão (`hand_grip` do
## KartVisual), que usa essas mesmas medidas.
##
## Confira com um piloto que já tem pegada (jarbas, henrique, ulysses, rafael): tem de dar
## os números do `<nome>_esqueleto.tres`.
##
##   Godot --headless --path . -s res://tools/personagens/medir_pegada.gd -- <personagem>
##
## <personagem> = nome do .tres em res://data/personagens/ (o `.tres` aponta o modelo e a
## biblioteca de animações). Imprime também as linhas prontas para colar no esqueleto.

var _f := 0


func _process(_d: float) -> bool:
	_f += 1
	if _f < 2:
		return false
	var args := OS.get_cmdline_user_args()
	_run(args[0] if args.size() > 0 else "henrique")
	return true


func _run(who: String) -> void:
	CharacterMesh.enabled = false
	var data: CharacterData = load("res://data/personagens/%s.tres" % who)
	var sd: CharacterSkeleton = data.skeleton
	var kart: KartData = load("res://data/karts/standard_kart.tres")
	var kv := KartVisual.new()
	root.add_child(kv)
	kv.setup(kart, data)

	# Aro de referência no espaço do piloto (o piloto fica na origem do veículo, virado
	# para o outro lado: o kart olha para -Z).
	var to_pilot := Transform3D(Basis(Vector3.UP, PI), kart.driver_origin()).affine_inverse()
	var grips := {}
	for side in [-1, 1]:
		var g := kv.hand_grip(side)
		grips[side] = [to_pilot * g[0], to_pilot.basis * g[1]]
	kv.free()

	# O modelo na pose sentada, sem IK.
	var model := (data.model_scene as PackedScene).instantiate() as Node3D
	root.add_child(model)
	var skeleton := model.find_child("Skeleton3D", true, false) as Skeleton3D
	var anim: Animation = sd.animations.get_animation(sd.drive_pose)
	for t in anim.get_track_count():
		var bone := skeleton.find_bone(anim.track_get_path(t).get_concatenated_subnames())
		if bone < 0:
			continue
		match anim.track_get_type(t):
			Animation.TYPE_POSITION_3D:
				skeleton.set_bone_pose_position(bone, anim.position_track_interpolate(t, 0.0))
			Animation.TYPE_ROTATION_3D:
				skeleton.set_bone_pose_rotation(bone, anim.rotation_track_interpolate(t, 0.0))
			Animation.TYPE_SCALE_3D:
				skeleton.set_bone_pose_scale(bone, anim.scale_track_interpolate(t, 0.0))
	var sk_to_model: Transform3D = model.global_transform.affine_inverse() * skeleton.global_transform
	var out := {}
	for pair in [[-1, 0, "LeftHand"], [1, 1, "RightHand"]]:
		var hand := skeleton.find_bone(pair[2])
		var hand_pose: Transform3D = sk_to_model * skeleton.get_bone_global_pose(hand)
		var want: Array = grips[pair[0]]
		var point: Vector3 = hand_pose.affine_inverse() * (want[0] as Vector3)
		var axis: Vector3 = (hand_pose.basis.inverse() * (want[1] as Vector3)).normalized()
		out[pair[0]] = [point, axis]
		print("%s: grip_point (%.4f, %.4f, %.4f)  grip_axis (%.4f, %.4f, %.4f)" % [pair[2],
				point.x, point.y, point.z, axis.x, axis.y, axis.z])
	model.free()

	var left: Array = out[-1]
	var right: Array = out[1]
	var mirror_point := Vector3(-(left[0] as Vector3).x, (left[0] as Vector3).y, (left[0] as Vector3).z)
	var mirror_axis := Vector3(-(left[1] as Vector3).x, (left[1] as Vector3).y, (left[1] as Vector3).z)
	var d_point := ((right[0] as Vector3) - mirror_point).length()
	var d_axis := ((right[1] as Vector3) - mirror_axis).length()
	print("a mão direita %s o espelho da esquerda (ponto %.1f mm, eixo %.3f)" % [
			"é" if d_point < 0.001 and d_axis < 0.01 else "NÃO é", d_point * 1000.0, d_axis])
	print("--- no %s_esqueleto.tres:" % who)
	print("grip_point = Vector3(%s)" % _v(left[0]))
	print("grip_axis = Vector3(%s)" % _v(left[1]))
	if d_point >= 0.001 or d_axis >= 0.01:
		print("grip_point_right = Vector3(%s)" % _v(right[0]))
		print("grip_axis_right = Vector3(%s)" % _v(right[1]))


static func _v(v: Vector3) -> String:
	var parts := []
	for x in [v.x, v.y, v.z]:
		var s := "%.4f" % x
		if "." in s:
			s = s.rstrip("0").rstrip(".")
		parts.append("0" if s == "-0" else s)
	return ", ".join(parts)
