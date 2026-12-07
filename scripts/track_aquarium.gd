@tool
class_name TrackAquarium
extends RefCounted
## Aquário Ativos no fundo do mar (Track.aquarium_track). A pista corre dentro de um
## túnel de vidro (com costelas de aço, luzes no alto e o casco escuro por baixo) e o
## mar fica em volta:
## - a largada numa estação com cúpula de vidro (com a arquibancada lá dentro) e o anel
##   de comporta com a marca;
## - as câmaras abertas (TrackSection CAMARA): o túnel termina numa comporta com as
##   portas abertas para fora, uma cortina de bolhas e luzes de aviso; lá dentro a pista
##   segue pelo mar aberto entre postes acesos (e paredes invisíveis altas que seguram
##   os pulos longos);
## - cidades submersas (Track.aquarium_cities): cúpula de vidro com prédios de janelas
##   acesas, torres com anéis de luz e farol na ponta, cúpulas menores ligadas por
##   tubos, o logo no alto da torre maior e, na primeira, ruínas de colunas;
## - o fundo: florestas de algas altas, rochas, corais, estrelas-do-mar, colunas de
##   bolhas, o navio naufragado com o baú e o submarino amarelo, raios de sol e a
##   superfície vista de baixo lá no alto;
## - bichos (creature.gdshader): cardumes coloridos, tubarões, baleias enormes dando
##   voltas por cima das cidades, arraias, tartarugas e águas-vivas acesas.
## Tudo em espaço local da pista. As peças repetidas vão em MultiMesh ou numa malha só.

const GLASS_SHADER := preload("res://shaders/glass_tunnel.gdshader")
const BUILDING_SHADER := preload("res://shaders/city_building.gdshader")
const UNDER_SHADER := preload("res://shaders/water_under.gdshader")
const SHAFT_SHADER := preload("res://shaders/light_shaft.gdshader")
const KELP_SHADER := preload("res://shaders/kelp.gdshader")
const BUBBLE_SHADER := preload("res://shaders/bubble.gdshader")
const STONE_SHADER := preload("res://shaders/stone.gdshader")
const MEMBRANE_SHADER := preload("res://shaders/water_membrane.gdshader")
const LOGO_ICON := preload("res://assets/logos/ativos_icone.png")
const WORDMARK_DARK := preload("res://assets/logos/ativos_marca_branca.png")

const CYAN := Color(0.25, 0.95, 1.0)
const TEAL := Color(0.1, 0.8, 0.72)
const AMBER := Color(1.0, 0.62, 0.12)
const PINK := Color(1.0, 0.35, 0.7)
const STEEL := Color(0.36, 0.41, 0.48)
const STEEL_DARK := Color(0.15, 0.18, 0.23)
const HAZARD := Color(1.0, 0.78, 0.1)
const NEONS: Array[Color] = [CYAN, TEAL, Color(0.45, 0.6, 1.0), PINK, Color(1.0, 0.82, 0.3)]

## Túnel: altura do vidro acima do asfalto, quanto ele passa para fora da mureta e
## quanto o casco desce embaixo do asfalto.
const TUBE_HEIGHT := 9.0
const TUBE_MARGIN := 0.9
const TUBE_BELOW := 2.6
## Ângulo (rad, a partir da borda) onde o vidro começa: abaixo dele é casco de aço.
const GLASS_FROM := 0.2
const GLASS_STEPS := 22
const HULL_STEPS := 12
## Costelas de aço a cada RIB_SPACING m (as de número par com uma luz no alto).
const RIB_SPACING := 12.0
## Amostras por bloco do túnel (a câmera descarta os blocos que não vê, e o vidro
## de cada bloco é ordenado à parte com as outras transparências).
const CHUNK_SAMPLES := 40
## Cúpula da estação de largada: semieixos (de lado, altura, ao longo da pista).
const DOME := Vector3(46.0, 26.0, 70.0)
## Até onde (m da largada, para os dois lados) vai a cúpula sem túnel. O túnel entra um
## pouco nela, por um portal recortado no vidro (DOME_PORTAL m da largada).
const DOME_REACH := 63.0
const DOME_PORTAL := 66.0
## Câmaras abertas: altura das paredes invisíveis (os pulos com metade da gravidade sobem
## até ~18 m acima da pista) e distância entre os postes acesos.
const CHAMBER_WALL_HEIGHT := 26.0
const POST_SPACING := 10.0
## Luzes de verdade (OmniLight3D, sem sombra): a cada LIGHT_SPACING m no túnel e a cada
## dois postes nas câmaras; somem de longe.
const LIGHT_SPACING := 36.0
const LIGHT_FADE_BEGIN := 90.0
const LIGHT_FADE_LENGTH := 30.0
## Cores das luzes do túnel (alternadas).
const TUNNEL_LIGHTS: Array[Color] = [CYAN, Color(0.55, 0.7, 1.0), PINK, TEAL]

## Modos de creature.gdshader (os de 0 a 3 são de TrackSectionBuilder.Creature).
enum Creature { PEIXE = 0, TUBARAO = 4, BALEIA = 5, ARRAIA = 6, AGUA_VIVA = 7, TARTARUGA = 8 }

var track: Track
var terrain: TrackTerrain
var root: Node3D
var rng := RandomNumberGenerator.new()
## Ajudantes do mergulho (algas, corais, raios de sol, bolhas, naufrágio, bichos).
var _sec: TrackSectionBuilder
var _outside := 0.0
## Meia largura do túnel (do meio da pista até o vidro, na altura do asfalto).
var _half := 0.0
## Áreas sem enfeites soltos: Vector3(x, z, raio) (cidades, cúpula da largada).
var _keep_out: Array[Vector3] = []
var _tint: StandardMaterial3D
var _mats := {}


func _init(p_track: Track, p_terrain: TrackTerrain, p_root: Node3D) -> void:
	track = p_track
	terrain = p_terrain
	root = p_root
	_outside = track.road_width * 0.5 + track.shoulder_width + track.wall_thickness
	_half = _outside + TUBE_MARGIN


# --- Materiais ---------------------------------------------------------------------

## Muretas do aquário: painéis azul-petróleo com a marca, friso ciano aceso e a base
## escura; a face de fora (vista do mar) fica escura.
static func wall_colors(mat: ShaderMaterial, outer := false) -> void:
	mat.set_shader_parameter("brand_blue", Color(0.04, 0.32, 0.46))
	mat.set_shader_parameter("brand_light", Color(0.2, 0.85, 0.9))
	mat.set_shader_parameter("navy", Color(0.03, 0.08, 0.14))
	mat.set_shader_parameter("trim_color", Color(0.6, 1.0, 1.0))
	mat.set_shader_parameter("base_color", Color(0.08, 0.1, 0.13))
	mat.set_shader_parameter("glow", 0.35)
	if outer:
		mat.set_shader_parameter("brand_blue", Color(0.06, 0.1, 0.15))
		mat.set_shader_parameter("trim_color", Color(0.15, 0.35, 0.4))
		mat.set_shader_parameter("glow", 0.15)


