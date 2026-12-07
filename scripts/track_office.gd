@tool
class_name TrackOffice
extends RefCounted
## Escritório Ativos (Track.office_track): os karts são de brinquedo e correm numa sala de
## escritório gigante (1 cm de verdade = 25 cm aqui: a mesa tem 18,75 m de altura e as
## pessoas, ~48 m).
## - A sala: carpete (o terreno, TrackTheme.office_terrain_params), paredes com janelas,
##   quadros brancos, pôsteres e relógio, forro com luminárias, pilares, armários,
##   bebedouro, impressora e vasos de planta.
## - Ilhas de mesas com cadeiras, monitores, teclados, canecas e papéis, com
##   funcionários sentados (assados numa malha só, OfficeWorker.bake), uma mesa de
##   reunião e funcionários andando em volta (OfficeWorker com `path`).
## - Material de escritório gigante no chão em volta da pista: lápis, réguas, clipes,
##   borrachas, post-its, bolinhas de papel, folhas soltas, prendedores, tachinhas,
##   marca-textos e grampeador.
## - Onde a pista sobe (pontes, Track.bridges): rampas de papelão em cima de pilhas de
##   livros e, na altura do tampo, a bancada de mesas — lá a pista não tem papel, zebras
##   nem réguas (Track._hidden_mask): o kart anda em cima da própria mesa (`build_bridges`).
## - A largada: duas pilhas de livros com uma régua em cima e a faixa de papel da marca.
## Os obstáculos (coisas caindo da mesa) ficam em TrackObstacles (Kind.OBJETO).

const LOGO_ICON := preload("res://assets/logos/ativos_icone.png")
const WORDMARK := preload("res://assets/logos/ativos_marca.png")
const WORDMARK_DARK := preload("res://assets/logos/ativos_marca_branca.png")

## Tampo das mesas (m acima do chão) e altura do forro.
const DESK_H := TrackObstacles.DESK_HEIGHT
const CEILING := 78.0
## Folga (m) entre a sala e a pista (as paredes ficam além disso).
const ROOM_MARGIN := 120.0
## Bancada de mesas embaixo da pista no alto: meia largura e comprimento de cada mesa.
const BENCH_HALF := 24.0
## Quanto a bancada começa antes da primeira amostra no alto (m).
const FRONT_LIP := 3.0
const BENCH_DESK := 40.0
## Ilhas de mesas: tamanho de cada mesa (fundo × largura).
const DESK_DEPTH := 20.0
const DESK_WIDTH := 40.0
## Altura do assento das cadeiras.
const SEAT := 11.5

const WOOD := Color(0.76, 0.58, 0.38)
const WOOD_DARK := Color(0.55, 0.38, 0.22)
const METAL := Color(0.62, 0.64, 0.68)
const BLACK := Color(0.08, 0.08, 0.09)
const PAPER := Color(0.96, 0.96, 0.93)
const CARDBOARD := Color(0.72, 0.53, 0.33)
const BOOKS: Array[Color] = [Color(0.15, 0.24, 0.75), Color(0.85, 0.2, 0.2), Color(0.95, 0.75, 0.15),
		Color(0.2, 0.55, 0.3), Color(0.35, 0.2, 0.45), Color(0.9, 0.9, 0.88), Color(0.12, 0.12, 0.15),
		Color(0.9, 0.45, 0.15), Color(0.3, 0.6, 0.85)]
const NOTES: Array[Color] = [Color(1.0, 0.9, 0.3), Color(1.0, 0.55, 0.7), Color(0.55, 0.9, 0.6),
		Color(0.5, 0.8, 1.0), Color(1.0, 0.7, 0.3)]
const PENCILS: Array[Color] = [Color(1.0, 0.78, 0.1), Color(0.2, 0.45, 0.95), Color(0.9, 0.2, 0.25),
		Color(0.25, 0.7, 0.35), Color(0.6, 0.3, 0.8)]
const CHAIRS: Array[Color] = [Color(0.12, 0.13, 0.16), Color(0.15, 0.24, 0.75), Color(0.25, 0.27, 0.3)]

var track: Track
var terrain: TrackTerrain
var root: Node3D
var rng := RandomNumberGenerator.new()

var _outside := 0.0
## Retângulo da sala (x, z).
var _room := Rect2()
## Áreas ocupadas: (x, z, raio).
var _keep_out: Array[Vector3] = []
## Amostras da pista num grade (para a distância até qualquer trecho, inclusive o alto).
var _grid := {}
const GRID_CELL := 24.0
## Malhas juntadas por material e por pedaço do mapa (para a câmera descartar).
var _batches := {}
var _mats := {}
var _ceiling: Node3D

static var _box := BoxMesh.new()
static var _cyl: CylinderMesh
static var _hex: CylinderMesh
static var _cone: CylinderMesh
static var _ball: SphereMesh


func _init(p_track: Track, p_terrain: TrackTerrain, p_root: Node3D) -> void:
	track = p_track
	terrain = p_terrain
	root = p_root
	_outside = track.road_width * 0.5 + track.shoulder_width + track.wall_thickness
	if _cyl == null:
		_cyl = CylinderMesh.new()
		_cyl.top_radius = 0.5
		_cyl.bottom_radius = 0.5
		_cyl.height = 1.0
		_cyl.radial_segments = 18
		_cyl.rings = 1
		_hex = CylinderMesh.new()
		_hex.top_radius = 0.5
		_hex.bottom_radius = 0.5
		_hex.height = 1.0
		_hex.radial_segments = 6
		_hex.rings = 1
		_cone = CylinderMesh.new()
		_cone.top_radius = 0.0
		_cone.bottom_radius = 0.5
		_cone.height = 1.0
		_cone.radial_segments = 12
		_cone.rings = 1
		_ball = SphereMesh.new()
		_ball.radius = 0.5
		_ball.height = 1.0
		_ball.radial_segments = 14
		_ball.rings = 7


# --- Materiais e utilidades ----------------------------------------------------------------

