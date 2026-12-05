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

Les tâches sont des issues GitHub : #238 zone de construction, #196 champ de force revu, #239 système de modules, #240 modules du palier 2, #241 modules du palier 3, #226 labo avancé, #242 avant-postes, #197 image des pierres de passage.

## Questions de conception ouvertes

- Soute : reste-t-elle illimitée ? Le code ne montre pas de limite, à confirmer en jeu.
- Effet chiffré de l'infirmerie : dépend du temps de retour d'un allié K.O. (chantier 02).
- Rayons, coûts et recettes : valeurs de départ à régler après les tests en jeu.

## Tests en jeu liés

Kanban « Tests manuels », labels : `test:soute`, `test:palissades`, `test:postes`.

## Décisions

Document de conception validé : https://claude.ai/artifact/9Kf15bfDLHCcDUo22xnmTF

- 2026-12-05 : les postes d'artisanat et le poste de travail se posent seulement dans une zone de construction : 600 px autour du vaisseau, 300 px autour d'un avant-poste. Palissades, portails et feu de camp se posent partout.
- 2026-12-05 : la zone de construction est séparée du champ de force, plus petit, qui protège et coûte de l'énergie.
- 2026-12-05 : champ revu : rayons 150, 250, 400 px, coût 1, 2, 4 par minute, niveau 4 à 600 px avec un module. Il ne consomme que si un joueur est là (actif) ou si un dino travaille (veille, niveau 1). Sinon il est au repos.
- 2026-12-05 : 6 modules en liste fixe, fabriqués à la fonderie, installés une fois, qui voyagent avec le vaisseau. Palier 2 : Réservoir, Générateur 1, Infirmerie. Palier 3 : Labo avancé, Générateur 2, Champ étendu (pièce d'épave des Égarés).
- 2026-12-05 : avant-postes : balise à la fonderie, 2 au plus par ère, zone de 300 px, petit champ avec sa propre réserve au charbon, coffre, pierre de passage intégrée.

## Démarrer une conversation sur ce chantier

Dans le projet claude.ai « projet de jeu vidéo », nouvelle conversation, premier message :

```
Chantier 06 : Vaisseau et base.
Lis claude/chantiers/00_feuille_de_route.md et claude/chantiers/06_vaisseau-base.md,
puis claude/etat_des_lieux.md et claude/passation.md.
On ne travaille que sur ce chantier. Commence par me proposer la prochaine tâche.
```
