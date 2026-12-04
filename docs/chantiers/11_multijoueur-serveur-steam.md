# Chantier 11 : Multijoueur, serveur et Steam

**Périmètre** : Réseau, coop, poignée de main, serveur dédié, Docker, sauvegardes, intégration Steam, export.

**Label GitHub** : `chantier:11-multijoueur-serveur-steam` (tâches de dev : label `dev` en plus ; tests : label `test`)

## Fichiers principaux

- `scripts/net/`
- `scripts/world/save_game.gd`
- `docker/`
- `tests/server_test.sh`

## Fait

- Coop à 4, hôte qui simule tout. Poignée de main : version, mot de passe, place libre, carte envoyée.
- Serveur dédié : server.cfg, pause réglable, commandes par fichier, fichiers Docker.

## À faire

- [ ] Construire et lancer l'image Docker sur vubuntu (jamais essayé).
- [ ] Authentification Steam (aujourd'hui n'importe qui peut se faire passer pour un autre joueur).
- [ ] Préréglages d'export Windows et serveur Linux, page Steam, titre définitif.
- [ ] Le client fige quelques secondes en recevant la carte : la garder en cache.

## Questions de conception ouvertes

- Jeu en ligne par Steam (relais, invitations) ou seulement IP directe ?

## Tests en jeu liés

Kanban « Tests manuels », labels : `test:coop`, `test:chargement`, `test:serveur`.

## Décisions

_Aucune décision enregistrée dans ce chantier pour l'instant. Noter ici chaque choix validé par Mido, avec sa date._

## Démarrer une conversation sur ce chantier

Dans le projet claude.ai « projet de jeu vidéo », nouvelle conversation, premier message :

```
Chantier 11 : Multijoueur, serveur et Steam.
Lis claude/chantiers/00_feuille_de_route.md et claude/chantiers/11_multijoueur-serveur-steam.md,
puis claude/etat_des_lieux.md et claude/passation.md.
On ne travaille que sur ce chantier. Commence par me proposer la prochaine tâche.
```
