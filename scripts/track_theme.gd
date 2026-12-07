@tool
class_name TrackTheme
extends RefCounted
## Cores e vegetação de cada cenário da pista. O cenário é escolhido no nó raiz da
## pista ("Cenário"); o céu, o sol e a névoa ficam nos nós WorldEnvironment e Sol.

enum Scenery { CAMPO, PRAIA, DESERTO, NEVE }


## Parâmetros do shaders/terrain.gdshader (o que não aparece fica no padrão).
static func terrain_params(scenery: int) -> Dictionary:
	match scenery:
		Scenery.PRAIA:
			return {
				"grass_a": Color(0.3, 0.66, 0.17), "grass_b": Color(0.52, 0.76, 0.2), "grass_dark": Color(0.17, 0.48, 0.13),
				"mowed_light": Color(0.42, 0.78, 0.2), "mowed_dark": Color(0.33, 0.67, 0.16),
				"sand": Color(1.0, 0.91, 0.68), "rock": Color(0.5, 0.45, 0.4), "rock_dark": Color(0.3, 0.27, 0.26),
				"snow_height": 9999.0, "sand_band": 2.6, "stripe_strength": 0.7,
			}
		Scenery.DESERTO:
			return {
				"grass_a": Color(0.88, 0.6, 0.35), "grass_b": Color(0.95, 0.72, 0.45), "grass_dark": Color(0.74, 0.45, 0.25),
				"mowed_light": Color(0.86, 0.6, 0.38), "mowed_dark": Color(0.79, 0.52, 0.32),
				"sand": Color(0.95, 0.8, 0.56), "rock": Color(0.82, 0.44, 0.25), "rock_dark": Color(0.56, 0.26, 0.16),
				"rock_band": Color(0.95, 0.68, 0.45), "band_mix": 0.45, "strata": 0.16, "strata_freq": 0.55,
				"rock_slope": 0.24, "snow_height": 9999.0, "sand_band": 0.9, "stripe_strength": 0.3,
				# Margens verdes do oásis e do rio.
				"shore_grass": Color(0.36, 0.6, 0.15), "grass_band": 3.4,
				"dune_light": Color(0.9, 0.71, 0.45), "dune_dark": Color(0.76, 0.52, 0.3),
			}
		Scenery.NEVE:
			return {
				"grass_a": Color(0.78, 0.85, 0.96), "grass_b": Color(0.95, 0.97, 1.0), "grass_dark": Color(0.6, 0.7, 0.9),
				"mowed_light": Color(0.93, 0.96, 1.0), "mowed_dark": Color(0.82, 0.88, 0.97),
				"sand": Color(0.78, 0.85, 0.95), "rock": Color(0.52, 0.53, 0.58), "rock_dark": Color(0.3, 0.31, 0.36),
				"snow": Color(0.95, 0.97, 1.0), "snow_height": 30.0, "sand_band": 1.2, "stripe_strength": 0.3,
				"rock_slope": 0.34,
				"caustic_strength": 0.0,
			}
	return {}


## Pista de praia (Track.beach_track), por cima de terrain_params(PRAIA): areia branca
## de praia em volta da pista inteira (no lugar da grama aparada) e até uns 3 m acima
## da água; grama só nos morros mais altos.
static func beach_terrain_params() -> Dictionary:
	return {
		"mowed_light": Color(0.75, 0.66, 0.48), "mowed_dark": Color(0.72, 0.63, 0.45), "stripe_strength": 0.0,
		"sand": Color(0.77, 0.68, 0.5), "sand_band": 3.4, "wet_band": 0.55,
		"grass_a": Color(0.3, 0.57, 0.16), "grass_b": Color(0.44, 0.65, 0.2), "grass_dark": Color(0.17, 0.42, 0.12),
		"rock": Color(0.62, 0.58, 0.5), "rock_dark": Color(0.42, 0.4, 0.36), "rock_slope": 0.38,
		# Fundo de areia clara debaixo d'água fica turquesa (lagoa rasa).
		"underwater_tint": 1.0,
	}


