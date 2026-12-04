# Chantier 01 : Carte et monde

**Périmètre** : Génération de la carte, relief, eau, biomes, sentiers, ponts, bords, rendu du sol, décor, ambiance (vent, eau), jour, nuit et saisons.

**Label GitHub** : `chantier:01-carte-monde` (tâches de dev : label `dev` en plus ; tests : label `test`)

## Fichiers principaux

- `scripts/world/map_gen.gd`
- `scripts/world/biome_map.gd`
- `shaders/ground_structured.gdshader`
- `scripts/world/decor_chunk.gd`
- `scripts/world/ambience.gd`
- `scripts/world/clock.gd`
- `data/eras/trias.json`
- `data/clock.json`

## Fait

- Carte du Trias 33 280 x 24 960 px générée depuis une graine, enregistrée avec le monde (MapGen.VERSION 2).
- Deux mers, deux rivières, gués, ponts sur pilotis, relief sur 3 niveaux, falaises organiques, rampes, mares.
- Biomes : plaine aride, forêt, berges, plage. Bande de forêt infranchissable aux bords.
- Vent, végétation qui plie, eau vivante, poissons, éclaboussures.
- Journée de 20 min, saisons sèche et humide, pluie, obscurité et lumières.

## À faire

- [ ] Vérifier si les conifères au bout des ponts gênent le passage (cartes PNT2, PNT4) et les écarter si besoin.
- [ ] Raccourcir la création d'un monde (environ 24 s aujourd'hui).
- [ ] Vérifier le relief sous la bande de forêt du bord (faces de falaise visibles entre les arbres ?).
- [ ] Repères visuels pour s'orienter sur une carte aussi grande (points de vue, lieux remarquables).

## Questions de conception ouvertes

- Faut-il des lieux remarquables uniques (grotte, volcan, cimetière de fossiles) pour rythmer l'exploration ?
- Biomes supplémentaires au Trias (marais, désert de sable) ou on garde les quatre ?

## Tests en jeu liés

Kanban « Tests manuels », labels : `test:carte`, `test:ambiance`, `test:ponts`, `test:grande-carte`, `test:temps`.

## Décisions

_Aucune décision enregistrée dans ce chantier pour l'instant. Noter ici chaque choix validé par Mido, avec sa date._

## Démarrer une conversation sur ce chantier

Dans le projet claude.ai « projet de jeu vidéo », nouvelle conversation, premier message :

```
Chantier 01 : Carte et monde.
Lis claude/chantiers/00_feuille_de_route.md et claude/chantiers/01_carte-monde.md,
puis claude/etat_des_lieux.md et claude/passation.md.
On ne travaille que sur ce chantier. Commence par me proposer la prochaine tâche.
```