## Material aceso de uma cor só (luzes, frisos).
static func glow_material(color: Color, energy := 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.roughness = 0.4
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _mat(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	var m: Material
	match key:
		"glass":
			m = _glass(Vector2(6.0, 3.2), 0.05)
		"glass_dome":
			# Esfera: UV de 0 a 1 (as emendas viram uma grade de gomos).
			m = _glass(Vector2(1.0 / 28.0, 1.0 / 9.0), 0.08)
		"glass_tube":
			m = _glass(Vector2(1.0 / 8.0, 1.0 / 5.0), 0.1)
		"steel":
			m = TrackScenery.color_material(STEEL, 0.35, 0.6)
		"steel_dark":
			var s := TrackScenery.color_material(STEEL_DARK, 0.5, 0.5)
			s.cull_mode = BaseMaterial3D.CULL_DISABLED
			m = s
		"neon":
			m = TrackCity.neon_material(2.6)
		"stone":
			var st := ShaderMaterial.new()
			st.shader = STONE_SHADER
			st.set_shader_parameter("stone_a", Color(0.62, 0.66, 0.66))
			st.set_shader_parameter("stone_b", Color(0.42, 0.48, 0.5))
			st.set_shader_parameter("mortar", Color(0.25, 0.3, 0.32))
			st.set_shader_parameter("block_w", 1.6)
			st.set_shader_parameter("block_h", 0.9)
			m = st
		"building":
			var b := ShaderMaterial.new()
			b.shader = BUILDING_SHADER
			b.set_shader_parameter("facade", Color(0.16, 0.22, 0.28))
			b.set_shader_parameter("glass", Color(0.03, 0.08, 0.12))
			b.set_shader_parameter("window_w", 2.0)
			b.set_shader_parameter("window_h", 2.8)
			b.set_shader_parameter("lit", 0.6)
			b.set_shader_parameter("window_glow", 1.8)
			m = b
	_mats[key] = m
	return m


func _glass(panel: Vector2, alpha: float) -> ShaderMaterial:
	var g := ShaderMaterial.new()
	g.shader = GLASS_SHADER
	g.set_shader_parameter("panel", panel)
	g.set_shader_parameter("base_alpha", alpha)
	return g


# --- Utilidades --------------------------------------------------------------------

func _add(mesh: Mesh, xform: Transform3D, parent: Node3D, shadows := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = xform
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _node(name: String, parent: Node3D = null) -> Node3D:
	var n := Node3D.new()
	n.name = name
	(parent if parent else root).add_child(n)
	return n


## Luz pontual sem sombra que some de longe.
func _light(parent: Node3D, at: Vector3, color: Color, reach: float, energy: float) -> void:
	var l := OmniLight3D.new()
	l.name = "Luz"
	l.light_color = color
	l.omni_range = reach
	l.omni_attenuation = 1.2
	l.light_energy = energy
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = LIGHT_FADE_BEGIN
	l.distance_fade_length = LIGHT_FADE_LENGTH
	l.position = at
	parent.add_child(l)


func _commit(st: MeshMerge, material: Material, parent: Node3D, name: String, shadows := true) -> void:
	if st._verts.is_empty():
		return
	st.set_material(material)
	var mi := _add(st.commit(), Transform3D(), parent, shadows)
	mi.name = name


## Ponto do contorno do túnel no plano da seção (x = lateral, y = altura acima do
## asfalto) no ângulo `phi` (0 = borda direita, PI/2 = alto, PI = borda esquerda,
## 3PI/2 = fundo do casco).
func _profile(phi: float) -> Vector2:
	var s := sin(phi)
	return Vector2(_half * cos(phi), s * (TUBE_HEIGHT if s >= 0.0 else TUBE_BELOW))


## Normal (para fora) do contorno no plano da seção.
func _profile_normal(phi: float) -> Vector2:
	var s := sin(phi)
	var h := TUBE_HEIGHT if s >= 0.0 else TUBE_BELOW
	return Vector2(cos(phi) / _half, s / h).normalized()


## Amostra `i` com túnel (seca, fora da cúpula da largada).
func _tube_at(i: int) -> bool:
	if not track.is_dry(i):
		return false
	return absf(_from_start(i)) > DOME_REACH


## Metros da largada até a amostra (negativo = antes da linha).
func _from_start(i: int) -> float:
	return wrapf(track.distances[i], -track.length * 0.5, track.length * 0.5)


## Base da seção na amostra: x = lateral, y = cima da pista (perpendicular a ela também
## nas subidas e nas curvas inclinadas), z = para trás.
func _frame(i: int) -> Basis:
	var t := track.tangents[i]
	var r := track.rights[i]
	return Basis(r, r.cross(t).normalized(), -t)


## Fora das cidades, da cúpula e das áreas reservadas?
func _free(x: float, z: float, margin := 0.0) -> bool:
	for k in _keep_out:
		if Vector2(x, z).distance_to(Vector2(k.x, k.y)) < k.z + margin:
			return false
	return true


## Ponto no fundo do mar ao lado da pista, entre `lat_min` e `lat_max` m do meio dela,
## longe das cidades. Vector3.INF se não deu.
func _seabed_spot(lat_min: float, lat_max: float, margin := 2.0) -> Vector3:
	var n := track.samples.size()
	var i := rng.randi() % n
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var r := Vector3(track.rights[i].x, 0.0, track.rights[i].z).normalized()
	var p := track.ground_samples[i] + r * side * rng.randf_range(lat_min, lat_max) \
			+ track.tangents[i] * rng.randf_range(-3.0, 3.0)
	if terrain.distance_to_track(p.x, p.z) < _half + margin or not _free(p.x, p.z, margin):
		return Vector3.INF
	return Vector3(p.x, terrain.height_at(p.x, p.z), p.z)


# --- Largada --------------------------------------------------------------------------

## Anel de comporta na linha de largada (espaço da largada: -Z = para a frente), com a
## marca na frente e o ícone no verso.
func build_start_gate(gate: Node3D) -> void:
	var steel := MeshMerge.new()
	var glow := MeshMerge.new()
	_ring(steel, glow, Basis(), Vector3.ZERO, 0.0, PI, 1.4, 1.0, 16, CYAN)
	_commit(steel, _mat("steel"), gate, "Anel")
	_commit(glow, _mat("neon"), gate, "AnelAceso", false)
	var span := track.road_width + 3.0
	var panel := QuadMesh.new()
	panel.size = Vector2(span, 2.4)
	var aspect := panel.size.x / panel.size.y
	var y := TUBE_HEIGHT - 2.2
	var back := BoxMesh.new()
	back.size = Vector3(span + 0.4, 2.7, 0.5)
	_add(back, Transform3D(Basis(), Vector3(0.0, y, 0.0)), gate).material_override = TrackScenery.color_material(TrackScenery.NAVY, 0.4)
	var front := _add(panel, Transform3D(Basis(), Vector3(0.0, y, 0.26)), gate, false)
	front.material_override = TrackScenery.brand_material(WORDMARK_DARK, TrackScenery.NAVY, aspect,
			{"logo_fill": 0.66, "emission": 0.5, "border_width": 0.04, "border_color": CYAN})
	var rear := _add(panel, Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, y, -0.26)), gate, false)
	rear.material_override = TrackScenery.brand_material(LOGO_ICON, Color(0.03, 0.2, 0.32), aspect,
			{"logo_fill": 0.8, "logo_count": 3, "recolor": true, "recolor_main": Color.WHITE, "recolor_accent": CYAN, "emission": 0.35})
	var title := _label("AQUÁRIO", 150, CYAN)
	title.position = Vector3(0.0, y + 2.1, 0.3)
	gate.add_child(title)
	# Faixa quadriculada no alto do vão.
	var img := Image.create(24, 2, false, Image.FORMAT_RGB8)
	for x in 24:
		for yy in 2:
			img.set_pixel(x, yy, Color.WHITE if (x + yy) % 2 == 0 else Color(0.05, 0.05, 0.07))
	var checker := StandardMaterial3D.new()
	checker.albedo_texture = ImageTexture.create_from_image(img)
	checker.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	checker.cull_mode = BaseMaterial3D.CULL_DISABLED
	var strip := QuadMesh.new()
	strip.size = Vector2(span - 1.0, 0.5)
	strip.material = checker
	_add(strip, Transform3D(Basis(), Vector3(0.0, y - 1.65, 0.0)), gate, false)


func _label(text: String, size: int, color: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.01
	l.outline_size = 18
	l.modulate = color
	l.outline_modulate = Color(0.0, 0.05, 0.1)
	l.shaded = false
	l.double_sided = false
	return l


## Anel de aço que segue o contorno do túnel entre os ângulos `from` e `to`, em
## `seg` pedaços, com um friso aceso por dentro. `basis`/`origin`: a seção.
func _ring(steel: MeshMerge, glow: MeshMerge, basis: Basis, origin: Vector3, from: float, to: float,
		depth: float, thick: float, seg: int, glow_color: Color, hazard := false) -> void:
	for k in seg:
		var a0 := lerpf(from, to, float(k) / seg)
		var a1 := lerpf(from, to, float(k + 1) / seg)
		var p0 := _profile(a0)
		var p1 := _profile(a1)
		var mid := (p0 + p1) * 0.5
		var along := (p1 - p0)
		var n := _profile_normal((a0 + a1) * 0.5)
		var x_axis := basis * Vector3(along.x, along.y, 0.0).normalized()
		var y_axis := basis * Vector3(n.x, n.y, 0.0)
		var z_axis := x_axis.cross(y_axis).normalized()
		var b := Basis(x_axis, y_axis, z_axis)
		var center := origin + basis * Vector3(mid.x, mid.y, 0.0) + y_axis * thick * 0.5
		var box := BoxMesh.new()
		box.size = Vector3(along.length() + 0.08, thick, depth)
		var c := Color.WHITE
		if hazard:
			c = HAZARD if k % 2 == 0 else Color(0.08, 0.08, 0.1)
		steel.append_from(box, 0, Transform3D(b, center), c)
		if glow:
			var strip := BoxMesh.new()
			strip.size = Vector3(along.length() + 0.04, 0.08, depth * 0.35)
			glow.append_from(strip, 0, Transform3D(b, center - y_axis * (thick * 0.5 + 0.03)), glow_color)


# --- Tudo em volta --------------------------------------------------------------------

func build_landmarks(reserved: Array[Vector3], preview: bool) -> void:
	rng.seed = track.decoration_seed * 4241 + 17
	_tint = StandardMaterial3D.new()
	_tint.vertex_color_use_as_albedo = true
	_tint.vertex_color_is_srgb = true
	_tint.roughness = 0.8
	_sec = TrackSectionBuilder.new(track, terrain, root)
	_sec.rng.seed = track.decoration_seed * 911 + 5
	_sec._outside = _outside
	_sec._tint = _tint
	var start := track.get_point_at(0.0)
	_keep_out.append(Vector3(start.x, start.z, DOME.z + 6.0))
	for k in reserved:
		_keep_out.append(k)
	for c in track.aquarium_cities:
		_keep_out.append(Vector3(c.x, c.y, c.z * 2.3))
	_build_tunnel()
	_build_dome()
	_build_chambers(preview)
	_build_surface()
	_build_seabed(preview)
	_build_cities(preview)
	_build_creatures(preview)
	_build_hoops()
	_build_gap_edges()
	_build_glow_plants(preview)


# --- Túnel de vidro ---------------------------------------------------------------------

func _build_tunnel() -> void:
	var node := _node("TunelDeVidro")
	var n := track.samples.size()
	var chunks := {}
	for i in n:
		var j := (i + 1) % n
		if not _tube_at(i) or not _tube_at(j):
			continue
		var key := i / CHUNK_SAMPLES
		if not chunks.has(key):
			chunks[key] = [Track.MeshData.new(), Track.MeshData.new(), Track.MeshData.new()]
		var parts: Array = chunks[key]
		var v0 := track.distances[i]
		var v1 := track.distances[j] if j > i else track.length
		_tube_strip(parts[0], i, j, v0, v1, GLASS_FROM, PI - GLASS_FROM, GLASS_STEPS)
		_tube_strip(parts[1], i, j, v0, v1, PI - GLASS_FROM, TAU + GLASS_FROM, HULL_STEPS)
		# Friso aceso na emenda do vidro com o casco, dos dois lados.
		_tube_strip(parts[2], i, j, v0, v1, GLASS_FROM - 0.035, GLASS_FROM, 1)
		_tube_strip(parts[2], i, j, v0, v1, PI - GLASS_FROM, PI - GLASS_FROM + 0.035, 1)
	var glow := glow_material(CYAN, 1.6)
	for key: int in chunks:
		var parts: Array = chunks[key]
		var glass := _add((parts[0] as Track.MeshData).to_mesh(_mat("glass")), Transform3D(), node, false)
		glass.name = "Vidro"
		var hull := _add((parts[1] as Track.MeshData).to_mesh(_mat("steel_dark")), Transform3D(), node, false)
		hull.name = "Casco"
		var line := _add((parts[2] as Track.MeshData).to_mesh(glow), Transform3D(), node, false)
		line.name = "Friso"
	_build_ribs(node)


## Faixa do contorno do túnel entre as amostras `i` e `j`, de `from` a `to` (rad).
func _tube_strip(md: Track.MeshData, i: int, j: int, v0: float, v1: float, from: float, to: float, steps: int) -> void:
	var fi := _frame(i)
	var fj := _frame(j)
	var base := md.verts.size()
	for k in steps + 1:
		var a := lerpf(from, to, float(k) / steps)
		var p := _profile(a)
		var nn := _profile_normal(a)
		var arc := a * 11.0
		md.add_vertex(track.samples[i] + fi * Vector3(p.x, p.y, 0.0), fi * Vector3(nn.x, nn.y, 0.0), Vector2(v0, arc))
		md.add_vertex(track.samples[j] + fj * Vector3(p.x, p.y, 0.0), fj * Vector3(nn.x, nn.y, 0.0), Vector2(v1, arc))
	for k in steps:
		var a := base + k * 2
		md.indices.append_array([a, a + 2, a + 1, a + 1, a + 2, a + 3])


## Costelas de aço por fora do túnel; as pares com uma luz no alto.
func _build_ribs(node: Node3D) -> void:
	var n := track.samples.size()
	var steel := MeshMerge.new()
	var glow := MeshMerge.new()
	var last := -1
	for i in n:
		var slot := int(track.distances[i] / RIB_SPACING)
		if slot == last:
			continue
		last = slot
		if not _tube_at(i) or not _tube_at((i + 1) % n) or not _tube_at((i - 1 + n) % n):
			continue
		var b := _frame(i)
		var o := track.samples[i]
		var color := TUNNEL_LIGHTS[slot % TUNNEL_LIGHTS.size()]
		_ring(steel, glow, b, o, -GLASS_FROM, PI + GLASS_FROM, 0.5, 0.3, 14, color)
		# Luz no alto e duas nos pés da costela, acesas.
		var lamp := SphereMesh.new()
		lamp.radius = 0.34
		lamp.height = 0.68
		lamp.radial_segments = 8
		lamp.rings = 4
		glow.append_from(lamp, 0, Transform3D(Basis(), o + b * Vector3(0.0, TUBE_HEIGHT + 0.35, 0.0)), color)
		for side: float in [-1.0, 1.0]:
			var foot := _profile(GLASS_FROM if side > 0.0 else PI - GLASS_FROM)
			var small := SphereMesh.new()
			small.radius = 0.22
			small.height = 0.44
			small.radial_segments = 8
			small.rings = 4
			glow.append_from(small, 0, Transform3D(Basis(), o + b * Vector3(foot.x - side * 0.4, foot.y + 0.3, 0.0)), AMBER)
		if slot % int(LIGHT_SPACING / RIB_SPACING) == 0:
			_light(node, o + b * Vector3(0.0, TUBE_HEIGHT - 1.2, 0.0), color, 20.0, 1.6)
	_commit(steel, _mat("steel"), node, "Costelas")
	_commit(glow, _mat("neon"), node, "LuzesDoTunel", false)


# --- Cúpula da largada ------------------------------------------------------------------

func _build_dome() -> void:
	var xf := track.get_transform_at(0.0)
	var fwd := Vector3(xf.basis.z.x, 0.0, xf.basis.z.z).normalized()
	var basis := Basis.looking_at(-fwd, Vector3.UP)
	var origin := Vector3(xf.origin.x, xf.origin.y - 0.2, xf.origin.z)
	var node := _node("CupulaDaLargada")
	node.transform = Transform3D(basis, origin)
	# Casca de vidro (meio elipsoide), com um portal no formato do túnel recortado em
	# cada ponta, por onde a pista entra e sai.
	const LON := 112
	const LAT := 26
	var md := Track.MeshData.new()
	for la in LAT:
		for lo in LON:
			var corners := [Vector2(lo, la), Vector2(lo + 1, la), Vector2(lo + 1, la + 1), Vector2(lo, la + 1)]
			var cut := false
			for c: Vector2 in corners:
				if _in_portal(_dome_point(c.x * TAU / LON, c.y * PI * 0.5 / LAT), 0.4):
					cut = true
					break
			if cut:
				continue
			var ids := []
			for c: Vector2 in corners:
				var p := _dome_point(c.x * TAU / LON, c.y * PI * 0.5 / LAT)
				var n := Vector3(p.x / (DOME.x * DOME.x), p.y / (DOME.y * DOME.y), p.z / (DOME.z * DOME.z)).normalized()
				ids.append(md.add_vertex(p, n, Vector2(c.x / LON, c.y / LAT)))
			var out := _dome_point((lo + 0.5) * TAU / LON, (la + 0.5) * PI * 0.5 / LAT)
			md.add_tri(ids[0], ids[1], ids[2], out)
			md.add_tri(ids[0], ids[2], ids[3], out)
	var glass := _add(md.to_mesh(_mat("glass_dome")), Transform3D(), node, false)
	glass.name = "Vidro"
	# Meridianos, paralelos e a base de aço (fora dos portais) e o friso aceso na base.
	var steel := MeshMerge.new()
	var glow := MeshMerge.new()
	for k in 12:
		var phi := k * TAU / 12.0
		for la in LAT:
			_dome_beam(steel, phi, la * PI * 0.5 / LAT, phi, (la + 1) * PI * 0.5 / LAT, 0.45)
	for h: float in [0.42, 0.75, 0.93]:
		var th := asin(h)
		for lo in LON:
			_dome_beam(steel, lo * TAU / LON, th, (lo + 1) * TAU / LON, th, 0.4)
	for lo in LON:
		_dome_beam(steel, lo * TAU / LON, 0.0, (lo + 1) * TAU / LON, 0.0, 1.2)
		_dome_beam(glow, lo * TAU / LON, asin(1.4 / DOME.y), (lo + 1) * TAU / LON, asin(1.4 / DOME.y), 0.3, CYAN)
	# Luzes acesas em volta da base e no alto.
	for k in 16:
		var lamp := SphereMesh.new()
		lamp.radius = 0.55
		lamp.height = 1.1
		var p := _dome_point(k * TAU / 16.0 + 0.1, asin(4.0 / DOME.y))
		if not _in_portal(p, 3.0):
			glow.append_from(lamp, 0, Transform3D(Basis(), p), AMBER if k % 2 == 0 else CYAN)
	var top := SphereMesh.new()
	top.radius = 0.9
	top.height = 1.8
	glow.append_from(top, 0, Transform3D(Basis(), Vector3(0.0, DOME.y + 0.6, 0.0)), CYAN)
	_commit(steel, _mat("steel"), node, "Estrutura")
	_commit(glow, _mat("neon"), node, "Luzes", false)
	# Lustres de luz de verdade lá dentro.
	for z: float in [-35.0, 0.0, 35.0]:
		_light(node, Vector3(0.0, DOME.y * 0.75, z), Color(0.75, 0.95, 1.0), 34.0, 1.4)
	# Portais: anel de aço com friso aceso onde o túnel atravessa o vidro.
	var portal_steel := MeshMerge.new()
	var portal_glow := MeshMerge.new()
	var n := track.samples.size()
	for d: float in [DOME_PORTAL, -DOME_PORTAL]:
		var i := int(fposmod(d, track.length) / track.length * n) % n
		_ring(portal_steel, portal_glow, _frame(i), track.samples[i], -GLASS_FROM - 0.2, PI + GLASS_FROM + 0.2,
				2.2, 1.0, 18, CYAN)
	_commit(portal_steel, _mat("steel"), root, "PortaisDaCupula")
	_commit(portal_glow, _mat("neon"), root, "PortaisDaCupulaAcesos", false)
	# Letreiro por fora, sobre a entrada do túnel de chegada.
	var title := _label("ESTAÇÃO AQUÁRIO ATIVOS", 260, CYAN)
	title.position = Vector3(0.0, DOME.y * 0.62, DOME.z * 0.78)
	title.rotation = Vector3(-0.35, 0.0, 0.0)
	node.add_child(title)


## Ponto da casca da cúpula (espaço da cúpula: -Z = sentido da corrida) na longitude
## `phi` e na latitude `theta` (0 = base, PI/2 = alto).
func _dome_point(phi: float, theta: float) -> Vector3:
	return Vector3(DOME.x * cos(theta) * cos(phi), DOME.y * sin(theta), DOME.z * cos(theta) * sin(phi))


## O ponto (espaço da cúpula) fica no buraco do portal (a seção do túnel, com folga)?
func _in_portal(p: Vector3, margin: float) -> bool:
	if absf(p.z) < DOME.z * 0.5:
		return false
	var e := Vector2(p.x / (_half + margin), maxf(p.y - 0.2, 0.0) / (TUBE_HEIGHT + margin))
	return e.length() < 1.0


## Viga da estrutura da cúpula entre dois pontos da casca (some nos portais).
func _dome_beam(st: MeshMerge, phi0: float, th0: float, phi1: float, th1: float, thick: float, color := Color.WHITE) -> void:
	var a := _dome_point(phi0, th0)
	var b := _dome_point(phi1, th1)
	if _in_portal((a + b) * 0.5, 1.0) or _in_portal(a, 0.6) or _in_portal(b, 0.6):
		return
	var d := b - a
	if d.length() < 0.01:
		return
	var z := d.normalized()
	var x := z.cross(Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT).normalized()
	var box := BoxMesh.new()
	box.size = Vector3(thick, thick, d.length() + thick * 0.5)
	st.append_from(box, 0, Transform3D(Basis(x, x.cross(z) * -1.0, z).orthonormalized(), (a + b) * 0.5), color)


# --- Câmaras abertas ---------------------------------------------------------------------

func _build_chambers(preview: bool) -> void:
	var n := track.samples.size()
	var node := _node("CamarasAbertas")
	var steel := MeshMerge.new()
	var hazard := MeshMerge.new()
	var glow := MeshMerge.new()
	var wet := PackedByteArray()
	wet.resize(n)
	for i in n:
		wet[i] = 0 if track.is_dry(i) else 1
	for i in n:
		var prev := (i - 1 + n) % n
		if wet[i] == wet[prev]:
			continue
		# Comporta entre a amostra seca e a molhada: o túnel termina aqui.
		var entering := wet[i] == 1
		var g := prev if entering else i
		var into := -1.0 if entering else 1.0
		_build_gate(node, steel, hazard, glow, g, into, entering, preview)
	_commit(steel, _mat("steel"), node, "Comportas")
	_commit(hazard, _tint, node, "Faixas")
	_commit(glow, _mat("neon"), node, "Avisos", false)
	_build_chamber_walls(node, wet)


## Comporta na amostra `g`. `into` = sentido (em -Z da seção) de onde fica a câmara
## aberta: -1 para a frente (entrada), +1 para trás (saída).
func _build_gate(node: Node3D, steel: MeshMerge, hazard: MeshMerge, glow: MeshMerge,
		g: int, into: float, entering: bool, preview: bool) -> void:
	var b := _frame(g)
	var o := track.samples[g]
	# Anel grosso com faixas de aviso e o friso aceso.
	_ring(hazard, glow, b, o, -GLASS_FROM - 0.25, PI + GLASS_FROM + 0.25, 1.6, 0.9, 18, AMBER, true)
	_ring(steel, null, b, o + b.z * into * 0.9, PI + GLASS_FROM + 0.25, TAU - GLASS_FROM - 0.25, 1.4, 0.7, 6, Color.WHITE)
	# Duas portas de vidro (meia seção cada) abertas para fora, presas na borda.
	var chamber_dir := b.z * into
	for side: float in [-1.0, 1.0]:
		var hinge := Vector3(side * _half, 0.0, 0.0)
		var pts := PackedVector3Array()
		pts.append(Vector3.ZERO - hinge)
		var a0 := 0.0 if side > 0.0 else PI
		for k in 9:
			var a := lerpf(a0, PI * 0.5, float(k) / 8.0)
			var p := _profile(a)
			pts.append(Vector3(p.x, p.y, 0.0) - hinge)
		# Gira em volta do eixo vertical da dobradiça para o lado da câmara.
		var ang := PI * 0.58
		var rot := Basis(Vector3.UP, ang)
		if (b * (rot * (-hinge))).dot(chamber_dir) < 0.0:
			rot = Basis(Vector3.UP, -ang)
		var leaf := SurfaceTool.new()
		leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in range(1, pts.size() - 1):
			for idx: int in [0, k, k + 1]:
				var q := pts[idx]
				leaf.set_normal(b * (rot * Vector3.BACK))
				leaf.set_uv(Vector2(q.x, q.y))
				leaf.add_vertex(o + b * (rot * q + hinge))
		var door := _add(leaf.commit(), Transform3D(), node, false)
		door.material_override = _mat("glass")
		door.name = "Porta"
		# Moldura da porta.
		for k in range(1, pts.size() - 1):
			var p0 := o + b * (rot * pts[k] + hinge)
			var p1 := o + b * (rot * pts[k + 1] + hinge)
			_beam(steel, p0, p1, 0.35)
		_beam(steel, o + b * (rot * pts[0] + hinge), o + b * (rot * pts[1] + hinge), 0.35)
		_beam(steel, o + b * (rot * pts[0] + hinge), o + b * (rot * pts[pts.size() - 1] + hinge), 0.35)
		# Luz de aviso no alto de cada lado.
		var lamp := SphereMesh.new()
		lamp.radius = 0.45
		lamp.height = 0.9
		var lp := _profile(0.0 if side > 0.0 else PI)
		glow.append_from(lamp, 0, Transform3D(Basis(), o + b * Vector3(lp.x, 4.5, 0.0)), AMBER)
	var top := SphereMesh.new()
	top.radius = 0.7
	top.height = 1.4
	glow.append_from(top, 0, Transform3D(Basis(), o + b * Vector3(0.0, TUBE_HEIGHT + 1.2, 0.0)), AMBER)
	# Letreiro virado para quem chega.
	var label := _label("CÂMARA ABERTA" if entering else "TÚNEL", 190, AMBER if entering else CYAN)
	label.transform = Transform3D(b, o + b * Vector3(0.0, TUBE_HEIGHT + 2.6, -0.9 * into))
	node.add_child(label)
	_membrane(node, b, o + chamber_dir * 1.0)
	_light(node, o + b * Vector3(0.0, TUBE_HEIGHT * 0.6, 0.0) + chamber_dir * 3.0, Color(0.5, 0.95, 1.0), 22.0, 2.0)
	if not preview:
		_bubble_curtain(node, b, o)


## Parede de água fechando a seção do túnel na comporta (water_membrane.gdshader): a
## fronteira entre o túnel seco e o mar aberto. Só visual: o kart passa por ela.
func _membrane(node: Node3D, b: Basis, o: Vector3) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Vector2(0.0, TUBE_HEIGHT * 0.4)
	var rim := PackedVector2Array()
	for k in 33:
		rim.append(_profile(float(k) / 32.0 * PI))
	for k in range(1, 8):
		rim.append(Vector2(lerpf(-_half, _half, float(k) / 8.0), 0.0))
	for k in rim.size():
		for q: Vector2 in [center, rim[k], rim[(k + 1) % rim.size()]]:
			st.set_normal(b.z)
			st.set_uv(q)
			st.add_vertex(o + b * Vector3(q.x, maxf(q.y, -0.25) - (0.25 if q.y <= 0.0 else 0.0), 0.0))
	var mat := ShaderMaterial.new()
	mat.shader = MEMBRANE_SHADER
	mat.set_shader_parameter("half_width", _half)
	mat.set_shader_parameter("height", TUBE_HEIGHT)
	var mi := _add(st.commit(), Transform3D(), node, false)
	mi.material_override = mat
	mi.name = "ParedeDeAgua"


func _beam(st: MeshMerge, a: Vector3, b: Vector3, thick: float, color := Color.WHITE) -> void:
	var d := b - a
	if d.length() < 0.01:
		return
	var z := d.normalized()
	var x := z.cross(Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT).normalized()
	var y := x.cross(z)
	var box := BoxMesh.new()
	box.size = Vector3(thick, thick, d.length())
	st.append_from(box, 0, Transform3D(Basis(x, y, z), (a + b) * 0.5), color)


## Cortina de bolhas subindo do chão da comporta, de mureta a mureta.
func _bubble_curtain(node: Node3D, b: Basis, o: Vector3) -> void:
	var p := GPUParticles3D.new()
	p.name = "CortinaDeBolhas"
	p.add_to_group(GraphicsQuality.PARTICLE_GROUP)
	p.amount = 140
	p.lifetime = 3.6
	p.preprocess = 3.0
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(_half - 0.5, 0.1, 0.5)
	pm.direction = Vector3.UP
	pm.spread = 6.0
	pm.initial_velocity_min = 2.0
	pm.initial_velocity_max = 3.6
	pm.gravity = Vector3(0.0, 0.4, 0.0)
	pm.scale_min = 0.12
	pm.scale_max = 0.38
	p.process_material = pm
	var q := QuadMesh.new()
	var bm := ShaderMaterial.new()
	bm.shader = BUBBLE_SHADER
	q.material = bm
	p.draw_pass_1 = q
	p.transform = Transform3D(b, o + b.y * 0.2)
	p.visibility_aabb = AABB(Vector3(-_half - 2.0, -1.0, -2.0), Vector3(_half * 2.0 + 4.0, 16.0, 4.0))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(p)


## Nas câmaras: paredes invisíveis altas (os pulos com metade da gravidade vão longe e
## alto) e postes acesos ligados por uma linha de luz marcando o limite.
func _build_chamber_walls(node: Node3D, wet: PackedByteArray) -> void:
	var n := track.samples.size()
	var faces := PackedVector3Array()
	var glow := MeshMerge.new()
	var posts := MeshMerge.new()
	var lat := _outside - track.wall_thickness * 0.5
	var last_post := -1
	for i in n:
		var j := (i + 1) % n
		if wet[i] == 0 and wet[j] == 0:
			continue
		var bi := _frame(i)
		var bj := _frame(j)
		for side: float in [-1.0, 1.0]:
			var a0 := track.samples[i] + bi * Vector3(side * lat, track.wall_height, 0.0)
			var a1 := track.samples[j] + bj * Vector3(side * lat, track.wall_height, 0.0)
			var t0 := track.samples[i] + bi * Vector3(side * lat, CHAMBER_WALL_HEIGHT, 0.0)
			var t1 := track.samples[j] + bj * Vector3(side * lat, CHAMBER_WALL_HEIGHT, 0.0)
			faces.append_array([a0, a1, t1, a0, t1, t0])
			# Linha de luz no alto dos postes.
			var y := 5.2
			var l0 := track.samples[i] + bi * Vector3(side * lat, y, 0.0)
			var l1 := track.samples[j] + bj * Vector3(side * lat, y, 0.0)
			var d := l1 - l0
			if d.length() > 0.01:
				var box := BoxMesh.new()
				box.size = Vector3(0.07, 0.07, d.length() + 0.02)
				glow.append_from(box, 0, Transform3D(Basis.looking_at(d.normalized(), bi.y), (l0 + l1) * 0.5), CYAN)
		var slot := int(track.distances[i] / POST_SPACING)
		if slot != last_post and wet[i] == 1 and not track.is_gap(i):
			last_post = slot
			for side: float in [-1.0, 1.0]:
				var base := track.samples[i] + bi * Vector3(side * lat, track.wall_height, 0.0)
				var cyl := CylinderMesh.new()
				cyl.top_radius = 0.12
				cyl.bottom_radius = 0.16
				cyl.height = 4.3
				cyl.radial_segments = 8
				posts.append_from(cyl, 0, Transform3D(bi, base + bi.y * 2.15))
				var lamp := SphereMesh.new()
				lamp.radius = 0.38
				lamp.height = 0.76
				glow.append_from(lamp, 0, Transform3D(Basis(), base + bi.y * 4.4), CYAN if slot % 2 == 0 else AMBER)
				if slot % 2 == 0:
					_light(node, base + bi.y * 4.0 - bi.x * side * 2.0, CYAN if slot % 4 == 0 else AMBER, 16.0, 1.5)
	_commit(posts, _mat("steel"), node, "Postes")
	_commit(glow, _mat("neon"), node, "LinhaDeLuz", false)
	if faces.is_empty() or not track.with_collision:
		return
	track.physics_job(func() -> void:
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(faces)
		track._add_static_body(shape, Transform3D.IDENTITY, "wall"))


# --- Superfície e fundo do mar --------------------------------------------------------

## A superfície lá no alto, vista de baixo, e os raios de sol descendo até o fundo.
func _build_surface() -> void:
	var node := _node("Superficie")
	var wl := track.water_level
	var c := terrain.center
	var plane := PlaneMesh.new()
	plane.size = Vector2(2600.0, 2600.0)
	var under := ShaderMaterial.new()
	under.shader = UNDER_SHADER
	var fog := TrackTheme.aquarium_underwater_fog()
	under.set_shader_parameter("deep_color", fog)
	under.set_shader_parameter("bright_color", fog.lerp(Color(0.85, 1.0, 1.0), 0.8))
	plane.material = under
	_add(plane, Transform3D(Basis(), Vector3(c.x, wl - 0.005, c.y)), node, false)
	var shaft_mat := ShaderMaterial.new()
	shaft_mat.shader = SHAFT_SHADER
	shaft_mat.set_shader_parameter("water_level", wl)
	shaft_mat.set_shader_parameter("strength", 0.07)
	var shaft := _sec._shaft_mesh(shaft_mat)
	var xs: Array[Transform3D] = []
	for k in 70:
		var p := _seabed_spot(4.0, 110.0, -_half)
		if p == Vector3.INF:
			continue
		var depth := wl - p.y
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, 0.22)
		xs.append(Transform3D(b.scaled(Vector3(rng.randf_range(3.0, 7.0), depth + 1.0, 1.0)), Vector3(p.x, wl, p.z)))
	_sec._multimesh(shaft, xs, [], "RaiosDeSol", node)


func _build_seabed(preview: bool) -> void:
	var node := _node("FundoDoMar")
	var wl := track.water_level
	var div := 4 if preview else 1
	# Florestas de algas: tufos de algas bem altas em volta de cada ponto.
	var kelp_mat := ShaderMaterial.new()
	kelp_mat.shader = KELP_SHADER
	kelp_mat.set_shader_parameter("sway", 0.4)
	var kelp := _sec._kelp_mesh(kelp_mat)
	var kx: Array[Transform3D] = []
	var kc: Array[Color] = []
	for f in 46 / div:
		var c := _seabed_spot(_half + 6.0, 90.0, 3.0)
		if c == Vector3.INF:
			continue
		for k in rng.randi_range(10, 22):
			var p := c + Vector3(rng.randf_range(-12.0, 12.0), 0.0, rng.randf_range(-12.0, 12.0))
			if terrain.distance_to_track(p.x, p.z) < _half + 1.5 or not _free(p.x, p.z):
				continue
			p.y = terrain.height_at(p.x, p.z)
			var tall := minf(wl - p.y - 2.0, rng.randf_range(5.0, 16.0))
			var w := rng.randf_range(0.8, 1.5)
			kx.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(w, tall, w)), p - Vector3.UP * 0.1))
			kc.append(Color.from_hsv(rng.randf_range(0.2, 0.33), rng.randf_range(0.5, 0.9), rng.randf_range(0.7, 1.0)))
	_sec._multimesh(kelp, kx, kc, "FlorestaDeAlgas", node)
	# Rochas grandes e pequenas.
	var rocks: Array[Transform3D] = []
	var rock_colors: Array[Color] = []
	for k in 220 / div:
		var p := _seabed_spot(_half + 2.0, 160.0, 2.0)
		if p == Vector3.INF:
			continue
		var big := rng.randf() < 0.25
		var sc := rng.randf_range(3.0, 9.0) if big else rng.randf_range(0.6, 2.6)
		# A pedra inteira (não só o meio dela) fica fora do túnel e da cúpula.
		if terrain.distance_to_track(p.x, p.z) < _half + sc * 2.0 + 1.5 or not _free(p.x, p.z, sc * 2.0):
			continue
		rocks.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.5, 1.0), sc)),
				p - Vector3.UP * 0.3 * sc))
		var v := rng.randf_range(0.3, 0.5)
		rock_colors.append(Color(v * 0.9, v, v * 1.05))
	_sec._multimesh(TrackProps._rock_mesh(_tint), rocks, rock_colors, "Rochas", node, true)
	# Corais e estrelas-do-mar perto do túnel, em três trechos da volta.
	var n := track.samples.size()
	for part in 3:
		var ids := PackedInt32Array()
		for i in range(part * n / 3, (part + 1) * n / 3):
			if absf(_from_start(i)) > DOME_REACH + 15.0:
				ids.append(i)
		_sec._build_corals(ids, node, 50.0)
	# Colunas de bolhas saindo do fundo.
	if not preview:
		var bubble_mat := ShaderMaterial.new()
		bubble_mat.shader = BUBBLE_SHADER
		for k in 22:
			var p := _seabed_spot(_half + 3.0, 60.0, 2.0)
			if p == Vector3.INF:
				continue
			_sec._add_bubble_column(node, p, minf(wl - p.y, 30.0), bubble_mat)
	# Naufrágio com o baú do tesouro (e o submarino amarelo dando voltas).
	var all := PackedInt32Array()
	for i in n:
		if absf(_from_start(i)) > DOME_REACH + 30.0 and track.ground_samples[i].y < 2.0 and not track.is_bridge(i):
			all.append(i)
	_sec._build_wreck(all, node, 60.0, true)


