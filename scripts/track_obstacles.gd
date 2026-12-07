@tool
class_name TrackObstacles
extends Node3D
## Obstáculos que se mexem na pista, um tipo por cenário (TrackTheme.Scenery):
##   Campo  → pneus gigantes atravessando a pista aos pulos (dá para passar por baixo
##            no alto do pulo);
##   Praia  → ondas do mar que passam por cima da mureta e varrem a pista;
##   Deserto → tambores de coluna de templo (arenito pintado) rolando aos trancos;
##   Neve   → bolas de neve enormes descendo do lado do morro;
##   Escritório (Track.office_track) → lápis, rolos de fita e canecas caindo de uma mesa
##            ao lado da pista: rolam até a outra mureta, um funcionário gigante agacha,
##            pega do chão e joga de volta em cima da mesa — e cai de novo.
## Cada trecho (Track.obstacle_zones) tem alguns obstáculos. O movimento de cada um é
## uma função do relógio (`clock`), sem física: o padrão se repete igual a cada
## corrida (a corrida acerta o relógio pela largada), o piloto do computador consegue
## prever onde o obstáculo vai estar (`lane_danger`) e a prévia da tela de pistas
## anima sozinha. Quem é atingido roda e perde moedas (Kart.hit_by_obstacle); a onda
## empurra e balança o kart.

enum Kind { PNEU, ONDA, TAMBOR, NEVE, OBJETO }

const SHADER := preload("res://shaders/obstacle.gdshader")
const WAVE_SHADER := preload("res://shaders/obstacle_wave.gdshader")
const LOGO_ICON := preload("res://assets/logos/ativos_icone.png")
const WORDMARK_DARK := preload("res://assets/logos/ativos_marca_branca.png")
## Meio do kart acima do chão e "raio" do kart nas contas de batida (m), para a caixa
## padrão da cena (res://scenes/kart.tscn); cada veículo desconta Kart.hitbox_shrink, a
## diferença da caixa dele para essa (veja _hits). Na altura vale o tamanho dos karts do
## encaixe piloto × kart (KartScale.ITEMS).
const KART_CENTER := 0.55 * KartScale.ITEMS
const KART_RADIUS := 0.8
const KART_HALF_LENGTH := 1.0
const KART_HALF_HEIGHT := 0.8 * KartScale.ITEMS
## Onda: comprimento do trecho (m), altura máxima (m) e fases (s): chegando pelo mar,
## atravessando a pista e sumindo. Depois um tempo de calmaria.
const WAVE_LENGTH := 26.0
const WAVE_HEIGHT := 2.1
const WAVE_START := 44.0
const WAVE_APPROACH := 2.6
const WAVE_CROSS := 2.8
const WAVE_FADE := 0.7
const WAVE_CALM := 1.6
## Faixa perigosa em volta da crista (m): atrás e na frente dela.
const WAVE_BAND_BACK := 1.6
const WAVE_BAND_FRONT := 1.4

## Ajustes de cada tipo de obstáculo que rola.
const ROLLERS := {
	Kind.PNEU: {"radius": 1.05, "half_len": 0.42, "speed": 8.5, "reach": 30.0, "rest": 1.6,
			"along": [-7.0, 0.0, 7.0], "sides": [1.0, -1.0, 1.0], "push": 6.0, "slow": 0.35},
	Kind.TAMBOR: {"radius": 0.9, "half_len": 0.95, "speed": 7.0, "reach": 28.0, "rest": 1.4,
			"along": [-9.0, -3.0, 3.0, 9.0], "sides": [-1.0, 1.0, -1.0, 1.0], "push": 5.5, "slow": 0.4},
	Kind.NEVE: {"radius": 1.35, "half_len": 1.35, "speed": 6.5, "reach": 32.0, "rest": 1.6,
			"along": [-8.0, 0.0, 8.0], "sides": [0.0, 0.0, 0.0], "push": 7.0, "slow": 0.3},
}


## Escritório: altura do tampo da mesa (m acima da pista), ciclo de cada objeto (s) e
## os tempos dele dentro do ciclo: escorrega no tampo até a beirada, cai, quica, rola
## atravessando a pista, fica parado junto da outra mureta, o funcionário pega, levanta
## e joga de volta na mesa.
const DESK_HEIGHT := 18.75
const OBJ_PERIOD := 10.0
const OBJ_SLIDE := 1.4
const OBJ_LAND := OBJ_SLIDE + 1.08
const OBJ_BOUNCE := OBJ_LAND + 0.38
const OBJ_STOP := OBJ_BOUNCE + 2.45
const OBJ_REACH := 4.6
const OBJ_GRAB := 6.0
const OBJ_LIFT := 6.6
const OBJ_HELD := 7.8
const OBJ_THROW := 8.2
const OBJ_CATCH := 9.4
## Lápis, rolo de fita adesiva e caneca: raio e meio comprimento (m) e a escala da malha
## (feita no tamanho "de verdade" da escala do escritório; aqui um pouco maior, para ler
## de longe e virar obstáculo de verdade para o kart).
const OBJECTS := [
	{"name": "Lapis", "radius": 0.9, "half_len": 5.9, "scale": 1.5},
	{"name": "RoloDeFita", "radius": 2.0, "half_len": 0.75, "scale": 1.5},
	{"name": "Caneca", "radius": 1.8, "half_len": 1.95, "scale": 1.5},
]


## Um obstáculo (rolando ou onda).
class Mover:
	var kind := 0
	var zone := 0
	## Lado de onde vem (+1 = direita da pista, -1 = esquerda); vai para o outro lado.
	var side := 1.0
	## Posição ao longo do trecho (m, + = sentido da corrida).
	var along := 0.0
	var phase := 0.0
	var period := 8.0
	var duration := 7.0
	var reach := 30.0
	var speed := 8.0
	var radius := 1.0
	var half_len := 0.5
	var push := 6.0
	var slow := 0.35
	## Altura do chão (m, relativa ao meio do trecho) de -reach a +reach, de metro em metro.
	var ground := PackedFloat32Array()
	var node: Node3D
	var material: ShaderMaterial
	## Estado no último quadro: lateral, altura, escala (0 = fora) e distância rolada.
	var state := Vector4.ZERO
	## Escritório: qual objeto (OBJECTS), o funcionário que pega (e onde ele fica no
	## trecho) e a sombra que cresce no chão enquanto o objeto cai.
	var variant := 0
	var worker: OfficeWorker
	var worker_xf := Transform3D.IDENTITY
	var shadow: MeshInstance3D


