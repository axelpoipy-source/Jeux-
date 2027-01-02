#!/bin/sh
# Exporte la version d'essai 3D, coupée en morceaux : sh outils/exporter_essai.sh dossier (neuf). Le préréglage revient comme avant.
cd "$(dirname "$0")/.." && mkdir -p "$1" && cp export_presets.cfg /tmp/prereglages.cfg
python3 - <<'P'
import re
s = open('export_presets.cfg').read(); i = s.index('[preset.2]')
t = s[i:].replace('custom_features=""', 'custom_features="essai3d"', 1)
t = re.sub(r'include_filter="([^"]*)"', r'include_filter="\1,*.lisse"', t, count=1)      # les images lisses ne sont pas des ressources
open('export_presets.cfg', 'w').write(s[:i] + t)
P
godot --headless --path . --export-release Web "$1/index.html" > /tmp/export.log 2>&1
cp /tmp/prereglages.cfg export_presets.cfg
# le même contenu, serré plus fort (30 Mo de moins à télécharger) ; sans l'outil, l'essai se publie quand même
python3 -c "import zstandard, PIL" 2>/dev/null || pip install -q zstandard pillow
python3 outils/tasser_essai.py "$1/index.pck" || echo "non tassé"
python3 outils/couper_essai.py "$1"