# --- Cidades submersas -------------------------------------------------------------------

func _build_cities(preview: bool) -> void:
	var node := _node("CidadesSubmersas")
	for ci in track.aquarium_cities.size():
		var c := track.aquarium_cities[ci]
		_build_city(node, Vector3(c.x, terrain.height_at(c.x, c.y), c.y), c.z, ci, preview)


func _build_city(parent: Node3D, center: Vector3, radius: float, index: int, preview: bool) -> void:
	var node := _node("Cidade%d" % index, parent)
	var wl := track.water_level
	var steel := MeshMerge.new()
	var glow := MeshMerge.new()
	var towers := Track.MeshData.new()
	var palette_neon := NEONS[index % NEONS.size()]
	# Cúpula principal.
	_dome(node, steel, glow, center, radius, palette_neon)
	# Prédios lá dentro.
	var inner := rng.randi_range(4, 7)
	for k in inner:
		var a := k * TAU / inner + rng.randf_range(-0.3, 0.3)
		var d := rng.randf_range(0.0, radius * 0.6) if k > 0 else 0.0
		var p := center + Vector3(cos(a), 0.0, sin(a)) * d
		var room := sqrt(maxf(radius * radius - d * d, 1.0)) - 3.0
		var tw := rng.randf_range(2.6, 5.0) if k > 0 else radius * 0.22
		var h := minf(room, rng.randf_range(radius * 0.35, radius * 0.75)) if k > 0 else room * 0.92
		_tower(towers, p, tw, h, rng.randi_range(6, 8), palette_neon, rng.randf())
		glow.append_from(_ring_mesh(tw + 0.15, 0.12), 0, Transform3D(Basis(), p + Vector3.UP * h * 0.9), palette_neon)
	# Torres em volta, com anéis de luz e farol na ponta; a maior leva o logo.
	var outer := rng.randi_range(3, 5)
	var tallest := Vector3.ZERO
	var tallest_h := 0.0
	var tallest_w := 0.0
	for k in outer:
		var a := (k + 0.5) * TAU / outer + rng.randf_range(-0.35, 0.35)
		var d := radius + rng.randf_range(7.0, radius * 0.9)
		var p := center + Vector3(cos(a), 0.0, sin(a)) * d
		p.y = terrain.height_at(p.x, p.z) - 1.0
		var h := minf(wl - p.y - 8.0, rng.randf_range(radius * 0.9, radius * 1.9))
		var w := rng.randf_range(3.0, 5.5)
		_tower(towers, p, w, h, 8, palette_neon, rng.randf())
		var band := 7.0
		var y := band
		while y < h - 2.0:
			glow.append_from(_ring_mesh(w + 0.2, 0.18), 0, Transform3D(Basis(), p + Vector3.UP * y), palette_neon)
			y += band
		var spire := CylinderMesh.new()
		spire.top_radius = 0.0
		spire.bottom_radius = w * 0.6
		spire.height = w * 2.2
		spire.radial_segments = 8
		steel.append_from(spire, 0, Transform3D(Basis(), p + Vector3.UP * (h + w * 1.1)))
		var beacon := SphereMesh.new()
		beacon.radius = 0.8
		beacon.height = 1.6
		glow.append_from(beacon, 0, Transform3D(Basis(), p + Vector3.UP * (h + w * 2.3)), AMBER if k % 2 == 0 else palette_neon)
		if h > tallest_h:
			tallest_h = h
			tallest = p
			tallest_w = w
	# Cúpulas menores ligadas à principal por tubos de vidro.
	var tubes := MeshMerge.new()
	var sats := rng.randi_range(2, 3)
	for k in sats:
		var a := rng.randf() * TAU
		var r2 := rng.randf_range(6.0, 10.0)
		var d := radius + r2 + rng.randf_range(10.0, 22.0)
		var p := center + Vector3(cos(a), 0.0, sin(a)) * d
		p.y = terrain.height_at(p.x, p.z)
		if terrain.distance_to_track(p.x, p.z) < _half + r2 + 4.0:
			continue
		_dome(node, steel, glow, p, r2, NEONS[(index + k + 1) % NEONS.size()])
		_tower(towers, p, r2 * 0.35, r2 * 0.7, 6, NEONS[(index + k + 1) % NEONS.size()], rng.randf())
		var a0 := center + (p - center).normalized() * (radius - 1.0) + Vector3.UP * 3.0
		var a1 := p + (center - p).normalized() * (r2 - 1.0) + Vector3.UP * 3.0
		a0.y = maxf(a0.y, p.y + 3.0)
		a1.y = a0.y
		var tube_len := a0.distance_to(a1)
		var tube := CylinderMesh.new()
		tube.top_radius = 2.2
		tube.bottom_radius = 2.2
		tube.height = tube_len
		tube.radial_segments = 16
		tube.cap_top = false
		tube.cap_bottom = false
		var dir := (a1 - a0).normalized()
		var x := dir.cross(Vector3.UP).normalized()
		var tb := Basis(x, dir, x.cross(dir))
		tubes.append_from(tube, 0, Transform3D(tb, (a0 + a1) * 0.5))
		var rib := 0.0
		while rib < tube_len:
			steel.append_from(_ring_mesh(2.3, 0.18), 0, Transform3D(tb * Basis(Vector3.RIGHT, 0.0), a0 + dir * rib))
			rib += 4.0
	_commit(tubes, _mat("glass_tube"), node, "Tubos", false)
	var mi := _add(towers.to_mesh(_mat("building")), Transform3D(), node)
	mi.name = "Predios"
	_commit(steel, _mat("steel"), node, "Estrutura")
	_commit(glow, _mat("neon"), node, "Luzes", false)
	if tallest_h > 0.0:
		_logo_crown(node, tallest, tallest_h, tallest_w)
		# Holofotes varrendo a água acima da cidade (até a superfície).
		var reach := maxf(track.water_level - (tallest.y + tallest_h), 12.0)
		TrackCity.add_beam(node, tallest + Vector3.UP * (tallest_h + tallest_w * 2.3), palette_neon, index * 1.7, reach)
		TrackCity.add_beam(node, center + Vector3.UP * (radius + 0.5), Color(0.75, 0.95, 1.0), index * 2.9 + 1.0, maxf(track.water_level - center.y - radius, 12.0))
		_light(node, center + Vector3.UP * radius * 0.5, palette_neon, radius * 1.6, 2.0)
	if index == 0:
		_ruins(node, center, radius)


