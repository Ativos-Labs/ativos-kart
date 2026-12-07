@tool
class_name OfficeWorker
extends Node3D
## Funcionário gigante do Escritório Ativos (Track.office_track), feito de peças simples
## (sapatos, pernas, tronco com gravata ou crachá, braços, mãos, cabeça e cabelo) e
## posado por cinemática inversa: a pose diz onde ficam o quadril, os pés e as mãos, e
## os joelhos e cotovelos se ajeitam sozinhos (`pose`). Espaço local: pés no chão
## (y = 0), olhando para -Z.
## - Andando (`path` com 2+ pontos): dá a volta num caminho fechado com o passo
##   balançando as pernas e os braços (não anda no editor).
## - Parado: quem usa chama `pose` (o funcionário que pega o que caiu da mesa, em
##   TrackObstacles) ou `bake` (sentado à mesa, junto com o resto da decoração numa
##   malha só, sem nó por peça).

## Medidas (m) na escala do escritório: 1 cm de verdade = 25 cm aqui.
const ANKLE := 2.0
const SHIN := 11.0
const THIGH := 11.0
const HIP_HALF := 2.7
const TORSO := 15.5
const TORSO_W := 10.6
const TORSO_D := 6.4
const SHOULDER_HALF := 5.0
const SHOULDER_DROP := 1.8
const UPPER_ARM := 8.2
const FOREARM := 7.6
const HAND_R := 1.7
const HEAD_R := 3.6
const NECK := 2.6
## Altura do quadril em pé (pernas quase esticadas).
const STAND_HIP := ANKLE + (SHIN + THIGH) * 0.985
## Passada (m por ciclo de passo) e velocidade de quem anda (m/s).
const STRIDE := 15.0
const WALK_SPEED := 9.0

const SKINS: Array[Color] = [Color(0.96, 0.8, 0.66), Color(0.86, 0.64, 0.47), Color(0.68, 0.47, 0.32),
		Color(0.45, 0.3, 0.2), Color(0.98, 0.86, 0.75)]
const HAIRS: Array[Color] = [Color(0.12, 0.09, 0.07), Color(0.35, 0.22, 0.12), Color(0.75, 0.58, 0.3),
		Color(0.55, 0.55, 0.57), Color(0.5, 0.2, 0.1)]
const SHIRTS: Array[Color] = [Color(0.96, 0.96, 0.98), Color(0.62, 0.75, 0.93), Color(0.15, 0.24, 0.75),
		Color(0.88, 0.62, 0.66), Color(0.55, 0.7, 0.55), Color(0.97, 0.88, 0.6), Color(0.3, 0.3, 0.34)]
const PANTS: Array[Color] = [Color(0.13, 0.15, 0.22), Color(0.25, 0.25, 0.28), Color(0.42, 0.36, 0.28),
		Color(0.2, 0.28, 0.45), Color(0.55, 0.52, 0.48)]
const TIES: Array[Color] = [Color(0.15, 0.24, 0.75), Color(0.94, 0.17, 0.18), Color(1.0, 0.82, 0.1),
		Color(0.1, 0.1, 0.12)]

## Peças (nome → malha unitária).
static var _meshes := {}
static var _materials := {}

## Caminho fechado para andar (espaço do pai) e de onde começa (m).
var path := PackedVector3Array()
var offset := 0.0
var speed := WALK_SPEED

var skin := SKINS[0]
var hair := HAIRS[0]
var shirt := SHIRTS[0]
var pants := PANTS[0]
var tie := TIES[0]
## Gravata (false = crachá azul pendurado).
var has_tie := true
## Cabelo comprido (preso atrás).
var long_hair := false

var _parts := {}
var _cum := PackedFloat32Array()
var _d := 0.0
var _seg := 0


## Sorteia as cores e o cabelo.
func randomize_look(rng: RandomNumberGenerator) -> void:
	skin = SKINS[rng.randi() % SKINS.size()]
	hair = HAIRS[rng.randi() % HAIRS.size()]
	shirt = SHIRTS[rng.randi() % SHIRTS.size()]
	pants = PANTS[rng.randi() % PANTS.size()]
	tie = TIES[rng.randi() % TIES.size()]
	has_tie = rng.randf() < 0.55
	long_hair = rng.randf() < 0.4


