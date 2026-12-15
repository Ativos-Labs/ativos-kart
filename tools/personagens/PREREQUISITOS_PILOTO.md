# Pré-requisitos de um piloto (proporção humana)

Vale para um personagem novo no padrão do Jarbas, do Henrique e do Ulysses: gente em
metros, esqueleto estilo Mixamo, cotovelos, textura. O Celerino não entra aqui (folha,
braço elástico, outro esqueleto, `standard_fit` desligado). Rosto por shape keys (o
Rafael, o Henrique e o Padela) e piloto **sem rosto animado** (a Marília, veja "Piloto sem rosto")
são variantes; o caminho normal é rosto por osso.

O jogo não lê `.blend`. O Blender exporta um GLB de trabalho; um script gera o GLB que
o Godot carrega. Não copie o export do Blender por cima de
`assets/models/personagens/<nome>.glb`.

## Onde cada arquivo fica

| Arquivo | Onde | Quem grava |
|---|---|---|
| `<nome>.blend` | Fora do repositório do jogo | Blender. Não coloque em `res://`: o Godot importaria. |
| `tools/personagens/originais/<nome>-piloto.glb` | Pasta ignorada pelo Godot (`.gdignore`) | Export do Blender. É a entrada. |
| `assets/models/personagens/<nome>.glb` | Projeto | `build_personagem.py` |
| `assets/models/personagens/<nome>_atlas.png` | Projeto | Extraído no import do Godot |
| `assets/models/personagens/<nome>_animacoes.res` | Projeto | `gerar_animacoes.gd` |
| `data/personagens/<nome>.tres` | Projeto | `CharacterData` (duplique o do Jarbas) |
| `data/personagens/<nome>_esqueleto.tres` | Projeto | `CharacterSkeleton` (duplique o do Jarbas) |

Um `.glb` solto em qualquer pasta que o Godot importe entra no export do jogo. O
original fica em `originais/`.

## Modelo

- Unidades em **metros**. Altura final por volta de **1,03–1,06 m** (Jarbas 1,03,
  Henrique 1,06, Ulysses 1,03). O jogo coloca o piloto em **escala 1** em todo kart.
  Corpo mais alto ou mais baixo não é compensado por `kart_scale`.
- **Origem entre os pés**, pés em Y = 0. Essa origem é a origem do piloto no veículo.
- **Frente em +Z** (convenção glTF / Godot). Esquerda do personagem = **+X**.
- **Pose T** de repouso, palmas para baixo. A transferência de gestos do Celerino
  assume essa pose. Na pose T a palma do Celerino olha para a frente; a do piloto, para
  baixo. O gerador corrige isso nos gestos (25% do giro no braço, 75% no antebraço,
  100% na mão).
- Um esqueleto, no máximo 4 influências por vértice. Malhas com peso nesse esqueleto.
- Texturas em imagem (o passo 1 junta tudo num atlas de **2048×2048**). Mapas de
  normal, metal e rugosidade são descartados: o shader do piloto não usa. Partes de
  cor lisa (olhos, boca, luvas, pálpebras) podem ser material sem textura; viram um
  quadradinho branco no atlas e mantêm a cor.
- Logos com transparência (`BLEND` ou `MASK`): o UV da logo fica em [0, 1] e o
  material vira recorte (alpha scissor, corte 0,5). Sem isso a logo sai com um
  retângulo em volta.
- Pode exportar o volante e o guidão de referência e os controles do rig. O passo 1
  apaga os nós `Ref_Volante_Kart`, `Ref_Guidao_Moto`, `WGT_Circulo` e `WGT_Olhar_Alvo`,
  as cores de vértice (`COLOR_*`) e o segundo UV (`TEXCOORD_1`).

## Esqueleto

Nomes Mixamo **sem** o prefixo `mixamorig:` (o passo 1 tira o prefixo se ele vier).
Os dois lados usam `Left` / `Right`, não `.L` / `.R`, exceto os ossos de rosto.

