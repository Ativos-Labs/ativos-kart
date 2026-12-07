class_name KartVisual
extends Node3D
## Modelo do kart com o piloto: rodas girando, volante virando e o personagem sentado
## no banco segurando o volante. Usado na corrida, no menu e nas telas de seleção.
##
## Rodas e volante podem ser nós do modelo ou ossos de um Skeleton3D (karts com
## esqueleto): o nome em KartData é procurado primeiro entre os nós e depois entre os
## ossos. Os giros são calculados no espaço deste nó (frente = -Z, direita = +X).

## Uma peça móvel do modelo (roda ou volante): um nó ou um osso.
class Part:
	var node: Node3D
	var skeleton: Skeleton3D
	var bone := -1
	## Transformação da peça em repouso, relativa ao KartVisual.
	var rest: Transform3D
	## Inversa da transformação do pai da peça (nó pai ou osso pai) relativa ao KartVisual.
	var parent_inv: Transform3D

	## Aplica `pivot` (espaço do KartVisual) sobre a pose de repouso.
	func apply(pivot: Transform3D) -> void:
		var local := parent_inv * pivot * rest
		if node:
			node.transform = local
		else:
			skeleton.set_bone_pose_position(bone, local.origin)
			skeleton.set_bone_pose_rotation(bone, local.basis.get_rotation_quaternion())


## Velocidade de ré (m/s) a partir da qual o piloto olha para trás.
const REVERSE_LOOK_SPEED := 1.5
## Moto: velocidade de ré (m/s) em que o piloto desce para empurrar e quanto (m) a moto
## anda para a frente com ele em pé até ele subir de volta.
const PUSH_START_SPEED := 1.0
const REMOUNT_DISTANCE := 1.5
## Celerino e adversários na moto: fração da perna até onde o tornozelo desce rumo à
## pedaleira (0,84 ≈ joelho a 115°, como o dos pilotos do padrão na Motoca).
const BIKE_FOOT_REACH := 0.84
## Mão direita levantada (Fila do tribunal, segurando a senha): onde fica o punho e para
## onde aponta o polegar (para cima: a mão fechada segura a borda de baixo da senha, em
## pé). Celerino: em relação ao banco (KartData.seat_position), para kart_scale 0,55.
## Pilotos do padrão: em relação à origem do piloto (KartData.driver_origin), ao lado da
## cabeça, com o cotovelo dobrado.
const RAISED_HAND := Vector3(0.34, 0.92, -0.02)
const RAISED_HAND_STANDARD := Vector3(0.24, 0.66, 0.03)
const RAISED_THUMB := Vector3.UP

var kart_data: KartData
var character: CharacterData
var model: Node3D
var driver: CharacterRig

## Ângulo atual do volante (rad, positivo = esquerda).
var wheel_turn := 0.0
## 0 = mão direita no volante, 1 = levantada em raised_hand_point() (a Fila do tribunal
## leva de um ao outro).
var hand_raise := 0.0

var _spin_front := 0.0
var _spin_rear := 0.0
var _wheel_steer := 0.0
var _front_wheels: Array[Part] = []
var _rear_wheels: Array[Part] = []
var _steering: Array[Part] = []
## Moto: metros andados para a frente desde que o piloto desceu para empurrar.
var _forward_since_push := 0.0