## Um trecho com obstáculos.
class Zone:
	var along := 0.0
	var xform := Transform3D.IDENTITY
	var inverse := Transform3D.IDENTITY


## Relógio dos obstáculos (s). Com `external_clock` a corrida acerta o relógio.
var clock := 0.0
var external_clock := false
var kind := Kind.PNEU
## Comprimento de uma volta da pista (para a distância até os trechos).
var track_length := 1.0

var _zones: Array[Zone] = []
var _movers: Array[Mover] = []
var _live := false
var _karts: Array[Node] = []
var _karts_frame := -1
var _wall_in := 12.5
var _wall_out := 13.3
var _wall_height := 1.1
var _road_half := 7.5
var _prewarming := false


## O tipo de obstáculo de cada cenário.
static func kind_for(scenery: int) -> int:
	match scenery:
		TrackTheme.Scenery.PRAIA:
			return Kind.ONDA
		TrackTheme.Scenery.DESERTO:
			return Kind.TAMBOR
		TrackTheme.Scenery.NEVE:
			return Kind.NEVE
	return Kind.PNEU


## Monta os obstáculos dos trechos da pista (`zones` = frações da volta).
func setup(track: Track, terrain: TrackTerrain, zones: PackedFloat32Array, with_collision: bool) -> void:
	kind = Kind.OBJETO if track.office_track else kind_for(track.scenery)
	track_length = track.length
	_road_half = track.road_width * 0.5
	_wall_in = _road_half + track.shoulder_width
	_wall_out = _wall_in + track.wall_thickness
	_wall_height = track.wall_height
	var shared := _shared_parts()
	for zi in zones.size():
		var z := Zone.new()
		z.along = wrapf(zones[zi], 0.0, 1.0) * track.length
		var xf := track.get_transform_at(z.along)
		z.xform = Transform3D(Basis.looking_at(Vector3(-xf.basis.z.x, 0.0, -xf.basis.z.z).normalized(), Vector3.UP), xf.origin)
		z.inverse = z.xform.affine_inverse()
		_zones.append(z)
		if kind == Kind.ONDA:
			_add_wave(zi, z, track, terrain)
		elif kind == Kind.OBJETO:
			_add_office(zi, z)
		else:
			_add_rollers(zi, z, track, terrain, shared)
	_live = with_collision and not Engine.is_editor_hint()
	set_physics_process(not Engine.is_editor_hint())
	# Pose inicial (no editor fica parado nela).
	_update_movers(3.0)


func _ready() -> void:
	if _movers.is_empty():
		set_physics_process(false)


# --- Montagem -------------------------------------------------------------------------

## Malhas e materiais compartilhados pelos obstáculos do mesmo tipo.
func _shared_parts() -> Dictionary:
	var parts := {}
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	match kind:
		Kind.TAMBOR:
			mat.set_shader_parameter("mode", 3)
			var cyl := CylinderMesh.new()
			cyl.top_radius = 1.0
			cyl.bottom_radius = 1.0
			cyl.height = 2.0
			cyl.radial_segments = 22
			cyl.rings = 1
			cyl.material = mat
			parts.mesh = cyl
		Kind.NEVE:
			mat.set_shader_parameter("mode", 1)
			var sphere := SphereMesh.new()
			sphere.radius = 1.0
			sphere.height = 2.0
			sphere.radial_segments = 28
			sphere.rings = 14
			sphere.material = mat
			parts.mesh = sphere
		Kind.PNEU:
			mat.set_shader_parameter("mode", 2)
			var torus := TorusMesh.new()
			torus.inner_radius = 0.52
			torus.outer_radius = 1.0
			torus.rings = 28
			torus.ring_segments = 12
			torus.material = mat
			parts.mesh = torus
			var hub := CylinderMesh.new()
			hub.top_radius = 0.58
			hub.bottom_radius = 0.58
			hub.height = 0.42
			hub.radial_segments = 20
			hub.rings = 1
			hub.material = TrackScenery.color_material(TrackScenery.BRAND_BLUE, 0.35, 0.3)
			parts.hub = hub
			var logo := QuadMesh.new()
			logo.size = Vector2(0.78, 0.78)
			logo.material = TrackScenery.brand_material(LOGO_ICON, TrackScenery.BRAND_BLUE, 1.0,
					{"logo_fill": 0.86, "recolor": true, "recolor_main": Color.WHITE, "recolor_accent": TrackScenery.YELLOW})
			parts.logo = logo
	return parts


func _add_rollers(zi: int, z: Zone, track: Track, terrain: TrackTerrain, shared: Dictionary) -> void:
	var cfg: Dictionary = ROLLERS[kind]
	var alongs: Array = cfg.along
	var sides: Array = cfg.sides
	# Bolas de neve descem do lado do morro (o mais alto).
	var uphill := _higher_side(z, terrain) if kind == Kind.NEVE else 1.0
	var count := alongs.size()
	for i in count:
		var m := Mover.new()
		m.kind = kind
		m.zone = zi
		m.side = uphill if float(sides[i]) == 0.0 else float(sides[i])
		m.along = alongs[i]
		m.radius = cfg.radius
		m.half_len = cfg.half_len
		m.speed = cfg.speed
		m.reach = cfg.reach
		m.duration = 2.0 * m.reach / m.speed
		m.period = m.duration + float(cfg.rest)
		# Espalhados no tempo; cada trecho começa num ponto diferente do ciclo.
		m.phase = m.period * (float(i) / count + zi * 0.37)
		m.push = cfg.push
		m.slow = cfg.slow
		m.ground = _sample_ground(z, m.along, m.reach, track, terrain)
		m.node = _make_roller_node(shared)
		_movers.append(m)


