# Chantier 05 : Survie, artisanat, combat et déplacements

**Périmètre** : Ressources, récolte, recettes, postes d'artisanat, armes, combat du joueur, apprivoisement au breuvage, course.

**Label GitHub** : `chantier:05-survie-craft-combat` (tâches de dev : label `dev` en plus ; tests : label `test`)

## Fichiers principaux

- `scripts/player/player.gd`
- `scripts/combat/`
- `data/items.json`
- `data/recipes.json`
- `scripts/components/capture_component.gd`

## Fait

- Récolte : bois, pierre, fibre, plantes, viande, charbon. 38 objets, 19 recettes, établi, table d'alchimie, four.
- Armes : poing, gourdin (n'achève pas), lance, épée, arc et flèches.
- Breuvages : herbivores sans combat, carnivores affaiblis d'abord. Un sauvage mis K.O. meurt.
- Course avec endurance, ancre de retour.

## À faire

La liste des tâches vit dans les issues GitHub, pas ici. Une issue fermée = fait.

- [Tâches de dev du chantier](https://github.com/Mido509/dino-survival/issues?q=is%3Aopen%20label%3A%22chantier%3A05-survie-craft-combat%22%20label%3Adev)
- [Tout le chantier (dev, décisions, tests)](https://github.com/Mido509/dino-survival/issues?q=is%3Aopen%20label%3A%22chantier%3A05-survie-craft-combat%22)

## Questions de conception ouvertes

- Faim, soif, température : oui ou non ?
- Combien de paliers d'armes et d'outils par ère ?

## Tests en jeu liés

Kanban « Tests manuels », labels : `test:recolte`, `test:combat`, `test:deplacements`.

## Décisions

_Aucune décision enregistrée dans ce chantier pour l'instant. Noter ici chaque choix validé par Mido, avec sa date._

## Démarrer une conversation sur ce chantier

Dans le projet claude.ai « projet de jeu vidéo », nouvelle conversation, premier message :

```
Chantier 05 : Survie, artisanat, combat et déplacements.
Lis claude/chantiers/00_feuille_de_route.md et claude/chantiers/05_survie-craft-combat.md,
puis claude/etat_des_lieux.md et claude/passation.md.
On ne travaille que sur ce chantier. Commence par me proposer la prochaine tâche.
```
