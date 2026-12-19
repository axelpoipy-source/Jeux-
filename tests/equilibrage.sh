#!/bin/sh
# Joueur automatique d'équilibrage (tests/joueur_auto.gd) : une partie par graine, en parallèle,
# puis un rapport commun (rapport.md + un JSON par graine) dans le dossier de sortie.
# Usage : GODOT=/chemin/godot tests/equilibrage.sh [graines] [minutes] [sortie] [parallèle]
#   ex. tests/equilibrage.sh "1 2 3 4" 90 /tmp/equilibrage 4
GODOT="${GODOT:-godot}"
GRAINES="${1:-1 2 3 4}"
MINUTES="${2:-60}"
SORTIE="${3:-$(pwd)/equilibrage}"
PAR="${4:-$(nproc 2>/dev/null || echo 2)}"
cd "$(dirname "$0")/.." || exit 1
mkdir -p "$SORTIE"
rm -f "$SORTIE"/graine_*.json
$GODOT --headless --path . --import >/dev/null 2>&1
lancer() {
	timeout $((MINUTES * 20 + 600)) $GODOT --headless --fixed-fps 10 --path . -s tests/joueur_auto.gd -- \
		graines="$1" minutes="$MINUTES" sortie="$SORTIE" </dev/null 2>&1 | grep -E "^graine|SCRIPT ERROR" | head -20
}
en_cours=0
for g in $GRAINES; do
	lancer "$g" &
	en_cours=$((en_cours + 1))
	if [ "$en_cours" -ge "$PAR" ]; then
		wait
		en_cours=0
	fi
done
wait
$GODOT --headless --path . -s tests/joueur_auto.gd -- rapport=1 sortie="$SORTIE" </dev/null 2>&1 | grep -E "^rapport|SCRIPT ERROR"
