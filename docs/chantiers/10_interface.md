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
- Carte [M] : repaires des mini-boss et avant-postes (#333).
- Menu d'options : volumes, plein écran, synchronisation verticale, aide des touches (#207).
- Habillage pixel art commun à toutes les fenêtres (#209).
- Manette, Steam Deck (#208).
- Police pixel Pixel Operator 8, CC0 (PR #354).
- Jeu en français et en anglais, choix dans Options (#335).

## À faire

La liste des tâches vit dans les issues GitHub, pas ici. Une issue fermée = fait.

- [Tâches de dev du chantier](https://github.com/Mido509/dino-survival/issues?q=is%3Aopen%20label%3A%22chantier%3A10-interface%22%20label%3Adev)
- [Tout le chantier (dev, décisions, tests)](https://github.com/Mido509/dino-survival/issues?q=is%3Aopen%20label%3A%22chantier%3A10-interface%22)

## Questions de conception ouvertes

- Autres langues après le français et l'anglais ?
- Police définitive : à revoir avec tout le graphisme (chantier 08).

## Tests en jeu liés

Kanban « Tests manuels », labels : `test:menu`, `test:carte-m`.

## Décisions

- 2026-12-06 : Mido autorise la fusion des PR vertes du chantier sans redemander.
- 2026-12-06 : jeu en français et en anglais dès le début (#335).
- 2026-12-06 : oui à une police pixel ; tout l'aspect graphique sera retravaillé (chantier 08).

Choix faits par Claude, pas encore validés par Mido (à juger avec les cartes de test) : palette bronze et bois sombre ; disposition de la manette (voir `Controls.PAD_BUTTONS`) ; manette non réglable en jeu (Steam Input s'en charge) ; repaires visibles sur la carte dès que leur zone est explorée.

## Démarrer une conversation sur ce chantier

Dans le projet claude.ai « projet de jeu vidéo », nouvelle conversation, premier message :

```
Chantier 10 : Interface.
Lis claude/chantiers/00_feuille_de_route.md et claude/chantiers/10_interface.md,
puis claude/etat_des_lieux.md et claude/passation.md.
On ne travaille que sur ce chantier. Commence par me proposer la prochaine tâche.
```