func _mat(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	match key:
		"tint":
			m.roughness = 0.75
		"shiny":
			m.roughness = 0.3
		"metal":
			m.roughness = 0.45
			m.metallic = 0.4
		"glow", "ceiling_glow":
			m.emission_enabled = true
			m.emission = Color(1.0, 0.98, 0.92)
			m.emission_energy_multiplier = 1.6
			m.roughness = 0.5
		"ceiling":
			m.roughness = 0.9
		"window":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.disable_fog = false
		"screen":
			var s := TrackScenery.brand_material(WORDMARK_DARK, TrackScenery.BRAND_BLUE, 1.6,
					{"logo_fill": 0.42, "emission": 0.55})
			_mats[key] = s
			return s
	_mats[key] = m
	return m


## Malha juntada para o material `key` no pedaço do mapa em volta de `at`.
func _batch(key: String, at: Vector3) -> MeshMerge:
	var chunk := Vector2i(floori(at.x / 220.0), floori(at.z / 220.0))
	var k := "%s|%d|%d" % [key, chunk.x, chunk.y]
	if not _batches.has(k):
		_batches[k] = MeshMerge.new()
	return _batches[k]


func _put(mesh: PrimitiveMesh, xf: Transform3D, color: Color, key := "tint") -> void:
	_batch(key, xf.origin).append_from(mesh, 0, xf, color)


## Caixa com o meio da base em `at` (espaço da pista), girada `yaw` em volta de Y.
func _block(at: Vector3, size: Vector3, color: Color, yaw := 0.0, key := "tint", tilt := Basis()) -> void:
	var b := Basis(Vector3.UP, yaw) * tilt
	_put(_box, Transform3D(b * Basis.from_scale(size), at + b * Vector3(0.0, size.y * 0.5, 0.0)), color, key)


## Cilindro de pé com o meio da base em `at`.
func _column(at: Vector3, radius: float, height: float, color: Color, key := "tint", basis := Basis()) -> void:
	_put(_cyl, Transform3D(basis * Basis.from_scale(Vector3(radius * 2.0, height, radius * 2.0)), at + basis * Vector3(0.0, height * 0.5, 0.0)), color, key)


## Bastão (cilindro) de `a` até `b`.
func _rod(a: Vector3, b: Vector3, radius: float, color: Color, key := "tint", mesh: PrimitiveMesh = null) -> void:
	var d := b - a
	var len := d.length()
	if len < 0.001:
		return
	var y := d / len
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	_put(mesh if mesh else _cyl, Transform3D(Basis(x, y, z) * Basis.from_scale(Vector3(radius * 2.0, len, radius * 2.0)), (a + b) * 0.5), color, key)


func _commit() -> void:
	for k: String in _batches:
		var st: MeshMerge = _batches[k]
		if st._verts.is_empty():
			continue
		var key := k.get_slice("|", 0)
		st.set_material(_mat(key))
		var mi := MeshInstance3D.new()
		mi.name = "Escritorio_" + key
		mi.mesh = st.commit()
		if key in ["window", "glow", "ceiling", "ceiling_glow"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# O forro e as luminárias ficam num nó próprio ("Forro"): as fotos de cima o escondem.
		if key.begins_with("ceiling"):
			if _ceiling == null:
				_ceiling = _node("Forro")
			_ceiling.add_child(mi)
		else:
			root.add_child(mi)
	_batches.clear()


func _node(name: String) -> Node3D:
	var n := Node3D.new()
	n.name = name
	root.add_child(n)
	return n


## Grade das amostras da pista (todas, inclusive as do alto).
func _build_grid() -> void:
	if not _grid.is_empty():
		return
	for i in track.samples.size():
		var p := track.samples[i]
		var key := Vector2i(floori(p.x / GRID_CELL), floori(p.z / GRID_CELL))
		# PackedInt32Array é cópia: tira do dicionário, acrescenta e põe de volta.
		var ids: PackedInt32Array = _grid.get(key, PackedInt32Array())
		ids.append(i)
		_grid[key] = ids


## Distância (no plano) até o meio de qualquer trecho da pista, até `limit` m.
func _track_distance(x: float, z: float, limit := 80.0) -> float:
	_build_grid()
	var best := limit
	var reach := ceili(limit / GRID_CELL)
	var c := Vector2i(floori(x / GRID_CELL), floori(z / GRID_CELL))
	for dx in range(-reach, reach + 1):
		for dz in range(-reach, reach + 1):
			var ids: PackedInt32Array = _grid.get(c + Vector2i(dx, dz), PackedInt32Array())
			for i in ids:
				var p := track.samples[i]
				best = minf(best, Vector2(p.x - x, p.z - z).length())
	return best


## Como `_track_distance`, mas só até os trechos da pista no chão (abaixo de `max_y`),
## fora das amostras `skip_from`..`skip_to` (a própria ponte, por exemplo).
func _floor_distance(x: float, z: float, limit := 80.0, skip_from := -1, skip_to := -1, max_y := 1.0) -> float:
	_build_grid()
	var n := track.samples.size()
	var best := limit
	var reach := ceili(limit / GRID_CELL)
	var c := Vector2i(floori(x / GRID_CELL), floori(z / GRID_CELL))
	for dx in range(-reach, reach + 1):
		for dz in range(-reach, reach + 1):
			var ids: PackedInt32Array = _grid.get(c + Vector2i(dx, dz), PackedInt32Array())
			for i in ids:
				var p := track.samples[i]
				if p.y < max_y and (skip_from < 0 or posmod(i - skip_from, n) > skip_to - skip_from):
					best = minf(best, Vector2(p.x - x, p.z - z).length())
	return best


## Lugar livre para algo de raio `r`: longe da pista (`clear` m além da mureta), dentro da
## sala e fora das áreas ocupadas.
func _free(x: float, z: float, r: float, clear := 4.0) -> bool:
	if not _room.grow(-r - 6.0).has_point(Vector2(x, z)):
		return false
	for k in _keep_out:
		if Vector2(x - k.x, z - k.y).length() < k.z + r:
			return false
	return _track_distance(x, z, _outside + clear + r + 1.0) >= _outside + clear + r


# --- Largada ---------------------------------------------------------------------------------

## Pórtico: duas pilhas de livros, uma régua gigante atravessando por cima e a faixa de
## papel com a marca pendurada nela (espaço da largada: -Z = para a frente).
func build_start_gate(gate: Node3D) -> void:
	rng.seed = track.decoration_seed * 37 + 3
	var x := track.road_width * 0.5 + track.shoulder_width + 2.6
	var top := 0.0
	var books := MeshMerge.new()
	for side: float in [-1.0, 1.0]:
		var y := 0.0
		for k in 7:
			var h := rng.randf_range(1.3, 2.1)
			var size := Vector3(rng.randf_range(6.0, 7.5), h, rng.randf_range(8.0, 9.5))
			var b := Basis(Vector3.UP, rng.randf_range(-0.12, 0.12))
			books.append_from(_box, 0, Transform3D(b * Basis.from_scale(size), Vector3(side * x, y + h * 0.5, 0.0)), BOOKS[rng.randi() % BOOKS.size()])
			# Folhas (miolo branco) aparecendo de lado.
			books.append_from(_box, 0, Transform3D(b * Basis.from_scale(Vector3(size.x - 0.4, h * 0.8, size.z + 0.08)), Vector3(side * x + side * 0.25, y + h * 0.5, 0.0)), PAPER)
			y += h
		top = maxf(top, y)
	books.set_material(_mat("tint"))
	var mi := MeshInstance3D.new()
	mi.name = "Livros"
	mi.mesh = books.commit()
	gate.add_child(mi)
	# Régua por cima das pilhas.
	var ruler := BoxMesh.new()
	ruler.size = Vector3(x * 2.0 + 8.0, 0.5, 3.4)
	var rmi := MeshInstance3D.new()
	rmi.name = "Regua"
	rmi.mesh = ruler
	rmi.position = Vector3(0.0, top + 0.25, 0.0)
	rmi.material_override = TrackScenery.color_material(Color(0.98, 0.8, 0.16), 0.35)
	gate.add_child(rmi)
	# Faixa de papel com a marca, dos dois lados.
	var banner := QuadMesh.new()
	banner.size = Vector2(x * 2.0 - 4.0, 3.2)
	for face: float in [1.0, -1.0]:
		var bmi := MeshInstance3D.new()
		bmi.name = "Faixa"
		bmi.mesh = banner
		bmi.material_override = TrackScenery.brand_material(WORDMARK, PAPER, banner.size.x / banner.size.y,
				{"logo_fill": 0.7, "border_width": 0.06, "border_color": TrackScenery.BRAND_BLUE, "wave": 0.15})
		bmi.transform = Transform3D(Basis(Vector3.UP, 0.0 if face > 0.0 else PI), Vector3(0.0, top - 1.8, 0.12 * face))
		bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gate.add_child(bmi)
	# Tachinhas segurando a faixa.
	var pin := MeshMerge.new()
	for side: float in [-1.0, 1.0]:
		pin.append_from(_cyl, 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(1.2, 0.5, 1.2)), Vector3(side * (x - 3.0), top - 0.6, 0.4)), Color(0.9, 0.15, 0.2))
	pin.set_material(_mat("shiny"))
	var pmi := MeshInstance3D.new()
	pmi.mesh = pin.commit()
	gate.add_child(pmi)


# --- Pontes: bancada de mesas e rampas de papelão -------------------------------------------

func build_bridges() -> void:
	rng.seed = track.decoration_seed * 613 + 29
	_build_grid()
	var n := track.samples.size()
	# Tampo da mesa: amostras na altura da mesa, fora dos vãos (lá o kart anda na mesa).
	var desk := PackedByteArray()
	desk.resize(n)
	for i in n:
		desk[i] = 1 if track.samples[i].y >= DESK_H - 0.1 and not track.is_gap(i) else 0
	_build_cardboard(desk)
	var first_off := desk.find(0)
	if first_off >= 0:
		var run_from := -1
		for k in range(1, n + 1):
			var i := first_off + k
			if desk[i % n] == 1:
				if run_from < 0:
					run_from = i
			elif run_from >= 0:
				if (i - 1 - run_from) * track.length / n > BENCH_DESK:
					_build_bench(run_from, i - 1)
				run_from = -1
	_commit()