## `TorusMesh` deitado (anel horizontal) de raio `r` e espessura `t`.
func _ring_mesh(r: float, t: float) -> TorusMesh:
	var tor := TorusMesh.new()
	tor.inner_radius = r - t
	tor.outer_radius = r + t
	tor.rings = 24
	tor.ring_segments = 4
	return tor


## Cúpula de vidro de raio `r` com meridianos de aço e o anel aceso na base.
func _dome(node: Node3D, steel: MeshMerge, glow: MeshMerge, at: Vector3, r: float, neon: Color) -> void:
	var shell := SphereMesh.new()
	shell.radius = r
	shell.height = r
	shell.is_hemisphere = true
	shell.radial_segments = 36
	shell.rings = 12
	var g := _add(shell, Transform3D(Basis(), at - Vector3.UP * 0.5), node, false)
	g.material_override = _mat("glass_dome")
	for k in 4:
		var torus := TorusMesh.new()
		torus.inner_radius = r - 0.15
		torus.outer_radius = r + 0.15
		torus.rings = 36
		torus.ring_segments = 4
		steel.append_from(torus, 0, Transform3D(Basis(Vector3.UP, k * PI / 4.0) * Basis(Vector3.RIGHT, PI * 0.5), at - Vector3.UP * 0.5))
	steel.append_from(_ring_mesh(r + 0.3, 0.6), 0, Transform3D(Basis(), at))
	glow.append_from(_ring_mesh(r + 0.35, 0.12), 0, Transform3D(Basis(), at + Vector3.UP * 0.9), neon)
	var top := SphereMesh.new()
	top.radius = 0.6
	top.height = 1.2
	glow.append_from(top, 0, Transform3D(Basis(), at + Vector3.UP * (r - 0.2)), neon)


