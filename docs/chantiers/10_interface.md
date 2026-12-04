# Chantier 10 : Interface

**Périmètre** : HUD, menus, panneaux, carte [M], touches, options, manette, accessibilité.

**Label GitHub** : `chantier:10-interface` (tâches de dev : label `dev` en plus ; tests : label `test`)

## Fichiers principaux

- `scripts/ui/`
- `scripts/ui/map_view.gd`
- `scripts/ui/controls.gd`

## Fait

- HUD, panneaux artisanat, inventaire, vaisseau, poste, journal, dialogue, voyage.
- Carte [M] avec brouillard d'exploration (off, explored, full). Touches réglables (Pause > Touches).

## À faire

- [ ] Menu d'options (volume, plein écran, langue).
- [ ] Manette (Steam Deck).
- [ ] Habillage graphique des panneaux (aujourd'hui fonctionnels mais bruts).

## Questions de conception ouvertes

- Le jeu sera-t-il traduit (anglais au moins pour Steam) ?

## Tests en jeu liés

Kanban « Tests manuels », labels : `test:menu`, `test:carte-m`.

## Décisions

_Aucune décision enregistrée dans ce chantier pour l'instant. Noter ici chaque choix validé par Mido, avec sa date._

## Démarrer une conversation sur ce chantier

Dans le projet claude.ai « projet de jeu vidéo », nouvelle conversation, premier message :

```
Chantier 10 : Interface.
Lis claude/chantiers/00_feuille_de_route.md et claude/chantiers/10_interface.md,
puis claude/etat_des_lieux.md et claude/passation.md.
On ne travaille que sur ce chantier. Commence par me proposer la prochaine tâche.
```