func _make_roller_node(shared: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = {Kind.PNEU: "Pneu", Kind.TAMBOR: "TamborDeColuna", Kind.NEVE: "BolaDeNeve"}[kind]
	var body := MeshInstance3D.new()
	body.mesh = shared.mesh
	# Tambor e pneu deitados com o eixo ao longo da pista (rolam atravessando-a).
	if kind != Kind.NEVE:
		body.rotation = Vector3(PI * 0.5, 0.0, 0.0)
	root.add_child(body)
	if kind == Kind.PNEU:
		var hub := MeshInstance3D.new()
		hub.mesh = shared.hub
		hub.rotation = Vector3(PI * 0.5, 0.0, 0.0)
		root.add_child(hub)
		for face: float in [1.0, -1.0]:
			var logo := MeshInstance3D.new()
			logo.mesh = shared.logo
			logo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			logo.transform = Transform3D(Basis(Vector3.UP, 0.0 if face > 0.0 else PI), Vector3(0.0, 0.0, 0.215 * face))
			root.add_child(logo)
	add_child(root)
	return root


func _add_wave(zi: int, z: Zone, track: Track, terrain: TrackTerrain) -> void:
	var m := Mover.new()
	m.kind = Kind.ONDA
	m.zone = zi
	# A onda vem do mar: o lado mais baixo.
	m.side = -_higher_side(z, terrain)
	m.along = 0.0
	m.reach = WAVE_START
	m.half_len = WAVE_LENGTH * 0.5
	m.duration = WAVE_APPROACH + WAVE_CROSS + WAVE_FADE
	m.period = m.duration + WAVE_CALM
	m.phase = m.period * zi * 0.45
	m.push = 8.5
	m.slow = 0.6
	m.ground = _sample_ground(z, 0.0, m.reach, track, terrain)
	var mi := MeshInstance3D.new()
	mi.name = "Onda"
	mi.mesh = _wave_mesh()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.material = ShaderMaterial.new()
	m.material.shader = WAVE_SHADER
	var water := TrackTheme.water_params(track.scenery)
	if water.has("shallow_color"):
		m.material.set_shader_parameter("shallow_color", water.shallow_color)
		m.material.set_shader_parameter("deep_color", water.deep_color)
	mi.material_override = m.material
	add_child(mi)
	m.node = mi
	_movers.append(m)


## Lado (+1 direita / -1 esquerda) com o chão mais alto perto do trecho.
func _higher_side(z: Zone, terrain: TrackTerrain) -> float:
	var sums := [0.0, 0.0]
	for k in 2:
		var side := -1.0 if k == 0 else 1.0
		for lat: float in [30.0, 45.0, 60.0, 80.0]:
			for along: float in [-10.0, 0.0, 10.0]:
				var p := z.xform * Vector3(side * lat, 0.0, -along)
				sums[k] += terrain.height_at(p.x, p.z) if terrain else 0.0
	return 1.0 if sums[1] > sums[0] else -1.0


## Altura do chão (relativa ao meio do trecho) ao longo da linha que o obstáculo
## percorre: asfalto e acostamento entre as muretas, o terreno fora delas.
func _sample_ground(z: Zone, along: float, reach: float, track: Track, terrain: TrackTerrain) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var steps := int(ceil(reach)) * 2
	for i in steps + 1:
		var lat := -reach + float(i) * (2.0 * reach / steps)
		var h := 0.0
		if absf(lat) > _wall_out + 0.6 and terrain:
			var p := z.xform * Vector3(lat, 0.0, -along)
			h = maxf(terrain.height_at(p.x, p.z), track.water_level - 0.4) - z.xform.origin.y
		out.append(h)
	return out


## Faixa ao longo do trecho com o perfil de uma onda (UV.x = perfil, UV.y = ao longo).
## +X = sentido em que a onda anda; a crista fica em x = 0.
func _wave_mesh() -> ArrayMesh:
	var profile: Array[Vector2] = [
		Vector2(-7.0, 0.0), Vector2(-5.6, 0.06), Vector2(-4.2, 0.18), Vector2(-3.0, 0.36),
		Vector2(-2.0, 0.58), Vector2(-1.1, 0.8), Vector2(-0.45, 0.94), Vector2(0.1, 1.0),
		Vector2(0.55, 0.95), Vector2(0.9, 0.8), Vector2(1.15, 0.56), Vector2(1.3, 0.3),
		Vector2(1.38, 0.0), Vector2(1.38, -0.5),
	]
	var segs := 28
	var md := Track.MeshData.new()
	for j in segs + 1:
		var v := float(j) / segs
		var z := (v - 0.5) * WAVE_LENGTH
		# Mais baixa nas pontas do trecho (vira espuma rasa).
		var taper := smoothstep(0.0, 0.32, 1.0 - absf(v - 0.5) * 2.0)
		for k in profile.size():
			var p := profile[k]
			var u := clampf(remap(p.x, -7.0, 1.38, 0.0, 1.0), 0.0, 1.0)
			var y := p.y * lerpf(0.25, 1.0, taper) if p.y > 0.0 else p.y
			md.add_vertex(Vector3(p.x, y, z), Vector3.UP, Vector2(u, v))
	var cols := profile.size()
	for j in segs:
		for k in cols - 1:
			var a := j * cols + k
			var b := a + 1
			var c := a + cols
			var d := c + 1
			md.indices.append_array([a, b, c, b, d, c])
	# Normais suaves a partir dos triângulos.
	var normals := PackedVector3Array()
	normals.resize(md.verts.size())
	for t in range(0, md.indices.size(), 3):
		var ia := md.indices[t]
		var ib := md.indices[t + 1]
		var ic := md.indices[t + 2]
		var n := (md.verts[ib] - md.verts[ia]).cross(md.verts[ic] - md.verts[ia])
		normals[ia] += n
		normals[ib] += n
		normals[ic] += n
	for i in normals.size():
		var n := normals[i].normalized()
		md.normals[i] = n if n.y >= 0.0 else -n
	var mesh := md.to_mesh(null)
	mesh.custom_aabb = AABB(Vector3(-8.0, -1.0, -WAVE_LENGTH * 0.5 - 1.0), Vector3(10.0, 3.5, WAVE_LENGTH + 2.0))
	return mesh


# --- Escritório ------------------------------------------------------------------------

## Mesa ao lado da pista (do lado `desk_side`, com o tampo passando por cima do
## acostamento) com dois objetos na beirada, e um funcionário do outro lado da pista
## para cada objeto.
func _add_office(zi: int, z: Zone) -> void:
	var desk_side := 1.0 if zi % 2 == 0 else -1.0
	var zone_node := Node3D.new()
	zone_node.name = "MesaDoTrecho"
	zone_node.transform = z.xform
	add_child(zone_node)
	_build_zone_desk(zone_node, desk_side)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4507 + zi * 31
	var alongs := [-9.0, 9.0]
	for i in alongs.size():
		var m := Mover.new()
		m.kind = Kind.OBJETO
		m.zone = zi
		m.side = desk_side
		m.along = alongs[i]
		m.variant = (zi * 2 + i) % OBJECTS.size()
		var cfg: Dictionary = OBJECTS[m.variant]
		m.radius = cfg.radius
		m.half_len = cfg.half_len
		m.period = OBJ_PERIOD
		m.duration = OBJ_PERIOD
		m.phase = OBJ_PERIOD * (0.5 * i + 0.27 * zi)
		m.push = 6.5
		m.slow = 0.35
		m.node = _make_office_object(m.variant)
		m.shadow = _make_shadow()
		var worker := OfficeWorker.new()
		worker.name = "Funcionario"
		worker.randomize_look(rng)
		worker.build()
		# Do outro lado da pista, de frente para a mesa.
		m.worker_xf = Transform3D(Basis(Vector3.UP, -desk_side * PI * 0.5), Vector3(-desk_side * (_wall_out + 7.5), 0.0, -m.along))
		worker.transform = m.worker_xf
		zone_node.add_child(worker)
		m.worker = worker
		_movers.append(m)


## Lateral da beirada da mesa (de onde o objeto cai) e de onde ele fica no tampo.
func _desk_edge() -> float:
	return _road_half + 2.6


## Mesa: tampo de madeira, pés de metal fora da mureta, painel de trás e, no tampo, um
## monitor, um teclado e uma pilha de papel.
func _build_zone_desk(node: Node3D, side: float) -> void:
	var wood := MeshMerge.new()
	var metal := MeshMerge.new()
	var dark := MeshMerge.new()
	var paper := MeshMerge.new()
	var unit := BoxMesh.new()
	var near := _desk_edge() - 0.6
	var depth := 20.0
	var length := 46.0
	var cx := side * (near + depth * 0.5)
	wood.append_from(unit, 0, Transform3D(Basis.from_scale(Vector3(depth, 1.0, length)), Vector3(cx, DESK_HEIGHT - 0.5, 0.0)))
	# Pés e travessas só do lado de fora da mureta (a pista faz curva nas pontas da mesa).
	var leg_in := _wall_out + 2.5
	var leg_out := near + depth - 1.6
	for a: float in [-length * 0.5 + 2.0, length * 0.5 - 2.0]:
		for lat: float in [leg_in, leg_out]:
			metal.append_from(unit, 0, Transform3D(Basis.from_scale(Vector3(1.4, DESK_HEIGHT - 1.0, 1.4)), Vector3(side * lat, (DESK_HEIGHT - 1.0) * 0.5, a)))
		metal.append_from(unit, 0, Transform3D(Basis.from_scale(Vector3(leg_out - leg_in, 1.0, 1.2)), Vector3(side * (leg_in + leg_out) * 0.5, 1.6, a)))
	# Painel do fundo.
	wood.append_from(unit, 0, Transform3D(Basis.from_scale(Vector3(0.6, 9.0, length - 6.0)), Vector3(side * (near + depth - 2.0), DESK_HEIGHT - 6.0, 0.0)))
	# Monitor, teclado e papéis no tampo, longe da beirada.
	var mon := Vector3(side * (near + depth - 5.0), DESK_HEIGHT, 0.0)
	dark.append_from(unit, 0, Transform3D(Basis.from_scale(Vector3(1.0, 11.0, 18.0)), mon + Vector3(0.0, 8.5, 0.0)))
	dark.append_from(unit, 0, Transform3D(Basis.from_scale(Vector3(1.2, 4.0, 1.6)), mon + Vector3(0.0, 2.0, 0.0)))
	dark.append_from(unit, 0, Transform3D(Basis.from_scale(Vector3(5.0, 0.5, 6.0)), mon + Vector3(0.0, 0.25, 0.0)))
	dark.append_from(unit, 0, Transform3D(Basis.from_scale(Vector3(5.0, 0.8, 14.0)), Vector3(side * (near + 9.0), DESK_HEIGHT + 0.4, 0.0)))
	for k in 4:
		paper.append_from(unit, 0, Transform3D(Basis(Vector3.UP, 0.1 * k - 0.15) * Basis.from_scale(Vector3(7.5, 0.25, 5.3)),
				Vector3(side * (near + 10.0), DESK_HEIGHT + 0.13 + 0.26 * k, -16.0)))
	var mats := [[wood, TrackScenery.color_material(Color(0.74, 0.56, 0.36), 0.6)],
			[metal, TrackScenery.color_material(Color(0.6, 0.62, 0.66), 0.45, 0.4)],
			[dark, TrackScenery.color_material(Color(0.08, 0.09, 0.1), 0.4)],
			[paper, TrackScenery.color_material(Color(0.96, 0.96, 0.94), 0.8)]]
	for pair in mats:
		var st: MeshMerge = pair[0]
		st.set_material(pair[1])
		var mi := MeshInstance3D.new()
		mi.name = "Mesa"
		mi.mesh = st.commit()
		node.add_child(mi)
	# Tela acesa do monitor (virada para a pista: quem passa vê o logo).
	var screen := QuadMesh.new()
	screen.size = Vector2(17.0, 10.0)
	var smi := MeshInstance3D.new()
	smi.mesh = screen
	smi.material_override = TrackScenery.brand_material(WORDMARK_DARK, TrackScenery.BRAND_BLUE, 1.7,
			{"logo_fill": 0.4, "emission": 0.6})
	smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	smi.transform = Transform3D(Basis(Vector3.UP, -side * PI * 0.5), mon + Vector3(-side * 0.55, 8.5, 0.0))
	node.add_child(smi)


func _make_office_object(variant: int) -> Node3D:
	var root := Node3D.new()
	root.name = OBJECTS[variant].name
	# As peças ficam num filho com a escala (o nó do objeto é posto a cada quadro).
	var body := Node3D.new()
	body.scale = Vector3.ONE * float(OBJECTS[variant].scale)
	root.add_child(body)
	var parts: Array = []
	match variant:
		0:
			# Lápis amarelo sextavado: ponta de madeira e grafite numa ponta, a cinta de
			# metal e a borracha rosa na outra.
			var shaft := CylinderMesh.new()
			shaft.top_radius = 0.58
			shaft.bottom_radius = 0.58
			shaft.height = 5.6
			shaft.radial_segments = 6
			shaft.rings = 1
			parts.append([shaft, Vector3(0.0, 0.0, 0.0), Color(1.0, 0.78, 0.1), 0.5])
			var tip := CylinderMesh.new()
			tip.top_radius = 0.0
			tip.bottom_radius = 0.58
			tip.height = 1.4
			tip.radial_segments = 6
			tip.rings = 1
			parts.append([tip, Vector3(0.0, 3.5, 0.0), Color(0.9, 0.72, 0.5), 0.8])
			var lead := CylinderMesh.new()
			lead.top_radius = 0.0
			lead.bottom_radius = 0.2
			lead.height = 0.5
			lead.radial_segments = 8
			lead.rings = 1
			parts.append([lead, Vector3(0.0, 4.0, 0.0), Color(0.2, 0.2, 0.22), 0.3])
			var band := CylinderMesh.new()
			band.top_radius = 0.6
			band.bottom_radius = 0.6
			band.height = 0.6
			band.radial_segments = 12
			band.rings = 1
			parts.append([band, Vector3(0.0, -3.1, 0.0), Color(0.75, 0.76, 0.78), 0.25])
			var eraser := CylinderMesh.new()
			eraser.top_radius = 0.56
			eraser.bottom_radius = 0.56
			eraser.height = 0.7
			eraser.radial_segments = 12
			eraser.rings = 1
			parts.append([eraser, Vector3(0.0, -3.7, 0.0), Color(0.98, 0.55, 0.62), 0.9])
		1:
			# Rolo de fita adesiva: fita âmbar brilhante em volta do miolo de papelão.
			parts.append([_ring_mesh(0.82, 1.35, 1.0, 28), Vector3.ZERO, Color(0.92, 0.7, 0.32), 0.15])
			parts.append([_ring_mesh(0.7, 0.84, 1.04, 28), Vector3.ZERO, Color(0.8, 0.66, 0.45), 0.9])
		2:
			# Caneca branca com faixa azul e o logo.
			var mug := CylinderMesh.new()
			mug.top_radius = 1.2
			mug.bottom_radius = 1.12
			mug.height = 2.6
			mug.radial_segments = 22
			mug.rings = 1
			parts.append([mug, Vector3.ZERO, Color(0.96, 0.96, 0.97), 0.3])
			var rim := CylinderMesh.new()
			rim.top_radius = 1.22
			rim.bottom_radius = 1.21
			rim.height = 0.45
			rim.radial_segments = 22
			rim.rings = 1
			parts.append([rim, Vector3(0.0, 1.1, 0.0), TrackScenery.BRAND_BLUE, 0.3])
			var coffee := CylinderMesh.new()
			coffee.top_radius = 1.02
			coffee.bottom_radius = 1.02
			coffee.height = 0.1
			coffee.radial_segments = 18
			coffee.rings = 1
			parts.append([coffee, Vector3(0.0, 1.2, 0.0), Color(0.25, 0.13, 0.06), 0.2])
			var handle := TorusMesh.new()
			handle.inner_radius = 0.42
			handle.outer_radius = 0.72
			handle.rings = 16
			handle.ring_segments = 8
			parts.append([handle, Vector3(1.25, 0.0, 0.0), Color(0.96, 0.96, 0.97), 0.3, Basis(Vector3.RIGHT, PI * 0.5)])
	for part in parts:
		var mi := MeshInstance3D.new()
		mi.mesh = part[0]
		mi.material_override = TrackScenery.color_material(part[2], part[3])
		var b: Basis = part[4] if part.size() > 4 else Basis()
		# Eixo do objeto ao longo da pista (Z): ele rola atravessando.
		mi.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * b, Basis(Vector3.RIGHT, PI * 0.5) * part[1])
		body.add_child(mi)
	if variant == 2:
		var logo := QuadMesh.new()
		logo.size = Vector2(1.5, 1.1)
		var lmi := MeshInstance3D.new()
		lmi.mesh = logo
		lmi.material_override = TrackScenery.brand_material(LOGO_ICON, Color(0.96, 0.96, 0.97), 1.36, {"logo_fill": 0.8})
		lmi.transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-1.32, 0.0, 0.0))
		body.add_child(lmi)
	add_child(root)
	return root


