# Décors : de ComfyUI au jeu

Recette utilisée pour les décors du Trias (2 décembre 2026). Elle tourne dans un onglet du navigateur ouvert sur ComfyUI (`http://127.0.0.1:8188`), en JavaScript.

## Génération

- Modèle : FLUX.2 klein base 4B + LoRA pixel art (`pytorch_lora_weights.safetensors`, force 0.8), encodeur `qwen_3_4b` (type flux2).
- 1024 × 1024, 24 pas, CFG 4, sampler euler, Flux2Scheduler. Lots de 4 images.
- Objets : description + « isolated on plain white background, pixel art game asset, three-quarter top-down view like a 2D survival game, 16-bit style, realistic muted natural colors, single object centered ».
- Sols : description + « seamless ground texture seen directly from above, flat top-down orthographic, uniform lighting, no objects ». Négatif : perspective, horizon, sky, objects.

## Réduction en pixel art

Script : `tools/pixelize.py` (Python, Pillow + numpy). `tools/build_decor_trias.sh <dossier des originaux>` refait tout le lot du Trias. La fougère est éclaircie (`--light 1.35`) pour ressortir sur le sol de forêt.

Objets :
1. fond blanc retiré par remplissage depuis les bords (seuil 220 à 235) ;
2. recadrage sur l'objet ;
3. réduction par moyenne à la hauteur voulue (alpha gardé au-dessus de 0,5 ; 0,25 pour les tiges fines) ;
4. palette réduite par k-means (6 à 12 couleurs) ;
5. pixels isolés retirés, contour sombre de 1 px.

Hauteurs : arbre 40, rocher 16, buisson 18, fougère 16, prêle 24, cycas 18.

Sols :
1. crop 512 × 512 du coin haut gauche ;
2. raccord : mélange avec la même image décalée d'une demi-taille, poids nul aux bords ;
3. réduction à 96 × 96 ;
4. contraste et saturation baissés (0,6 à 0,7), palette 8 couleurs.

## Choix retenus (graine)

| Fichier | Graine | Image du lot |
| --- | --- | --- |
| arbre | 21 | 1 |
| rocher | 21 | 4 |
| buisson | 21 | 3 |
| fougere | 21 | 3 |
| prele | 44 (prompt « reed stems ») | 1 |
| cycas | 21 | 2 |
| sol_plaine_aride | 31 | 1 (puis teinte rapprochée de l'ocre) |
| sol_foret_fougeres | 31 | 2 |
| sol_berges | 31 | 2 |

## Dans le jeu

- `assets/decor/<ressource>.png` : dessiné à la place de la forme provisoire, pieds sur la position de la ressource.
- `assets/decor/sol_<biome>.png` : texture répétée du biome (shader `shaders/ground.gdshader`). S'il manque un sol pour une ère, on garde les couleurs unies.
