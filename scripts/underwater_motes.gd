class_name UnderwaterMotes
extends GPUParticles3D
## Partículas em suspensão em volta da câmera debaixo d'água (pontinhos claros boiando
## e algumas bolhinhas subindo). Como a neve (Snowfall), ficam no mundo e só o lugar
## onde nascem acompanha a câmera. Race liga/desliga quando a câmera mergulha.

const AREA := Vector3(16.0, 7.0, 16.0)

var target_camera: Camera3D


func _init() -> void:
	name = "ParticulasSubmersas"
	# Menos partículas no cenário reduzido (GraphicsQuality).
	add_to_group(GraphicsQuality.PARTICLE_GROUP)
	amount = 1400
	lifetime = 6.0
	preprocess = 6.0
	local_coords = false
	fixed_fps = 30
	visible = false
	emitting = false
	visibility_aabb = AABB(Vector3(-30, -20, -30), Vector3(60, 40, 60))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = AREA
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.05
	pm.initial_velocity_max = 0.35
	pm.gravity = Vector3(0.0, 0.08, 0.0)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.5
	pm.turbulence_noise_scale = 4.0
	pm.turbulence_influence_min = 0.03
	pm.turbulence_influence_max = 0.1
	pm.scale_min = 0.4
	pm.scale_max = 1.6
	# Nasce e some aos poucos (sem pipocar na tela).
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.15, 0.8, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	pm.color_ramp = ramp
	process_material = pm
	var dot := QuadMesh.new()
	dot.size = Vector2(0.09, 0.09)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.85, 1.0, 0.95, 0.7)
	mat.albedo_texture = Snowfall._flake_texture()
	dot.material = mat
	draw_pass_1 = dot


func set_active(on: bool) -> void:
	if visible == on:
		return
	visible = on
	emitting = on
	if on:
		_follow()
		restart()


func _process(_delta: float) -> void:
	if visible:
		_follow()


func _follow() -> void:
	if is_instance_valid(target_camera) and target_camera.is_inside_tree():
		global_position = target_camera.global_position - target_camera.global_basis.z * (AREA.z * 0.6)