## Cria as peças (nós). Chame depois de escolher as cores.
func build() -> void:
	for part in _part_list():
		var mi := MeshInstance3D.new()
		mi.name = part[0]
		mi.mesh = _mesh(part[1])
		mi.material_override = _material(part[2])
		add_child(mi)
		_parts[part[0]] = mi
	pose(stand_pose())


func _ready() -> void:
	set_process(false)
	if Engine.is_editor_hint() or path.size() < 2:
		return
	var n := path.size()
	_cum.resize(n + 1)
	_cum[0] = 0.0
	for i in n:
		_cum[i + 1] = _cum[i] + path[i].distance_to(path[(i + 1) % n])
	_d = fposmod(offset, _cum[n])
	set_process(true)
	_walk(0.0)


func _process(delta: float) -> void:
	_walk(delta)


# --- Peças -------------------------------------------------------------------------------

## [nome, malha, cor] de cada peça.
func _part_list() -> Array:
	var list := [
		["SapatoE", "shoe", Color(0.1, 0.08, 0.07)], ["SapatoD", "shoe", Color(0.1, 0.08, 0.07)],
		["CanelaE", "limb", pants], ["CanelaD", "limb", pants],
		["CoxaE", "limb", pants], ["CoxaD", "limb", pants],
		["Tronco", "limb", shirt],
		["BracoE", "limb", shirt], ["BracoD", "limb", shirt],
		["AntebracoE", "limb", shirt], ["AntebracoD", "limb", shirt],
		["MaoE", "ball", skin], ["MaoD", "ball", skin],
		["Pescoco", "limb", skin], ["Cabeca", "ball", skin], ["Cabelo", "ball", hair],
		["Gravata", "box", tie if has_tie else Color(0.15, 0.24, 0.75)],
	]
	if long_hair:
		list.append(["Coque", "ball", hair])
	return list


static func _mesh(key: String) -> Mesh:
	if _meshes.has(key):
		return _meshes[key]
	var m: Mesh
	match key:
		"limb":
			var c := CapsuleMesh.new()
			c.radius = 0.5
			c.height = 2.0
			c.radial_segments = 12
			c.rings = 3
			m = c
		"ball":
			var s := SphereMesh.new()
			s.radius = 1.0
			s.height = 2.0
			s.radial_segments = 14
			s.rings = 8
			m = s
		"shoe":
			var c := CapsuleMesh.new()
			c.radius = 0.5
			c.height = 2.0
			c.radial_segments = 10
			c.rings = 2
			m = c
		_:
			var b := BoxMesh.new()
			b.size = Vector3.ONE
			m = b
	_meshes[key] = m
	return m