## Rampa de papelão (prancha ondulada debaixo da pista) em cima de pilhas de livros, onde a
## pista está entre o chão e o tampo das mesas (fora dos vãos).
func _build_cardboard(desk: PackedByteArray) -> void:
	var n := track.samples.size()
	var step := track.length / n
	var half := _outside + 0.5
	var next_stack := 0.0
	var run := 0.0
	for j in n:
		var k := (j + 1) % n
		var a := track.samples[j]
		var b := track.samples[k]
		run += step
		if desk[j] == 1 or desk[k] == 1 or track.is_gap(j) or track.is_gap(k) or a.y < 0.15:
			continue
		# Prancha: uma caixa fina por amostra, inclinada com a pista.
		var t := (b - a).normalized()
		var r := Vector3(track.rights[j].x, 0.0, track.rights[j].z).normalized()
		var up := t.cross(r).normalized() * -1.0
		if up.y < 0.0:
			up = -up
		var basis := Basis(r, up, -t)
		var mid := (a + b) * 0.5 - up * 0.45
		_put(_box, Transform3D(basis * Basis.from_scale(Vector3(half * 2.0, 0.8, step + 0.12)), mid), CARDBOARD)
		# Borda ondulada (mais escura) dos dois lados.
		for side: float in [-1.0, 1.0]:
			_put(_box, Transform3D(basis * Basis.from_scale(Vector3(0.3, 0.84, step + 0.12)), mid + r * side * half), WOOD_DARK)
		# Pilhas de livros embaixo a cada ~18 m (nunca em cima de outro trecho no chão).
		if run >= next_stack and a.y > 1.6:
			next_stack = run + 18.0
			for side: float in [-1.0, 1.0]:
				var base := Vector3(a.x, 0.0, a.z) + r * side * (half * 0.5)
				if _floor_distance(base.x, base.z, 30.0, j - 40, j + 40) < _outside + 9.0:
					continue
				# Na subida a pista baixa ao longo da pilha: o topo segue o lado mais baixo.
				var slope := absf(b.y - a.y) / step
				_book_stack(base, a.y - 0.9 - slope * 6.0, atan2(-t.x, -t.z), Vector2(half - 1.0, 9.0))


## Pilha de livros deitados de `base` até a altura `top`.
func _book_stack(base: Vector3, top: float, yaw: float, size: Vector2) -> void:
	var y := 0.0
	while y < top - 0.3:
		var h := minf(rng.randf_range(1.2, 2.4), top - y)
		var b := Basis(Vector3.UP, yaw + rng.randf_range(-0.1, 0.1))
		var s := Vector3(size.x * rng.randf_range(0.82, 1.0), h, size.y * rng.randf_range(0.85, 1.0))
		_put(_box, Transform3D(b * Basis.from_scale(s), base + Vector3(0.0, y + h * 0.5, 0.0)), BOOKS[rng.randi() % BOOKS.size()])
		_put(_box, Transform3D(b * Basis.from_scale(Vector3(s.x - 0.5, h * 0.8, s.z + 0.06)), base + b * Vector3(0.3, 0.0, 0.0) + Vector3(0.0, y + h * 0.5, 0.0)), PAPER)
		y += h


## Bancada de mesas encostadas (duas fileiras de costas uma para a outra) embaixo da pista
## no alto, com monitores, teclados e coisas no tampo de fora das muretas e funcionários
## sentados dos dois lados.
func _build_bench(from: int, to: int) -> void:
	var n := track.samples.size()
	var a := track.samples[from % n]
	var b := track.samples[to % n]
	var dir := Vector3(b.x - a.x, 0.0, b.z - a.z)
	var total := dir.length()
	dir /= maxf(total, 0.001)
	var right := Vector3(-dir.z, 0.0, dir.x)
	# A frente da mesa fica um pouco antes de onde o kart pousa (o voo chega por cima
	# dela) e o fim é a beirada de onde ele cai: as mesas dividem o comprimento igualmente.
	var span := total + FRONT_LIP
	var count := maxi(1, ceili(span / BENCH_DESK))
	var desk_len := span / count
	var start := Vector3(a.x, 0.0, a.z) - dir * FRONT_LIP
	var yaw := atan2(-dir.x, -dir.z)
	var basis := Basis(Vector3.UP, yaw)
	var seat_rng := RandomNumberGenerator.new()
	seat_rng.seed = track.decoration_seed * 97 + 1
	for k in count:
		var c := start + dir * (desk_len * (k + 0.5))
		var top := DESK_H
		for side: float in [-1.0, 1.0]:
			var dc := c + right * side * (BENCH_HALF * 0.5 + 0.1)
			_put(_box, Transform3D(basis * Basis.from_scale(Vector3(BENCH_HALF, 1.0, desk_len - 0.3)), dc + Vector3(0.0, top - 0.52, 0.0)), WOOD)
			# Pés de metal nos cantos (menos em cima da pista de baixo).
			for along: float in [-desk_len * 0.5 + 1.5, desk_len * 0.5 - 1.5]:
				for lat: float in [2.0, BENCH_HALF - 1.5]:
					var p := c + right * side * lat + dir * along
					if _floor_distance(p.x, p.z, _outside + 3.0) < _outside + 2.0:
						continue
					_put(_box, Transform3D(basis * Basis.from_scale(Vector3(1.3, top - 1.0, 1.3)), p + Vector3(0.0, (top - 1.0) * 0.5, 0.0)), METAL, "metal")
			# Painel de baixo (sem passar por cima da pista de baixo).
			var panel := c + right * side * (BENCH_HALF - 2.0)
			if _floor_distance(panel.x, panel.z, _outside + 24.0) >= _outside + 22.0:
				_put(_box, Transform3D(basis * Basis.from_scale(Vector3(0.5, 8.0, desk_len - 6.0)), panel + Vector3(0.0, top - 5.2, 0.0)), WOOD_DARK)
			# Coisas no tampo, do lado de fora da mureta (virados para quem senta ali).
			var ob := Basis(Vector3.UP, yaw + (PI * 0.5 if side > 0.0 else -PI * 0.5))
			var lat0 := _outside + 1.8
			var item := c + right * side * lat0 + Vector3(0.0, top, 0.0)
			_desk_items(item, ob, BENCH_HALF - lat0 - 0.5, seat_rng)
			# Cadeira e funcionário sentado do lado de fora.
			var chair_at := c + right * side * (BENCH_HALF + 9.0)
			if _track_distance(chair_at.x, chair_at.z, 40.0) > _outside + 14.0 and seat_rng.randf() < 0.8:
				_chair(chair_at, yaw + (PI * 0.5 if side > 0.0 else -PI * 0.5), CHAIRS[seat_rng.randi() % CHAIRS.size()])
				var kb := Vector3(0.0, top + 0.8, -(BENCH_HALF + 9.0 - (lat0 + 5.5)))
				_seated(Transform3D(ob, chair_at), [kb + Vector3(-3.0, 0.0, 0.0), kb + Vector3(3.0, 0.0, 0.0)], seat_rng)
			_keep_out.append(Vector3(chair_at.x, chair_at.z, 14.0))
		_keep_out.append(Vector3(c.x, c.z, desk_len * 0.5 + BENCH_HALF))


