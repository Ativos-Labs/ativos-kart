#!/bin/bash
# Roda um probe do desktop (tools/aquario/*.gd copiado para _probe/) numa janela RES (1280x720), sem som,
# guardando e devolvendo as opções e os recordes do jogo instalado.
#   tools/aquario/rodar.sh <probe.gd> <log> [timeout_s] [args do probe...]
set -u
UD="${XDG_DATA_HOME:-$HOME/.local/share}/godot/app_userdata/Ativos Kart"
PROBE=$1; LOG=$2; TO=${3:-600}; RES=${RES:-1280x720}; shift 3
B=$(mktemp -d)
cp "$UD/opcoes.cfg" "$B/opcoes.cfg" 2>/dev/null
cp "$UD/recordes.cfg" "$B/recordes.cfg" 2>/dev/null
restore() {
	if [ -f "$B/opcoes.cfg" ]; then cp "$B/opcoes.cfg" "$UD/opcoes.cfg"; else rm -f "$UD/opcoes.cfg"; fi
	if [ -f "$B/recordes.cfg" ]; then cp "$B/recordes.cfg" "$UD/recordes.cfg"; else rm -f "$UD/recordes.cfg"; fi
	rm -rf "$B"
}
trap restore EXIT
mkdir -p "$UD"
printf '[audio]\n\nMaster=0.0\nEfeitos=0.0\nMusica=0.0\n\n[tela]\n\ntela_cheia=false\nresolucao="'"$RES"'"\n\n[graficos]\n\nmostrar_fps=false\ncenario=1\nsombras=2\nefeitos=2\nantisserrilhado=3\nresolucao_3d=0.0\n' > "$UD/opcoes.cfg"
cd "$(dirname "$0")/../.."
timeout $TO ${GODOT:-godot} --audio-driver Dummy --resolution $RES --path . -s "res://_probe/$PROBE" -- "$@" > "$LOG" 2>&1
