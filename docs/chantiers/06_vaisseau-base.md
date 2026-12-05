# Chantier 06 : Vaisseau et base

**Périmètre** : Vaisseau (énergie, champ de force, soute, labo, saut temporel), constructions (palissades, portails, postes de travail), pierres de passage.

**Label GitHub** : `chantier:06-vaisseau-base` (tâches de dev : label `dev` en plus ; tests : label `test`)

## Fichiers principaux

- `scripts/world/world.gd (champ, soute, postes, pierres)`
- `scripts/world/waystone.gd`
- `data/ship.json`
- `data/structures.json`
- `data/work.json`

## Fait

- Énergie au charbon, champ de force sur 4 niveaux, zone sûre.
- Soute, balise de renvoi, stase des dinos.
- Palissades, portails, enclos, démontage. Postes de travail : les dinos produisent, même en ton absence.
- Pierres de passage aux villages et à l'arène. Saut vers l'ère suivante voté par le groupe.

## À faire

La liste des tâches vit dans les issues GitHub, pas ici. Une issue fermée = fait.

- [Tâches de dev du chantier](https://github.com/Mido509/dino-survival/issues?q=is%3Aopen%20label%3A%22chantier%3A06-vaisseau-base%22%20label%3Adev)
- [Tout le chantier (dev, décisions, tests)](https://github.com/Mido509/dino-survival/issues?q=is%3Aopen%20label%3A%22chantier%3A06-vaisseau-base%22)

## Questions de conception ouvertes

- Quels modules, à quel prix, que débloquent-ils ?
- Bases secondaires loin du vaisseau ?

## Tests en jeu liés

Kanban « Tests manuels », labels : `test:soute`, `test:palissades`, `test:postes`.

## Décisions

_Aucune décision enregistrée dans ce chantier pour l'instant. Noter ici chaque choix validé par Mido, avec sa date._

## Démarrer une conversation sur ce chantier

Dans le projet claude.ai « projet de jeu vidéo », nouvelle conversation, premier message :

```
Chantier 06 : Vaisseau et base.
Lis claude/chantiers/00_feuille_de_route.md et claude/chantiers/06_vaisseau-base.md,
puis claude/etat_des_lieux.md et claude/passation.md.
On ne travaille que sur ce chantier. Commence par me proposer la prochaine tâche.
```