## Prédio (prisma de `sides` lados) com as janelas do city_building.gdshader: UV em
## metros (x ao longo da fachada, y de altura; no telhado y < 0) e COLOR = (neon, sorteio).
func _tower(md: Track.MeshData, at: Vector3, radius: float, height: float, sides: int, neon: Color, seed: float) -> void:
	var col := Color(neon.r, neon.g, neon.b, seed)
	var edge := 2.0 * radius * sin(PI / sides)
	for k in sides:
		var a0 := k * TAU / sides
		var a1 := (k + 1) * TAU / sides
		var p0 := at + Vector3(cos(a0), 0.0, sin(a0)) * radius
		var p1 := at + Vector3(cos(a1), 0.0, sin(a1)) * radius
		var nrm := Vector3(cos((a0 + a1) * 0.5), 0.0, sin((a0 + a1) * 0.5))
		var base := md.verts.size()
		md.add_vertex(p0, nrm, Vector2(k * edge, 0.0))
		md.add_vertex(p1, nrm, Vector2((k + 1) * edge, 0.0))
		md.add_vertex(p1 + Vector3.UP * height, nrm, Vector2((k + 1) * edge, height))
		md.add_vertex(p0 + Vector3.UP * height, nrm, Vector2(k * edge, height))
		md.colors.append_array([col, col, col, col])
		md.add_tri(base, base + 1, base + 2, nrm)
		md.add_tri(base, base + 2, base + 3, nrm)
	var top := at + Vector3.UP * height
	var c := md.add_vertex(top, Vector3.UP, Vector2(0.0, -1.0))
	md.colors.append(col)
	for k in sides:
		var a0 := k * TAU / sides
		var a1 := (k + 1) * TAU / sides
		var i0 := md.add_vertex(top + Vector3(cos(a0), 0.0, sin(a0)) * radius, Vector3.UP, Vector2(0.0, -1.0))
		var i1 := md.add_vertex(top + Vector3(cos(a1), 0.0, sin(a1)) * radius, Vector3.UP, Vector2(0.0, -1.0))
		md.colors.append_array([col, col])
		md.add_tri(c, i0, i1, Vector3.UP)