## Cidade neon à noite (Track.city_track), por cima de terrain_params(CAMPO): o chão vira
## concreto e calçada escuros (as faixas de "grama aparada" viram placas de calçada) e as
## margens do canal são de concreto.
static func city_terrain_params() -> Dictionary:
	return {
		"grass_a": Color(0.11, 0.11, 0.15), "grass_b": Color(0.15, 0.15, 0.2), "grass_dark": Color(0.07, 0.07, 0.1),
		"mowed_light": Color(0.22, 0.22, 0.28), "mowed_dark": Color(0.18, 0.18, 0.24), "stripe_strength": 0.5,
		"sand": Color(0.2, 0.2, 0.25), "sand_band": 0.8,
		"rock": Color(0.3, 0.31, 0.37), "rock_dark": Color(0.2, 0.21, 0.26), "rock_slope": 0.3,
		"snow_height": 9999.0, "caustic_strength": 0.15, "shore_grass": Color(0.12, 0.12, 0.16),
	}


## Fundo do mar do aquário (Track.aquarium_track), por cima de terrain_params(CAMPO): o
## chão todo fica debaixo d'água (abaixo de `water_level`), então a "areia da beira"
## cobre tudo — areia clara azulada, um pouco mais clara perto da pista — com rochas
## escuras nas encostas e a luz do sol dançando em qualquer profundidade.
static func aquarium_terrain_params() -> Dictionary:
	return {
		"sand": Color(0.72, 0.7, 0.6), "sand_band": 0.5,
		"mowed_light": Color(0.8, 0.77, 0.66), "mowed_dark": Color(0.74, 0.71, 0.6), "stripe_strength": 0.0,
		"grass_a": Color(0.7, 0.68, 0.58), "grass_b": Color(0.76, 0.73, 0.62), "grass_dark": Color(0.6, 0.58, 0.5),
		"rock": Color(0.34, 0.4, 0.44), "rock_dark": Color(0.17, 0.21, 0.26), "rock_slope": 0.32,
		"snow_height": 9999.0, "caustic_strength": 0.28, "caustic_max_depth": 9999.0,
	}


## Escritório gigante (Track.office_track), por cima de terrain_params(CAMPO): o chão é
## um carpete cinza-azulado (as faixas de "grama aparada" viram placas de carpete).
static func office_terrain_params() -> Dictionary:
	return {
		"grass_a": Color(0.34, 0.37, 0.42), "grass_b": Color(0.4, 0.43, 0.48), "grass_dark": Color(0.28, 0.3, 0.35),
		"mowed_light": Color(0.42, 0.45, 0.5), "mowed_dark": Color(0.36, 0.39, 0.45), "stripe_strength": 0.35,
		"sand": Color(0.4, 0.43, 0.48), "sand_band": 0.0,
		"rock": Color(0.4, 0.42, 0.46), "rock_dark": Color(0.3, 0.32, 0.36), "rock_slope": 0.9,
		"snow_height": 9999.0, "caustic_strength": 0.0, "shore_grass": Color(0.36, 0.39, 0.45),
	}


## Névoa com a câmera dentro d'água nas câmaras abertas do aquário: azul de mar fundo.
static func aquarium_underwater_fog() -> Color:
	return Color(0.12, 0.5, 0.72)


## Água do canal da cidade: escura, com o brilho da lua.
static func city_water_params() -> Dictionary:
	return {"shallow_color": Color(0.05, 0.3, 0.42), "deep_color": Color(0.02, 0.05, 0.16), "depth_range": 5.0,
			"foam_color": Color(0.5, 0.8, 1.0), "foam_width": 0.25, "glitter": 1.4}


## Água da pista de praia: mar turquesa bem claro no raso, espuma só na beirada (o
## baixio passa por cima da pista).
static func beach_water_params() -> Dictionary:
	return {"shallow_color": Color(0.16, 0.8, 0.74), "lagoon_color": Color(0.0, 0.56, 0.68),
			"deep_color": Color(0.0, 0.26, 0.58), "depth_range": 6.0, "foam_width": 0.16, "vertical_foam": true,
			"glitter": 2.4}