func setup(p_kart: KartData, p_character: CharacterData) -> void:
	kart_data = p_kart
	character = p_character
	for child in get_children():
		child.queue_free()
	model = p_kart.instantiate_model()
	add_child(model)
	_front_wheels = _find_parts(p_kart.front_wheels)
	_rear_wheels = _find_parts(p_kart.rear_wheels)
	_steering = _find_parts(p_kart.steering_wheel_nodes)
	# Sem nomes de rodas no .tres as rodas ficam paradas em todo lugar (já aconteceu
	# de um ResourceSaver regravar os karts sem essas listas).
	if _front_wheels.is_empty() and _rear_wheels.is_empty():
		push_warning("Kart '%s' sem rodas mapeadas (front_wheels/rear_wheels): as rodas não vão girar." % p_kart.display_name)
	driver = null
	if p_character and p_character.model_scene:
		driver = p_character.instantiate_rig()
		driver.cockpit = p_kart.cockpit()
		if p_character.standard_fit:
			# Encaixe piloto × kart: escala 1 e origem na origem do piloto do veículo (fora
			# de qualquer escala do modelo do kart); a pose sentada faz o resto.
			driver.setup_drive(1.0, 0.0, p_kart.is_bike())
			driver.position = p_kart.driver_origin()
			if p_kart.foot_point != Vector3.ZERO:
				driver.foot_target_r = p_kart.foot_point
				driver.foot_target_l = p_kart.foot_point * Vector3(-1.0, 1.0, 1.0)
				driver.has_foot_targets = true
		else:
			driver.setup_drive(p_character.kart_scale, p_character.seat_height, p_kart.is_bike(),
					p_character.seat_forward)
			driver.position = p_kart.seat_position
			var foot := p_kart.seat_foot_point if p_kart.seat_foot_point != Vector3.ZERO else p_kart.foot_point
			if p_kart.is_bike() and foot != Vector3.ZERO:
				# Na moto as pernas da pose de kart (esticadas para a frente, juntas) entram no
				# tanque: elas descem por fora da carenagem, com o joelho dobrado como o dos
				# pilotos do padrão.
				driver.foot_target_r = foot
				driver.foot_target_l = foot * Vector3(-1.0, 1.0, 1.0)
				driver.foot_reach = BIKE_FOOT_REACH
				driver.has_foot_targets = true
		driver.rotation = Vector3(0.0, PI, 0.0)
		if p_kart.is_bike():
			# Empurrando de ré: em pé do lado esquerdo, entre o guidão e o selim.
			var grip := hand_grip(-1)[0]
			driver.push_stand_point = Vector3(grip.x - 0.22, 0.0, (grip.z + _saddle_point().z) * 0.5)
		add_child(driver)
	_update_steering(0.0)


## Atualiza rodas, volante e piloto. `steer` positivo = esquerda. `rear_slip` (m/s) é
## o quanto as rodas de trás giram a mais que o chão (patinando parado na largada).
func update_motion(delta: float, speed: float, steer: float, drift_dir := 0, rear_slip := 0.0) -> void:
	if kart_data == null:
		return
	var dist := speed * delta
	_spin_front = wrapf(_spin_front + dist / kart_data.front_wheel_radius, 0.0, TAU)
	_spin_rear = wrapf(_spin_rear + (dist + rear_slip * delta) / kart_data.rear_wheel_radius, 0.0, TAU)
	var steer_target := steer * 0.45
	if drift_dir != 0:
		steer_target = drift_dir * 0.2 + steer * 0.2
	_wheel_steer = lerpf(_wheel_steer, steer_target, 1.0 - exp(-14.0 * delta))
	# Rodar para a frente (-Z) = girar em volta de +X com ângulo negativo.
	for part in _front_wheels:
		part.apply(_pivot(part.rest.origin, Basis(Vector3.UP, _wheel_steer) * Basis(Vector3.RIGHT, -_spin_front)))
	for part in _rear_wheels:
		part.apply(_pivot(part.rest.origin, Basis(Vector3.RIGHT, -_spin_rear)))

	# Volante: no drift ele fica virado para o lado da derrapagem.
	var turn_target := steer * 0.85
	if drift_dir != 0:
		turn_target = drift_dir * 0.55 + steer * 0.4
	wheel_turn = lerpf(wheel_turn, turn_target, 1.0 - exp(-10.0 * delta))
	_update_steering(wheel_turn)
	if driver:
		driver.steer = steer
		driver.drift_dir = drift_dir
		# Ré: olha para trás a partir de REVERSE_LOOK_SPEED e volta a olhar para a frente
		# quase parado (sem ficar virando e desvirando perto do zero).
		if speed < -REVERSE_LOOK_SPEED:
			driver.reversing = true
		elif speed > -REVERSE_LOOK_SPEED * 0.3:
			driver.reversing = false
		if kart_data.is_bike():
			# Moto: desce para empurrar dando ré e sobe de novo depois de andar um pouco
			# para a frente (parado, continua em pé do lado).
			if speed < -PUSH_START_SPEED:
				driver.pushing = true
				_forward_since_push = 0.0
			elif driver.pushing and speed > 0.0:
				_forward_since_push += speed * delta
				if _forward_since_push > REMOUNT_DISTANCE:
					driver.pushing = false
			driver.walk_speed = -speed / maxf(scale.x, 0.01)