## Quatro painéis acesos com o "at" da Ativos em volta do alto da torre.
func _logo_crown(node: Node3D, at: Vector3, h: float, w: float) -> void:
	var q := QuadMesh.new()
	q.size = Vector2(w * 1.5, w * 1.0)
	var m := TrackScenery.brand_material(LOGO_ICON, Color(0.02, 0.16, 0.26), 1.5,
			{"logo_fill": 0.82, "recolor": true, "recolor_main": Color.WHITE, "recolor_accent": CYAN, "emission": 0.9})
	for k in 4:
		var a := k * PI * 0.5
		var dir := Vector3(sin(a), 0.0, cos(a))
		var mi := _add(q, Transform3D(Basis(Vector3.UP, a), at + Vector3.UP * (h - w * 0.9) + dir * (w + 0.12)), node, false)
		mi.material_override = m


## Ruínas de um templo afundado: colunas de pedra (algumas quebradas e caídas) em
## volta da cidade.
func _ruins(node: Node3D, center: Vector3, radius: float) -> void:
	var st := MeshMerge.new()
	var count := 14
	for k in count:
		var a := k * TAU / count
		var p := center + Vector3(cos(a), 0.0, sin(a)) * (radius * 1.95)
		if terrain.distance_to_track(p.x, p.z) < _half + 4.0:
			continue
		p.y = terrain.height_at(p.x, p.z)
		var h := 9.0 if rng.randf() < 0.6 else rng.randf_range(2.5, 6.0)
		var col := CylinderMesh.new()
		col.top_radius = 0.75
		col.bottom_radius = 0.85
		col.height = h
		col.radial_segments = 12
		var fallen := rng.randf() < 0.18
		if fallen:
			st.append_from(col, 0, Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, PI * 0.5), p + Vector3.UP * 0.7))
			continue
		st.append_from(col, 0, Transform3D(Basis(Vector3.FORWARD, rng.randf_range(-0.08, 0.08)), p + Vector3.UP * (h * 0.5 - 0.3)))
		var cap := BoxMesh.new()
		cap.size = Vector3(2.1, 0.6, 2.1)
		st.append_from(cap, 0, Transform3D(Basis(), p + Vector3.UP * (h - 0.1)))
	_commit(st, _mat("stone"), node, "Ruinas")


# --- Bichos -------------------------------------------------------------------------------

static func _bx(size: Vector3) -> BoxMesh:
	return TrackSectionBuilder._box(size)


static func _sp(r: float, seg: int) -> SphereMesh:
	return TrackSectionBuilder._sphere(r, seg)