## Parâmetros do shaders/water.gdshader (lagos, rios e mar).
static func water_params(scenery: int) -> Dictionary:
	match scenery:
		Scenery.PRAIA:
			return {"shallow_color": Color(0.24, 0.93, 0.86), "deep_color": Color(0.0, 0.42, 0.78), "depth_range": 7.0}
		Scenery.DESERTO:
			# Água de oásis: verde-azulada e clara.
			return {"shallow_color": Color(0.3, 0.86, 0.74), "deep_color": Color(0.03, 0.4, 0.52), "depth_range": 5.0}
		Scenery.NEVE:
			# O mesmo gelo da pista de gelo (snow_road.gdshader).
			return {"ice": 1.0, "shallow_color": Color(0.6, 0.86, 0.97), "deep_color": Color(0.09, 0.33, 0.52), "depth_range": 5.0}
	return {}


## Cor da névoa debaixo d'água: turquesa no mar, verde-azulado nos lagos.
static func underwater_fog(scenery: int) -> Color:
	match scenery:
		Scenery.PRAIA:
			return Color(0.06, 0.52, 0.66)
		Scenery.NEVE:
			return Color(0.32, 0.5, 0.66)
		Scenery.DESERTO:
			return Color(0.08, 0.5, 0.5)
	return Color(0.1, 0.42, 0.42)


## Cor da base e da ponta dos tufos de grama.
static func grass_colors(scenery: int) -> Array[Color]:
	match scenery:
		Scenery.PRAIA:
			return [Color(0.12, 0.42, 0.08), Color(0.55, 0.88, 0.25)]
		Scenery.DESERTO:
			return [Color(0.46, 0.36, 0.18), Color(0.8, 0.68, 0.4)]
		Scenery.NEVE:
			return [Color(0.16, 0.3, 0.16), Color(0.86, 0.92, 0.98)]
	return [Color(0.12, 0.36, 0.08), Color(0.5, 0.8, 0.22)]


## Cores das flores (vazio = sem flores).
static func flower_palette(scenery: int) -> Array[Color]:
	match scenery:
		Scenery.PRAIA:
			return [Color(0.95, 0.15, 0.25), Color(1.0, 0.45, 0.7), Color(1.0, 0.82, 0.1), Color(1.0, 0.55, 0.15), Color(1, 1, 1)]
		Scenery.DESERTO:
			return [Color(0.75, 0.4, 1.0), Color(1.0, 0.82, 0.1), Color(1.0, 0.45, 0.6)]
		Scenery.NEVE:
			return []
	return [Color(1, 1, 1), Color(1.0, 0.82, 0.1), Color(1.0, 0.45, 0.7), Color(0.95, 0.2, 0.25), Color(0.65, 0.4, 1.0), Color(0.45, 0.75, 1.0)]


## Quanto de neve cobre o alto das copas e arbustos (0 a 1).
static func snow_cover(scenery: int) -> float:
	return 1.0 if scenery == Scenery.NEVE else 0.0


## Cor de um arbusto.
static func bush_color(scenery: int, rng: RandomNumberGenerator) -> Color:
	match scenery:
		Scenery.PRAIA:
			if rng.randf() < 0.25:
				return Color.from_hsv(rng.randf_range(0.95, 1.02), rng.randf_range(0.5, 0.75), 1.0)
			return Color.from_hsv(rng.randf_range(0.26, 0.36), rng.randf_range(0.7, 0.9), rng.randf_range(0.55, 0.8))
		Scenery.DESERTO:
			return Color.from_hsv(rng.randf_range(0.14, 0.24), rng.randf_range(0.3, 0.5), rng.randf_range(0.5, 0.7))
		Scenery.NEVE:
			return Color.from_hsv(rng.randf_range(0.36, 0.42), rng.randf_range(0.55, 0.75), rng.randf_range(0.32, 0.46))
	if rng.randf() < 0.18:
		return Color.from_hsv(rng.randf_range(0.9, 1.0), 0.45, 1.0)
	return Color.from_hsv(rng.randf_range(0.25, 0.33), rng.randf_range(0.65, 0.85), rng.randf_range(0.5, 0.75))


## --- Efeitos do kart no chão (veja Kart.set_ground_theme) ------------------------------

## Cor das marcas de pneu fora do asfalto (no asfalto elas são de borracha escura).
## O alfa é a força da marca.
static func offroad_mark_color(scenery: int) -> Color:
	match scenery:
		Scenery.PRAIA:
			return Color(0.62, 0.5, 0.32, 0.55)
		Scenery.DESERTO:
			return Color(0.5, 0.27, 0.14, 0.5)
		Scenery.NEVE:
			return Color(0.5, 0.58, 0.74, 0.5)
	return Color(0.2, 0.24, 0.08, 0.5)