## Coisas em cima de uma mesa: `at` = beira do tampo do lado de quem senta mais longe,
## `basis` olhando para quem senta (−Z), `room` = fundo livre do tampo (m).
func _desk_items(at: Vector3, basis: Basis, room: float, r: RandomNumberGenerator) -> void:
	var side := basis.x
	# Monitor no fundo do tampo, com a tela (da marca) virada para quem senta.
	var mon_pos := at + basis.z * 0.8
	var screen_c := mon_pos + Vector3(0.0, 8.0, 0.0)
	_put(_box, Transform3D(basis * Basis.from_scale(Vector3(16.0, 9.5, 0.9)), screen_c), BLACK)
	_put(_box, Transform3D(basis * Basis.from_scale(Vector3(1.4, 3.6, 1.2)), mon_pos + Vector3(0.0, 1.8, 0.0) - basis.z * 0.8), BLACK)
	_put(_box, Transform3D(basis * Basis.from_scale(Vector3(5.0, 0.4, 4.0)), mon_pos + Vector3(0.0, 0.2, 0.0) - basis.z * 0.8), BLACK)
	var quad := QuadMesh.new()
	quad.size = Vector2(15.0, 8.6)
	_batch("screen", screen_c).append_from(quad, 0, Transform3D(basis, screen_c + basis.z * 0.47), Color.WHITE)
	# Teclado e mouse.
	var kb := at + basis.z * clampf(room - 3.0, 5.5, 11.0)
	_put(_box, Transform3D(basis * Basis.from_scale(Vector3(13.0, 0.7, 4.2)), kb + Vector3(0.0, 0.35, 0.0)), Color(0.18, 0.18, 0.2))
	_put(_box, Transform3D(basis * Basis.from_scale(Vector3(12.0, 0.3, 3.4)), kb + Vector3(0.0, 0.8, 0.0)), Color(0.85, 0.86, 0.88))
	_put(_ball, Transform3D(basis * Basis.from_scale(Vector3(1.8, 0.9, 2.8)), kb + side * 9.0 + Vector3(0.0, 0.4, 0.0)), Color(0.15, 0.15, 0.17), "shiny")
	if room < 9.0:
		return
	# Caneca, papéis, porta-lápis ou plantinha nos cantos.
	var spots := [side * -13.0 + basis.z * 3.0, side * 12.5 + basis.z * 2.0, side * -9.0 + basis.z * 7.0]
	for sp: Vector3 in spots:
		var p := at + sp
		match r.randi() % 5:
			0:
				_column(p, 1.2, 2.6, Color(0.96, 0.96, 0.97), "shiny")
				_column(p + Vector3(0.0, 2.55, 0.0), 1.02, 0.1, Color(0.25, 0.13, 0.06), "shiny")
			1:
				for k in 3:
					_block(p + Vector3(0.0, 0.12 * k, 0.0), Vector3(7.4, 0.12, 5.2), PAPER, r.randf_range(-0.3, 0.3))
			2:
				_column(p, 1.5, 4.0, Color(0.15, 0.24, 0.75))
				for k in 3:
					var tip := p + Vector3(cos(k * 2.1) * 0.6, 7.5 + k * 0.4, sin(k * 2.1) * 0.6)
					_rod(p + Vector3(0.0, 1.0, 0.0), tip, 0.28, PENCILS[(k + r.randi()) % PENCILS.size()], "tint", _hex)
			3:
				_column(p, 1.6, 2.5, Color(0.85, 0.45, 0.3))
				_put(_ball, Transform3D(Basis.from_scale(Vector3(4.0, 3.6, 4.0)), p + Vector3(0.0, 4.0, 0.0)), Color(0.22, 0.55, 0.22))
			_:
				_block(p, Vector3(4.0, 0.5, 4.0), NOTES[r.randi() % NOTES.size()], r.randf_range(-0.4, 0.4))


## Cadeira de escritório: estrela de cinco pés com rodinhas, coluna a gás, assento,
## encosto e braços. `yaw` = para onde quem senta olha.
func _chair(at: Vector3, yaw: float, color: Color) -> void:
	var b := Basis(Vector3.UP, yaw)
	for k in 5:
		var a := TAU * k / 5.0 + 0.3
		var d := Vector3(cos(a), 0.0, sin(a))
		_rod(at + Vector3(0.0, 1.6, 0.0), at + d * 6.0 + Vector3(0.0, 1.2, 0.0), 0.55, BLACK, "shiny")
		_put(_ball, Transform3D(Basis.from_scale(Vector3(1.3, 1.3, 1.3)), at + d * 6.0 + Vector3(0.0, 0.65, 0.0)), BLACK, "shiny")
	_column(at + Vector3(0.0, 1.5, 0.0), 0.7, SEAT - 3.0, METAL, "metal")
	_put(_box, Transform3D(b * Basis.from_scale(Vector3(11.0, 2.0, 11.0)), at + Vector3(0.0, SEAT - 0.5, 0.0)), color)
	_put(_box, Transform3D(b * Basis(Vector3.RIGHT, -0.12) * Basis.from_scale(Vector3(10.5, 13.0, 1.8)), at + b * Vector3(0.0, SEAT + 7.0, 5.6)), color)
	for side: float in [-1.0, 1.0]:
		_put(_box, Transform3D(b * Basis.from_scale(Vector3(0.9, 0.7, 6.0)), at + b * Vector3(side * 5.6, SEAT + 4.0, 0.5)), BLACK)
		_put(_box, Transform3D(b * Basis.from_scale(Vector3(0.7, 4.0, 0.7)), at + b * Vector3(side * 5.6, SEAT + 2.0, 2.5)), BLACK)


## Funcionário sentado (assado na malha da decoração). `hands` no espaço da cadeira.
func _seated(xf: Transform3D, hands: Array, r: RandomNumberGenerator) -> void:
	var w := OfficeWorker.new()
	w.randomize_look(r)
	var st := _batch("tint", xf.origin)
	w.bake(st, xf, OfficeWorker.seated_pose(SEAT, hands))
	w.free()


# --- Paisagem ------------------------------------------------------------------------------

func build_landmarks(reserved: Array[Vector3], preview: bool) -> void:
	rng.seed = track.decoration_seed * 4241 + 17
	_build_grid()
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in track.samples:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
	_room = Rect2(lo - Vector2.ONE * ROOM_MARGIN, hi - lo + Vector2.ONE * ROOM_MARGIN * 2.0)
	for k in reserved:
		_keep_out.append(k)
	# Largada, trechos com obstáculos (mesa e funcionário) e a bancada.
	var start := track.get_point_at(0.0)
	_keep_out.append(Vector3(start.x, start.z, 26.0))
	for f in track.obstacle_zones:
		var p := track.get_point_at(f * track.length)
		_keep_out.append(Vector3(p.x, p.z, 58.0))
	for span in track.bridge_spans:
		for i in range(int(span.from), int(span.to) + 1, 6):
			var s := track.samples[i % track.samples.size()]
			_keep_out.append(Vector3(s.x, s.z, BENCH_HALF + 6.0))
	_build_room()
	_build_walkers(preview)
	_build_desk_islands()
	_build_meeting_table()
	_build_room_props()
	_build_start_crowd()
	_build_supplies(preview)
	_commit()