| Grupo | Ossos |
|---|---|
| Raiz | `Raiz`, pai de `Hips`. Fica no arquivo mesmo sem peso: na `POSE_Kart` é ela que desce o corpo até o assento (~0,19 m). O jogo não anima a raiz; o gerador passa esse deslocamento para o quadril. **Opcional:** o Padela veio sem `Raiz`, com `Hips` como raiz do esqueleto e o deslocamento já nas trilhas do quadril; também funciona. |
| Quadril e coluna | `Hips`, `Spine`, `Spine1`, `Spine2`, `Neck`, `Head` |
| Clavículas | `LeftShoulder`, `RightShoulder` |
| Braços | `LeftArm`, `LeftForeArm`, `LeftHand` e o lado `Right` |
| Dedos | `LeftHandIndex1..3`, `Middle`, `Ring`, `Pinky`, `Thumb` (e `Right`). Três falanges. O anelar existe; na transferência de gestos ele segue o médio, porque o Celerino não tem anelar. |
| Pernas | `LeftUpLeg`, `LeftLeg`, `LeftFoot`, `LeftToeBase` e o lado `Right` |
| Olhos | `Olho.L`, `Olho.R` |
| Pálpebras | `Palpebra_Sup.L/R`, `Palpebra_Inf.L/R` |
| Sobrancelhas | `Sobrancelha_Int.L/R`, `Sobrancelha_Ext.L/R` |
| Boca | `Canto_Boca.L/R`, `Labio_Sup`, `Labio_Inf`, `Mandibula` |

Ossos sem peso (IK, polos, alvos de olhar, pontas de dedo e de pé) saem no passo 1.
A `Raiz` é a exceção e permanece.

Auxiliares de dobra, se o rig tiver: `Quadril_Meio.L/R` seguem 50% do giro da coxa.
No esqueleto do Ulysses também existem `Cotovelo_Meio` e `Joelho_Meio` (50% do
antebraço e da canela). No Blender isso é Copy Rotation; o GLB não leva a restrição.
Liste-os em `follow_bones` do `CharacterSkeleton` com `follow_share` 0,5. Sem esses
ossos, não crie o par.

Repouso sem escala no osso (escala 1). Escala no rest gera aviso no gerador de gestos
e entorta o IK.

## Animações que o Blender entrega

Dez clipes, feitos **neste** personagem (não copiados de outro piloto). Poses paradas
podem ser um quadro. Os nomes são exatamente estes:

| Clipe | O que é |
|---|---|
| `POSE_Kart` | Sentado no kart, corpo todo. A `Raiz` desce até o assento. Mãos fechadas no aro de referência (abaixo). Vira `drive_kart`. |
| `POSE_Moto` | Sentado na moto. A `Raiz` fica no lugar. Vira `drive_moto`. |
| `ANIM_Piscar` | Pálpebras abrem, fecham e abrem. Vira `blink`. |
| `EXP_Neutro` | Rosto neutro. |
| `EXP_Alegria` | Sorriso de boca aberta. Vira `face_happy`. Com a mandíbula do neutro vira `face_smiling`. |
| `EXP_Surpresa` | Surpresa. Vira `face_surprised`. |
| `EXP_Raiva` | Raiva. Vira `face_angry`. |
| `EXP_Tristeza` | Vira `face_confused` e `face_sad`. |
| `EXP_Olhos_Fechados` | Vira `face_eepy` e `face_sleeping`. |
| `EXP_Boca_Aberta` | Boca aberta. Somada à surpresa vira `face_screaming`. |

Essas expressões animam só os ossos de rosto da tabela acima. `POSE_Kart` e
`POSE_Moto` animam o corpo; o gerador tira o rosto delas.

O gerador ainda fabrica, a partir do Celerino e de curvas próprias: `idle`,
`idle_stand`, `gesture_*` de braço, `hand_*`, `eyes_look_*` e `body_lean` /
`body_bend` / `body_twist`. Não é preciso animar isso no Blender, desde que os nomes
de osso e a pose T estejam certos.

Durante a corrida o jogo chama, entre outras, `face_happy`, `face_surprised`,
`face_angry`, `gesture_cheer` e `gesture_point`. Essas saem do passo 2; se o clipe
de origem (`EXP_*`) faltar, o passo 2 quebra.

## Piloto sem rosto (Marília)

Um modelo sem ossos de rosto nem de olho, sem shape keys e sem as animações `EXP_*` e
`ANIM_Piscar` entra no jogo sem rosto animado. O que o Blender entrega é só o corpo: o
esqueleto da tabela acima (sem as linhas de olhos, pálpebras, sobrancelhas e boca) e as
duas poses, `POSE_Kart` e `POSE_Moto`. O rosto fica pintado na textura. Registre assim:

- `build_personagem.py`: `"<nome>": {"src": "<nome>-piloto.glb"}`, sem opções;
- `gerar_animacoes.gd`: `"no_face": true` e `"gestos": []` (ou os gestos que existirem). A
  biblioteca sai sem `face_*`, `blink` e `eyes_*`;
- `<nome>_esqueleto.tres`: `face`, `eyes` e `lids` vazios, sem `corrective_shapes`. É isso
  (`face` vazio) que faz o `CharacterRig` ignorar expressão, olhar e piscada sem avisar;
- sem `pick_gesture`, a seleção usa `gesture_cheer`.

A pegada das mãos continua valendo (`medir_pegada.gd`).

## Encaixe no kart

