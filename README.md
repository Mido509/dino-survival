# dino-survival (titre provisoire)

Survie-craft 2D vue de dessus, progression par boss, capture de dinosaures. Coop jusqu'à 4 joueurs, l'hôte fait autorité.
Moteur : **Godot 4.7.1**.

## Lancer le prototype
Ouvrir le projet dans Godot 4.7.1, lancer la scène principale.
- **Jouer seul / Héberger** : démarre une partie (port 24680).
- **Rejoindre** : entrer l'IP de l'hôte.

Touches : ZQSD / WASD / flèches pour bouger, Espace pour frapper ou récolter, E pour donner un breuvage,
R pour changer l'ordre des alliés, 1 / 2 / 3 pour fabriquer hache / breuvage d'herbes / breuvage de chair.

Règles du prototype :
- Apprivoisement par breuvage (une recette par régime, recette spéciale possible par espèce via `special_brew`) :
  - herbivore : breuvage d'herbes (2 fougères + 1 prêle), sans combat ; il est attiré si tu portes le breuvage
  - carnivore : breuvage de chair (2 viandes + 1 cycas), seulement une fois affaibli
  - le breuvage est consommé à chaque tentative
- Un dino sauvage meurt à 0 PV et donne de la viande.
- Récolte : arbre → bois (x2 avec la hache), rocher → pierre, buisson → fibre, plantes → fougère, prêle, cycas. Les ressources repoussent.
- Hache : 3 bois + 2 pierres + 2 fibres.
- Alliés : ordres suivre / attaquer ma cible / rester ici. Ils défendent toujours leur propriétaire.
- Retenue : les alliés arrêtent de frapper un dino sauvage sous 30 % de PV, pour laisser la capture au joueur.
- Un allié mis K.O. retourne au vaisseau (stockage en mémoire pour l'instant).
- Un joueur à 0 PV réapparaît au vaisseau (centre de la carte) après 3 secondes.
- Un herbivore blessé fuit 3 secondes puis s'arrête.

## Sauvegarde
- Une sauvegarde par monde, chez l'hôte : `user://saves/<monde>.json` (sous Windows : `%APPDATA%\Godot\app_userdata\Dino Survival (titre provisoire)\saves\`).
- Automatique toutes les 60 s et à la fermeture, manuelle avec F5. Écriture via un fichier temporaire, pour ne jamais laisser une sauvegarde à moitié écrite.
- Joueurs retrouvés par leur identifiant stable (plus tard le Steam ID) : position, vie, inventaire, ordre des alliés.
- Un joueur qui quitte : ses dinos passent en stase dans le vaisseau, et ressortent quand il revient.
- Ligne de commande : `--world=NOM` (monde à charger, « monde » par défaut), `--fresh` (repartir de zéro).

## Tests (sans écran)
```
GODOT=godot tests/run_all.sh    # tout
```
- `run_tests.gd` : tests unitaires
- `net_test.sh` : coop hôte + client (boucle complète jouée par un robot)
- `save_test.sh` : sauvegarde puis rechargement d'un monde
- `rejoin_test.sh` : un joueur part puis revient, ses dinos ressortent du vaisseau

## Structure
- `data/species/` : une espèce = un fichier `.tres` (aucun code à écrire)
- `data/items.json`, `data/recipes.json`, `data/resource_nodes.json` : objets, recettes, ressources (équilibrage sans code)
- `scripts/components/` : vie, capture
- `scripts/dino/` : créature, fiche autonome de dino (`DinoRecord`, identifiant stable du propriétaire)
- `scripts/net/` : réseau (autoload `Net`)
- `scripts/world/` : monde du prototype, bot de test