static func _material(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if _materials.has(key):
		return _materials[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.75
	_materials[key] = m
	return m


# --- Pose --------------------------------------------------------------------------------

## Em pé, parado, braços soltos.
func stand_pose() -> Dictionary:
	return {"hip": Vector3(0.0, STAND_HIP, 0.0), "lean": 0.0, "feet": [Vector3(-HIP_HALF, ANKLE, 0.0), Vector3(HIP_HALF, ANKLE, 0.0)]}


## Sentado numa cadeira (assento a `seat` m do chão) com as mãos no teclado em `hands`.
static func seated_pose(seat: float, hands: Array) -> Dictionary:
	return {"hip": Vector3(0.0, seat + 2.4, 0.0), "lean": -0.08,
			"feet": [Vector3(-HIP_HALF - 0.4, ANKLE, -THIGH + 0.5), Vector3(HIP_HALF + 0.4, ANKLE, -THIGH - 0.5)],
			"hands": hands, "knee_pole": Vector3(0.0, 1.0, -1.0)}


## Posa o corpo. `p`: "hip" (meio do quadril), "lean" (rad, + = inclinado para a
## frente), "feet" [esq, dir] (tornozelos), opcionais "hands" [esq, dir] (null = braço
## solto), "yaw" (giro do tronco, rad), "knee_pole" (para onde os joelhos dobram).
func pose(p: Dictionary) -> void:
	for part in _pose_parts(p):
		var mi: MeshInstance3D = _parts.get(part[0])
		if mi:
			mi.transform = part[1]


## Transformações de cada peça na pose `p`: [[nome, Transform3D], ...].
func _pose_parts(p: Dictionary) -> Array:
	var out := []
	var hip: Vector3 = p.hip
	var lean: float = p.get("lean", 0.0)
	var yaw: float = p.get("yaw", 0.0)
	var feet: Array = p.feet
	var hands: Array = p.get("hands", [null, null])
	var knee_pole: Vector3 = p.get("knee_pole", Vector3(0.0, 0.0, -1.0))
	var tb := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -lean)
	# Pernas.
	for k in 2:
		var side := -1.0 if k == 0 else 1.0
		var tag := "E" if k == 0 else "D"
		var h := hip + Basis(Vector3.UP, yaw) * Vector3(side * HIP_HALF, -1.2, 0.0)
		var ankle: Vector3 = feet[k]
		var leg := _ik(h, ankle, THIGH, SHIN, h + knee_pole * 10.0 + Vector3(side * 1.5, 0.0, 0.0))
		out.append(["Coxa" + tag, _limb(h, leg[0], 2.5)])
		out.append(["Canela" + tag, _limb(leg[0], leg[1], 2.0)])
		var fwd := Basis(Vector3.UP, yaw) * Vector3(side * 0.12, 0.0, -1.0).normalized()
		var foot_c: Vector3 = leg[1] + fwd * 1.7 + Vector3(0.0, -ANKLE + 1.05, 0.0)
		var fb := (Basis.looking_at(fwd, Vector3.UP) * Basis.from_scale(Vector3(2.6, 2.1, 3.3)))
		out.append(["Sapato" + tag, Transform3D(fb * Basis(Vector3.RIGHT, PI * 0.5), foot_c)])
	# Tronco, pescoço e cabeça.
	var neck := hip + tb * Vector3(0.0, TORSO, 0.0)
	var mid := (hip + neck) * 0.5
	out.append(["Tronco", Transform3D((tb * Basis.from_scale(Vector3(TORSO_W, (TORSO + 3.0) * 0.5, TORSO_D))), mid)])
	var head := neck + tb * Vector3(0.0, NECK + HEAD_R * 0.75, -0.3)
	out.append(["Pescoco", _limb(neck - tb.y * 1.0, head, 1.7)])
	out.append(["Cabeca", Transform3D((tb * Basis.from_scale(Vector3(HEAD_R * 0.92, HEAD_R * 1.05, HEAD_R))), head)])
	out.append(["Cabelo", Transform3D((tb * Basis.from_scale(Vector3(HEAD_R * 0.98, HEAD_R * 0.8, HEAD_R * 1.02))),
			head + tb * Vector3(0.0, 1.0, 0.45))])
	out.append(["Coque", Transform3D((tb * Basis.from_scale(Vector3.ONE * 1.7)), head + tb * Vector3(0.0, 0.6, 3.6))])
	# Gravata (ou crachá) na frente do peito.
	var tie_len := 7.0 if has_tie else 3.0
	var tie_c := neck + tb * Vector3(0.0, -2.0 - tie_len * 0.5, -TORSO_D * 0.5 - 0.15)
	var tie_w := 1.3 if has_tie else 2.0
	out.append(["Gravata", Transform3D((tb * Basis.from_scale(Vector3(tie_w, tie_len, 0.4))), tie_c)])
	# Braços.
	for k in 2:
		var side := -1.0 if k == 0 else 1.0
		var tag := "E" if k == 0 else "D"
		var sh := neck + tb * Vector3(side * SHOULDER_HALF, -SHOULDER_DROP, 0.0)
		var target = hands[k] if k < hands.size() else null
		if target == null:
			# Solto ao lado do corpo, um pouco para fora.
			target = sh + tb * Vector3(side * 1.4, -(UPPER_ARM + FOREARM) * 0.97, -0.6)
		var pole := sh + tb * Vector3(side * 4.0, -3.0, 8.0)
		var arm := _ik(sh, target, UPPER_ARM, FOREARM, pole)
		out.append(["Braco" + tag, _limb(sh, arm[0], 1.75)])
		out.append(["Antebraco" + tag, _limb(arm[0], arm[1], 1.45)])
		var dir: Vector3 = (arm[1] - arm[0]).normalized()
		out.append(["Mao" + tag, Transform3D((Basis() * Basis.from_scale(Vector3(HAND_R, HAND_R * 1.15, HAND_R))), arm[1] + dir * HAND_R * 0.7)])
	return out


## Põe as peças da pose `p` numa malha só (`st`, cor por vértice), com `xform` do corpo.
func bake(st: MeshMerge, xform: Transform3D, p: Dictionary) -> void:
	var colors := {}
	for part in _part_list():
		colors[part[0]] = [part[1], part[2]]
	for part in _pose_parts(p):
		if not colors.has(part[0]):
			continue
		var info: Array = colors[part[0]]
		st.append_from(_mesh(info[0]) as PrimitiveMesh, 0, xform * (part[1] as Transform3D), info[1])


## Mão no fim do braço que sai de `sh` para `target` (cinemática inversa de dois ossos):
## [cotovelo/joelho, ponta]. Se não alcança, estica na direção do alvo.
static func _ik(a: Vector3, target: Vector3, l1: float, l2: float, pole: Vector3) -> Array:
	var d := target - a
	var dist := clampf(d.length(), absf(l1 - l2) + 0.05, l1 + l2 - 0.05)
	var dir := d.normalized() if d.length_squared() > 0.0001 else Vector3.DOWN
	var x := (l1 * l1 - l2 * l2 + dist * dist) / (2.0 * dist)
	var h := sqrt(maxf(l1 * l1 - x * x, 0.0))
	var pd := pole - a
	pd -= dir * pd.dot(dir)
	if pd.length_squared() < 0.0001:
		pd = dir.cross(Vector3.RIGHT)
	pd = pd.normalized()
	return [a + dir * x + pd * h, a + dir * dist]


## Cápsula de `a` até `b` com raio `r` (as pontas arredondadas passam um pouco das juntas).
static func _limb(a: Vector3, b: Vector3, r: float) -> Transform3D:
	var d := b - a
	var len := d.length()
	var y := d / maxf(len, 0.001)
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	var basis := (Basis(x, y, z) * Basis.from_scale(Vector3(r * 2.0, (len + r * 1.2) * 0.5, r * 2.0)))
	return Transform3D(basis, (a + b) * 0.5)


# --- Andando -----------------------------------------------------------------------------

func _walk(delta: float) -> void:
	var total := _cum[_cum.size() - 1]
	_d = fposmod(_d + speed * delta, total)
	var n := path.size()
	for _k in n:
		if _d >= _cum[_seg] and _d < _cum[_seg + 1]:
			break
		_seg = (_seg + 1) % n
	var a := path[_seg]
	var b := path[(_seg + 1) % n]
	var t := (_d - _cum[_seg]) / maxf(_cum[_seg + 1] - _cum[_seg], 0.001)
	var dir := b - a
	dir.y = 0.0
	position = a.lerp(b, t)
	if dir.length_squared() > 0.0001:
		# Vira devagar nas quinas do caminho.
		var want := Basis.looking_at(dir.normalized(), Vector3.UP)
		basis = basis.orthonormalized().slerp(want, minf(1.0, delta * 2.5)) if delta > 0.0 else want
	pose(walk_pose(_d / STRIDE * TAU))


## Pose do passo na fase `ph` (rad): pés indo e vindo, quadril subindo e descendo,
## braços balançando ao contrário das pernas.
static func walk_pose(ph: float) -> Dictionary:
	var feet := []
	var hands := []
	for k in 2:
		var side := -1.0 if k == 0 else 1.0
		var q := ph + (0.0 if k == 0 else PI)
		var fwd := sin(q) * STRIDE * 0.32
		var lift := maxf(0.0, cos(q)) * 2.6
		feet.append(Vector3(side * HIP_HALF, ANKLE + lift, -fwd))
		var sh := Vector3(side * SHOULDER_HALF, STAND_HIP + TORSO - SHOULDER_DROP, 0.0)
		hands.append(sh + Vector3(side * 1.6, -(UPPER_ARM + FOREARM) * 0.92, fwd * 0.55))
	var bob := absf(cos(ph)) * 0.9
	return {"hip": Vector3(0.0, STAND_HIP - 1.2 + bob, 0.0), "lean": 0.05, "feet": feet, "hands": hands}
