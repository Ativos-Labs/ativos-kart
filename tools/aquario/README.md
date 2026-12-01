# Aquário Ativos (fundo do mar)

| Arquivo | Para que serve |
| --- | --- |
| `tracado_aquario.py` | Pontos de controle do traçado (o oito com o elevado por cima da reta) → `Curve3D` (`tools/pistas/tracado.py`); vista de cima colorida pela altura, raio mínimo, rampas e o cruzamento |
| `cena_aquario.py` | Gera `scenes/tracks/aquario_ativos.tscn` inteira a partir da curva: elevado, rampas, câmaras abertas, curvas inclinadas (com o parafuso), caixas, moedas, turbos, cidades, céu e sol |
| `sonda_aquario.gd` | Sonda de corrida no desktop (janela de verdade): J1 no piloto automático com os 7 adversários; imprime entradas/saídas da água, pulos (tempo no ar, distância, altura), voltas e resgates; tira fotos da câmera de corrida nas frações pedidas e, no fim, vistas paradas (aérea, cruzamento, cúpula, comporta, queda, cidades, parafuso) |
| `fotos_aquario.gd` | Fotos da tela de pistas no desktop (mesmo enquadramento do `tools/track_shots`, que usa a build web) |
| `rodar.sh` | Roda um desses probes numa janela `RES` (1280x720), sem som, guardando e devolvendo as opções e os recordes do jogo |

## Uso

```sh
cd tools/aquario
python3 -I tracado_aquario.py /tmp/ak/tracado.png
python3 -I cena_aquario.py ../../scenes/tracks/aquario_ativos.tscn /tmp/ak/tracado.png.json
cd ../..
cp tools/aquario/sonda_aquario.gd _probe/zz_aquario.gd
tools/aquario/rodar.sh zz_aquario.gd /tmp/ak/sonda.log 400 out=/tmp/ak laps=1          # fotos + 1 volta (100cc)
tools/aquario/rodar.sh zz_aquario.gd /tmp/ak/150.log 400 shots=0 views=0 laps=3 cls=2  # só números, 3x mais rápido
cp tools/aquario/fotos_aquario.gd _probe/zz_aquario_fotos.gd
RES=1920x1080 tools/aquario/rodar.sh zz_aquario_fotos.gd /tmp/ak/fotos.log 120 out=/tmp/ak/p fog=0.05
python3 -I tools/track_shots/make_images.py /tmp/ak/p assets/pistas
```

Os probes rodam de `_probe/` (o Godot não enxerga `tools/`). Com `shots=0` o jogo roda 3×
mais rápido: os tempos no ar que a sonda imprime saem 3× maiores (o resto não muda).

## Números de 2026-11-30

Volta de 2200 m, raio mínimo 52 m, `water_level` 55. O elevado (`TrackBridge` PILARES,
altura 0, 0,37–0,775) passa 19 m acima da reta de largada (0,054 ↔ 0,61). Câmaras abertas:
fossa 0,148–0,238 (rampa em 0,19) e abismo 0,745–0,83 (rampa com turbo em 0,756, no alto da
descida de y 17 até o fundo) e, mais tarde, a do cruzamento 0,575–0,655 no elevado (rampa
com turbo em 0,59: o pulo voa por cima da reta de largada, 19 m abaixo, e passa pela argola
em 0,601, centro 12 m acima da pista, raio 10,5).

Os três saltos têm **buraco** depois da borda e rampa de pouso do outro lado
(`TrackRamp.gap`): fossa 24 m (com fenda cavada no chão), cruzamento 40 m (o elevado é cortado
em duas pontes, 0,37–0,59 e 0,606–0,756, e o buraco mostra a reta de largada lá embaixo) e
abismo 36 m (fenda cavada; o elevado termina na borda). Volta de teste (100cc): fossa 45 m,
cruzamento 90–95 m, abismo 101 m, nenhum resgate. Com vão, todo kart decola com 105% da
velocidade máxima, então o pulo mais curto (50cc, batido antes da rampa) ainda passa do
buraco.

| Classe | Voltas do J1 | Pulo da fossa | Pulo do abismo | Resgates |
| --- | --- | --- | --- | --- |
| 50cc | ~100 s | 26–51 m | 81–82 m (2,6 s no ar, 7 m de altura) | 0 |
| 100cc | 77–82 s | 64–67 m | 101–105 m (2,7 s, 8 m) | 0 |
| 150cc | 64–67 s | 68–89 m | 80–119 m (até 2,7 s) | 0 |

## Cuidados

- O túnel de vidro não tem colisão: só a pista, as muretas e (nas câmaras) as paredes
  invisíveis altas. Nada de rampa dentro do túnel — o kart atravessaria o teto.
- O pulo da câmara precisa cair dentro dela no 150cc (o kart que passa da comporta voando
  volta à gravidade normal). Mudou rampa ou câmara? Rode a sonda no 150cc.
- A ponte tem que começar dentro do buraco (ou antes dele): uma amostra sólida entre o fim
  do vão e o começo da ponte, lá no alto, faz o chão subir num paredão de 19 m até ela.
- Pilares de ponte numa curva inclinada atravessavam a pista: no aquário a coluna do lado
  que sobe some (`TrackBridgeBuilder._build_piers`). As paredes embaixo das curvas
  inclinadas também somem (o casco do túnel fecha).
- Raios de sol são aditivos e sem névoa (`fog_disabled`): de longe eles continuam acesos,
  então ficam a no máximo ~110 m da pista.
- Mudou o traçado ou o cenário? Refaça as fotos da tela de pistas (acima).
- Não rode o `rodar.sh` dentro de outro `timeout`: se o script for morto antes do jogo
  fechar, ele devolve as opções, mas o jogo ainda aberto salva as de teste por cima (volume
  zero, janela 1280x720).