## Anel (cilindro oco) com o eixo em Y: fita adesiva.
static func _ring_mesh(r_in: float, r_out: float, width: float, segs: int) -> ArrayMesh:
	var md := Track.MeshData.new()
	var h := width * 0.5
	for face in 4:
		var base := md.verts.size()
		for k in segs + 1:
			var a := TAU * k / segs
			var d := Vector3(cos(a), 0.0, sin(a))
			match face:
				0:
					md.add_vertex(d * r_out + Vector3(0.0, -h, 0.0), d, Vector2(0.0, 0.0))
					md.add_vertex(d * r_out + Vector3(0.0, h, 0.0), d, Vector2(0.0, 0.0))
				1:
					md.add_vertex(d * r_in + Vector3(0.0, h, 0.0), -d, Vector2(0.0, 0.0))
					md.add_vertex(d * r_in + Vector3(0.0, -h, 0.0), -d, Vector2(0.0, 0.0))
				2:
					md.add_vertex(d * r_in + Vector3(0.0, h, 0.0), Vector3.UP, Vector2(0.0, 0.0))
					md.add_vertex(d * r_out + Vector3(0.0, h, 0.0), Vector3.UP, Vector2(0.0, 0.0))
				3:
					md.add_vertex(d * r_out + Vector3(0.0, -h, 0.0), Vector3.DOWN, Vector2(0.0, 0.0))
					md.add_vertex(d * r_in + Vector3(0.0, -h, 0.0), Vector3.DOWN, Vector2(0.0, 0.0))
		for k in segs:
			var a := base + k * 2
			md.indices.append_array([a, a + 2, a + 1, a + 1, a + 2, a + 3])
	return md.to_mesh(null)