## Paredes com janelas, rodapé, quadros, pôsteres e relógio; forro com luminárias; pilares.
func _build_room() -> void:
	var r := _room
	var wall_col := Color(0.88, 0.86, 0.82)
	var t := 6.0
	var h := CEILING
	var corners := [Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y), Vector2(r.position.x, r.end.y)]
	for k in 4:
		var a: Vector2 = corners[k]
		var b: Vector2 = corners[(k + 1) % 4]
		var mid := (a + b) * 0.5
		var len := a.distance_to(b)
		var d := (b - a) / len
		var yaw := atan2(-d.y, d.x)
		var inward := Vector2(-d.y, d.x)
		# Para dentro da sala.
		if inward.dot(r.get_center() - mid) < 0.0:
			inward = -inward
		var basis := Basis(Vector3.UP, yaw)
		var wc := Vector3(mid.x, 0.0, mid.y) - Vector3(inward.x, 0.0, inward.y) * t * 0.5
		var windows := k == 0 or k == 3
		if windows:
			# Parede com uma fileira de janelas grandes (céu azul claro atrás do vidro).
			_put(_box, Transform3D(basis * Basis.from_scale(Vector3(len + t * 2.0, 20.0, t)), wc + Vector3(0.0, 10.0, 0.0)), wall_col)
			_put(_box, Transform3D(basis * Basis.from_scale(Vector3(len + t * 2.0, 12.0, t)), wc + Vector3(0.0, h - 6.0, 0.0)), wall_col)
			var count := int(len / 46.0)
			var span := len / count
			for w in count + 1:
				var x := -len * 0.5 + w * span
				_put(_box, Transform3D(basis * Basis.from_scale(Vector3(5.0, h - 32.0, t + 1.0)), wc + basis * Vector3(x, 0.0, 0.0) + Vector3(0.0, 20.0 + (h - 32.0) * 0.5, 0.0)), Color(0.75, 0.76, 0.78), "metal")
			for w in count:
				var x := -len * 0.5 + (w + 0.5) * span
				var center := wc + basis * Vector3(x, 0.0, 0.0) + Vector3(0.0, 20.0 + (h - 32.0) * 0.5, 0.0)
				var glass := Transform3D(basis * Basis.from_scale(Vector3(span - 5.0, h - 32.0, 0.5)), center)
				_put(_box, glass, Color(0.62, 0.8, 0.95), "window")
				# Travessa no meio da janela.
				_put(_box, Transform3D(basis * Basis.from_scale(Vector3(span - 5.0, 1.6, t * 0.6)), center), Color(0.75, 0.76, 0.78), "metal")
				# Prédios lá fora (silhuetas mais escuras no vidro).
				for q in 3:
					var bw := rng.randf_range(6.0, 12.0)
					var bh := rng.randf_range(4.0, 14.0)
					var bx := rng.randf_range(-span * 0.5 + 4.0 + bw * 0.5, span * 0.5 - 4.0 - bw * 0.5)
					_put(_box, Transform3D(basis * Basis.from_scale(Vector3(bw, bh, 0.6)), center + basis * Vector3(bx, -(h - 32.0) * 0.5 + bh * 0.5, -0.3) + Vector3(inward.x, 0.0, inward.y) * -0.4),
							Color(0.48, 0.62, 0.76), "window")
		else:
			_put(_box, Transform3D(basis * Basis.from_scale(Vector3(len + t * 2.0, h, t)), wc + Vector3(0.0, h * 0.5, 0.0)), wall_col)
			# Quadro branco, pôsteres da marca e relógio.
			var board := wc + Vector3(inward.x, 0.0, inward.y) * (t * 0.5 + 0.6)
			var bb := Basis(Vector3.UP, atan2(inward.x, inward.y))
			for q in 3:
				var off := (q - 1) * len * 0.28
				var p := board + Vector3(d.x, 0.0, d.y) * off
				if q == 1:
					_put(_box, Transform3D(bb * Basis.from_scale(Vector3(60.0, 26.0, 1.2)), p + Vector3(0.0, 34.0, 0.0)), Color(0.75, 0.76, 0.78), "metal")
					_put(_box, Transform3D(bb * Basis.from_scale(Vector3(57.0, 23.5, 1.0)), p + Vector3(0.0, 34.0, 0.0) + Vector3(inward.x, 0.0, inward.y) * 0.3), Color(0.97, 0.97, 0.98), "shiny")
					_brand_panel(Transform3D(bb, p + Vector3(0.0, 36.0, 0.0) + Vector3(inward.x, 0.0, inward.y) * 0.85), Vector2(40.0, 11.0), WORDMARK, Color(0.97, 0.97, 0.98))
					_put(_box, Transform3D(bb * Basis.from_scale(Vector3(40.0, 1.0, 3.0)), p + Vector3(0.0, 20.5, 0.0) + Vector3(inward.x, 0.0, inward.y) * 1.2), Color(0.7, 0.71, 0.73), "metal")
				else:
					_put(_box, Transform3D(bb * Basis.from_scale(Vector3(26.0, 34.0, 0.8)), p + Vector3(0.0, 38.0, 0.0)), TrackScenery.BRAND_BLUE)
					_brand_panel(Transform3D(bb, p + Vector3(0.0, 38.0, 0.0) + Vector3(inward.x, 0.0, inward.y) * 0.45), Vector2(22.0, 30.0), LOGO_ICON, TrackScenery.BRAND_BLUE,
							{"recolor": true, "recolor_main": Color.WHITE, "recolor_accent": TrackScenery.YELLOW, "logo_fill": 0.5})
			# Relógio.
			var clock := board + Vector3(d.x, 0.0, d.y) * len * 0.14 + Vector3(0.0, 58.0, 0.0)
			_put(_cyl, Transform3D(bb * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(11.0, 1.0, 11.0)), clock), Color(0.12, 0.12, 0.14), "shiny")
			_put(_cyl, Transform3D(bb * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(9.6, 1.2, 9.6)), clock), Color(0.97, 0.97, 0.97))
			_put(_box, Transform3D(bb * Basis(Vector3.BACK, 0.5) * Basis.from_scale(Vector3(0.5, 3.6, 0.3)), clock + Vector3(inward.x, 0.0, inward.y) * 0.7 + bb * (Basis(Vector3.BACK, 0.5) * Vector3(0.0, 1.5, 0.0))), BLACK)
			_put(_box, Transform3D(bb * Basis(Vector3.BACK, -2.0) * Basis.from_scale(Vector3(0.4, 2.4, 0.3)), clock + Vector3(inward.x, 0.0, inward.y) * 0.7 + bb * (Basis(Vector3.BACK, -2.0) * Vector3(0.0, 1.0, 0.0))), BLACK)
		# Rodapé.
		_put(_box, Transform3D(basis * Basis.from_scale(Vector3(len, 2.2, 0.8)), wc + Vector3(inward.x, 0.0, inward.y) * (t * 0.5 + 0.4) + Vector3(0.0, 1.1, 0.0)), Color(0.3, 0.3, 0.32))
	# Forro (placas com frisos) e luminárias acesas.
	var c := r.get_center()
	_put(_box, Transform3D(Basis.from_scale(Vector3(r.size.x + 20.0, 2.0, r.size.y + 20.0)), Vector3(c.x, h + 1.0, c.y)), Color(0.93, 0.93, 0.92), "ceiling")
	var nx := int(r.size.x / 70.0)
	var nz := int(r.size.y / 70.0)
	for ix in nx:
		for iz in nz:
			var p := Vector3(r.position.x + (ix + 0.5) * r.size.x / nx, h - 0.2, r.position.y + (iz + 0.5) * r.size.y / nz)
			_put(_box, Transform3D(Basis.from_scale(Vector3(14.0, 0.6, 30.0)), p), Color(1.0, 1.0, 0.97), "ceiling_glow")
			_put(_box, Transform3D(Basis.from_scale(Vector3(16.0, 0.4, 32.0)), p + Vector3(0.0, 0.1, 0.0)), Color(0.8, 0.8, 0.8), "ceiling")
	# Pilares (longe da pista).
	var tries := 0
	var placed := 0
	while placed < 6 and tries < 200:
		tries += 1
		var x := rng.randf_range(r.position.x + 40.0, r.end.x - 40.0)
		var z := rng.randf_range(r.position.y + 40.0, r.end.y - 40.0)
		if not _free(x, z, 10.0, 20.0):
			continue
		_block(Vector3(x, 0.0, z), Vector3(14.0, h, 14.0), Color(0.9, 0.89, 0.86))
		_block(Vector3(x, 0.0, z), Vector3(14.8, 2.2, 14.8), Color(0.3, 0.3, 0.32))
		_keep_out.append(Vector3(x, z, 14.0))
		placed += 1


## Painel com logo (malha própria: o material tem a textura).
func _brand_panel(xf: Transform3D, size: Vector2, logo: Texture2D, bg: Color, options := {"logo_fill": 0.8}) -> void:
	var quad := QuadMesh.new()
	quad.size = size
	var mi := MeshInstance3D.new()
	mi.name = "Marca"
	mi.mesh = quad
	mi.transform = xf
	mi.material_override = TrackScenery.brand_material(logo, bg, size.x / size.y, options)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


