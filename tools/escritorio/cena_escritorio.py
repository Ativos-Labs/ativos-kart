"""Gera scenes/tracks/escritorio_ativos.tscn: curva (de tracado_escritorio.py), bancada de mesas
e rampas de papelão (pontes), pulos, caixas, moedas, turbos, trechos com coisas caindo da
mesa, céu (visto pelas janelas) e o sol.

Uso: python3 -I cena_escritorio.py <saida.tscn> <curva.json>
"""
import json
import math
import sys
d = json.load(open(sys.argv[2]))
L = []
def res(id_, script, **kw):
    s = '[sub_resource type="Resource" id="%s"]\nscript = ExtResource("%s")\n' % (id_, script)
    for k, v in kw.items():
        if isinstance(v, bool): v = "true" if v else "false"
        s += "%s = %s\n" % (k, v)
    return s + "\n"

# O traçado é todo no chão; as pontes levantam a pista:
# - rampa de papelão: sobe 10 m em 90 m e fica 20 m no alto até a borda (0,4746), onde está
#   a rampa de asa-delta;
# - mesa: 18,75 m (o tampo), do fim do vão do voo (0,5005) até a beirada (0,619); a rampa de
#   5 m dela fica dentro dos vãos (o voo e a queda), então a beirada é um degrau.
LIP = 0.4746
TABLE = (0.4995, 0.619)
bridges = [
    ("Resource_papelao", dict(start=0.4638, end=LIP, height=10.0, ramp=90.0)),
    ("Resource_mesa", dict(start=TABLE[0], end=TABLE[1], height=18.75, ramp=5.0)),
]
ramps = [
    # Rampa de asa-delta no alto do papelão: o kart sobe forte, a asa abre e ele plana por
    # cima do vão de 48 m até pousar no tampo da mesa.
    ("Resource_voo_mesa", dict(at=LIP, length=14.0, height=2.5, angle=26.0, turbo=True, full_width=True,
                               glider=True, glide_launch=24.0, glide_distance=60.0,
                               gap=48.0, landing_length=0.0, landing_height=0.0, trench=False)),
    # Beirada da mesa: sem rampa, só o vão — a pista acaba e o kart cai no chão.
    ("Resource_queda_mesa", dict(at=TABLE[1], kicker=False, gap=10.0, landing_length=0.0,
                                 landing_height=0.0, trench=False)),
    # Pulinho no chão, logo depois de passar por baixo da bancada.
    ("Resource_pulo_regua", dict(at=0.09, length=12.0, height=1.4, angle=22.0)),
]
out = '''[gd_scene format=3]

[ext_resource type="Script" uid="uid://b6nhub6iovuqo" path="res://scripts/track.gd" id="1_track"]
[ext_resource type="Shader" uid="uid://w3dvvi0opuc0" path="res://shaders/sky.gdshader" id="2_sky"]
[ext_resource type="Script" uid="uid://djlvhqy6ktt7f" path="res://scripts/track_bridge.gd" id="3_bridge"]
[ext_resource type="Script" uid="uid://cmctvjjxwx0sn" path="res://scripts/track_ramp.gd" id="4_ramp"]

'''
for i, kw in bridges: out += res(i, "3_bridge", **kw)
for i, kw in ramps: out += res(i, "4_ramp", **kw)
n = d["n"]
out += '''[sub_resource type="Curve3D" id="Curve3D_tracado"]
closed = true
bake_interval = 0.5
_data = {
"points": %s,
"tilts": PackedFloat32Array(%s)
}
point_count = %d

''' % (d["data"], ", ".join(["0"] * n), n)
out += '''[sub_resource type="ShaderMaterial" id="ShaderMaterial_ceu"]
shader = ExtResource("2_sky")
shader_parameter/zenith_color = Color(0.36, 0.6, 0.92, 1)
shader_parameter/horizon_color = Color(0.78, 0.86, 0.95, 1)
shader_parameter/ground_color = Color(0.4, 0.42, 0.46, 1)
shader_parameter/bounce_color = Color(0.5, 0.5, 0.52, 1)
shader_parameter/bounce_energy = 0.7
shader_parameter/sun_color = Color(1, 0.96, 0.88, 1)
shader_parameter/sun_size = 0.04
shader_parameter/sun_glow = 0.6
shader_parameter/cloud_light = Color(1, 1, 1, 1)
shader_parameter/cloud_shadow = Color(0.7, 0.76, 0.85, 1)
shader_parameter/cloud_coverage = 0.25
shader_parameter/cloud_softness = 0.3
shader_parameter/cloud_scale = 1.3
shader_parameter/energy = 1.0
shader_parameter/halo = 0.0
shader_parameter/stars = 0.0

[sub_resource type="Sky" id="Sky_ceu"]
sky_material = SubResource("ShaderMaterial_ceu")

[sub_resource type="Environment" id="Environment_pista"]
background_mode = 2
sky = SubResource("Sky_ceu")
ambient_light_source = 3
ambient_light_color = Color(0.92, 0.9, 0.86, 1)
ambient_light_sky_contribution = 0.3
ambient_light_energy = 0.6
reflected_light_source = 2
tonemap_mode = 3
tonemap_exposure = 0.95
tonemap_white = 6.0
ssao_enabled = true
ssao_radius = 2.2
ssao_intensity = 1.6
ssao_power = 1.4
ssao_detail = 0.0
ssao_light_affect = 0.3
glow_enabled = true
glow_intensity = 0.7
glow_strength = 1.0
glow_bloom = 0.04
glow_hdr_threshold = 1.0
fog_enabled = true
fog_light_color = Color(0.86, 0.86, 0.85, 1)
fog_light_energy = 1.0
fog_density = 0.00045
fog_aerial_perspective = 0.0
fog_sky_affect = 0.3
adjustment_enabled = true
adjustment_contrast = 1.12
adjustment_saturation = 1.1

'''
def fmt(v): return ("%.3f" % v).rstrip("0").rstrip(".")
def arr(vals): return ", ".join(fmt(v) for v in vals)
coin_lines = [0.02,-4,5, 0.12,4,5, 0.175,-4,5, 0.27,4,5, 0.33,-4,5, 0.375,4,4, 0.445,-3.5,5, 0.505,4,6,
              0.575,-4,6, 0.66,0,4, 0.71,4,5, 0.79,-4,5, 0.86,4,5, 0.9,-4,4, 0.945,3.5,4]