## Pontos de contato das rodas de trás com o chão (espaço deste nó, y = 0): onde
## nascem as marcas de pneu e a poeira. Moto = uma roda; kart sem rodas mapeadas (ou
## com o eixo inteiro num nó só) = duas rodas genéricas.
func rear_contact_points() -> PackedVector3Array:
	var out := PackedVector3Array()
	for part in _rear_wheels:
		out.append(Vector3(part.rest.origin.x, 0.0, part.rest.origin.z))
	var bike := kart_data != null and kart_data.turn_lean_degrees > 0.0
	if out.size() == 1 and not bike:
		var z := out[0].z
		out = PackedVector3Array([Vector3(-0.66, 0.0, z), Vector3(0.66, 0.0, z)])
	elif out.is_empty():
		out = PackedVector3Array([Vector3(-0.66, 0.0, 0.8), Vector3(0.66, 0.0, 0.8)])
	return out


## Meio do eixo da frente (espaço deste nó, no chão): em volta dele a traseira balança
## quando o kart patina parado na largada.
func front_axle_center() -> Vector3:
	if _front_wheels.is_empty():
		return Vector3(0.0, 0.0, -0.7)
	var z := 0.0
	for part in _front_wheels:
		z += part.rest.origin.z
	return Vector3(0.0, 0.0, z / _front_wheels.size())


func _update_steering(angle: float) -> void:
	var axis := kart_data.steering_wheel_axis.normalized()
	var pivot := _pivot(kart_data.steering_wheel_center, Basis(axis, angle))
	for part in _steering:
		part.apply(pivot)
	if driver:
		# Se o volante faz parte da carroceria (não gira), as mãos ficam paradas nele.
		var hand_turn := angle if not _steering.is_empty() else 0.0
		var left := hand_grip(-1, hand_turn)
		var right := hand_grip(1, hand_turn)
		if hand_raise > 0.0:
			right[0] = right[0].lerp(raised_hand_point(), hand_raise)
			right[1] = right[1].lerp(RAISED_THUMB, hand_raise).normalized()
		var push := driver.push_amount()
		if push > 0.0:
			# Empurrando do lado: a mão direita sai do guidão e apoia no selim.
			right[0] = right[0].lerp(_saddle_point() + Vector3(-0.1, 0.06, 0.0), push)
			right[1] = right[1].lerp(Vector3.FORWARD, push).normalized()
		driver.hand_target_l = left[0]
		driver.hand_grip_l = left[1]
		driver.hand_target_r = right[0]
		driver.hand_grip_r = right[1]
		driver.has_hand_targets = true


## Selim da moto (espaço deste nó).
func _saddle_point() -> Vector3:
	return kart_data.seat_point if kart_data.seat_point != Vector3.ZERO else kart_data.seat_position


## Escala do kart com o piloto nas telas de seleção (KartScale.SHOWCASE): os veículos altos
## (piloto sentado no alto) crescem menos, para o conjunto caber no palco. Depois de setup.
func showcase_scale() -> float:
	if kart_data == null:
		return KartScale.SHOWCASE
	# Topo da cabeça do piloto sentado (o Henrique, o mais alto; na moto, a POSE_Moto).
	var head := kart_data.driver_origin().y + (0.99 if kart_data.is_bike() else 0.87)
	var top := maxf(head, GliderVisual.kart_bounds(self).end.y)
	return minf(KartScale.SHOWCASE, KartScale.SHOWCASE_HEIGHT / maxf(top, 0.1))