## Funcionários andando em volta de caminhos fechados nas áreas livres.
func _build_walkers(preview: bool) -> void:
	var node := _node("Funcionarios")
	var wr := RandomNumberGenerator.new()
	wr.seed = track.decoration_seed * 53 + 11
	var made := 0
	var tries := 0
	while made < 8 and tries < 400:
		tries += 1
		var c := Vector2(wr.randf_range(_room.position.x, _room.end.x), wr.randf_range(_room.position.y, _room.end.y))
		var radius := Vector2(wr.randf_range(22.0, 60.0), wr.randf_range(16.0, 40.0))
		var ang := wr.randf_range(0.0, PI)
		var path := PackedVector3Array()
		var ok := true
		for k in 16:
			var a := TAU * k / 16.0
			var p := Vector2(cos(a) * radius.x, sin(a) * radius.y).rotated(ang) + c
			if not _free(p.x, p.y, 9.0, 14.0):
				ok = false
				break
			path.append(Vector3(p.x, 0.0, p.y))
		if not ok:
			continue
		for p in path:
			_keep_out.append(Vector3(p.x, p.z, 12.0))
		var count := 1 if radius.x < 40.0 else 2
		var length := 0.0
		for k in path.size():
			length += path[k].distance_to(path[(k + 1) % path.size()])
		for q in count:
			var w := OfficeWorker.new()
			w.name = "Funcionario"
			w.randomize_look(wr)
			w.path = path
			w.offset = length * q / count + wr.randf_range(0.0, 20.0)
			w.speed = OfficeWorker.WALK_SPEED * wr.randf_range(0.85, 1.15)
			if wr.randf() < 0.5:
				path.reverse()
				w.path = path.duplicate()
			w.build()
			w.position = path[0]
			node.add_child(w)
		made += 1


## Ilhas de quatro mesas (duas de cada lado, de costas) com cadeiras, monitores e coisas
## no tampo, e funcionários sentados.
func _build_desk_islands() -> void:
	var tries := 0
	var made := 0
	var dr := RandomNumberGenerator.new()
	dr.seed = track.decoration_seed * 71 + 5
	while made < 14 and tries < 600:
		tries += 1
		var x := dr.randf_range(_room.position.x, _room.end.x)
		var z := dr.randf_range(_room.position.y, _room.end.y)
		var radius := 58.0
		if not _free(x, z, radius, 8.0):
			continue
		var yaw := dr.randf_range(-0.2, 0.2) + (PI * 0.5 if dr.randf() < 0.5 else 0.0)
		var b := Basis(Vector3.UP, yaw)
		var center := Vector3(x, 0.0, z)
		for row: float in [-1.0, 1.0]:
			for col: float in [-1.0, 1.0]:
				var dc := center + b * Vector3(col * DESK_WIDTH * 0.5, 0.0, row * DESK_DEPTH * 0.5)
				# Quem senta fica do lado de fora da ilha, olhando para o meio.
				var face := Basis(Vector3.UP, yaw + (0.0 if row > 0.0 else PI))
				_desk(dc, face)
				var seat := dc + face * Vector3(0.0, 0.0, DESK_DEPTH * 0.5 + 6.0)
				if dr.randf() < 0.85:
					var chair_yaw := yaw + (0.0 if row > 0.0 else PI) + dr.randf_range(-0.3, 0.3)
					_chair(seat, chair_yaw, CHAIRS[dr.randi() % CHAIRS.size()])
					if dr.randf() < 0.55:
						var kb := Vector3(0.0, DESK_H + 0.8, -13.0)
						_seated(Transform3D(face, seat), [kb + Vector3(-3.0, 0.0, 0.0), kb + Vector3(3.0, 0.0, 0.0)], dr)
				var items := dc + face * Vector3(0.0, DESK_H, -DESK_DEPTH * 0.5 + 2.0)
				_desk_items(items, face, DESK_DEPTH - 3.0, dr)
		# Divisória no meio da ilha.
		_put(_box, Transform3D(b * Basis.from_scale(Vector3(DESK_WIDTH * 2.0, 10.0, 0.8)), center + Vector3(0.0, DESK_H + 5.0, 0.0)), Color(0.45, 0.55, 0.65))
		_keep_out.append(Vector3(x, z, radius))
		made += 1


## Uma mesa: tampo, pés e painel de trás. `face` olha para quem senta (+Z da mesa).
func _desk(c: Vector3, face: Basis) -> void:
	_put(_box, Transform3D(face * Basis.from_scale(Vector3(DESK_WIDTH, 1.0, DESK_DEPTH)), c + Vector3(0.0, DESK_H - 0.5, 0.0)), WOOD)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_put(_box, Transform3D(face * Basis.from_scale(Vector3(1.3, DESK_H - 1.0, 1.3)), c + face * Vector3(sx * (DESK_WIDTH * 0.5 - 1.6), (DESK_H - 1.0) * 0.5, sz * (DESK_DEPTH * 0.5 - 1.6))), METAL, "metal")
	_put(_box, Transform3D(face * Basis.from_scale(Vector3(DESK_WIDTH - 5.0, 8.0, 0.5)), c + face * Vector3(0.0, DESK_H - 5.2, -DESK_DEPTH * 0.5 + 1.8)), WOOD_DARK)


## Mesa de reunião comprida com cadeiras em volta e um notebook aberto.
func _build_meeting_table() -> void:
	var tries := 0
	while tries < 300:
		tries += 1
		var x := rng.randf_range(_room.position.x, _room.end.x)
		var z := rng.randf_range(_room.position.y, _room.end.y)
		if not _free(x, z, 70.0, 10.0):
			continue
		var yaw := rng.randf_range(0.0, PI)
		var b := Basis(Vector3.UP, yaw)
		var c := Vector3(x, 0.0, z)
		_put(_box, Transform3D(b * Basis.from_scale(Vector3(100.0, 1.4, 34.0)), c + Vector3(0.0, DESK_H - 0.7, 0.0)), Color(0.32, 0.22, 0.15), "shiny")
		for sx: float in [-1.0, 1.0]:
			_put(_box, Transform3D(b * Basis.from_scale(Vector3(3.0, DESK_H - 1.4, 20.0)), c + b * Vector3(sx * 38.0, (DESK_H - 1.4) * 0.5, 0.0)), METAL, "metal")
		for k in 4:
			for sz: float in [-1.0, 1.0]:
				var p := c + b * Vector3(-36.0 + k * 24.0, 0.0, sz * 25.0)
				_chair(p, yaw + (0.0 if sz > 0.0 else PI), CHAIRS[(k + int(sz > 0.0)) % CHAIRS.size()])
		# Notebook aberto com a marca e uma pilha de papéis.
		var lap := c + b * Vector3(-10.0, DESK_H, 6.0)
		_put(_box, Transform3D(b * Basis.from_scale(Vector3(13.0, 0.6, 9.0)), lap + Vector3(0.0, 0.3, 0.0)), Color(0.75, 0.76, 0.8), "metal")
		var lid := b * Basis(Vector3.RIGHT, -0.25)
		_put(_box, Transform3D(lid * Basis.from_scale(Vector3(13.0, 9.0, 0.5)), lap + b * Vector3(0.0, 4.8, -4.8)), Color(0.75, 0.76, 0.8), "metal")
		var quad := QuadMesh.new()
		quad.size = Vector2(12.0, 8.0)
		_batch("screen", lap).append_from(quad, 0, Transform3D(lid, lap + b * Vector3(0.0, 4.8, -4.8) + lid.z * 0.27), Color.WHITE)
		for k in 6:
			_block(c + b * Vector3(14.0, DESK_H + 0.15 * k, -4.0), Vector3(7.4, 0.15, 5.2), PAPER, yaw + rng.randf_range(-0.2, 0.2))
		_keep_out.append(Vector3(x, z, 70.0))
		return