out += '''[node name="EscritorioAtivos" type="Node3D"]
script = ExtResource("1_track")
track_id = "escritorio_ativos"
track_name = "Escritório Ativos"
office_track = true
bridges = Array[ExtResource("3_bridge")]([%s])
ramps = Array[ExtResource("4_ramp")]([%s])
item_rows = PackedFloat32Array(0.035, 0.15, 0.3, 0.44, 0.545, 0.7, 0.83, 0.93)
coin_lines = PackedVector3Array(%s)
obstacle_zones = PackedFloat32Array(0.215, 0.745)
boost_pads = PackedFloat32Array(0.06, 0.29, 0.52, 0.79, 0.965)
tree_count = 0
grass_count = 0
flower_count = 0
balloon_count = 0
show_blimp = false
decoration_seed = 61
water_level = -30.0
hill_height = 0.0
mountain_height = 0.0
hill_bias = 0.0
mountain_start = 2000.0
mountain_end = 2400.0

[node name="Tracado" type="Path3D" parent="."]
curve = SubResource("Curve3D_tracado")

[node name="WorldEnvironment" type="WorldEnvironment" parent="."]
environment = SubResource("Environment_pista")

''' % (", ".join('SubResource("%s")' % i for i, _ in bridges), ", ".join('SubResource("%s")' % i for i, _ in ramps), arr(coin_lines))
# Sol entrando pelas janelas, de lado.
yaw, pitch = 0.9, -0.85
cy, sy, cp, sp = math.cos(yaw), math.sin(yaw), math.cos(pitch), math.sin(pitch)
# Basis(UP,yaw) * Basis(RIGHT,pitch): columns
Ry = [[cy,0,sy],[0,1,0],[-sy,0,cy]]
Rx = [[1,0,0],[0,cp,-sp],[0,sp,cp]]
M = [[sum(Ry[i][k]*Rx[k][j] for k in range(3)) for j in range(3)] for i in range(3)]
# Transform3D(xx, xy, xz, yx, yy, yz, zx, zy, zz, ox, oy, oz) = columns x,y,z
cols = [M[0][0], M[1][0], M[2][0], M[0][1], M[1][1], M[2][1], M[0][2], M[1][2], M[2][2]]
out += '''[node name="Sol" type="DirectionalLight3D" parent="."]
transform = Transform3D(%s, 0, 0, 0)
light_color = Color(1, 0.95, 0.86, 1)
light_energy = 1.4
light_angular_distance = 1.5
shadow_enabled = true
shadow_bias = 0.06
shadow_blur = 1.6
directional_shadow_blend_splits = true
directional_shadow_fade_start = 0.85
''' % ", ".join("%.6f" % c for c in cols)
open(sys.argv[1], "w").write(out)