func _creature_mesh(kind: int) -> ArrayMesh:
	var m := _sec._creature_material(kind)
	match kind:
		Creature.TUBARAO:
			var grey := Color(0.48, 0.55, 0.62)
			var belly := Color(0.9, 0.92, 0.94)
			return _sec._parts([
				[_sp(0.5, 12), Transform3D(Basis().scaled(Vector3(0.42, 0.5, 2.1)), Vector3.ZERO), grey],
				[_sp(0.5, 10), Transform3D(Basis().scaled(Vector3(0.36, 0.3, 1.7)), Vector3(0.0, -0.1, 0.1)), belly],
				[_bx(Vector3(0.06, 0.55, 0.5)), Transform3D(Basis(Vector3.RIGHT, -0.6), Vector3(0.0, 0.38, 0.05)), grey],
				[_bx(Vector3(0.05, 0.7, 0.35)), Transform3D(Basis(Vector3.RIGHT, -0.5), Vector3(0.0, 0.22, -1.08)), grey],
				[_bx(Vector3(0.05, 0.4, 0.3)), Transform3D(Basis(Vector3.RIGHT, 0.6), Vector3(0.0, -0.15, -1.05)), grey],
				[_bx(Vector3(0.75, 0.04, 0.32)), Transform3D(Basis(Vector3.FORWARD, 0.0) * Basis(Vector3.UP, 0.0), Vector3(0.0, -0.18, 0.35)), grey],
				[_sp(0.05, 6), Transform3D(Basis(), Vector3(0.14, 0.08, 0.82)), Color(0.03, 0.03, 0.03)],
				[_sp(0.05, 6), Transform3D(Basis(), Vector3(-0.14, 0.08, 0.82)), Color(0.03, 0.03, 0.03)],
			], m)
		Creature.BALEIA:
			var top := Color(0.25, 0.33, 0.45)
			var under := Color(0.78, 0.82, 0.86)
			return _sec._parts([
				[_sp(0.5, 16), Transform3D(Basis().scaled(Vector3(2.6, 2.5, 14.0)), Vector3.ZERO), top],
				[_sp(0.5, 12), Transform3D(Basis().scaled(Vector3(2.2, 1.6, 11.0)), Vector3(0.0, -0.65, 0.9)), under],
				[_bx(Vector3(5.2, 0.22, 1.7)), Transform3D(Basis(), Vector3(0.0, 0.1, -7.2)), top],
				[_bx(Vector3(0.35, 0.5, 1.0)), Transform3D(Basis(Vector3.RIGHT, -0.4), Vector3(0.0, 1.0, -3.6)), top],
				[_bx(Vector3(4.2, 0.18, 1.1)), Transform3D(Basis(Vector3.FORWARD, 0.35) * Basis(Vector3.UP, 0.5), Vector3(1.9, -0.6, 2.4)), under],
				[_bx(Vector3(4.2, 0.18, 1.1)), Transform3D(Basis(Vector3.FORWARD, -0.35) * Basis(Vector3.UP, -0.5), Vector3(-1.9, -0.6, 2.4)), under],
				[_sp(0.14, 6), Transform3D(Basis(), Vector3(1.05, 0.05, 4.6)), Color(0.04, 0.04, 0.05)],
				[_sp(0.14, 6), Transform3D(Basis(), Vector3(-1.05, 0.05, 4.6)), Color(0.04, 0.04, 0.05)],
			], m)
		Creature.ARRAIA:
			var dark := Color(0.16, 0.19, 0.26)
			return _sec._parts([
				[_sp(0.5, 14), Transform3D(Basis().scaled(Vector3(4.6, 0.32, 2.2)) * Basis(Vector3.UP, 0.0), Vector3.ZERO), dark],
				[_sp(0.5, 12), Transform3D(Basis().scaled(Vector3(4.2, 0.2, 1.9)), Vector3(0.0, -0.08, 0.0)), Color(0.92, 0.93, 0.95)],
				[TrackSectionBuilder._cyl(0.01, 0.07, 2.4, 5), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.0, -2.2)), dark],
				[_bx(Vector3(0.18, 0.12, 0.6)), Transform3D(Basis(), Vector3(0.45, 0.0, 1.15)), dark],
				[_bx(Vector3(0.18, 0.12, 0.6)), Transform3D(Basis(), Vector3(-0.45, 0.0, 1.15)), dark],
			], m)
		Creature.AGUA_VIVA:
			var parts := [[_sp(0.5, 12), Transform3D(Basis().scaled(Vector3(1.0, 0.75, 1.0)), Vector3(0.0, 0.3, 0.0))]]
			for k in 8:
				var a := k * TAU / 8.0
				parts.append([TrackSectionBuilder._cyl(0.015, 0.03, 1.4, 4), Transform3D(Basis(), Vector3(cos(a) * 0.34, -0.6, sin(a) * 0.34))])
			parts.append([TrackSectionBuilder._cyl(0.06, 0.1, 0.9, 6), Transform3D(Basis(), Vector3(0.0, -0.3, 0.0))])
			return _sec._parts(parts, m)
		Creature.TARTARUGA:
			var shell := Color(0.4, 0.32, 0.16)
			var skin := Color(0.55, 0.62, 0.36)
			return _sec._parts([
				[_sp(0.5, 12), Transform3D(Basis().scaled(Vector3(1.1, 0.42, 1.35)), Vector3.ZERO), shell],
				[_sp(0.5, 10), Transform3D(Basis().scaled(Vector3(1.0, 0.2, 1.25)), Vector3(0.0, -0.1, 0.0)), Color(0.8, 0.72, 0.45)],
				[_sp(0.2, 8), Transform3D(Basis().scaled(Vector3(1.0, 0.85, 1.25)), Vector3(0.0, 0.0, 0.8)), skin],
				[_bx(Vector3(0.9, 0.06, 0.32)), Transform3D(Basis(Vector3.UP, -0.4), Vector3(0.72, -0.05, 0.38)), skin],
				[_bx(Vector3(0.9, 0.06, 0.32)), Transform3D(Basis(Vector3.UP, 0.4), Vector3(-0.72, -0.05, 0.38)), skin],
				[_bx(Vector3(0.45, 0.05, 0.25)), Transform3D(Basis(Vector3.UP, 0.5), Vector3(0.45, -0.05, -0.55)), skin],
				[_bx(Vector3(0.45, 0.05, 0.25)), Transform3D(Basis(Vector3.UP, -0.5), Vector3(-0.45, -0.05, -0.55)), skin],
			], m)
	return _sec._creature_mesh(TrackSectionBuilder.Creature.PEIXE)


## Centro de nado ao lado da pista (fora do túnel), `rise` m acima do asfalto.
func _swim_spot(lat_min: float, lat_max: float, rise: Vector2) -> Vector3:
	var n := track.samples.size()
	var i := rng.randi() % n
	if absf(_from_start(i)) < DOME_REACH + 10.0:
		return Vector3.INF
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var r := Vector3(track.rights[i].x, 0.0, track.rights[i].z).normalized()
	var p := track.samples[i] + r * side * rng.randf_range(lat_min, lat_max)
	if terrain.distance_to_track(p.x, p.z) < lat_min * 0.8:
		return Vector3.INF
	var floor_y := terrain.height_at(p.x, p.z)
	p.y = maxf(track.samples[i].y + rng.randf_range(rise.x, rise.y), floor_y + 2.0)
	if p.y > track.water_level - 4.0:
		return Vector3.INF
	return p


func _build_creatures(preview: bool) -> void:
	var node := _node("Bichos")
	var div := 3 if preview else 1
	var wl := track.water_level
	# Cardumes coloridos dos dois lados do túnel (e alguns por cima dele).
	var fx: Array[Transform3D] = []
	var fc: Array[Color] = []
	var fcu: Array[Color] = []
	var tropical: Array[Color] = [Color(1.0, 0.82, 0.1), Color(0.2, 0.55, 1.0), Color(1.0, 0.45, 0.1), Color(0.95, 0.95, 1.0),
			Color(0.9, 0.3, 0.6), Color(0.3, 0.95, 0.8), Color(0.75, 0.8, 0.9)]
	var made := 0
	for k in 160:
		if made >= 70 / div:
			break
		var c := _swim_spot(_half + 12.0, 60.0, Vector2(1.0, 14.0))
		if c == Vector3.INF:
			continue
		made += 1
		var one: Array[Color] = [tropical[rng.randi() % tropical.size()]]
		_sec._flock(fx, fc, fcu, c, rng.randi_range(14, 30), Vector2(3.0, 10.0), rng.randf_range(2.0, 4.0),
				rng.randf_range(0.8, 1.3), 1.5, 0.4, one)
	for k in 18 / div:
		var c := _swim_spot(_half + 3.0, _half + 10.0, Vector2(TUBE_HEIGHT + 3.0, TUBE_HEIGHT + 9.0))
		if c == Vector3.INF:
			continue
		var one: Array[Color] = [tropical[rng.randi() % tropical.size()]]
		_sec._flock(fx, fc, fcu, c, rng.randi_range(12, 22), Vector2(2.0, 6.0), rng.randf_range(2.0, 3.0), 1.0, 1.0, 0.3, one)
	_sec._multimesh(_sec._creature_mesh(TrackSectionBuilder.Creature.PEIXE), fx, fc, "Cardumes", node, false, fcu)
	_swimmers(node, Creature.TUBARAO, 6 / div, Vector2(_half + 18.0, 70.0), Vector2(3.0, 16.0), Vector2(18.0, 40.0), 4.0, 1.9,
			[Color(1, 1, 1), Color(0.85, 0.9, 1.0)], 1.0)
	_swimmers(node, Creature.ARRAIA, 12 / div, Vector2(_half + 10.0, 55.0), Vector2(2.0, 12.0), Vector2(14.0, 30.0), 2.5, 1.0,
			[Color(1, 1, 1), Color(0.8, 0.9, 1.0), Color(0.75, 0.75, 0.85)], 0.8)
	_swimmers(node, Creature.TARTARUGA, 14 / div, Vector2(_half + 6.0, 45.0), Vector2(1.0, 10.0), Vector2(8.0, 20.0), 1.4, 1.2,
			[Color(1, 1, 1), Color(0.9, 1.0, 0.85)], 0.5)
	# Águas-vivas acesas: muitas perto das câmaras abertas, outras soltas.
	var jx: Array[Transform3D] = []
	var jc: Array[Color] = []
	var jcu: Array[Color] = []
	var jelly_cols: Array[Color] = [Color(1.0, 0.45, 0.85), Color(0.7, 0.5, 1.0), Color(0.4, 0.9, 1.0), Color(1.0, 0.7, 0.5)]
	var wet_ids := PackedInt32Array()
	for i in track.samples.size():
		if not track.is_dry(i):
			wet_ids.append(i)
	for k in 140 / div:
		var p := Vector3.INF
		if not wet_ids.is_empty() and k % 2 == 0:
			var i := wet_ids[rng.randi() % wet_ids.size()]
			var side := -1.0 if rng.randf() < 0.5 else 1.0
			var r := Vector3(track.rights[i].x, 0.0, track.rights[i].z).normalized()
			p = track.samples[i] + r * side * rng.randf_range(_outside + 3.0, 34.0) + Vector3.UP * rng.randf_range(3.0, 16.0)
		else:
			p = _swim_spot(_half + 4.0, 70.0, Vector2(2.0, 20.0))
		if p == Vector3.INF or p.y > wl - 3.0:
			continue
		var s := rng.randf_range(0.7, 1.8)
		jx.append(Transform3D(Basis().scaled(Vector3.ONE * s), p))
		jc.append(jelly_cols[rng.randi() % jelly_cols.size()])
		jcu.append(Color(rng.randf_range(0.5, 2.0) / s, rng.randf_range(0.1, 0.25), rng.randf() * TAU, rng.randf_range(0.6, 1.4) / s))
	_sec._multimesh(_creature_mesh(Creature.AGUA_VIVA), jx, jc, "AguasVivas", node, false, jcu)
	# Baleias enormes dando voltas largas por cima das cidades (e da pista).
	var wx: Array[Transform3D] = []
	var wc: Array[Color] = []
	var wcu: Array[Color] = []
	var spots := track.aquarium_cities
	for k in mini(spots.size(), 3 if not preview else 1):
		var c := spots[k]
		var floor_y := terrain.height_at(c.x, c.y)
		var y := clampf(floor_y + c.z * 2.0 + rng.randf_range(4.0, 10.0), 26.0, wl - 8.0)
		var r := c.z * 2.6 + rng.randf_range(10.0, 30.0)
		wx.append(Transform3D(Basis(), Vector3(c.x, y, c.y)))
		wc.append(Color(1, 1, 1))
		wcu.append(Color(r, (1.0 if k % 2 == 0 else -1.0) * 3.2 / r, rng.randf() * TAU, 2.5))
	_sec._multimesh(_creature_mesh(Creature.BALEIA), wx, wc, "Baleias", node, true, wcu)