## Sombra redonda no chão (cresce e escurece enquanto o objeto cai).
func _make_shadow() -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	quad.orientation = PlaneMesh.FACE_Y
	var tex := GradientTexture2D.new()
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	var g := Gradient.new()
	g.set_color(0, Color(0.0, 0.0, 0.0, 0.6))
	g.set_color(1, Color(0.0, 0.0, 0.0, 0.0))
	tex.gradient = g
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = tex
	mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	var mi := MeshInstance3D.new()
	mi.name = "Sombra"
	mi.mesh = quad
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return mi


## Lateral do objeto parado junto da mureta do outro lado.
func _rest_lat(m: Mover) -> float:
	return -m.side * (_road_half - 1.0)


## Onde o funcionário segura o objeto em pé e na hora de jogar (no trecho).
func _held_point(m: Mover, wind := 0.0) -> Vector3:
	return m.worker_xf * Vector3(0.0, 31.0 + wind * 8.0, -4.0 + wind * 7.0)


## Estado do objeto no instante `t`: (lateral, altura do meio, 1 = na pista, giro).
func _office_state(m: Mover, t: float) -> Vector4:
	var u := fposmod(t + m.phase, m.period)
	var top := DESK_HEIGHT + m.radius
	var edge := m.side * _desk_edge()
	var settle := m.side * (_desk_edge() + 3.5)
	var land := m.side * (_road_half + 0.5)
	var rest := _rest_lat(m)
	if u < OBJ_SLIDE:
		# Escorrega no tampo até a beirada (balançando no fim).
		var k := smoothstep(0.0, 1.0, u / OBJ_SLIDE)
		return Vector4(lerpf(settle, edge, k), top, 0.0, 0.0)
	if u < OBJ_LAND:
		# Queda livre (gravidade do kart: 32 m/s²).
		var k := (u - OBJ_SLIDE) / (OBJ_LAND - OBJ_SLIDE)
		return Vector4(lerpf(edge, land, k), lerpf(top, m.radius, k * k), 1.0, k * 3.0)
	if u < OBJ_BOUNCE:
		var k := (u - OBJ_LAND) / (OBJ_BOUNCE - OBJ_LAND)
		var x := lerpf(land, land - m.side * 2.5, k)
		return Vector4(x, m.radius + 1.6 * sin(PI * k), 1.0, 3.0 + k)
	if u < OBJ_STOP:
		# Rola atravessando a pista, cada vez mais devagar.
		var k := (u - OBJ_BOUNCE) / (OBJ_STOP - OBJ_BOUNCE)
		var e := 1.0 - (1.0 - k) * (1.0 - k)
		var from := land - m.side * 2.5
		var x := lerpf(from, rest, e)
		return Vector4(x, m.radius, 1.0, 4.0 + absf(x - from) / maxf(m.radius, 0.1))
	var spin_end := 4.0 + absf(rest - (land - m.side * 2.5)) / maxf(m.radius, 0.1)
	if u < OBJ_LIFT:
		return Vector4(rest, m.radius, 1.0, spin_end)
	var grab := Vector3(rest, m.radius, -m.along)
	var held := _held_point(m)
	if u < OBJ_HELD:
		var k := smoothstep(0.0, 1.0, (u - OBJ_LIFT) / (OBJ_HELD - OBJ_LIFT))
		var p := grab.lerp(held, k)
		return Vector4(p.x, p.y, 1.0, spin_end)
	var wind := _held_point(m, 1.0)
	if u < OBJ_THROW:
		var k := smoothstep(0.0, 1.0, (u - OBJ_HELD) / (OBJ_THROW - OBJ_HELD))
		var p := held.lerp(wind, k)
		return Vector4(p.x, p.y, 1.0, spin_end)
	if u < OBJ_CATCH:
		# Arco por cima da pista até o tampo da mesa.
		var k := (u - OBJ_THROW) / (OBJ_CATCH - OBJ_THROW)
		var x := lerpf(wind.x, settle, k)
		var y := lerpf(wind.y, top, k) + 4.0 * 14.0 * k * (1.0 - k)
		return Vector4(x, y, 1.0, spin_end + k * 6.0)
	return Vector4(settle, top, 0.0, 0.0)