`standard_fit = true`. O `KartVisual` põe o modelo em escala 1 em
`KartData.driver_origin()` e gira 180° (o kart olha para −Z). `kart_scale`,
`seat_height` e `seat_forward` não valem.

A pose faz o resto. Os veículos já estão escalados para o assento e o volante
caírem onde a `POSE_Kart` espera. `fit_seat` fica desligado.

Volante de referência (o mesmo aro em todos os pilotos):

- diâmetro **0,217 m** na linha de pega
- inclinado **59°**
- mãos a **70°** do topo
- pegas em **(±0,102; 0,339; 0,215)** no espaço do piloto

A pegada gravada no esqueleto é o ponto da barra **dentro da mão fechada** da
`POSE_Kart` e a direção dela para o lado do polegar, no espaço do osso da mão
(`grip_point`, `grip_axis`). A mão direita é o espelho em X, salvo pose assimétrica
(o Henrique e a Marília): aí preencha `grip_point_right` e `grip_axis_right`. Meça de novo
em cada piloto; não copie o número do Jarbas. O `tools/personagens/medir_pegada.gd` faz a
conta e imprime as linhas do `.tres`:

```sh
Godot --headless --path . -s res://tools/personagens/medir_pegada.gd -- <nome>
```

No jogo, com cotovelo (`bend_elbows = true`):

- as mãos seguem o volante por IK; o cotovelo aponta para fora e para baixo
  (`elbow_pole` ≈ `(0,8; −0,6; 0)`);
- volante baixo (Cometa, Bugre): o tronco inclina até `max_reach_lean` 0,4 (cerca de
  12°) antes de esticar o braço. No Kart Padrão, no Kart de Treino e no Bólido os
  cotovelos já dobram e ele não inclina;
- capô baixo ou moto: as pernas vão por IK até `foot_point` do kart. Na moto o joelho
  abre para fora (`bike_knee_spread` 0,35) para não entrar no tanque.

Conferência no Kart Padrão (valores dos pilotos atuais, para o novo ficar na mesma
faixa): topo da cabeça **~0,84 m** acima da origem do piloto, erro de IK das mãos
**0 cm**, punho a **~6–9 cm** da pega, joelho interno **~113–119°**. O script
`poses_nos_karts.gd` exige erro de IK 0 em todos os veículos.

## O que registrar no projeto

1. Exportar para `tools/personagens/originais/<nome>-piloto.glb`.
2. Incluir o nome em `CHARACTERS` de `tools/personagens/build_personagem.py`
   (`"src": "<nome>-piloto.glb"`).
3. Incluir o nome em `CHARACTERS` de `tools/personagens/gerar_animacoes.gd`
   (`model`, `out` `…/<nome>_animacoes.res`, e `gestos` se houver gesto próprio).
4. Rodar:

```sh
python tools/personagens/build_personagem.py <nome>
Godot --headless --path . --import
Godot --headless --path . -s res://tools/personagens/gerar_animacoes.gd -- <nome>
```

5. No primeiro import, copiar de `henrique_atlas.png.import` as opções
   `compress/mode=2` e `detect_3d/compress_to=0` para o `.import` do atlas novo e
   importar de novo. Sem isso o atlas entra sem compressão de VRAM.
6. Duplicar `data/personagens/jarbas.tres` e `jarbas_esqueleto.tres`. Apontar
   `model_scene` para o GLB gerado e `animations` para `<nome>_animacoes.res`.
   Ligar `standard_fit`. Recalcular `grip_point` e `grip_axis`.
7. Retrato: `portrait_scale` 2,6 e `showcase_scale` 1,85, como os outros. Ajustar
   `portrait_offset` em Y até os olhos ficarem na mesma altura da grade (Jarbas
   −0,80, Henrique −0,86, Ulysses −0,75).
8. `tint_reference`: o matiz do macacão (ou da peça que muda de cor). Só os pontos
   da textura com matiz parecida são recoloridos; a pele fica.
9. Acrescentar o `.tres` na lista `characters` de `scripts/game_state.gd`. A grade
   tem 8 vagas (`character_slots`).

Gesto ao ser escolhido: `pick_gesture` e `pick_face` no `.tres`. Vazio usa
`gesture_cheer` e `face_surprised`. Um gesto novo é coreografado em
`tools/personagens/gestos_escolha.gd` e listado em `gestos` do passo 2. Sem gesto
próprio, o piloto já comemora com os braços.

Conferir o encaixe:

```sh
Godot --headless --path . -s res://tools/personagens/poses_nos_karts.gd -- /tmp/poses <nome>
```

O passo a passo das ferramentas (atlas, shape keys, gestos, objetos na mão) está em
`tools/personagens/README.md`.
