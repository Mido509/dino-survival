# Retro Diffusion

`retro_diffusion_proxy.py` va dans `ComfyUI/custom_nodes`. La clé API est lue dans un `.env`
(`RD_API_KEY=...`) à la racine de ComfyUI ; elle ne quitte pas la machine. Le relais ajoute
`POST /rd/generate` et `POST /rd/cost` au serveur ComfyUI ; les images arrivent dans `output/retro_diffusion/`.

## Sols du Trias (3 décembre 2026)

1. Une tuile de référence par terrain (`rd_tile__single_tile`, 32 px, raccordable) : forêt, terre, berges, eau, sentier.
2. Un tileset par paire, construit sur ces références (`rd_tile__tileset_advanced`, `input_image` = terrain du dessus,
   `extra_input_image` = terrain du dessous) : berges/eau, sentier/berges, terre/sentier, forêt/sentier,
   terre/berges, forêt/berges, forêt/terre, sentier/eau.
3. Les 8 tilesets sont empilés dans `assets/tiles/trias_atlas.png`. Chacun fait 4 x 5 tuiles de 32 px ;
   `trias_atlas.json` donne la position de chaque tuile selon ses 4 coins (haut gauche, haut droit, bas gauche, bas droit ;
   1 = terrain du dessus). La disposition est la même pour tous les tilesets Retro Diffusion.
4. Le jeu pose les tuiles en grille double (`BiomeMap.dual_tile_image`) : une tuile par coin de cellule, choisie
   d'après les 4 cellules autour. Ordre de superposition : eau, berges, sentier, terre, forêt.

Coût de la séance : environ 2,30 $ d'usage du forfait (prix affichés par l'API), aucun dépassement facturé.