func _place_office(m: Mover, z: Zone, t: float) -> void:
	m.state = _office_state(m, t)
	var u := fposmod(t + m.phase, m.period)
	var st := m.state
	# Rola em volta do eixo ao longo da pista; no tampo, balança antes de cair.
	var rock := 0.0
	if u < OBJ_SLIDE:
		rock = sin(u * 18.0) * 0.12 * smoothstep(0.5, 1.0, u / OBJ_SLIDE)
	var roll := Basis(Vector3(0.0, 0.0, m.side), st.w + rock)
	var local := Transform3D(roll, Vector3(st.x, st.y, -m.along))
	m.node.transform = z.xform * local
	# Sombra no chão durante a queda.
	var falling := u >= OBJ_SLIDE - 0.3 and u < OBJ_LAND
	m.shadow.visible = falling
	if falling:
		var k := clampf((u - OBJ_SLIDE + 0.3) / (OBJ_LAND - OBJ_SLIDE + 0.3), 0.0, 1.0)
		var size := lerpf(m.radius * 5.0, m.radius * 2.4, k) + m.half_len
		var land := m.side * (_road_half + 0.5)
		var sb := Basis.from_scale(Vector3(lerpf(m.radius * 5.0, m.radius * 2.4, k), 1.0, size))
		m.shadow.transform = z.xform * Transform3D(sb, Vector3(land, 0.06, -m.along))
		var mat := m.shadow.material_override as StandardMaterial3D
		mat.albedo_color.a = lerpf(0.25, 1.0, k)
	if m.worker:
		m.worker.pose(_worker_pose(m, u, Vector3(st.x, st.y, -m.along)))


## Pose do funcionário no instante `u` do ciclo (`obj` = objeto, no trecho): olhando a
## mesa em pé, agacha e estica o braço até o objeto parado, levanta com ele, joga.
func _worker_pose(m: Mover, u: float, obj: Vector3) -> Dictionary:
	var inv := m.worker_xf.affine_inverse()
	var p := m.worker.stand_pose()
	var feet := [Vector3(-OfficeWorker.HIP_HALF - 0.8, OfficeWorker.ANKLE, 0.5), Vector3(OfficeWorker.HIP_HALF + 0.8, OfficeWorker.ANKLE, -0.5)]
	p.feet = feet
	# Quanto agachado (0 = em pé, 1 = agachado alcançando o chão).
	var crouch := 0.0
	if u >= OBJ_REACH and u < OBJ_LIFT:
		crouch = smoothstep(OBJ_REACH, OBJ_GRAB, u)
	elif u >= OBJ_LIFT and u < OBJ_HELD:
		crouch = 1.0 - smoothstep(OBJ_LIFT, OBJ_HELD, u)
	p.hip = Vector3(0.0, lerpf(OfficeWorker.STAND_HIP, 10.5, crouch), lerpf(0.0, 3.5, crouch))
	p.lean = lerpf(0.06, 1.15, crouch)
	p.knee_pole = Vector3(0.0, 0.0, -1.0)
	var rest_hand := inv * Vector3(_rest_lat(m), m.radius + 0.6, -m.along)
	var hands := [null, null]
	if u >= OBJ_REACH and u < OBJ_LIFT:
		var k := smoothstep(OBJ_REACH + 0.4, OBJ_GRAB, u)
		var hang := Vector3(OfficeWorker.SHOULDER_HALF + 1.0, 12.0, -6.0)
		hands[1] = hang.lerp(rest_hand, k)
		hands[0] = (hang * Vector3(-1.0, 1.0, 1.0)).lerp(rest_hand + Vector3(-2.6, 0.4, 0.6), k)
	elif u >= OBJ_LIFT and u < OBJ_THROW:
		var h := inv * obj
		hands[1] = h + Vector3(0.6, -m.radius * 0.6, 0.0)
		if u < OBJ_HELD:
			hands[0] = h + Vector3(-2.4, 0.2, 0.4)
	elif u >= OBJ_THROW and u < OBJ_THROW + 0.8:
		# Braço esticado para a frente depois de soltar.
		var k := smoothstep(OBJ_THROW, OBJ_THROW + 0.25, u) * (1.0 - smoothstep(OBJ_THROW + 0.45, OBJ_THROW + 0.8, u))
		var sh := Vector3(OfficeWorker.SHOULDER_HALF, OfficeWorker.STAND_HIP + OfficeWorker.TORSO - OfficeWorker.SHOULDER_DROP, 0.0)
		hands[1] = (sh + Vector3(1.2, -15.0, -1.5)).lerp(sh + Vector3(0.0, 4.0, -15.0), k)
	else:
		# Mãos na cintura, olhando a mesa.
		var hip_y: float = p.hip.y
		hands[0] = Vector3(-OfficeWorker.TORSO_W * 0.55, hip_y + 3.0, -1.0)
		hands[1] = Vector3(OfficeWorker.TORSO_W * 0.55, hip_y + 3.0, -1.0)
	p.hands = hands
	return p


