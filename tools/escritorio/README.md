# Escritório Ativos (escritório gigante)

| Arquivo | Para que serve |
| --- | --- |
| `tracado_escritorio.py` | Pontos de controle do traçado (o oito com a bancada de mesas por cima da reta de largada) → `Curve3D` (`tools/pistas/tracado.py`); vista de cima colorida pela altura, raio mínimo e o cruzamento |
| `cena_escritorio.py` | Gera `scenes/tracks/escritorio_ativos.tscn` inteira a partir da curva: rampa de papelão e mesa (pontes), voo de asa-delta e a queda da beirada (rampas), caixas, moedas, turbos, trechos com coisas caindo da mesa, céu, ambiente e sol |
| `sonda_escritorio.gd` | Sonda de corrida (J1 no piloto automático + 7 adversários): pulos (com onde pousou), voltas, resgates e batidas; fotos da câmera de corrida, vistas paradas (de cima sem o forro, largada, bancada, rampa de papelão, voo até a mesa, tampo, beirada da mesa, trechos dos objetos) e a sequência do ciclo de um objeto caindo (`queda_*`, relógio parado) |
| `vazamentos_escritorio.gd` | Procura decoração invadindo a pista: vértices das malhas (fora pista, muretas, zebras, rampas, caixas, moedas, turbos e obstáculos) entre as muretas e até 7 m acima do piso. Só as rampas de pulo devem aparecer |
| `fotos_escritorio.gd` | Fotos da tela de pistas no desktop (vista de cima sem o forro e a largada) |

Os probes rodam de `_probe/` e com o `tools/aquario/rodar.sh` (janela de verdade, sem som,
guardando as opções e os recordes).

## Uso

```sh
cd tools/escritorio
python3 -I tracado_escritorio.py /tmp/ak/tracado.png
python3 -I cena_escritorio.py ../../scenes/tracks/escritorio_ativos.tscn /tmp/ak/tracado.png.json
cd ../..
cp tools/escritorio/sonda_escritorio.gd _probe/zz_escritorio.gd
tools/aquario/rodar.sh zz_escritorio.gd /tmp/ak/sonda.log 400 out=/tmp/ak laps=1
# Só números (sem janela; com a tela do computador apagada a janela cai para 1 fps):
godot --headless --audio-driver Dummy --path . -s res://_probe/zz_escritorio.gd -- shots=0 views=0 laps=2 cls=0
cp tools/escritorio/vazamentos_escritorio.gd _probe/zz_vazamentos.gd
godot --headless --audio-driver Dummy --path . -s res://_probe/zz_vazamentos.gd | grep -E "MESH|TOTAL"
cp tools/escritorio/fotos_escritorio.gd _probe/zz_escritorio_fotos.gd
RES=1920x1080 tools/aquario/rodar.sh zz_escritorio_fotos.gd /tmp/ak/fotos.log 100 out=/tmp/ak/p/p fog=0.3 yaw=20 pitch=50
python3 -I tools/track_shots/make_images.py /tmp/ak/p/p assets/pistas
```

## Números de 2026-12-02

Volta de 1856 m, raio mínimo 43 m, traçado todo no chão. As pontes levantam a pista:
`papelao` (10 m, rampa de 90 m, de 0,4153 a 0,4746) e `mesa` (18,75 m, de 0,4995 a 0,619,
rampa de 5 m escondida nos vãos). Na borda do papelão (0,4746) a rampa de asa-delta
(turbo, `glide_launch` 24 m/s, vão de 48 m) leva o kart até o tampo; a mesa passa por cima
da reta de largada (0,071) e termina na beirada (0,619): vão de 10 m sem rampa
(`kicker` desligado) e o kart cai na pista do chão. Coisas caindo da mesa em 0,215 (mesa à
direita) e 0,745 (mesa à esquerda).

| Cilindrada | Volta | Voo até a mesa | Queda da beirada | Resgates |
| --- | --- | --- | --- | --- |
| 50cc | 82 s | 65–67 m (pousa em 0,51) | 19–25 m | 0 |
| 100cc | 66 s | 68–77 m | 32 m | 0 |
| 150cc | 60 s | 84–85 m | 36 m | 0 |

## Cuidados

- O carpete é plano e tem colisão (`Track.office_track`): nada de altura nos pontos do
  traçado — suba a pista com pontes. Em cima da mesa a pista é invisível (só colisão).
- A bancada só põe pés e painéis onde não há pista no chão embaixo (`_floor_distance`);
  mexeu no cruzamento? Olhe a vista `bancada_cruzamento`.
- Toda a decoração desvia da pista: rode `vazamentos_escritorio.gd` (só as rampas devem
  aparecer).
- Mudou o traçado ou a decoração? Refaça as fotos da tela de pistas (acima).
