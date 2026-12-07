"""Gera scenes/tracks/aquario_ativos.tscn: curva (de tracado_aquario.py), elevado, rampas,
câmaras abertas, curvas inclinadas, caixas, moedas, turbos, cidades, céu de mar e o sol.

Uso: python3 -I cena_aquario.py <saida.tscn> <curva.json>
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

# O elevado é cortado pelo buraco do salto do cruzamento e termina na borda do abismo.
bridges = [
    ("Resource_elevado", dict(start=0.37, end=0.59, height=0.0, ramp=10.0)),
    ("Resource_elevado_2", dict(start=0.606, end=0.756, height=0.0, ramp=10.0)),
]
ramps = [
    # Cada salto tem um buraco depois da borda (gap) e a rampa de pouso do outro lado.
    ("Resource_pulo_fossa", dict(at=0.19, length=12.0, height=1.6, angle=24.0, gap=24.0, landing_length=14.0,
                                 landing_height=1.4, trench_reach=45.0)),
    ("Resource_pulo_abismo", dict(at=0.756, length=14.0, height=2.0, angle=24.0, turbo=True, gap=36.0,
                                  landing_length=16.0, landing_height=1.8, trench_reach=45.0)),
    # Salto do cruzamento: o buraco no elevado mostra a reta de largada 19 m abaixo; o
    # pulo passa pela argola em cima dele.
    ("Resource_pulo_cruzamento", dict(at=0.59, length=14.0, height=2.4, angle=26.0, turbo=True, full_width=True,
                                      gap=40.0, landing_length=16.0, landing_height=1.8, trench=False)),
]
sections = [
    ("Resource_camara_fossa", dict(kind=6, start=0.148, end=0.238, ramp=10.0)),
    ("Resource_camara_abismo", dict(kind=6, start=0.745, end=0.83, ramp=10.0)),
    ("Resource_camara_cruzamento", dict(kind=6, start=0.575, end=0.655, ramp=10.0)),
]
banks = [
    ("Resource_curva_recife", dict(start=0.085, end=0.13, angle=25.0, ramp=30.0)),
    ("Resource_esse_1", dict(start=0.229, end=0.245, angle=40.0, ramp=24.0)),
    ("Resource_esse_2", dict(start=0.26, end=0.345, angle=50.0, ramp=28.0)),
    ("Resource_parede", dict(start=0.38, end=0.412, angle=70.0, ramp=35.0)),
    ("Resource_parafuso_1", dict(start=0.462, end=0.485, angle=70.0, ramp=34.0, side=1)),
    ("Resource_parafuso_2", dict(start=0.52, end=0.543, angle=70.0, ramp=34.0, side=-1)),
    ("Resource_curva_oeste", dict(start=0.668, end=0.715, angle=30.0, ramp=30.0)),
    ("Resource_curva_fundo", dict(start=0.82, end=0.865, angle=22.0, ramp=30.0)),
    ("Resource_curva_volta", dict(start=0.885, end=0.935, angle=20.0, ramp=30.0)),
]
out = '''[gd_scene format=3]

[ext_resource type="Script" uid="uid://b6nhub6iovuqo" path="res://scripts/track.gd" id="1_track"]
[ext_resource type="Shader" uid="uid://w3dvvi0opuc0" path="res://shaders/sky.gdshader" id="2_sky"]
[ext_resource type="Script" uid="uid://djlvhqy6ktt7f" path="res://scripts/track_bridge.gd" id="3_bridge"]
[ext_resource type="Script" uid="uid://cmctvjjxwx0sn" path="res://scripts/track_ramp.gd" id="4_ramp"]
[ext_resource type="Script" uid="uid://dga1qtl8l2npd" path="res://scripts/track_section.gd" id="5_section"]
[ext_resource type="Script" path="res://scripts/track_bank.gd" id="6_bank"]

'''
for i, kw in bridges: out += res(i, "3_bridge", **kw)
for i, kw in ramps: out += res(i, "4_ramp", **kw)
for i, kw in sections: out += res(i, "5_section", **kw)
for i, kw in banks: out += res(i, "6_bank", **kw)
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
shader_parameter/zenith_color = Color(0.2, 0.62, 0.8, 1)
shader_parameter/horizon_color = Color(0.03, 0.2, 0.36, 1)
shader_parameter/ground_color = Color(0.01, 0.05, 0.1, 1)
shader_parameter/bounce_color = Color(0.05, 0.25, 0.35, 1)
shader_parameter/bounce_energy = 0.6
shader_parameter/sun_color = Color(0.8, 1, 1, 1)
shader_parameter/sun_size = 0.06
shader_parameter/sun_glow = 1.0
shader_parameter/cloud_light = Color(0.5, 0.8, 0.9, 1)
shader_parameter/cloud_shadow = Color(0.05, 0.25, 0.4, 1)
shader_parameter/cloud_coverage = 0.0
shader_parameter/cloud_softness = 0.05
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
ambient_light_color = Color(0.26, 0.52, 0.68, 1)
ambient_light_sky_contribution = 0.35
ambient_light_energy = 1.55
reflected_light_source = 2
tonemap_mode = 3
tonemap_exposure = 1.1
tonemap_white = 6.0
ssao_enabled = true
ssao_radius = 1.8
ssao_intensity = 1.4
ssao_power = 1.3
ssao_detail = 0.0
ssao_light_affect = 0.3
glow_enabled = true
glow_intensity = 0.9
glow_strength = 1.0
glow_bloom = 0.06
glow_hdr_threshold = 0.95
fog_enabled = true
fog_light_color = Color(0.05, 0.3, 0.46, 1)
fog_light_energy = 1.0
fog_density = 0.0058
fog_aerial_perspective = 0.0
fog_sky_affect = 0.85
adjustment_enabled = true
adjustment_contrast = 1.08
adjustment_saturation = 1.15

'''
def fmt(v): return ("%.3f" % v).rstrip("0").rstrip(".")
def arr(vals): return ", ".join(fmt(v) for v in vals)
coin_lines = [0.02,-4,5, 0.09,4,4, 0.165,-3.5,5, 0.235,4,4, 0.27,-4,5, 0.33,4,5, 0.392,-5,6, 0.445,3.5,5,
              0.5,-3.5,5, 0.648,3,4, 0.7,-5,5, 0.845,4,5, 0.9,-4,5, 0.955,3.5,4]
out += '''[node name="AquarioAtivos" type="Node3D"]
script = ExtResource("1_track")
track_id = "aquario_ativos"
track_name = "Aquário Ativos"
aquarium_track = true
aquarium_cities = PackedVector3Array(250, -145, 30, -115, 60, 34, 150, -345, 24, 640, -140, 26, 250, 110, 26, -140, 350, 24)
aquarium_hoops = PackedVector3Array(0.601, 12, 10.5)
bridges = Array[ExtResource("3_bridge")]([%s])
ramps = Array[ExtResource("4_ramp")]([%s])
sections = Array[ExtResource("5_section")]([%s])
banks = Array[ExtResource("6_bank")]([%s])
item_rows = PackedFloat32Array(0.035, 0.155, 0.32, 0.445, 0.567, 0.715, 0.87)
coin_lines = PackedVector3Array(%s)
obstacle_zones = PackedFloat32Array()
boost_pads = PackedFloat32Array(0.05, 0.172, 0.355, 0.645, 0.92)
tree_count = 0
grass_count = 0
flower_count = 0
balloon_count = 0
show_blimp = false
decoration_seed = 53
water_level = 55.0
hill_height = 6.0
mountain_height = 40.0
hill_bias = 1.0
mountain_start = 420.0
mountain_end = 800.0

[node name="Tracado" type="Path3D" parent="."]
curve = SubResource("Curve3D_tracado")

[node name="WorldEnvironment" type="WorldEnvironment" parent="."]
environment = SubResource("Environment_pista")

''' % (", ".join('SubResource("%s")' % i for i, _ in bridges), ", ".join('SubResource("%s")' % i for i, _ in ramps),
       ", ".join('SubResource("%s")' % i for i, _ in sections), ", ".join('SubResource("%s")' % i for i, _ in banks), arr(coin_lines))
# Sol: quase a pino, um pouco inclinado.
yaw, pitch = 0.6, -1.2
cy, sy, cp, sp = math.cos(yaw), math.sin(yaw), math.cos(pitch), math.sin(pitch)
# Basis(UP,yaw) * Basis(RIGHT,pitch): columns
Ry = [[cy,0,sy],[0,1,0],[-sy,0,cy]]
Rx = [[1,0,0],[0,cp,-sp],[0,sp,cp]]
M = [[sum(Ry[i][k]*Rx[k][j] for k in range(3)) for j in range(3)] for i in range(3)]
# Transform3D(xx, xy, xz, yx, yy, yz, zx, zy, zz, ox, oy, oz) = columns x,y,z
cols = [M[0][0], M[1][0], M[2][0], M[0][1], M[1][1], M[2][1], M[0][2], M[1][2], M[2][2]]
out += '''[node name="Sol" type="DirectionalLight3D" parent="."]
transform = Transform3D(%s, 0, 0, 0)
light_color = Color(0.72, 0.94, 1, 1)
light_energy = 1.05
light_angular_distance = 1.5
shadow_enabled = true
shadow_bias = 0.06
shadow_blur = 1.6
directional_shadow_blend_splits = true
directional_shadow_fade_start = 0.85
''' % ", ".join("%.6f" % c for c in cols)
open(sys.argv[1], "w").write(out)