## Bichos que nadam sozinhos ou em dupla em voltas largas ao lado da pista.
func _swimmers(node: Node3D, kind: int, count: int, lateral: Vector2, rise: Vector2, radius: Vector2, speed: float,
		size: float, palette: Array, bob: float) -> void:
	var xs: Array[Transform3D] = []
	var cs: Array[Color] = []
	var cu: Array[Color] = []
	var tries := 0
	while xs.size() < count and tries < count * 8:
		tries += 1
		var c := _swim_spot(lateral.x, lateral.y, rise)
		if c == Vector3.INF:
			continue
		var r := rng.randf_range(radius.x, radius.y)
		# A volta não pode passar por dentro do túnel.
		var ni := terrain.nearest_track_index(c.x, c.z)
		if ni >= 0 and terrain.distance_to_track(c.x, c.z) < r + _half + 4.0 \
				and c.y < track.samples[ni].y + TUBE_HEIGHT + 3.0:
			continue
		var s := size * rng.randf_range(0.85, 1.2)
		var dir := 1.0 if rng.randf() < 0.5 else -1.0
		xs.append(Transform3D(Basis().scaled(Vector3.ONE * s), c))
		cs.append(palette[rng.randi() % palette.size()])
		cu.append(Color(r / s, dir * speed / r, rng.randf() * TAU, bob / s))
	_sec._multimesh(_creature_mesh(kind), xs, cs, "Bichos%d" % kind, node, kind == Creature.TUBARAO, cu)


# --- Argolas de salto e plantas acesas -------------------------------------------------

## Argolas gigantes acesas no ar (Track.aquarium_hoops: fração, altura do centro, raio),
## em pé de frente para a pista: o pulo da rampa passa por dentro. Quem passa ganha turbo.
func _build_hoops() -> void:
	if track.aquarium_hoops.is_empty():
		return
	var node := _node("Argolas")
	var steel := MeshMerge.new()
	var glow := MeshMerge.new()
	var cols: Array[Color] = [CYAN, PINK, AMBER]
	for h in track.aquarium_hoops:
		var d := wrapf(h.x, 0.0, 1.0) * track.length
		var i := int(d / track.length * track.samples.size()) % track.samples.size()
		var b := _frame(i)
		var c := track.samples[i] + b.y * h.y
		const SEG := 48
		for k in SEG:
			var a0 := k * TAU / SEG
			var a1 := (k + 1) * TAU / SEG
			var p0 := c + (b.x * cos(a0) + b.y * sin(a0)) * h.z
			var p1 := c + (b.x * cos(a1) + b.y * sin(a1)) * h.z
			_beam(glow, p0, p1, 0.8, cols[(k / 4) % cols.size()])
			var q0 := c + (b.x * cos(a0) + b.y * sin(a0)) * (h.z + 0.9)
			var q1 := c + (b.x * cos(a1) + b.y * sin(a1)) * (h.z + 0.9)
			_beam(steel, q0, q1, 0.7)
		# Cabos prendendo a argola nas paredes da câmara.
		for side: float in [-1.0, 1.0]:
			var top := c + (b.x * side * 0.7 + b.y * 0.7) * (h.z + 0.9)
			var anchor := track.samples[i] + b.x * side * (_outside + 3.0) + b.y * (h.y + h.z + 8.0)
			_beam(steel, top, anchor, 0.18)
		_light(node, c, CYAN, h.z * 2.2, 2.5)
		var label := _label("TURBO NA ARGOLA", 320, AMBER)
		label.transform = Transform3D(b, c + b.y * (h.z + 2.6) + b.z * 0.6)
		node.add_child(label)
		if track.with_collision:
			var xform := Transform3D(Basis(b.x, -b.z, b.y), c)
			var radius: float = h.z - 0.6
			track.physics_job(func() -> void:
				var shape := CylinderShape3D.new()
				shape.radius = radius
				shape.height = 3.0
				var area := Area3D.new()
				area.name = "TurboDaArgola"
				var col := CollisionShape3D.new()
				col.shape = shape
				area.add_child(col)
				area.transform = xform
				area.body_entered.connect(track._on_boost_pad_body_entered)
				node.add_child(area))
	_commit(steel, _mat("steel"), node, "Estrutura")
	_commit(glow, _mat("neon"), node, "Luzes", false)


## Plantas bioluminescentes no fundo: tufos de anêmonas e cogumelos-do-mar com a ponta
## acesa (ciano, rosa, verde-água e âmbar), mais perto do túnel.
func _build_glow_plants(preview: bool) -> void:
	var node := _node("PlantasAcesas")
	var stem := MeshMerge.new()
	stem.append_from(TrackSectionBuilder._cyl(0.05, 0.09, 1.0, 6), 0, Transform3D(Basis(), Vector3(0.0, 0.5, 0.0)), Color(0.2, 0.3, 0.35))
	stem.append_from(_sp(0.22, 8), 0, Transform3D(Basis(), Vector3(0.0, 1.05, 0.0)))
	stem.set_material(_mat("neon"))
	var mesh := stem.commit()
	var xs: Array[Transform3D] = []
	var cs: Array[Color] = []
	var palette: Array[Color] = [CYAN, PINK, TEAL, Color(0.6, 1.0, 0.5), AMBER]
	for f in (90 if not preview else 20):
		var c := _seabed_spot(_half + 2.0, 55.0, 1.5)
		if c == Vector3.INF:
			continue
		var col := palette[rng.randi() % palette.size()]
		for k in rng.randi_range(5, 12):
			var p := c + Vector3(rng.randf_range(-3.0, 3.0), 0.0, rng.randf_range(-3.0, 3.0))
			if terrain.distance_to_track(p.x, p.z) < _half + 1.0:
				continue
			p.y = terrain.height_at(p.x, p.z) - 0.05
			var sc := rng.randf_range(0.6, 1.8)
			xs.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.3, 0.3)).scaled(Vector3.ONE * sc), p))
			cs.append(col)
	_sec._multimesh(mesh, xs, cs, "Anemonas", node)


## Beiras dos vãos das rampas (TrackRamp.gap): viga de aço com faixas de aviso de mureta a
## mureta embaixo da borda, uma fileira de luzes âmbar e uma luz apontando para o buraco.
func _build_gap_edges() -> void:
	var node := _node("BeirasDosVaos")
	var hazard := MeshMerge.new()
	var glow := MeshMerge.new()
	var n := track.samples.size()
	var half := _outside + 0.4
	for span in track.gap_spans:
		if span.section != null:
			continue
		for edge: Array in [[(int(span.from) - 1 + n) % n, -1.0], [(int(span.to) + 1) % n, 1.0]]:
			var i: int = edge[0]
			var b := _frame(i)
			var o := track.samples[i]
			# A viga fica do lado do buraco (para trás na beira do pouso, para a frente na
			# da decolagem).
			var toward: Vector3 = b.z * float(edge[1])
			var segs := 10
			for k in segs:
				var x0 := lerpf(-half, half, float(k) / segs)
				var x1 := lerpf(-half, half, float(k + 1) / segs)
				var box := BoxMesh.new()
				box.size = Vector3(x1 - x0, 1.4, 1.0)
				hazard.append_from(box, 0, Transform3D(b, o + b * Vector3((x0 + x1) * 0.5, -0.75, 0.0) + toward * 0.5),
						HAZARD if k % 2 == 0 else Color(0.08, 0.08, 0.1))
			for k in 7:
				var lamp := SphereMesh.new()
				lamp.radius = 0.28
				lamp.height = 0.56
				var x := lerpf(-half + 1.0, half - 1.0, k / 6.0)
				glow.append_from(lamp, 0, Transform3D(Basis(), o + b * Vector3(x, -0.2, 0.0) + toward * 1.05), AMBER)
			_light(node, o - b.y * 5.0 + toward * 6.0, AMBER, 18.0, 2.2)
	_commit(hazard, _tint, node, "Vigas")
	_commit(glow, _mat("neon"), node, "Luzes", false)