# --- Movimento ------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if not external_clock:
		clock += delta
	if _prewarming:
		return
	_update_movers(clock)
	if _live:
		_check_hits()


func _update_movers(t: float) -> void:
	for m in _movers:
		var z := _zones[m.zone]
		if m.kind == Kind.ONDA:
			_place_wave(m, z, t)
		elif m.kind == Kind.OBJETO:
			_place_office(m, z, t)
		else:
			_place_roller(m, z, t)


## Estado de um obstáculo que rola no instante `t`: (lateral, altura, escala, distância
## rolada). Escala 0 = fora da pista (esperando a vez).
func _roller_state(m: Mover, t: float) -> Vector4:
	var u := fposmod(t + m.phase, m.period)
	if u >= m.duration:
		return Vector4.ZERO
	var k := u / m.duration
	var lat := m.side * m.reach * (1.0 - 2.0 * k)
	var dist := m.speed * u
	# Aparece e some longe da pista (crescendo/encolhendo).
	var s := smoothstep(0.0, 0.1, k) * smoothstep(1.0, 0.9, k)
	if m.kind == Kind.NEVE:
		s *= lerpf(0.75, 1.12, k)
	var hop := 0.0
	match m.kind:
		Kind.PNEU:
			# Quica alto: no topo do pulo o kart passa por baixo (~1/3 do tempo).
			var b := sin(PI * dist / 9.0)
			hop = b * b * 2.0
		Kind.TAMBOR:
			# Pedra pesada: pula pouco a cada pedra do chão.
			hop = absf(sin(PI * dist / 2.9)) * (0.12 + 0.25 * absf(sin(dist * 0.31 + m.phase)))
	# Pulo por cima das muretas.
	var x := (absf(lat) - (_wall_in + _wall_out) * 0.5) / (m.radius * s + 1.7)
	var wall := (_wall_height + 0.25) * (0.5 + 0.5 * cos(PI * x)) if absf(x) < 1.0 else 0.0
	var y := _ground_at(m, lat) + m.radius * s + maxf(hop, wall)
	return Vector4(lat, y, s, dist)


func _place_roller(m: Mover, z: Zone, t: float) -> void:
	m.state = _roller_state(m, t)
	var s := m.state.z
	if s <= 0.001:
		if m.node.visible:
			m.node.visible = false
		return
	if not m.node.visible:
		m.node.visible = true
		if m.node.is_inside_tree():
			m.node.reset_physics_interpolation()
	# Rola em volta do eixo ao longo da pista, para o lado em que anda.
	var roll := Basis(Vector3(0.0, 0.0, m.side), m.state.w / maxf(m.radius, 0.1))
	var local := Transform3D(roll.scaled(Vector3.ONE * m.radius * s), Vector3(m.state.x, m.state.y, -m.along))
	m.node.transform = z.xform * local


## Onda no instante `t`: (lateral da crista, altura da base, força 0..1, -).
func _wave_state(m: Mover, t: float) -> Vector4:
	var u := fposmod(t + m.phase, m.period)
	if u >= m.duration:
		return Vector4.ZERO
	var lat := 0.0
	var h := 0.0
	var mid := (_wall_in + _wall_out) * 0.5
	if u < WAVE_APPROACH:
		var k := u / WAVE_APPROACH
		lat = lerpf(m.side * m.reach, m.side * mid, k)
		h = lerpf(0.3, 1.0, smoothstep(0.0, 1.0, k))
	elif u < WAVE_APPROACH + WAVE_CROSS:
		var k := (u - WAVE_APPROACH) / WAVE_CROSS
		lat = lerpf(m.side * mid, -m.side * _wall_in, k)
		h = lerpf(1.0, 0.42, k)
	else:
		var k := (u - WAVE_APPROACH - WAVE_CROSS) / WAVE_FADE
		lat = -m.side * (_wall_in - 0.4 * k)
		h = 0.42 * (1.0 - k)
	return Vector4(lat, _ground_at(m, lat) - 0.25, h, 0.0)


func _place_wave(m: Mover, z: Zone, t: float) -> void:
	m.state = _wave_state(m, t)
	var h := m.state.z
	if h <= 0.001:
		if m.node.visible:
			m.node.visible = false
		return
	if not m.node.visible:
		m.node.visible = true
		if m.node.is_inside_tree():
			m.node.reset_physics_interpolation()
	# A malha anda para +X: virada quando a onda vem da direita.
	var basis := Basis(Vector3.UP, PI if m.side > 0.0 else 0.0).scaled(Vector3(1.0, WAVE_HEIGHT * h, 1.0))
	m.node.transform = z.xform * Transform3D(basis, Vector3(m.state.x, m.state.y, 0.0))
	m.material.set_shader_parameter("strength", clampf(h * 1.6, 0.0, 1.0))


func _ground_at(m: Mover, lat: float) -> float:
	var n := m.ground.size()
	if n < 2:
		return 0.0
	var f := clampf((lat + m.reach) / (2.0 * m.reach) * (n - 1), 0.0, n - 1.001)
	var i := int(f)
	return lerpf(m.ground[i], m.ground[i + 1], f - i)