## Onde fica o punho direito levantado (espaço deste nó), ao lado da cabeça do piloto.
func raised_hand_point() -> Vector3:
	if character and character.standard_fit:
		return kart_data.driver_origin() + RAISED_HAND_STANDARD
	var size := character.kart_scale / 0.55 if character else 1.0
	return kart_data.seat_position + RAISED_HAND * size


## Pegada de uma mão (`side`: -1 = esquerda, 1 = direita) com o volante girado `turn`
## rad, no espaço deste nó: [ponto da barra que passa por dentro do punho, direção da
## barra para o lado do polegar (no aro: rumo ao topo do volante)].
func hand_grip(side: int, turn := 0.0) -> PackedVector3Array:
	var center := kart_data.steering_wheel_center
	var axis := kart_data.steering_wheel_axis.normalized()
	var spin := Basis(axis, turn)
	var point: Vector3
	var thumb: Vector3
	if kart_data.hand_grip_point != Vector3.ZERO:
		point = kart_data.hand_grip_point
		thumb = kart_data.hand_grip_axis.normalized() if kart_data.hand_grip_axis != Vector3.ZERO else Vector3.UP
		if side < 0:
			point.x = 2.0 * center.x - point.x
			thumb.x = -thumb.x
	else:
		var up := (Vector3.UP - axis * axis.dot(Vector3.UP)).normalized()
		var right := up.cross(axis)
		var a := deg_to_rad(kart_data.hand_angle) * side
		point = center + (right * sin(a) + up * cos(a)) * kart_data.steering_wheel_radius
		# Tangente do aro rumo ao topo (a → 0).
		thumb = (up * sin(a) - right * cos(a)) * side
	return PackedVector3Array([center + spin * (point - center), spin * thumb])


## Rotação `basis` em volta do ponto `center` (espaço deste nó).
static func _pivot(center: Vector3, basis: Basis) -> Transform3D:
	return Transform3D(basis, center) * Transform3D(Basis.IDENTITY, -center)


## Procura cada nome entre os nós do modelo e, se não achar, entre os ossos.
func _find_parts(names: PackedStringArray) -> Array[Part]:
	var parts: Array[Part] = []
	if names.is_empty():
		return parts
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	for part_name in names:
		var part := Part.new()
		var node := model.find_child(part_name, true, false) as Node3D
		if node:
			part.node = node
			var parent_rel := _relative_to_self(node.get_parent())
			part.rest = parent_rel * node.transform
			part.parent_inv = parent_rel.affine_inverse()
			parts.append(part)
			continue
		for s in skeletons:
			var skeleton := s as Skeleton3D
			var bone := skeleton.find_bone(part_name)
			if bone < 0:
				continue
			var skel_rel := _relative_to_self(skeleton)
			var parent_bone := skeleton.get_bone_parent(bone)
			var parent_global := skeleton.get_bone_global_rest(parent_bone) if parent_bone >= 0 else Transform3D.IDENTITY
			part.skeleton = skeleton
			part.bone = bone
			part.rest = skel_rel * skeleton.get_bone_global_rest(bone)
			part.parent_inv = (skel_rel * parent_global).affine_inverse()
			parts.append(part)
			break
		if part.node == null and part.skeleton == null:
			push_warning("Peça '%s' não encontrada no kart '%s'." % [part_name, kart_data.display_name])
	return parts


## Transformação de `node` relativa a este nó (funciona mesmo fora da árvore).
func _relative_to_self(node: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	while node != null and node != self:
		if node is Node3D:
			t = (node as Node3D).transform * t
		node = node.get_parent()
	return t
