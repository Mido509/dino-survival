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

La liste des tâches vit dans les issues GitHub, pas ici. Une issue fermée = fait.

- [Tâches de dev du chantier](https://github.com/Mido509/dino-survival/issues?q=is%3Aopen%20label%3A%22chantier%3A01-carte-monde%22%20label%3Adev)
- [Tout le chantier (dev, décisions, tests)](https://github.com/Mido509/dino-survival/issues?q=is%3Aopen%20label%3A%22chantier%3A01-carte-monde%22)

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