# --- Batidas --------------------------------------------------------------------------

func _check_hits() -> void:
	var frame := Engine.get_physics_frames()
	if _karts_frame < 0 or frame - _karts_frame >= 60:
		_karts = get_tree().get_nodes_in_group(&"kart")
		_karts_frame = frame
	var inv := global_transform.affine_inverse()
	for node in _karts:
		if not is_instance_valid(node):
			continue
		var kart := node as Kart
		if kart == null or kart.is_spinning():
			continue
		var local := inv * kart.global_position
		for zi in _zones.size():
			var z := _zones[zi]
			var q := z.inverse * local
			var k_along := -q.z
			if absf(k_along) > 20.0 or absf(q.x) > _wall_in + 1.0:
				continue
			for m in _movers:
				if m.zone == zi and _hits(m, q.x, q.y + KART_CENTER, k_along, kart.hitbox_shrink):
					var dir := z.xform.basis * Vector3(-m.side, 0.0, 0.0)
					kart.hit_by_obstacle((global_basis * dir).normalized() * m.push, m.slow, m.kind != Kind.ONDA)
					break


## O kart (lateral `kx`, altura do meio `ky`, posição ao longo `kz` no trecho) encosta
## no obstáculo agora? `shrink` = quanto a caixa dele é menor que a de um kart comum, de
## cada lado (Kart.hitbox_shrink): a moto, mais estreita, tem menos alcance na lateral.
func _hits(m: Mover, kx: float, ky: float, kz: float, shrink := Vector2.ZERO) -> bool:
	var st := m.state
	if st.z <= 0.05:
		return false
	var dz := kz - m.along
	if m.kind == Kind.ONDA:
		if st.z < 0.35 or absf(dz) > m.half_len * 0.82:
			return false
		# Distância à crista no sentido em que a onda anda (+ = à frente dela).
		var ahead := (kx - st.x) * -m.side
		return ahead > -WAVE_BAND_BACK and ahead < WAVE_BAND_FRONT
	var r := m.radius * st.z
	if absf(dz) > m.half_len * st.z + KART_HALF_LENGTH - shrink.y:
		return false
	# Alcance do obstáculo + kart em cada eixo (elipse; num kart comum é um círculo).
	var dx := (kx - st.x) / maxf(r + KART_RADIUS - shrink.x, 0.1)
	var dy := (ky - st.y) / (r + KART_HALF_HEIGHT)
	if m.kind == Kind.NEVE:
		dx = (kx - st.x) / maxf(r + KART_RADIUS + 0.1 - shrink.x, 0.1)
		dy = (ky - st.y) / (r + KART_HALF_HEIGHT + 0.1)
		var dzn := dz / maxf(r + KART_RADIUS + 0.1 - shrink.y, 0.1)
		return Vector3(dx, dy, dzn).length() < 1.0
	return Vector2(dx, dy).length() < 1.0


# --- Piloto do computador -----------------------------------------------------------

## Perigo (0 = livre, 1 = vai bater) de cada lateral de `lanes` (m) para um kart em
## `along` (m desde a largada) a `speed` m/s: onde cada obstáculo à frente vai estar
## quando o kart chegar nele. Trechos longe (mais de 70 m) não contam.
func lane_danger(along: float, speed: float, lanes: PackedFloat32Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(lanes.size())
	var v := maxf(speed, 6.0)
	for zi in _zones.size():
		var to_zone := wrapf(_zones[zi].along - along, -track_length * 0.5, track_length * 0.5)
		if to_zone < -14.0 or to_zone > 70.0:
			continue
		for m in _movers:
			if m.zone != zi:
				continue
			var arrive := maxf((to_zone + m.along) / v, 0.0)
			for dt: float in [-0.25, 0.0, 0.3]:
				var t := clock + arrive + dt
				var st: Vector4
				if m.kind == Kind.ONDA:
					st = _wave_state(m, t)
				elif m.kind == Kind.OBJETO:
					st = _office_state(m, t)
				else:
					st = _roller_state(m, t)
				if st.z <= 0.05:
					continue
				var reach := 0.0
				var center := st.x
				if m.kind == Kind.ONDA:
					if st.z < 0.35:
						continue
					reach = 2.2
					center = st.x - m.side * 0.2
				else:
					# Pneu no alto do pulo: passa por baixo.
					if st.y - m.radius * st.z > KART_CENTER + KART_HALF_HEIGHT:
						continue
					reach = m.radius * st.z + 1.3
				if absf(center) > _road_half + reach:
					continue
				for i in lanes.size():
					if absf(lanes[i] - center) < reach:
						out[i] = 1.0
	return out


## Algum trecho com obstáculos nos próximos `ahead` metros?
func has_zone_ahead(along: float, ahead := 70.0) -> bool:
	for z in _zones:
		var to_zone := wrapf(z.along - along, -track_length * 0.5, track_length * 0.5)
		if to_zone > -14.0 and to_zone < ahead:
			return true
	return false


# --- Compilação dos shaders (web) ---------------------------------------------------

## Põe todos os obstáculos à vista em cima da pista (para os shaders compilarem atrás
## da tela de carregamento, veja Race.warm_up). `false` volta ao normal.
func prewarm(on: bool) -> void:
	_prewarming = on
	if not on:
		_update_movers(clock)
		return
	for i in _movers.size():
		var m := _movers[i]
		var z := _zones[m.zone]
		m.node.visible = true
		if m.kind == Kind.ONDA:
			m.node.transform = z.xform * Transform3D(Basis().scaled(Vector3(1.0, WAVE_HEIGHT, 1.0)), Vector3(-4.0, -0.25, 0.0))
			m.material.set_shader_parameter("strength", 1.0)
		elif m.kind == Kind.OBJETO:
			m.node.transform = z.xform * Transform3D(Basis(), Vector3((i % 3 - 1) * 4.0, m.radius, -m.along))
			m.shadow.visible = true
		else:
			m.node.transform = z.xform * Transform3D(Basis().scaled(Vector3.ONE * m.radius), Vector3((i % 3 - 1) * 4.0, m.radius, -m.along))
		if m.node.is_inside_tree():
			m.node.reset_physics_interpolation()


## Pontos para a câmera olhar ao compilar (um por trecho, no espaço global).
func zone_points() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for z in _zones:
		out.append(global_transform * z.xform)
	return out
