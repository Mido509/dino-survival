# Chantier 07 : Progression et équilibrage

**Périmètre** : La boucle du Trias de l'arrivée au boss, durée, difficulté, boss, saut vers l'ère suivante. Décide de l'ordre de tout le reste.

**Label GitHub** : `chantier:07-progression-equilibrage` (tâches de dev : label `dev` en plus ; tests : label `test`)

## Fichiers principaux

- `data/*.json (valeurs)`
- `scripts/dino/boss.gd`
- `tools/build_trias_species.py`

## Fait

- Boss Postosuchus (600 PV, charge, morsure) dans son arène, échantillon pour le labo.
- Formule de stats unique pour les espèces.

## À faire

- [ ] Écrire la boucle du Trias étape par étape (première heure, milieu, boss) avec une durée cible.
- [ ] En déduire l'ordre des recettes, armes, modules, quêtes.
- [ ] Équilibrer après les tests en jeu.

## Questions de conception ouvertes

- Combien d'heures pour finir le Trias ?
- Qu'est-ce qui ouvre le combat contre le boss : un niveau d'équipement, une quête, le journal ?

## Tests en jeu liés

Kanban « Tests manuels », labels : `test:boss-saut`, `test:equilibrage`, `test:ressenti`.

## Décisions

_Aucune décision enregistrée dans ce chantier pour l'instant. Noter ici chaque choix validé par Mido, avec sa date._

## Démarrer une conversation sur ce chantier

Dans le projet claude.ai « projet de jeu vidéo », nouvelle conversation, premier message :

```
Chantier 07 : Progression et équilibrage.
Lis claude/chantiers/00_feuille_de_route.md et claude/chantiers/07_progression-equilibrage.md,
puis claude/etat_des_lieux.md et claude/passation.md.
On ne travaille que sur ce chantier. Commence par me proposer la prochaine tâche.
```