## Armários de arquivo, bebedouro, impressora, vasos de planta e caixas de papelão junto
## das paredes e em lugares livres.
func _build_room_props() -> void:
	var tries := 0
	var placed := 0
	while placed < 26 and tries < 900:
		tries += 1
		# Metade junto das paredes, metade solta.
		var x: float
		var z: float
		var yaw := 0.0
		if rng.randf() < 0.6:
			var wall := rng.randi() % 4
			var in_d := 14.0
			match wall:
				0:
					x = rng.randf_range(_room.position.x, _room.end.x)
					z = _room.position.y + in_d
					yaw = PI
				1:
					x = _room.end.x - in_d
					z = rng.randf_range(_room.position.y, _room.end.y)
					yaw = -PI * 0.5
				2:
					x = rng.randf_range(_room.position.x, _room.end.x)
					z = _room.end.y - in_d
					yaw = 0.0
				_:
					x = _room.position.x + in_d
					z = rng.randf_range(_room.position.y, _room.end.y)
					yaw = PI * 0.5
		else:
			x = rng.randf_range(_room.position.x, _room.end.x)
			z = rng.randf_range(_room.position.y, _room.end.y)
			yaw = rng.randf_range(0.0, TAU)
		var kind := rng.randi() % 5
		var radius: float = [16.0, 9.0, 14.0, 11.0, 12.0][kind]
		if not _free(x, z, radius, 6.0):
			continue
		var p := Vector3(x, 0.0, z)
		var b := Basis(Vector3.UP, yaw)
		match kind:
			0:
				# Armário de arquivo de 4 gavetas (dois lado a lado).
				for s: float in [-1.0, 1.0]:
					var q := p + b * Vector3(s * 6.2, 0.0, 0.0)
					_block(q, Vector3(12.0, 34.0, 15.0), Color(0.55, 0.57, 0.6), yaw, "metal")
					for k in 4:
						var dy := 4.2 + k * 8.2
						_put(_box, Transform3D(b * Basis.from_scale(Vector3(11.0, 7.4, 0.5)), q + b * Vector3(0.0, dy, 7.6)), Color(0.62, 0.64, 0.67), "metal")
						_put(_box, Transform3D(b * Basis.from_scale(Vector3(4.0, 0.8, 0.8)), q + b * Vector3(0.0, dy + 1.5, 8.0)), Color(0.85, 0.86, 0.88), "metal")
			1:
				# Bebedouro com galão azul.
				_block(p, Vector3(8.0, 24.0, 8.0), Color(0.93, 0.93, 0.95), yaw)
				_column(p + Vector3(0.0, 24.0, 0.0), 3.6, 11.0, Color(0.45, 0.7, 0.95), "shiny")
				_column(p + Vector3(0.0, 35.0, 0.0), 1.6, 1.5, Color(0.35, 0.6, 0.9), "shiny")
				_put(_box, Transform3D(b * Basis.from_scale(Vector3(1.6, 1.6, 1.4)), p + b * Vector3(-1.5, 17.0, 4.4)), Color(0.85, 0.2, 0.2))
				_put(_box, Transform3D(b * Basis.from_scale(Vector3(1.6, 1.6, 1.4)), p + b * Vector3(1.5, 17.0, 4.4)), TrackScenery.BRAND_BLUE)
			2:
				# Impressora multifuncional.
				_block(p, Vector3(18.0, 22.0, 15.0), Color(0.88, 0.88, 0.86), yaw)
				_block(p + Vector3(0.0, 22.0, 0.0), Vector3(18.0, 4.0, 15.0), Color(0.3, 0.31, 0.34), yaw)
				_put(_box, Transform3D(b * Basis.from_scale(Vector3(8.0, 0.4, 5.0)), p + b * Vector3(-2.0, 14.0, 9.5)), PAPER)
				_put(_box, Transform3D(b * Basis.from_scale(Vector3(5.0, 2.0, 0.6)), p + b * Vector3(5.0, 26.6, 4.0)), Color(0.15, 0.4, 0.8), "glow")
			3:
				# Vaso com planta grande (folhas em tufos).
				_column(p, 5.0, 10.0, Color(0.85, 0.85, 0.82))
				for k in 7:
					var a := TAU * k / 7.0 + rng.randf()
					var l := Vector3(cos(a) * 4.0, 18.0 + rng.randf_range(-3.0, 6.0), sin(a) * 4.0)
					_rod(p + Vector3(0.0, 9.0, 0.0), p + l, 0.35, Color(0.3, 0.45, 0.2))
					_put(_ball, Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.BACK, 0.6) * Basis.from_scale(Vector3(3.0, 9.0, 5.0)), p + l), Color(0.18, 0.5, 0.2).lerp(Color(0.35, 0.65, 0.25), rng.randf()))
			_:
				# Caixas de papelão empilhadas.
				var y := 0.0
				for k in rng.randi_range(1, 3):
					var s := Vector3(rng.randf_range(14.0, 18.0), rng.randf_range(10.0, 13.0), rng.randf_range(12.0, 16.0))
					var yb := yaw + rng.randf_range(-0.2, 0.2)
					_block(p + Vector3(0.0, y, 0.0), s, CARDBOARD, yb)
					_put(_box, Transform3D(Basis(Vector3.UP, yb) * Basis.from_scale(Vector3(s.x + 0.05, 0.3, 2.0)), p + Vector3(0.0, y + s.y, 0.0)), Color(0.85, 0.75, 0.5), "shiny")
					y += s.y
		_keep_out.append(Vector3(x, z, radius))
		placed += 1


## Na largada, funcionários em pé atrás das muretas, torcendo de braços para cima.
func _build_start_crowd() -> void:
	var cr := RandomNumberGenerator.new()
	cr.seed = track.decoration_seed * 13 + 2
	var xf := track.get_transform_at(-30.0)
	var right := xf.basis.x
	right = Vector3(right.x, 0.0, right.z).normalized()
	var fwd := Vector3(-xf.basis.z.x, 0.0, -xf.basis.z.z).normalized()
	for k in 6:
		var side := -1.0 if k % 2 == 0 else 1.0
		var p := xf.origin + right * side * (_outside + 14.0 + cr.randf_range(0.0, 6.0)) + fwd * (-30.0 + k * 16.0)
		p.y = 0.0
		if _track_distance(p.x, p.z, 30.0) < _outside + 10.0:
			continue
		var w := OfficeWorker.new()
		w.randomize_look(cr)
		var look := Basis.looking_at(-right * side, Vector3.UP)
		var pose := w.stand_pose()
		var sh := OfficeWorker.STAND_HIP + OfficeWorker.TORSO - OfficeWorker.SHOULDER_DROP
		pose.hands = [Vector3(-OfficeWorker.SHOULDER_HALF - 4.0, sh + 13.0, -2.0), Vector3(OfficeWorker.SHOULDER_HALF + 4.0, sh + 13.0, -2.0)]
		w.bake(_batch("tint", p), Transform3D(look, p), pose)
		w.free()
		_keep_out.append(Vector3(p.x, p.z, 10.0))


# --- Material de escritório gigante -------------------------------------------------------

## Espalha lápis, réguas, clipes, borrachas, post-its, bolinhas de papel, folhas,
## prendedores, tachinhas, marca-textos e grampeadores no chão perto da pista.
func _build_supplies(preview: bool) -> void:
	var n := track.samples.size()
	var count := 90 if preview else 200
	var tries := 0
	var placed := 0
	while placed < count and tries < count * 8:
		tries += 1
		var i := rng.randi() % n
		if track.samples[i].y > 0.5:
			continue
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var r := Vector3(track.rights[i].x, 0.0, track.rights[i].z).normalized()
		var lat := rng.randf_range(_outside + 3.0, _outside + 46.0)
		var p := Vector3(track.samples[i].x, 0.0, track.samples[i].z) + r * side * lat
		var kind := rng.randi() % 11
		var radius: float = [4.5, 7.0, 3.5, 3.0, 3.0, 2.5, 6.0, 2.5, 2.0, 3.5, 5.0][kind]
		if not _free(p.x, p.z, radius, 1.5):
			continue
		var yaw := rng.randf_range(0.0, TAU)
		_supply(kind, p, yaw)
		_keep_out.append(Vector3(p.x, p.z, radius))
		placed += 1


