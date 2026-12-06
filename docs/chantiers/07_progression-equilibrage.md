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
- Bilan chiffré : `tools/balance_report.py` (rapport dans `docs/equilibrage/rapport_trias.md`, `--check` pour les alertes).
- 2026-12-05 : première passe (#200) : la lance gagne en portée (42, fer 44) et en cadence (0,5 s) pour rester utile face à l'épée.

## À faire

La liste des tâches vit dans les issues GitHub, pas ici. Une issue fermée = fait.

- [Tâches de dev du chantier](https://github.com/Mido509/dino-survival/issues?q=is%3Aopen%20label%3A%22chantier%3A07-progression-equilibrage%22%20label%3Adev)
- [Tout le chantier (dev, décisions, tests)](https://github.com/Mido509/dino-survival/issues?q=is%3Aopen%20label%3A%22chantier%3A07-progression-equilibrage%22)

## Questions de conception ouvertes

- Combien d'heures pour finir le Trias ?
- Qu'est-ce qui ouvre le combat contre le boss : un niveau d'équipement, une quête, le journal ?

## Tests en jeu liés

Kanban « Tests manuels », labels : `test:boss-saut`, `test:equilibrage`, `test:ressenti`.

## Décisions

Document de travail : https://claude.ai/artifact/D4ntWrxeEwvuY6uhTEq72P (onglet « Boucle du Trias » : 4 paliers ; onglet « Recettes par palier » : cahier des charges du chantier 05).

- 2026-12-04 : durée visée 8 à 10 h par ère, en solo. Paliers : arrivée (0 à 1 h 30), expansion (1 h 30 à 4 h), maîtrise (4 h à 7 h), gardien (7 h à 9 h).
- 2026-12-04 : le boss s'ouvre par une offrande en 3 composants : cœur d'ancien (combat), sceau d'un peuple (un seul suffit, les autres aident contre le boss), essence temporelle (labo). Plus tard, des sous-composants pour fabriquer chacun.
- 2026-12-04 : seuil du journal pour l'essence : 30 à 35 fiches complètes sur 50, réglable.
- 2026-12-04 : élites (espèces existantes avec un attribut), 3 mini-boss (Reine des Coelophysis, vieux Fasolasuchus, Plateosaurus ancien), 3 boss de faction (Saurosuchus de l'épave, Prestosuchus sacré, Allosaurus venu du Jurassique).
- 2026-12-04 : faim et nourriture à ajouter (chantier 05), cuisine plus tard.
- 2026-12-05 : tiers de matériaux : bois, pierre, cuivre (palier 2, pied des falaises), fer (palier 3, plateau aride). Os et cuir servent aux armures, à la selle et aux repas. Autres minerais possibles plus tard.
- 2026-12-05 : boss Postosuchus à 800 PV en solo (au lieu de 600), +60 % par joueur inchangé. À appliquer avec les armes de fer (#235).
- 2026-12-05 : la monture demande une selle (palier 2). Deux nouveaux postes : séchoir à peaux et fonderie.
- 2026-12-05 : ordre des chantiers après le 07 : 05, 06, 04, 03, 02.
- 2026-12-06 : les PV du boss suivent la meilleure arme létale du groupe à l'invocation : pierre 600, cuivre 800, fer 1000 en solo, puis +60 % par joueur (`data/boss.json`).
- 2026-12-06 : barème revu à pierre 600, cuivre 700, fer 800. Mesures Codex : avec 600/800/1000 il fallait environ 22 s de frappe à chaque palier, une meilleure arme ne servait à rien. Avec 600/700/800 : environ 22 s, 20 s, 17 s.

## Démarrer une conversation sur ce chantier

Dans le projet claude.ai « projet de jeu vidéo », nouvelle conversation, premier message :

```
Chantier 07 : Progression et équilibrage.
Lis claude/chantiers/00_feuille_de_route.md et claude/chantiers/07_progression-equilibrage.md,
puis claude/etat_des_lieux.md et claude/passation.md.
On ne travaille que sur ce chantier. Commence par me proposer la prochaine tâche.
```
