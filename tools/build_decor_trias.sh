#!/usr/bin/env bash
# Rebuilds assets/decor from the chosen ComfyUI originals (see tools/comfy_decor.md).
# Usage: tools/build_decor_trias.sh DOSSIER_DES_ORIGINAUX
set -eu
S="$1"; O="$(dirname "$0")/../assets/decor"; P="python3 $(dirname "$0")/pixelize.py"
$P sprite "$S/arbre_00001_.png"   "$O/arbre.png"   --height 40 --colors 12
$P sprite "$S/rocher_00004_.png"  "$O/rocher.png"  --height 16 --colors 8
$P sprite "$S/buisson_00003_.png" "$O/buisson.png" --height 18 --colors 8 --bg 220
$P sprite "$S/fougere_00003_.png" "$O/fougere.png" --height 16 --colors 8 --bg 220 --light 1.35
$P sprite "$S/prele2_00001_.png"  "$O/prele.png"   --height 24 --colors 6 --bg 230 --alpha 0.25 --no-outline
$P sprite "$S/cycas_00002_.png"   "$O/cycas.png"   --height 18 --colors 10 --bg 220
$P ground "$S/sol_plaine_aride_00001_.png"   "$O/sol_plaine_aride.png"   --contrast 0.7 --sat 0.6 --light 1.05 --tint 158,112,78,0.4
$P ground "$S/sol_foret_fougeres_00002_.png" "$O/sol_foret_fougeres.png" --contrast 0.6 --sat 0.8 --light 1.15
$P ground "$S/sol_berges_00002_.png"         "$O/sol_berges.png"         --contrast 0.65 --sat 0.75 --light 1.1
echo "décors reconstruits dans $O"
