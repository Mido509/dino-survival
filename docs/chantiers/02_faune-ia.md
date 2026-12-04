# Chantier 02 : Faune et IA

**Périmètre** : Espèces (données, stats, sprites), comportement des dinos sauvages et apprivoisés, habitats, espèces cachées, monture.

**Label GitHub** : `chantier:02-faune-ia` (tâches de dev : label `dev` en plus ; tests : label `test`)

## Fichiers principaux

- `scripts/dino/dino.gd`
- `scripts/data/species_data.gd`
- `data/species/*.tres`
- `data/atlas/trias.json`
- `tools/build_trias_species.py`
- `tools/build_dino_sprites.py`

## Fait

- 50 espèces de l'atlas : 26 terrestres, 9 marines, 5 amphibiens, 5 ptérosaures, 5 mammaliaformes.
- Stats par une formule unique (taille, régime). Grands carnivores lents et rares près du vaisseau.
- Habitats : terre, eau douce, mer, air. Activité jour, nuit ou toujours. 5 espèces cachées.
- Alliés : suivre, rester, attaquer ; défense du joueur, repli si blessés. Monture des herbivores de 3 m et plus.

## À faire

- [ ] Régler les stats après les tests en jeu (EQU, FAU).
- [ ] Petits mammaliaformes (9 px) difficiles à voir : contour, taille minimale ou indicateur.
- [ ] Un carnivore qu'on vient d'apprivoiser reste longtemps sans combattre (seuil de repli à 25 % des PV) : le soigner à l'apprivoisement ?
- [ ] Comportements de groupe : troupeaux, meutes.

## Questions de conception ouvertes

- Que peut-on faire avec les nageurs et les volants, à part les documenter ?
- Reproduction ou élevage des dinos apprivoisés ?

## Tests en jeu liés

Kanban « Tests manuels », labels : `test:faune`, `test:equilibrage`.

## Décisions

_Aucune décision enregistrée dans ce chantier pour l'instant. Noter ici chaque choix validé par Mido, avec sa date._

## Démarrer une conversation sur ce chantier

Dans le projet claude.ai « projet de jeu vidéo », nouvelle conversation, premier message :

```
Chantier 02 : Faune et IA.
Lis claude/chantiers/00_feuille_de_route.md et claude/chantiers/02_faune-ia.md,
puis claude/etat_des_lieux.md et claude/passation.md.
On ne travaille que sur ce chantier. Commence par me proposer la prochaine tâche.
```
