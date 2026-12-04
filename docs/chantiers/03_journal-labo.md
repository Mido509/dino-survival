# Chantier 03 : Journal et labo

**Périmètre** : Fiches des espèces et de la flore, observation, échantillons, analyse au labo, module pour les boss.

**Label GitHub** : `chantier:03-journal-labo` (tâches de dev : label `dev` en plus ; tests : label `test`)

## Fichiers principaux

- `scripts/world/codex.gd`
- `data/codex.json`
- `scripts/ui/hud.gd (panneau Journal)`

## Fait

- Observation : fiche partielle. Apprivoisement ou analyse d'échantillon : fiche complète.
- Analyse au labo : énergie et durée, un échantillon à la fois, progression hors ligne.
- Module d'analyse avancée nécessaire pour les boss. Flore documentée à la récolte.

## À faire

- [ ] Les échantillons des 44 espèces ajoutées avec l'atlas n'ont pas de nom dans data/items.json : ils s'affichent avec leur identifiant brut (« echantillon_proterosuchus »). Leur donner un nom.
- [ ] Décider ce que rapporte un journal complet (récompenses, déblocages).

## Questions de conception ouvertes

- Que rapporte une fiche complète, un pourcentage du journal, un journal entier d'ère ?
- Le journal sert-il de condition pour quitter une ère ?

## Tests en jeu liés

Kanban « Tests manuels », labels : `test:journal`.

## Décisions

_Aucune décision enregistrée dans ce chantier pour l'instant. Noter ici chaque choix validé par Mido, avec sa date._

## Démarrer une conversation sur ce chantier

Dans le projet claude.ai « projet de jeu vidéo », nouvelle conversation, premier message :

```
Chantier 03 : Journal et labo.
Lis claude/chantiers/00_feuille_de_route.md et claude/chantiers/03_journal-labo.md,
puis claude/etat_des_lieux.md et claude/passation.md.
On ne travaille que sur ce chantier. Commence par me proposer la prochaine tâche.
```