static var _dust_cache := {}


## Poeira (ou neve) que sai das rodas de trás no drift e fora do asfalto: terra no
## Campo, areia na Praia, nuvens de poeira vermelha no Deserto e neve fofa na Neve.
## Um material por cenário, compartilhado pelos karts.
static func dust_material(scenery: int) -> ParticleProcessMaterial:
	if _dust_cache.has(scenery):
		return _dust_cache[scenery]
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(0.18, 0.04, 0.12)
	m.direction = Vector3(0.0, 1.0, 1.0)
	m.spread = 35.0
	m.damping_min = 1.5
	m.damping_max = 2.5
	var color := Color(0.62, 0.55, 0.42, 0.5)
	var grow := 2.2
	match scenery:
		Scenery.PRAIA:
			# Areia: grãos pesados que sobem e caem rápido.
			color = Color(0.97, 0.87, 0.62, 0.7)
			m.initial_velocity_min = 2.0
			m.initial_velocity_max = 4.2
			m.gravity = Vector3(0.0, -7.0, 0.0)
			m.scale_min = 0.45
			m.scale_max = 0.9
			grow = 1.4
		Scenery.DESERTO:
			# Poeira fina: nuvens grandes que ficam no ar.
			color = Color(0.86, 0.58, 0.36, 0.5)
			m.initial_velocity_min = 0.8
			m.initial_velocity_max = 2.2
			m.gravity = Vector3(0.0, 0.4, 0.0)
			m.scale_min = 0.9
			m.scale_max = 1.5
			grow = 3.0
		Scenery.NEVE:
			# Neve fofa: um leque branco que sobe alto e cai.
			color = Color(0.97, 0.98, 1.0, 0.9)
			m.direction = Vector3(0.0, 1.3, 1.0)
			m.initial_velocity_min = 2.4
			m.initial_velocity_max = 4.6
			m.gravity = Vector3(0.0, -6.0, 0.0)
			m.scale_min = 0.5
			m.scale_max = 1.1
			grow = 1.8
		_:
			m.initial_velocity_min = 1.0
			m.initial_velocity_max = 2.6
			m.gravity = Vector3(0.0, -1.0, 0.0)
			m.scale_min = 0.7
			m.scale_max = 1.3
	m.color = color
	# Medidas feitas para os karts de antes do encaixe piloto × kart: a poeira encolhe com
	# eles (a malha da partícula é a do kart, já menor).
	m.emission_box_extents *= KartScale.ITEMS
	m.initial_velocity_min *= KartScale.ITEMS
	m.initial_velocity_max *= KartScale.ITEMS
	m.gravity *= KartScale.ITEMS
	# Cresce e some aos poucos (sem estalar no fim da vida).
	var size := Curve.new()
	size.add_point(Vector2(0.0, 1.0 / grow))
	size.add_point(Vector2(1.0, 1.0))
	var size_tex := CurveTexture.new()
	size_tex.curve = size
	m.scale_curve = size_tex
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.6, Color(1, 1, 1, 0.7))
	var fade_tex := GradientTexture1D.new()
	fade_tex.gradient = fade
	m.color_ramp = fade_tex
	_dust_cache[scenery] = m
	return m


## Solta os materiais guardados (fim do jogo).
static func clear_cache() -> void:
	_dust_cache.clear()


## Duração (s) de cada partícula de poeira.
static func dust_lifetime(scenery: int) -> float:
	match scenery:
		Scenery.PRAIA:
			return 0.55
		Scenery.DESERTO:
			return 1.2
		Scenery.NEVE:
			return 0.8
	return 0.8


## Cor das pedras soltas.
static func rock_color(scenery: int, rng: RandomNumberGenerator) -> Color:
	match scenery:
		Scenery.DESERTO:
			return Color.from_hsv(rng.randf_range(0.03, 0.07), rng.randf_range(0.45, 0.6), rng.randf_range(0.62, 0.82))
		Scenery.NEVE:
			return Color.from_hsv(0.6, rng.randf_range(0.05, 0.12), rng.randf_range(0.45, 0.6))
	return Color.from_hsv(0.08, rng.randf_range(0.08, 0.18), rng.randf_range(0.5, 0.68))