## Meia volta de arame (de `a0` a `a1` rad, em volta de `c`, no plano do chão): 0 = +X;
## os ângulos crescem para -Z (a volta de baixo do clipe vai de +X a -X por -Z).
static func _arc(pts: Array[Vector3], c: Vector3, r: float, a0: float, a1: float) -> void:
	for k in 7:
		var a := lerpf(a0, a1, k / 6.0)
		pts.append(c + Vector3(cos(a) * r, 0.0, -sin(a) * r))


func _supply(kind: int, p: Vector3, yaw: float) -> void:
	var b := Basis(Vector3.UP, yaw)
	match kind:
		0:
			# Lápis deitado.
			var col := PENCILS[rng.randi() % PENCILS.size()]
			var len := rng.randf_range(7.0, 9.0)
			var lay := b * Basis(Vector3.BACK, PI * 0.5)
			_put(_hex, Transform3D(lay * Basis.from_scale(Vector3(1.0, len, 1.0)), p + Vector3(0.0, 0.5, 0.0)), col, "shiny")
			_put(_cone, Transform3D(lay * Basis.from_scale(Vector3(1.0, 1.4, 1.0)), p + Vector3(0.0, 0.5, 0.0) + lay * Vector3(0.0, len * 0.5 + 0.7, 0.0)), Color(0.9, 0.72, 0.5))
			_put(_cone, Transform3D(lay * Basis.from_scale(Vector3(0.36, 0.5, 0.36)), p + Vector3(0.0, 0.5, 0.0) + lay * Vector3(0.0, len * 0.5 + 1.55, 0.0)), Color(0.2, 0.2, 0.22), "shiny")
			_put(_cyl, Transform3D(lay * Basis.from_scale(Vector3(1.04, 0.6, 1.04)), p + Vector3(0.0, 0.5, 0.0) + lay * Vector3(0.0, -len * 0.5 - 0.3, 0.0)), METAL, "metal")
			_put(_cyl, Transform3D(lay * Basis.from_scale(Vector3(1.0, 0.8, 1.0)), p + Vector3(0.0, 0.5, 0.0) + lay * Vector3(0.0, -len * 0.5 - 1.0, 0.0)), Color(0.98, 0.55, 0.62))
		1:
			# Régua deitada (madeira ou plástico).
			var col: Color = [Color(0.83, 0.64, 0.38), Color(0.98, 0.8, 0.16), Color(0.42, 0.64, 0.92)][rng.randi() % 3]
			_block(p, Vector3(3.2, 0.35, 13.0), col, yaw, "shiny")
			for k in 13:
				_put(_box, Transform3D(b * Basis.from_scale(Vector3(0.6 if k % 5 else 1.1, 0.04, 0.08)), p + b * Vector3(-1.6 + (0.3 if k % 5 else 0.55), 0.37, -6.0 + k)), BLACK)
		2:
			# Clipe de papel: arame de metal com as três voltas do clipe comum.
			var pts: Array[Vector3] = [Vector3(0.35, 0.0, 1.2)]
			_arc(pts, Vector3(0.0, 0.0, -1.6), 0.35, 0.0, PI)
			_arc(pts, Vector3(0.15, 0.0, 2.0), 0.5, PI, TAU)
			_arc(pts, Vector3(0.0, 0.0, -2.2), 0.65, 0.0, PI)
			pts.append(Vector3(-0.65, 0.0, 1.4))
			var s := rng.randf_range(1.5, 1.9)
			for k in pts.size() - 1:
				_rod(p + b * (pts[k] * s) + Vector3(0.0, 0.2, 0.0), p + b * (pts[k + 1] * s) + Vector3(0.0, 0.2, 0.0), 0.19, Color(0.8, 0.82, 0.86), "metal")
		3:
			# Borracha branca com a cinta azul.
			_block(p, Vector3(3.0, 1.3, 5.0), Color(0.97, 0.96, 0.93), yaw)
			_block(p - Vector3(0.0, 0.05, 0.0), Vector3(3.1, 1.4, 2.6), TrackScenery.BRAND_BLUE, yaw)
		4:
			# Bloquinho de post-it.
			var col := NOTES[rng.randi() % NOTES.size()]
			_block(p, Vector3(4.6, 1.6, 4.6), col, yaw)
			_block(p + Vector3(0.0, 1.6, 0.0), Vector3(4.6, 0.05, 4.6), col.lightened(0.15), yaw + 0.15)
		5:
			# Bolinha de papel amassado.
			var s := rng.randf_range(2.6, 3.8)
			_put(_ball, Transform3D(b * Basis.from_scale(Vector3(s, s * 0.85, s * 1.1)), p + Vector3(0.0, s * 0.4, 0.0)), PAPER)
		6:
			# Folhas soltas no chão.
			for k in rng.randi_range(1, 3):
				_block(p + Vector3(rng.randf_range(-2.0, 2.0), 0.02 + 0.05 * k, rng.randf_range(-2.0, 2.0)), Vector3(5.3, 0.05, 7.4), PAPER, yaw + rng.randf_range(-0.6, 0.6))
		7:
			# Tachinha caída.
			var col: Color = [Color(0.9, 0.15, 0.2), Color(0.15, 0.4, 0.9), Color(0.2, 0.7, 0.3)][rng.randi() % 3]
			var tilt := b * Basis(Vector3.BACK, 1.2)
			_put(_cyl, Transform3D(tilt * Basis.from_scale(Vector3(2.6, 0.5, 2.6)), p + Vector3(0.0, 1.3, 0.0)), col, "shiny")
			_put(_cyl, Transform3D(tilt * Basis.from_scale(Vector3(1.4, 1.6, 1.4)), p + Vector3(0.0, 1.3, 0.0) + tilt * Vector3(0.0, 1.0, 0.0)), col, "shiny")
			_put(_cone, Transform3D(tilt * Basis(Vector3.RIGHT, PI) * Basis.from_scale(Vector3(0.3, 1.6, 0.3)), p + Vector3(0.0, 1.3, 0.0) + tilt * Vector3(0.0, -1.0, 0.0)), METAL, "metal")
		8:
			# Prendedor de papel preto.
			_block(p, Vector3(3.2, 1.8, 2.2), BLACK, yaw, "shiny")
			for s: float in [-1.0, 1.0]:
				_rod(p + b * Vector3(s * 1.2, 1.8, 0.0), p + b * Vector3(s * 1.0, 3.4, -1.8), 0.12, METAL, "metal")
		9:
			# Marca-texto.
			var col: Color = [Color(1.0, 0.95, 0.2), Color(1.0, 0.4, 0.7), Color(0.4, 1.0, 0.4), Color(1.0, 0.6, 0.2)][rng.randi() % 4]
			var lay := b * Basis(Vector3.BACK, PI * 0.5)
			_put(_cyl, Transform3D(lay * Basis.from_scale(Vector3(1.4, 5.0, 1.4)), p + Vector3(0.0, 0.7, 0.0)), col, "shiny")
			_put(_cyl, Transform3D(lay * Basis.from_scale(Vector3(1.5, 2.2, 1.5)), p + Vector3(0.0, 0.75, 0.0) + lay * Vector3(0.0, 3.5, 0.0)), col.darkened(0.2), "shiny")
		_:
			# Grampeador.
			_block(p, Vector3(3.2, 1.0, 9.0), BLACK, yaw, "shiny")
			_put(_box, Transform3D(b * Basis(Vector3.RIGHT, 0.12) * Basis.from_scale(Vector3(3.0, 1.6, 8.6)), p + Vector3(0.0, 2.0, 0.0)), TrackScenery.BRAND_BLUE, "shiny")
			_put(_box, Transform3D(b * Basis.from_scale(Vector3(2.4, 1.2, 1.4)), p + b * Vector3(0.0, 1.2, 3.6)), METAL, "metal")
